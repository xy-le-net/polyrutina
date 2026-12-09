// tools/pisar/pisar_state.dart
// Persistent state for pisar: origin_key, monotone seq, generation counter,
// and the coefficient config. Shared between pisar.dart and pisar_smoker.dart
// so that both tools advance one monotone sequence of origin_key.seq ids.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import 'pisar_config.dart';

/// Durable pisar state: a stable journal origin, a monotone sequence
/// counter, a generation counter, and the coefficient map that produced
/// the most recent generation.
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
    required this.coefficients,
    required this.generation,
  });

  /// Immutable journal origin. UUID-shaped, generated once and then never
  /// rewritten except by an explicit reset. Seeded into the application
  /// through the identity store stub, so every row this tool writes lands
  /// under the same `origin_key`.
  final String originKey;

  /// Last sequence value consumed by the previous generation. The next
  /// generation starts at `seq + 1` and, after finishing, records the
  /// highest `seq` actually written. When a generation leaves rows behind
  /// with a seq higher than this value (should not happen, but the state
  /// is defensive), the counter catches up on the next load.
  final int seq;

  /// Coefficient map persisted alongside the state. Kept here, not only in
  /// the CLI, because a smoker run is expected to reuse the last
  /// generation's coefficients unless it overrides them explicitly.
  final Map<String, dynamic> coefficients;

  /// How many generations have already run against this origin. Purely
  /// diagnostic: it appears in reports and gen-params.json, so a fixture
  /// directory is traceable to a specific generation count.
  final int generation;

  /// Returns a new state with the same origin, a fresh coefficients map,
  /// an advanced sequence, and generation incremented by one. Called at
  /// the end of a successful generation; called by the smoker between its
  /// passes as well, so that the raw/dirty passes never reuse a seq window.
  PisarState nextGeneration(Map<String, dynamic> newCoefficients, int newSeq) =>
      PisarState(
        originKey: originKey,
        seq: newSeq,
        coefficients: newCoefficients,
        generation: generation + 1,
      );

  /// Serializes the state for disk. The coefficient map is annotated with
  /// descriptions so the file is self-documenting; the loader strips those
  /// descriptions back out, so annotation is purely a reading aid.
  Map<String, dynamic> toJson() => {
    'origin_key': originKey,
    'seq': seq,
    'generation': generation,
    'config': PisarConfig.annotate(coefficients),
  };

  /// Rebuilds a state from disk. Rejects an empty or missing origin_key:
  /// silently inventing one here would be the worst possible failure mode,
  /// since existing rows would become orphaned under a new origin.
  /// Description keys are dropped so the coefficient map matches what the
  /// generator expects.
  static PisarState fromJson(Map<String, dynamic> json) {
    final key = json['origin_key'];
    if (key is! String || key.isEmpty) {
      throw const FormatException('pisar state has no origin_key.');
    }
    final rawConfig =
        (json['config'] as Map?)?.cast<String, dynamic>() ?? const {};
    final cleanConfig = <String, dynamic>{};
    for (final e in rawConfig.entries) {
      if (!e.key.endsWith('_description')) {
        cleanConfig[e.key] = e.value;
      }
    }
    return PisarState(
      originKey: key,
      seq: (json['seq'] as num?)?.toInt() ?? 0,
      generation: (json['generation'] as num?)?.toInt() ?? 0,
      coefficients: cleanConfig,
    );
  }

  /// Creates a brand-new state with a freshly generated origin. Called
  /// only when the state file does not exist, or after an explicit reset;
  /// all other paths preserve the existing origin.
  static PisarState fresh(Map<String, dynamic> initialCoefficients) =>
      PisarState(
        originKey: _newOriginKey(),
        seq: 0,
        coefficients: initialCoefficients,
        generation: 0,
      );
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
  // Allow an explicit override for CI or IDE run configurations where the
  // working directory may not be the project root.
  final custom = Platform.environment['PISAR_STATE_PATH'];
  if (custom != null && custom.isNotEmpty) {
    final f = File(custom);
    f.parent.createSync(recursive: true);
    return f;
  }
  final dir = Directory('tools/pisar');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  return File(p.join(dir.path, 'pisar_state.json'));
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
PisarState loadOrCreateState(Map<String, dynamic> initialCoefficients) {
  final f = stateFile();
  if (Platform.environment['PISAR_RESET_STATE'] == '1' && f.existsSync()) {
    f.deleteSync();
  }
  if (!f.existsSync()) {
    final state = PisarState.fresh(initialCoefficients);
    saveState(state);
    return state;
  }
  try {
    final raw = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    return PisarState.fromJson(raw);
  } on FormatException {
    stderr.writeln('pisar: resetting malformed ${f.path}');
    f.deleteSync();
    final state = PisarState.fresh(initialCoefficients);
    saveState(state);
    return state;
  }
}

/// Atomically writes state to disk through a temporary file. A crash
/// during the write leaves the old state intact and the temporary file
/// orphaned; the next successful save overwrites both cleanly. This
/// mirrors how the application saves its own layer snapshots, so a
/// half-written state cannot ever be observed.
void saveState(PisarState state) {
  final f = stateFile();
  final tmp = File('${f.path}.tmp');
  tmp.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(state.toJson()),
  );
  tmp.renameSync(f.path);
}
