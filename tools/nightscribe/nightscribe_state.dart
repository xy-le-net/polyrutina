// tools/nightscribe/nightscribe_state.dart
// Persistent state shared by the pipeline and the smoke harness. Keeps a
// single origin key and a monotonic sequence cursor so runs and passes
// reserve non-overlapping seq windows. The state file lives next to the
// config: tools/nightscribe/nightscribe_state.json. To reset, delete it;
// there is no reset flag.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Last consumed sequence value and the shared origin key.
class NightscribeState {
  /// Origin key shared by all runs of this state file.
  final String originKey;

  /// Last consumed seq value; the next reservation starts at seq + 1.
  final int seq;

  /// Coefficients used by the last generation, for reference and diffing.
  final Map<String, int> coefficients;

  /// Monotonic generation counter, incremented by each reservation.
  final int generation;

  const NightscribeState({
    required this.originKey,
    required this.seq,
    required this.coefficients,
    required this.generation,
  });

  /// Returns a new state with `count` sequence values reserved. The
  /// returned state carries the updated cursor and generation; the
  /// start of the reserved window is `seq + 1`.
  NightscribeState reserve(int count, {Map<String, int>? coefficients}) {
    if (count < 0) {
      throw ArgumentError.value(count, 'count', 'must be non-negative');
    }
    return NightscribeState(
      originKey: originKey,
      seq: seq + count,
      coefficients: coefficients ?? this.coefficients,
      generation: generation + 1,
    );
  }

  Map<String, dynamic> toJson() => {
    'origin_key': originKey,
    'seq': seq,
    'coefficients': coefficients,
    'generation': generation,
  };

  factory NightscribeState.fromJson(Map<String, dynamic> json) {
    final originKey = json['origin_key'];
    final seq = (json['seq'] as num?)?.toInt();
    if (originKey is! String || originKey.isEmpty) {
      throw const FormatException(
        'state: origin_key must be a non-empty string',
      );
    }
    if (seq == null || seq < 0) {
      throw const FormatException('state: seq must be a non-negative integer');
    }
    final coefficientsRaw = json['coefficients'];
    final coefficients = <String, int>{};
    if (coefficientsRaw is Map) {
      for (final key in coefficientsRaw.keys) {
        final value = (coefficientsRaw[key] as num?)?.toInt();
        if (value != null) coefficients[key.toString()] = value;
      }
    }
    return NightscribeState(
      originKey: originKey,
      seq: seq,
      coefficients: coefficients,
      generation: (json['generation'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Path of the shared state file, resolved against the working directory.
String nightscribeStateFile() => 'tools/nightscribe/nightscribe_state.json';

/// Loads the state from [path] or, if missing, creates a fresh one with a
/// random UUID-shaped origin key. A fresh state starts at seq 0 and
/// generation 0, so the first reservation begins at seq 1.
Future<NightscribeState> loadOrCreateState([String? path]) async {
  final target = File(path ?? nightscribeStateFile());
  if (await target.exists()) {
    final raw = await target.readAsString();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('state: file must be an object');
    }
    return NightscribeState.fromJson(decoded);
  }
  final rng = Random.secure();
  String hex(int n) =>
      List.generate(n, (_) => rng.nextInt(16).toRadixString(16)).join();
  final originKey = '${hex(8)}-${hex(4)}-${hex(4)}-${hex(4)}-${hex(12)}';
  final fresh = NightscribeState(
    originKey: originKey,
    seq: 0,
    coefficients: const {},
    generation: 0,
  );
  await saveState(fresh, target.path);
  return fresh;
}

/// Atomically writes [state] to [path] through a temporary file.
Future<void> saveState(NightscribeState state, [String? path]) async {
  final target = File(path ?? nightscribeStateFile());
  final directory = target.parent;
  if (!await directory.exists()) {
    await directory.create(recursive: true);
  }
  final tmp = File(
    '${target.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
  );
  try {
    await tmp.writeAsString(jsonEncode(state.toJson()), flush: true);
    await tmp.rename(target.path);
  } catch (_) {
    try {
      if (await tmp.exists()) await tmp.delete();
    } catch (_) {}
    rethrow;
  }
}
