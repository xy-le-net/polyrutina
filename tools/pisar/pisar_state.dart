// tools/pisar/pisar_state.dart
// Persistent identity for pisar: origin_key, monotone seq, generation
// counter. Shared between pisar.dart and pisar_smoker.dart so that both
// tools advance one monotone sequence of origin_key.seq ids.
//
// Configuration does NOT live here. PisarConfig is the single source of
// truth for run parameters: defaults come from the code, --flags override
// them, and gen-params.json records what was used. Persisting coefficients
// in state made the state override the config on every subsequent run,
// so editing the config had no effect once a state file existed. This
// class is now deliberately minimal.
//
// The file name itself comes from PisarArtifacts, so a rename touches
// the tuning file rather than this one.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import 'pisar_tuning.dart';

/// Durable pisar identity: a stable journal origin, a monotone sequence
/// counter, and a generation counter for diagnostics.
///
/// The state file is the only place that carries the journal origin across
/// runs; without it, each generation would invent a fresh origin and the
/// application would see every run as a different device. The smoker and
/// the direct generator deliberately share this file so that seq ranges
/// never overlap between their passes.
class PisarState {
  PisarState({
    required this.originKey,
    required this.seq,
    required this.generation,
  });

  /// Immutable journal origin. UUID-shaped, generated once and then never
  /// rewritten except by an explicit reset. Seeded into the application
  /// through the identity store stub, so every row this tool writes lands
  /// under the same `origin_key`.
  final String originKey;

  /// Last sequence value consumed by the previous generation. The next
  /// generation starts at `seq + 1` and, after finishing, records the
  /// highest `seq` actually written.
  final int seq;

  /// How many generations have already run against this origin. Purely
  /// diagnostic: it appears in reports and gen-params.json, so a fixture
  /// directory is traceable to a specific generation count.
  final int generation;

  /// Returns a new state with the same origin, an advanced sequence, and
  /// generation incremented by one. Called at the end of a successful
  /// generation; called by the smoker between its passes as well, so that
  /// the raw/dirty passes never reuse a seq window.
  PisarState nextGeneration(int newSeq) =>
      PisarState(originKey: originKey, seq: newSeq, generation: generation + 1);

  /// Serializes the state for disk. Only identity is persisted.
  Map<String, dynamic> toJson() => {
    'origin_key': originKey,
    'seq': seq,
    'generation': generation,
  };

  /// Rebuilds a state from disk. Rejects an empty or missing origin_key:
  /// silently inventing one here would be the worst possible failure mode,
  /// since existing rows would become orphaned under a new origin. Any
  /// 'config' field written by an older pisar is ignored on read; a fresh
  /// save drops it entirely.
  static PisarState fromJson(Map<String, dynamic> json) {
    final key = json['origin_key'];
    if (key is! String || key.isEmpty) {
      throw const FormatException('pisar state has no origin_key.');
    }
    return PisarState(
      originKey: key,
      seq: (json['seq'] as num?)?.toInt() ?? 0,
      generation: (json['generation'] as num?)?.toInt() ?? 0,
    );
  }

  /// Creates a brand-new state with a freshly generated origin. Called
  /// only when the state file does not exist, or after an explicit reset;
  /// all other paths preserve the existing origin.
  static PisarState fresh() =>
      PisarState(originKey: _newOriginKey(), seq: 0, generation: 0);
}

/// Generates a random UUID-shaped origin key (version 4 variant). Uses
/// Random.secure() so that two pisar states created in quick succession
/// cannot collide, and sets the version/variant nibbles correctly so the
/// value is a valid UUID as far as any downstream validator is concerned.
String _newOriginKey() {
  final rng = Random.secure();
  final b = List<int>.generate(16, (_) => rng.nextInt(256));
  // Version 4 (random UUID) and variant 10 (RFC 4122).
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int v) => v.toRadixString(16).padLeft(2, '0');
  final hex = b.map(h).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20, 32)}';
}

/// Absolute path to the state file, located next to this file so that both
/// tools (pisar and pisar_smoker) read and write the same file regardless
/// of the current working directory. The parent directory is created on
/// first use so that a fresh checkout does not require manual setup.
File stateFile() {
  final dir = Directory('tools/pisar');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  return File(p.join(dir.path, PisarArtifacts.stateFile));
}

/// Loads state from disk or creates it on first run. Never returns an
/// empty state: on creation, the state is immediately written to disk so
/// that subsequent runs (including pisar_smoker) see the same origin_key.
///
/// A malformed state file is treated as missing: it is deleted, a fresh
/// state is written, and a warning is printed. Silently reusing a broken
/// origin_key would be worse than starting over, and losing a single
/// generation's continuity is preferable to accumulating parse failures.
/// The environment variable PISAR_RESET_STATE=1 forces a fresh state and
/// is intended for deliberate clean runs, not for recovery.
PisarState loadOrCreateState() {
  final f = stateFile();
  if (Platform.environment['PISAR_RESET_STATE'] == '1' && f.existsSync()) {
    f.deleteSync();
  }
  if (!f.existsSync()) {
    final state = PisarState.fresh();
    saveState(state);
    return state;
  }
  try {
    final raw = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    return PisarState.fromJson(raw);
  } on FormatException {
    stderr.writeln('pisar: resetting malformed ${f.path}');
    f.deleteSync();
    final state = PisarState.fresh();
    saveState(state);
    return state;
  }
}

/// Atomically writes state to disk through a temporary file. A crash
/// during the write leaves the old state intact and the temporary file
/// orphaned; the next successful save overwrites both cleanly.
void saveState(PisarState state) {
  final f = stateFile();
  final tmp = File('${f.path}.tmp');
  tmp.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(state.toJson()),
  );
  tmp.renameSync(f.path);
}
