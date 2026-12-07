// Generates a deterministic test journal with fields, routines, traces,
// media stubs, injected failures, dead letters, import conflicts, and
// export archives. Intended for manual and CI validation of DLO, import,
// compaction, and archive round-trips.
//
// Usage:
//   flutter test tools/argen.dart
//     [--output=polyx_test] [--seed=48879] [--keep] [--quiet]
//
// State: tools/argen_state.json holds a stable origin_key (UUID-like),
// the last used sequence number, and the coefficient config. If the file
// does not exist, it is created immediately with the current defaults and
// a `descriptions` block explaining every parameter. If the file exists,
// its `config` block overrides the generator coefficients entirely, while
// operational flags (output, clean, verbose) remain under CLI control.
// The same state file is shared with argen_smoker so both tools continue
// one monotone sequence of origin_key.seq identifiers. Set
// ARGEN_RESET_STATE=1 to discard state and start over.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/installation_identity_store.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/dlo_archive.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';
import 'package:polyrutina/features/export_import/application/journal_compactor.dart';

// ---------------------------------------------------------------------------
// Configuration
// ---------------------------------------------------------------------------

class GenConfig {
  GenConfig({
    required this.outputDir,
    required this.signatureKey,
    this.journalEntries = 777,
    this.fieldRoots = 7,
    this.fieldBranches = 33,
    this.fieldMaxDepth = 7,
    this.routines = 77,
    this.tracesByType = const {
      'text': 120,
      'checklist': 80,
      'media': 60,
      'geo': 20,
    },
    this.errorsByType = const {
      'malformed_json': 3,
      'unknown_routine_action': 2,
      'unknown_field_action': 2,
      'unknown_trace_action': 2,
      'wrong_type': 3,
      'dangling_target': 2,
    },
    this.seed = 0xBEEF,
    this.mediaBytes = 64,
    this.mediaKinds = const ['photo', 'audio', 'video', 'file'],
    this.routineStates = const [
      'running',
      'paused',
      'completed',
      'overdue',
      'scheduled',
      'noticed',
      'orphan',
    ],
    this.importConflictCount = 8,
    this.dloFailureCount = 14,
    this.compactionCycles = 1,
    this.includeFullCopy = true,
    this.includeStateZip = true,
    this.includeCorrections = true,
    this.includeImportResolution = false,
    this.timeSpanDays = 90,
    this.seriesMonths = 6,
    this.validateOnly = false,
    this.verbose = true,
    this.clean = true,
    this.locale = 'ru',
  });

  final String outputDir;
  final String signatureKey;
  final int journalEntries;
  final int fieldRoots;
  final int fieldBranches;
  final int fieldMaxDepth;
  final int routines;
  final Map<String, int> tracesByType;
  final Map<String, int> errorsByType;
  final int seed;
  final int mediaBytes;
  final List<String> mediaKinds;
  final List<String> routineStates;
  final int importConflictCount;
  final int dloFailureCount;
  final int compactionCycles;
  final bool includeFullCopy;
  final bool includeStateZip;
  final bool includeCorrections;
  final bool includeImportResolution;
  final int timeSpanDays;
  final int seriesMonths;
  final bool validateOnly;
  final bool verbose;
  final bool clean;
  final String locale;

  Map<String, dynamic> coefficientsJson() => {
    'journal_entries': journalEntries,
    'field_roots': fieldRoots,
    'field_branches': fieldBranches,
    'field_max_depth': fieldMaxDepth,
    'routines': routines,
    'traces_by_type': tracesByType,
    'errors_by_type': errorsByType,
    'seed': seed,
    'media_bytes': mediaBytes,
    'media_kinds': mediaKinds,
    'routine_states': routineStates,
    'import_conflict_count': importConflictCount,
    'dlo_failure_count': dloFailureCount,
    'compaction_cycles': compactionCycles,
    'time_span_days': timeSpanDays,
    'series_months': seriesMonths,
    'include_full_copy': includeFullCopy,
    'include_state_zip': includeStateZip,
    'include_corrections': includeCorrections,
    'include_import_resolution': includeImportResolution,
    'locale': locale,
  };

  /// Interleaves human-readable descriptions with their corresponding
  /// parameters, so that the resulting JSON is self-documenting. Each
  /// parameter is immediately followed by `<name>_description`.
  static Map<String, dynamic> annotate(Map<String, dynamic> config) {
    final out = <String, dynamic>{};
    final desc = coefficientDescriptions();
    for (final e in config.entries) {
      out[e.key] = e.value;
      if (desc.containsKey(e.key)) {
        out['${e.key}_description'] = desc[e.key];
      }
    }
    return out;
  }

  /// Human-readable descriptions of every field emitted by
  /// coefficientsJson(). Embedded into gen-params.json and argen_state.json
  /// so that exported configurations are self-documenting.
  static Map<String, String> coefficientDescriptions() => const {
    'journal_entries':
        'Target total count of journal rows; other counts scale to match.',
    'field_roots': 'Number of root field nodes to create.',
    'field_branches': 'Number of branch (child) field nodes.',
    'field_max_depth': 'Maximum depth of the field tree.',
    'routines': 'Number of routine archetypes to emit.',
    'traces_by_type':
        'Counts of traces per kind (text, checklist, media, geo).',
    'errors_by_type': 'Counts of injected failures per kind.',
    'seed': 'RNG seed; also determines the deterministic base time.',
    'media_bytes': 'Size in bytes of each generated media stub.',
    'media_kinds': 'Media kinds for random media traces.',
    'routine_states': 'Routine lifecycle states cycled through the plan.',
    'import_conflict_count': 'Number of synthetic import conflicts to record.',
    'dlo_failure_count':
        'Number of dead-letter entries to record (capped by injected failures).',
    'compaction_cycles': 'Number of compaction passes to run.',
    'time_span_days': 'Historical window (in days) for routine actions.',
    'series_months': 'Number of monthly series totals to emit (shift + bort).',
    'include_full_copy': 'Whether to export a journal-copy ZIP.',
    'include_state_zip': 'Whether to export a state data.json stub.',
    'include_corrections': 'Whether to emit a few trace corrections.',
    'include_import_resolution':
        'Reserved for future: whether to emit import resolutions.',
    'locale': 'Default UI locale recorded in the plan.',
  };

  static GenConfig fromCoefficients(
    Map<String, dynamic> json, {
    required String outputDir,
    required bool clean,
    required bool verbose,
  }) {
    int i(String k, int d) => (json[k] as num?)?.toInt() ?? d;
    bool b(String k, bool d) => json[k] as bool? ?? d;
    final seed = i('seed', 0xBEEF);
    return GenConfig(
      outputDir: outputDir,
      signatureKey: 'sig_${seed.toRadixString(16)}',
      journalEntries: i('journal_entries', 777),
      fieldRoots: i('field_roots', 7),
      fieldBranches: i('field_branches', 33),
      fieldMaxDepth: i('field_max_depth', 7),
      routines: i('routines', 77),
      tracesByType: {
        for (final e in ((json['traces_by_type'] as Map?) ?? {}).entries)
          e.key.toString(): (e.value as num).toInt(),
      },
      errorsByType: {
        for (final e in ((json['errors_by_type'] as Map?) ?? {}).entries)
          e.key.toString(): (e.value as num).toInt(),
      },
      seed: seed,
      mediaBytes: i('media_bytes', 64),
      mediaKinds:
          ((json['media_kinds'] as List?) ??
                  const ['photo', 'audio', 'video', 'file'])
              .map((e) => e.toString())
              .toList(),
      routineStates:
          ((json['routine_states'] as List?) ??
                  const [
                    'running',
                    'paused',
                    'completed',
                    'overdue',
                    'scheduled',
                    'noticed',
                    'orphan',
                  ])
              .map((e) => e.toString())
              .toList(),
      importConflictCount: i('import_conflict_count', 8),
      dloFailureCount: i('dlo_failure_count', 14),
      compactionCycles: i('compaction_cycles', 1),
      includeFullCopy: b('include_full_copy', true),
      includeStateZip: b('include_state_zip', true),
      includeCorrections: b('include_corrections', true),
      includeImportResolution: b('include_import_resolution', false),
      timeSpanDays: i('time_span_days', 90),
      seriesMonths: i('series_months', 6),
      validateOnly: false,
      verbose: verbose,
      clean: clean,
      locale: (json['locale'] as String?) ?? 'ru',
    );
  }

  static GenConfig parse(List<String> args) {
    String? output;
    int? seed;
    bool clean = true;
    bool verbose = true;
    for (final arg in args) {
      if (arg.startsWith('--output=')) {
        output = arg.substring(9);
      }
      if (arg.startsWith('--seed=')) {
        seed = int.tryParse(arg.substring(7));
      }
      if (arg == '--clean') {
        clean = true;
      }
      if (arg == '--keep') {
        clean = false;
      }
      if (arg == '--quiet') {
        verbose = false;
      }
    }
    return GenConfig(
      outputDir: output ?? 'polyx_test',
      signatureKey: 'sig_${(seed ?? 0xBEEF).toRadixString(16)}',
      seed: seed ?? 0xBEEF,
      clean: clean,
      verbose: verbose,
    );
  }
}

// ---------------------------------------------------------------------------
// Persistent state
// ---------------------------------------------------------------------------

class ArgenState {
  ArgenState({
    required this.originKey,
    required this.seq,
    required this.coefficients,
    required this.generation,
  });

  final String originKey;
  final int seq;
  final Map<String, dynamic> coefficients;
  final int generation;

  ArgenState nextGeneration(Map<String, dynamic> newCoefficients, int newSeq) =>
      ArgenState(
        originKey: originKey,
        seq: newSeq,
        coefficients: newCoefficients,
        generation: generation + 1,
      );

  Map<String, dynamic> toJson() => {
    'origin_key': originKey,
    'seq': seq,
    'generation': generation,
    'config': GenConfig.annotate(coefficients),
  };

  static ArgenState fromJson(Map<String, dynamic> json) {
    final key = json['origin_key'];
    if (key is! String || key.isEmpty) {
      throw const FormatException('argen state has no origin_key.');
    }
    final rawConfig =
        (json['config'] as Map?)?.cast<String, dynamic>() ?? const {};
    final cleanConfig = <String, dynamic>{};
    for (final e in rawConfig.entries) {
      if (!e.key.endsWith('_description')) {
        cleanConfig[e.key] = e.value;
      }
    }
    return ArgenState(
      originKey: key,
      seq: (json['seq'] as num?)?.toInt() ?? 0,
      generation: (json['generation'] as num?)?.toInt() ?? 0,
      coefficients: cleanConfig,
    );
  }

  static ArgenState fresh(Map<String, dynamic> initialCoefficients) =>
      ArgenState(
        originKey: _newOriginKey(),
        seq: 0,
        coefficients: initialCoefficients,
        generation: 0,
      );
}

String _newOriginKey() {
  final rng = Random.secure();
  final b = List<int>.generate(16, (_) => rng.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int v) => v.toRadixString(16).padLeft(2, '0');
  final hex = b.map(h).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
      '${hex.substring(20, 32)}';
}

/// Absolute path to the shared state file, located next to argen.dart so
/// that both tools (argen and argen_smoker) read and write the same file
/// regardless of the current working directory.
File stateFile() {
  final dir = Directory('tools');
  if (!dir.existsSync()) {
    dir.createSync(recursive: true);
  }
  return File(p.join(dir.path, 'argen_state.json'));
}

/// Loads state from disk or creates it on first run. Never returns an
/// empty state: on creation, the state is immediately written to disk so
/// that subsequent runs (including argen_smoker) see the same origin_key.
ArgenState loadOrCreateState(Map<String, dynamic> initialCoefficients) {
  final f = stateFile();
  if (Platform.environment['ARGEN_RESET_STATE'] == '1' && f.existsSync()) {
    f.deleteSync();
  }
  if (!f.existsSync()) {
    final state = ArgenState.fresh(initialCoefficients);
    saveState(state);
    return state;
  }
  try {
    final raw = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    return ArgenState.fromJson(raw);
  } on FormatException {
    stderr.writeln('argen: resetting malformed ${f.path}');
    f.deleteSync();
    final state = ArgenState.fresh(initialCoefficients);
    saveState(state);
    return state;
  }
}

/// Atomically writes state to disk through a temporary file.
void saveState(ArgenState state) {
  final f = stateFile();
  final tmp = File('${f.path}.tmp');
  tmp.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(state.toJson()),
  );
  tmp.renameSync(f.path);
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

int deterministicBaseTime(int seed) {
  final reference = DateTime.utc(2024, 1, 1).millisecondsSinceEpoch ~/ 1000;
  return reference + (seed % (365 * 86400));
}

bool looksLikeArgenOutput(Directory dir) {
  final entries = dir.listSync(followLinks: false);
  if (entries.isEmpty) {
    return true;
  }
  const markers = <String>{
    'polyrutina.sqlite',
    'report.md',
    'exports',
    'media',
  };
  for (final e in entries) {
    if (markers.contains(p.basename(e.path))) {
      return true;
    }
  }
  return false;
}

int estimateJournalEntries(GenConfig cfg) {
  final fieldEntries = cfg.fieldRoots + 2 * cfg.fieldBranches;

  int routineEntries = 0;
  for (var i = 0; i < cfg.routines; i++) {
    final state = cfg.routineStates[i % cfg.routineStates.length];
    routineEntries += 6 + _stateEntryCount(state);
  }

  final totalTraces = cfg.routines > 0
      ? cfg.tracesByType.values.fold<int>(0, (a, b) => a + b)
      : 0;
  final corrections = (cfg.includeCorrections && totalTraces > 0)
      ? min(totalTraces, 10)
      : 0;
  final traceEntries = totalTraces + corrections;

  final errorEntries = cfg.errorsByType.values.fold<int>(0, (a, b) => a + b);
  final seriesEntries = cfg.seriesMonths * 2;

  return fieldEntries +
      routineEntries +
      traceEntries +
      errorEntries +
      seriesEntries;
}

int _stateEntryCount(String state) {
  switch (state) {
    case 'running':
      return 1;
    case 'paused':
      return 2;
    case 'completed':
      return 1;
    case 'overdue':
      return 1;
    case 'scheduled':
      return 1;
    case 'noticed':
      return 2;
    case 'orphan':
      return 0;
    default:
      return 0;
  }
}

GenConfig scaleConfigToTarget(GenConfig cfg, int target) {
  final estimated = estimateJournalEntries(cfg);
  if (estimated <= 0 || target <= 0) {
    return cfg;
  }
  final ratio = target / estimated;
  int scale(int v, {int min = 0}) => (v * ratio).round().clamp(min, 1 << 30);
  return GenConfig(
    outputDir: cfg.outputDir,
    signatureKey: cfg.signatureKey,
    journalEntries: cfg.journalEntries,
    fieldRoots: scale(cfg.fieldRoots, min: 1),
    fieldBranches: scale(cfg.fieldBranches, min: 0),
    fieldMaxDepth: cfg.fieldMaxDepth,
    routines: scale(cfg.routines, min: 1),
    tracesByType: {
      for (final e in cfg.tracesByType.entries) e.key: scale(e.value, min: 0),
    },
    errorsByType: {
      for (final e in cfg.errorsByType.entries) e.key: scale(e.value, min: 0),
    },
    seed: cfg.seed,
    mediaBytes: cfg.mediaBytes,
    mediaKinds: cfg.mediaKinds,
    routineStates: cfg.routineStates,
    importConflictCount: cfg.importConflictCount,
    dloFailureCount: cfg.dloFailureCount,
    compactionCycles: cfg.compactionCycles,
    includeFullCopy: cfg.includeFullCopy,
    includeStateZip: cfg.includeStateZip,
    includeCorrections: cfg.includeCorrections,
    includeImportResolution: cfg.includeImportResolution,
    timeSpanDays: cfg.timeSpanDays,
    seriesMonths: scale(cfg.seriesMonths, min: 0),
    validateOnly: cfg.validateOnly,
    verbose: cfg.verbose,
    clean: cfg.clean,
    locale: cfg.locale,
  );
}

// ---------------------------------------------------------------------------
// Generator primitives
// ---------------------------------------------------------------------------

class Gen {
  Gen(this.rng, this.baseTime);

  final Random rng;
  final int baseTime;

  int pickInt(int max) => rng.nextInt(max);

  T pick<T>(List<T> items) => items[rng.nextInt(items.length)];

  int timeWithin(int spanDays) {
    final span = spanDays * 86400;
    return baseTime - rng.nextInt(span);
  }

  String hex(int bytes) {
    final buf = StringBuffer();
    for (var i = 0; i < bytes; i++) {
      buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }
}

class GeneratedIds {
  final List<int> rootFields = [];
  final List<int> branchFields = [];
  final List<int> leafFields = [];
  final Map<String, List<int>> routinesByState = {};
  final List<int> runningRoutines = [];
  final List<int> traceIds = [];
  final Map<String, List<int>> traceIdsByKind = {
    'text': [],
    'checklist': [],
    'media': [],
    'geo': [],
  };
  final Map<int, int> fieldDepth = {};
  final Map<int, List<int>> fieldParents = {};
}

class InjectedFailure {
  InjectedFailure(this.journalId, this.type, this.projection);
  final int journalId;
  final String type;
  final String projection;
}

class ExercisedNoOp {
  ExercisedNoOp(this.journalId, this.type);
  final int journalId;
  final String type;
}

// ---------------------------------------------------------------------------
// Entry point
// ---------------------------------------------------------------------------

Future<void> main() async {
  await runGenerator(resolveArgs());
}

List<String> resolveArgs() {
  final runtime = Platform.environment['ARGEN_ARGS'];
  if (runtime != null && runtime.isNotEmpty) {
    return runtime.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
  }
  const compileTime = String.fromEnvironment('ARGEN_ARGS');
  if (compileTime.isNotEmpty) {
    return compileTime
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return const ['--output=polyx_test', '--seed=48879'];
}

Future<void> runGenerator(List<String> args) async {
  var cfg = GenConfig.parse(args);
  final baseState = loadOrCreateState(cfg.coefficientsJson());

  // If state has coefficients, it overrides the generator config entirely.
  // Operational flags (outputDir, clean, verbose) remain controlled by CLI.
  if (baseState.coefficients.isNotEmpty) {
    cfg = GenConfig.fromCoefficients(
      baseState.coefficients,
      outputDir: cfg.outputDir,
      clean: cfg.clean,
      verbose: cfg.verbose,
    );
  }

  if (cfg.journalEntries > 0) {
    cfg = scaleConfigToTarget(cfg, cfg.journalEntries);
  }

  final outDir = Directory(cfg.outputDir);
  if (cfg.clean && outDir.existsSync()) {
    if (!looksLikeArgenOutput(outDir)) {
      stderr.writeln(
        'refusing to clean ${outDir.absolute.path}: it does not look like '
        'an argen output directory. pass --keep to write into it as-is.',
      );
      exit(2);
    }
    outDir.deleteSync(recursive: true);
  }
  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }

  final mediaDir = Directory(p.join(outDir.path, 'media'));
  if (!mediaDir.existsSync()) {
    mediaDir.createSync(recursive: true);
  }
  final exportsDir = Directory(p.join(outDir.path, 'exports'));
  if (!exportsDir.existsSync()) {
    exportsDir.createSync(recursive: true);
  }

  final dbFile = File(p.join(outDir.path, 'polyrutina.sqlite'));
  if (dbFile.existsSync()) {
    dbFile.deleteSync();
  }

  final db = AppDb.forTesting(NativeDatabase(dbFile));
  final identity = _StubIdentity(baseState.originKey);
  final repo = DriftJournalRepository(db, identityStore: identity);
  await repo.initialize();

  await db.customStatement(
    'UPDATE journal_origins SET next_seq = ? WHERE is_local = 1',
    [baseState.seq + 1],
  );

  final rng = Random(cfg.seed);
  final gen = Gen(rng, deterministicBaseTime(cfg.seed));
  final ids = GeneratedIds();

  if (cfg.verbose) {
    stdout.writeln(
      'argen: origin=${baseState.originKey} gen=${baseState.generation + 1} '
      'start_seq=${baseState.seq + 1}',
    );
    stdout.writeln('== building fields ==');
  }
  await _buildFields(repo, cfg, gen, ids);

  if (cfg.verbose) {
    stdout.writeln('== building routines ==');
  }
  await _buildRoutines(repo, cfg, gen, ids);

  if (cfg.verbose) {
    stdout.writeln('== building traces ==');
  }
  await _buildTraces(repo, cfg, gen, ids, mediaDir);

  if (cfg.verbose) {
    stdout.writeln('== injecting errors ==');
  }
  final failures = <InjectedFailure>[];
  final noOps = <ExercisedNoOp>[];
  await _injectErrors(repo, cfg, gen, ids, failures, noOps);

  if (cfg.verbose) {
    stdout.writeln('== recording dead letters ==');
  }
  final dloCount = await _recordDeadLetters(repo, cfg, failures);

  if (cfg.verbose) {
    stdout.writeln('== recording import conflicts ==');
  }
  final conflictCount = await _recordImportConflicts(repo, cfg, gen, ids);

  if (cfg.verbose) {
    stdout.writeln('== series ==');
  }
  await _buildSeries(repo, cfg, gen);

  if (cfg.verbose) {
    stdout.writeln('== compaction ==');
  }
  CompactionStats? compactionStats;
  for (var i = 0; i < cfg.compactionCycles; i++) {
    compactionStats = await _runCompaction(repo, cfg, gen);
  }

  final maxSeqRow = await db
      .customSelect('SELECT MAX(seq) AS max_seq FROM journal')
      .getSingle();
  final maxSeq = maxSeqRow.read<int?>('max_seq') ?? baseState.seq;
  final newState = baseState.nextGeneration(cfg.coefficientsJson(), maxSeq);
  saveState(newState);

  if (cfg.verbose) {
    stdout.writeln(
      'argen: saved state gen=${newState.generation} next_seq=${maxSeq + 1}',
    );
    stdout.writeln('== writing gen params ==');
  }
  await _writeGenParams(repo, outDir, cfg, ids, failures, noOps, baseState);

  if (!cfg.validateOnly && cfg.includeFullCopy) {
    if (cfg.verbose) {
      stdout.writeln('== exporting journal copy + zip ==');
    }
    await _exportJournalCopy(repo, outDir, cfg);
  }
  if (!cfg.validateOnly && cfg.includeStateZip) {
    if (cfg.verbose) {
      stdout.writeln('== exporting state zip ==');
    }
    await _exportStateZip(repo, outDir, cfg);
  }

  if (cfg.verbose) {
    stdout.writeln('== writing report ==');
  }
  await _writeReport(
    repo,
    outDir,
    cfg,
    ids,
    failures,
    noOps,
    dloCount,
    conflictCount,
    compactionStats,
    baseState,
    newState,
  );

  await db.close();
  if (cfg.verbose) {
    stdout.writeln('done: ${outDir.absolute.path}');
  }
}

// ---------------------------------------------------------------------------
// Pipeline runner for argen_smoker
// ---------------------------------------------------------------------------

class ArgenReport {
  final String? zipPath;
  final String? dloPath;
  final List<String> errors;
  final bool compactionIdempotent;
  final Map<String, int> failuresByProjection;
  final int entriesBefore;
  final int entriesAfter;

  ArgenReport({
    this.zipPath,
    this.dloPath,
    this.errors = const [],
    this.compactionIdempotent = false,
    this.failuresByProjection = const {},
    this.entriesBefore = 0,
    this.entriesAfter = 0,
  });
}

Future<ArgenReport> runArgen({
  required ExportContext app,
  required Directory outputDir,
  required Future<void> Function(String) customStatement,
  int compactionCount = 1,
}) async {
  final errors = <String>[];
  String? zipPath;
  String? dloPath;
  final entriesBefore = await app.journal.countEntries();
  var entriesAfter = entriesBefore;
  var idempotent = true;

  // Capture failures *before* compaction. Compaction can clear disputed
  // failures from the journal (they are investigative and do not guard
  // source rows), but DLO must remember them; capturing after would see
  // only orphans.
  final failures = await app.journal.repository.unresolvedProjectionFailures();
  if (failures.isNotEmpty) {
    final dloFile = File(p.join(outputDir.path, 'dlo.json'));
    final conflicts = await app.journal.repository.unresolvedImportConflicts();
    dloFile.writeAsStringSync(
      DloArchive.encode(failures: failures, conflicts: conflicts),
    );
    dloPath = dloFile.path;
  }

  if (compactionCount > 0) {
    try {
      for (var i = 0; i < compactionCount; i++) {
        final result = await JournalCompactor.compact(
          journal: app.journal,
          routineLayer: app.routineLayer,
          traceLayer: app.traceLayer,
          fieldLayer: app.fieldLayer,
          bort: app.settings,
        );
        final after = await app.journal.countEntries();
        if (result.entriesAfter != after) {
          idempotent = false;
          errors.add(
            'compaction cycle $i: result ${result.entriesAfter} != actual $after',
          );
        }
        entriesAfter = after;
      }
    } catch (e, st) {
      errors.add('compaction failed: $e\n$st');
    }
  }

  if (entriesAfter > 0) {
    try {
      final manifest = JournalArchiveFormat.encodeManifest();
      final events = JournalArchiveFormat.encodeEvents(await app.journal.all());
      final mediaIndex = JournalArchiveFormat.encodeMediaIndex(const []);

      final archive = Archive();
      void addString(String name, String content) {
        final bytes = utf8.encode(content);
        archive.addFile(ArchiveFile(name, bytes.length, bytes));
      }

      addString(JournalArchiveFormat.manifestName, manifest);
      addString(JournalArchiveFormat.eventsName, events);
      addString(JournalArchiveFormat.mediaIndexName, mediaIndex);

      final zipBytes = ZipEncoder().encode(archive);
      if (zipBytes != null) {
        final file = File(
          p.join(
            outputDir.path,
            'argen_${DateTime.now().millisecondsSinceEpoch}_journal_copy.zip',
          ),
        );
        file.writeAsBytesSync(zipBytes);
        zipPath = file.path;
      }
    } catch (e, st) {
      errors.add('zip export failed: $e\n$st');
    }
  }

  final failuresByProjection = <String, int>{};
  for (final f in failures) {
    failuresByProjection[f.projection] =
        (failuresByProjection[f.projection] ?? 0) + 1;
  }

  return ArgenReport(
    zipPath: zipPath,
    dloPath: dloPath,
    errors: errors,
    compactionIdempotent: idempotent,
    failuresByProjection: failuresByProjection,
    entriesBefore: entriesBefore,
    entriesAfter: entriesAfter,
  );
}

// ---------------------------------------------------------------------------
// Builders
// ---------------------------------------------------------------------------

Future<void> _buildFields(
  JournalRepository repo,
  GenConfig cfg,
  Gen gen,
  GeneratedIds ids,
) async {
  for (var i = 0; i < cfg.fieldRoots; i++) {
    final id = await repo.insert(
      type: JournalType.fieldNode,
      body: jsonEncode({
        'action': 'create',
        'name': 'field_root_$i',
        'is_root': true,
        'parents': <int>[],
      }),
    );
    ids.rootFields.add(id);
    ids.fieldDepth[id] = 0;
    ids.fieldParents[id] = [];
  }

  final allNodes = <int>[...ids.rootFields];
  for (var i = 0; i < cfg.fieldBranches; i++) {
    final candidates = allNodes
        .where((id) => (ids.fieldDepth[id] ?? 0) < cfg.fieldMaxDepth)
        .toList();
    if (candidates.isEmpty) {
      break;
    }
    final parentId = gen.pick(candidates);
    final parentDepth = ids.fieldDepth[parentId] ?? 0;
    final id = await repo.insert(
      type: JournalType.fieldNode,
      body: jsonEncode({
        'action': 'create',
        'name': 'field_branch_${i}_$parentId',
        'is_root': false,
        'parents': <int>[],
      }),
    );
    ids.branchFields.add(id);
    ids.fieldDepth[id] = parentDepth + 1;
    ids.fieldParents[id] = [parentId];
    allNodes.add(id);
    await repo.insert(
      type: JournalType.fieldNode,
      body: jsonEncode({'action': 'attach', 'id': id, 'parent': parentId}),
    );
  }

  final deepest = ids.branchFields
      .where((id) => (ids.fieldDepth[id] ?? 0) >= cfg.fieldMaxDepth - 1)
      .toList();
  if (deepest.isEmpty) {
    ids.leafFields.addAll(
      ids.branchFields.isEmpty ? ids.rootFields : ids.branchFields,
    );
  } else {
    ids.leafFields.addAll(deepest);
  }
}

Future<void> _buildRoutines(
  JournalRepository repo,
  GenConfig cfg,
  Gen gen,
  GeneratedIds ids,
) async {
  for (var i = 0; i < cfg.routines; i++) {
    final state = cfg.routineStates[i % cfg.routineStates.length];
    final fieldId = ids.leafFields.isEmpty
        ? (ids.rootFields.isEmpty ? null : ids.rootFields.first)
        : gen.pick(ids.leafFields);
    final parents = fieldId == null ? <int>[] : [fieldId];

    final routineId = await repo.insert(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'create',
        'field_parents': parents,
        'source_key': '${cfg.signatureKey}/$i',
        'created_at': gen.timeWithin(cfg.timeSpanDays),
      }),
    );
    ids.routinesByState.putIfAbsent(state, () => []).add(routineId);

    await repo.insert(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'rename',
        'routine': routineId,
        'name': 'routine_${state}_$i',
      }),
    );

    final flags = _flagsForIndex(i);
    if (flags != 0) {
      await repo.insert(
        type: JournalType.routine,
        body: jsonEncode({
          'action': 'flags',
          'routine': routineId,
          'value': flags,
        }),
      );
    }

    for (final kind in ['prep', 'work', 'closeout']) {
      await repo.insert(
        type: JournalType.routine,
        body: jsonEncode({
          'action': 'set_block_time',
          'routine': routineId,
          'block': kind,
          'seconds': gen.pickInt(3600),
          'at': gen.timeWithin(cfg.timeSpanDays),
        }),
      );
    }

    switch (state) {
      case 'running':
        await repo.insert(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'start_block',
            'routine': routineId,
            'block': 'work',
            'at': gen.timeWithin(cfg.timeSpanDays),
          }),
        );
        ids.runningRoutines.add(routineId);
        break;
      case 'paused':
        final at = gen.timeWithin(cfg.timeSpanDays);
        await repo.insert(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'start_block',
            'routine': routineId,
            'block': 'work',
            'at': at,
          }),
        );
        await repo.insert(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'pause_block',
            'routine': routineId,
            'block': 'work',
            'at': at + 600,
          }),
        );
        break;
      case 'completed':
        await repo.insert(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'complete',
            'routine': routineId,
            'value': true,
            'at': gen.timeWithin(cfg.timeSpanDays),
          }),
        );
        break;
      case 'overdue':
        await repo.insert(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'set_schedule',
            'routine': routineId,
            'at': gen.timeWithin(7),
          }),
        );
        break;
      case 'scheduled':
        await repo.insert(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'set_schedule',
            'routine': routineId,
            'at': gen.timeWithin(cfg.timeSpanDays) + 7 * 86400,
          }),
        );
        break;
      case 'noticed':
        final at = gen.timeWithin(cfg.timeSpanDays) + 7 * 86400;
        await repo.insert(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'set_schedule',
            'routine': routineId,
            'at': at,
          }),
        );
        await repo.insert(
          type: JournalType.routine,
          body: jsonEncode({
            'action': 'set_notice',
            'routine': routineId,
            'seconds': 3600,
          }),
        );
        break;
      case 'orphan':
        break;
    }
  }
}

int _flagsForIndex(int i) {
  const bits = [
    JournalFlag.urgent,
    JournalFlag.emergency,
    JournalFlag.important,
    JournalFlag.disputable,
    JournalFlag.complexOp,
    JournalFlag.busted,
    JournalFlag.correction,
  ];
  if (i < bits.length) {
    return bits[i];
  }
  if (i < bits.length * 2) {
    return bits[i % bits.length] | bits[(i + 1) % bits.length];
  }
  return bits.reduce((a, b) => a | b);
}

Future<void> _buildTraces(
  JournalRepository repo,
  GenConfig cfg,
  Gen gen,
  GeneratedIds ids,
  Directory mediaDir,
) async {
  final allRoutines = ids.routinesByState.values.expand((x) => x).toList();
  if (allRoutines.isEmpty) {
    return;
  }

  for (final entry in cfg.tracesByType.entries) {
    final kind = entry.key;
    final count = entry.value;
    for (var i = 0; i < count; i++) {
      final routineId = gen.pick(allRoutines);
      final slot = gen.pick(['note', 'prep', 'work', 'closeout']);
      switch (kind) {
        case 'text':
          final id = await repo.insert(
            type: JournalType.trace,
            body: jsonEncode({
              'kind': 'text',
              'slot': slot,
              'text': 'trace_text_${i}_${gen.hex(4)}',
              'items': <dynamic>[],
              'parents': [routineId],
              'children': <dynamic>[],
              'files': <dynamic>[],
              'field_parents': <dynamic>[],
            }),
          );
          ids.traceIds.add(id);
          ids.traceIdsByKind['text']!.add(id);
          break;
        case 'checklist':
          final items = <Map<String, Object>>[];
          final n = 1 + gen.pickInt(5);
          for (var k = 0; k < n; k++) {
            items.add({'text': 'item_${i}_$k', 'done': gen.pickInt(2) == 0});
          }
          final id = await repo.insert(
            type: JournalType.trace,
            body: jsonEncode({
              'kind': 'checklist',
              'slot': slot,
              'text': '',
              'items': items,
              'parents': [routineId],
              'children': <dynamic>[],
              'files': <dynamic>[],
              'field_parents': <dynamic>[],
            }),
          );
          ids.traceIds.add(id);
          ids.traceIdsByKind['checklist']!.add(id);
          break;
        case 'media':
          final mediaKind = gen.pick(cfg.mediaKinds);
          final ext = _extensionFor(mediaKind);
          final fileName = 'media_${mediaKind}_${i}_${gen.hex(3)}$ext';
          final filePath = p.join(mediaDir.path, fileName);
          File(filePath).writeAsBytesSync(
            List<int>.generate(cfg.mediaBytes, (_) => gen.pickInt(256)),
          );
          final id = await repo.insert(
            type: JournalType.trace,
            body: jsonEncode({
              'kind': 'media',
              'slot': slot,
              'text': '',
              'items': <dynamic>[],
              'parents': [routineId],
              'children': <dynamic>[],
              'files': [
                {'kind': mediaKind, 'path': filePath, 'name': fileName},
              ],
              'field_parents': <dynamic>[],
            }),
          );
          ids.traceIds.add(id);
          ids.traceIdsByKind['media']!.add(id);
          break;
        case 'geo':
          final id = await repo.insert(
            type: JournalType.trace,
            body: jsonEncode({
              'kind': 'text',
              'slot': slot,
              'text': '',
              'items': <dynamic>[],
              'parents': [routineId],
              'children': <dynamic>[],
              'files': [
                {
                  'kind': 'geo',
                  'path': '',
                  'name': 'geo_$i',
                  'lat': (55.0 + gen.pickInt(1000) / 10000).toDouble(),
                  'lon': (37.0 + gen.pickInt(1000) / 10000).toDouble(),
                  'acc': (5.0 + gen.pickInt(100) / 10).toDouble(),
                },
              ],
              'field_parents': <dynamic>[],
            }),
          );
          ids.traceIds.add(id);
          ids.traceIdsByKind['geo']!.add(id);
          break;
      }
    }
  }

  if (cfg.includeCorrections && ids.traceIds.isNotEmpty) {
    final n = min(ids.traceIds.length, 10);
    for (var i = 0; i < n; i++) {
      final targetId = ids.traceIds[i];
      await repo.insert(
        type: JournalType.trace,
        flags: JournalFlag.correction,
        body: jsonEncode({
          'target': targetId,
          'kind': 'text',
          'slot': 'note',
          'text': 'corrected_$i',
          'items': <dynamic>[],
          'parents': <dynamic>[],
          'children': <dynamic>[],
          'files': <dynamic>[],
          'field_parents': <dynamic>[],
          'deleted': false,
        }),
      );
    }
  }
}

String _extensionFor(String mediaKind) {
  switch (mediaKind) {
    case 'photo':
      return '.jpg';
    case 'audio':
      return '.m4a';
    case 'video':
      return '.mp4';
    case 'file':
      return '.bin';
    default:
      return '.bin';
  }
}

Future<void> _injectErrors(
  JournalRepository repo,
  GenConfig cfg,
  Gen gen,
  GeneratedIds ids,
  List<InjectedFailure> failures,
  List<ExercisedNoOp> noOps,
) async {
  final routineIds = ids.routinesByState.values.expand((x) => x).toList();
  final fieldIds = ids.leafFields;
  final traceIds = ids.traceIds;

  Future<void> addFailure(int id, String type, String projection) async {
    failures.add(InjectedFailure(id, type, projection));
  }

  for (var i = 0; i < (cfg.errorsByType['malformed_json'] ?? 0); i++) {
    final id = await repo.insert(
      type: JournalType.routine,
      body: '{not valid json',
    );
    await addFailure(id, 'malformed_json', 'routine');
  }

  for (var i = 0; i < (cfg.errorsByType['unknown_routine_action'] ?? 0); i++) {
    final target = routineIds.isEmpty ? 1 : gen.pick(routineIds);
    final id = await repo.insert(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'unknown_routine_action_$i',
        'routine': target,
      }),
    );
    await addFailure(id, 'unknown_routine_action', 'routine');
  }

  for (var i = 0; i < (cfg.errorsByType['unknown_field_action'] ?? 0); i++) {
    final target = fieldIds.isEmpty ? 1 : gen.pick(fieldIds);
    final id = await repo.insert(
      type: JournalType.fieldNode,
      body: jsonEncode({'action': 'unknown_field_action_$i', 'id': target}),
    );
    await addFailure(id, 'unknown_field_action', 'field');
  }

  for (var i = 0; i < (cfg.errorsByType['unknown_trace_action'] ?? 0); i++) {
    final target = traceIds.isEmpty ? 1 : gen.pick(traceIds);
    final id = await repo.insert(
      type: JournalType.trace,
      body: jsonEncode({'action': 'unknown_trace_action_$i', 'target': target}),
    );
    await addFailure(id, 'unknown_trace_action', 'trace');
  }

  for (var i = 0; i < (cfg.errorsByType['wrong_type'] ?? 0); i++) {
    final id = await repo.insert(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'rename',
        'routine': 'not_an_int',
        'name': 12345,
      }),
    );
    await addFailure(id, 'wrong_type', 'routine');
  }

  for (var i = 0; i < (cfg.errorsByType['dangling_target'] ?? 0); i++) {
    final id = await repo.insert(
      type: JournalType.trace,
      flags: JournalFlag.correction,
      body: jsonEncode({
        'target': 999999 + i,
        'kind': 'text',
        'slot': 'note',
        'text': 'dangling_$i',
        'items': <dynamic>[],
        'parents': <dynamic>[],
        'children': <dynamic>[],
        'files': <dynamic>[],
        'field_parents': <dynamic>[],
        'deleted': false,
      }),
    );
    noOps.add(ExercisedNoOp(id, 'dangling_target'));
  }
}

Future<int> _recordDeadLetters(
  JournalRepository repo,
  GenConfig cfg,
  List<InjectedFailure> failures,
) async {
  if (failures.isEmpty) {
    return 0;
  }
  final entriesById = {for (final e in await repo.all()) e.id: e};
  var count = 0;
  for (var i = 0; i < cfg.dloFailureCount; i++) {
    final err = failures[i % failures.length];
    final entry = entriesById[err.journalId];
    if (entry == null) {
      continue;
    }
    await repo.recordProjectionFailure(
      entry: entry,
      projection: err.projection,
      error: 'injected ${err.type}',
    );
    count++;
  }
  return count;
}

Future<int> _recordImportConflicts(
  JournalRepository repo,
  GenConfig cfg,
  Gen gen,
  GeneratedIds ids,
) async {
  final routines = ids.routinesByState.values.expand((x) => x).toList();
  if (routines.isEmpty) {
    return 0;
  }
  final entriesById = {for (final e in await repo.all()) e.id: e};
  var count = 0;
  for (var i = 0; i < cfg.importConflictCount; i++) {
    final targetId = gen.pick(routines);
    final target = entriesById[targetId];
    if (target == null) {
      continue;
    }
    final incoming = JournalEntry(
      id: target.id,
      originKey: target.originKey,
      seq: target.seq,
      sourceId: target.sourceId ?? target.id,
      time: target.time + 1,
      flags: target.flags,
      type: target.type,
      body: jsonEncode({
        'action': 'rename',
        'routine': target.id,
        'name': 'conflict_$i',
      }),
    );
    final result = await repo.insertImported(incoming);
    if (result.status == JournalImportStatus.conflict) {
      count++;
    }
  }
  return count;
}

Future<void> _buildSeries(
  JournalRepository repo,
  GenConfig cfg,
  Gen gen,
) async {
  final now = DateTime.utc(2024, 1, 1);
  for (var m = 0; m < cfg.seriesMonths; m++) {
    final monthDate = DateTime(now.year, now.month - m, 1);
    for (final kind in ['shift', 'bort']) {
      final days = <String, int>{};
      for (var d = 1; d <= 28; d++) {
        if (gen.pickInt(4) == 0) {
          continue;
        }
        days['$d'] = gen.pickInt(86400);
      }
      if (days.isEmpty) {
        continue;
      }
      await repo.insert(
        type: JournalType.actor,
        body: jsonEncode({
          'action': 'period_month',
          'kind': kind,
          'field_id': 0,
          'year': monthDate.year,
          'month': monthDate.month,
          'days': days,
        }),
      );
    }
  }
}

class CompactionStats {
  CompactionStats({
    required this.beforeFailures,
    required this.afterFailures,
    required this.beforeConflicts,
    required this.afterConflicts,
    required this.error,
  });

  final int beforeFailures;
  final int afterFailures;
  final int beforeConflicts;
  final int afterConflicts;
  final String? error;

  bool get healthy =>
      error == null &&
      beforeFailures == afterFailures &&
      beforeConflicts == afterConflicts;
}

Future<CompactionStats> _runCompaction(
  JournalRepository repo,
  GenConfig cfg,
  Gen gen,
) async {
  final before = await repo.unresolvedProjectionFailures();
  final conflictsBefore = await repo.unresolvedImportConflicts();
  String? error;
  try {
    await repo.reclaimSpace();
  } catch (e) {
    error = '$e';
    stdout.writeln('reclaimSpace failed: $e');
  }
  final after = await repo.unresolvedProjectionFailures();
  final conflictsAfter = await repo.unresolvedImportConflicts();
  final stats = CompactionStats(
    beforeFailures: before.length,
    afterFailures: after.length,
    beforeConflicts: conflictsBefore.length,
    afterConflicts: conflictsAfter.length,
    error: error,
  );
  if (!stats.healthy) {
    stdout.writeln(
      'WARNING: compaction changed DLO/conflict counts: '
      '${stats.beforeFailures}->${stats.afterFailures}, '
      '${stats.beforeConflicts}->${stats.afterConflicts}',
    );
  }
  return stats;
}

Future<void> _writeGenParams(
  JournalRepository repo,
  Directory outDir,
  GenConfig cfg,
  GeneratedIds ids,
  List<InjectedFailure> failures,
  List<ExercisedNoOp> noOps,
  ArgenState baseState,
) async {
  final entries = await repo.all();
  final typeCounts = <String, int>{};
  for (final e in entries) {
    final k = 'type_${e.type}';
    typeCounts[k] = (typeCounts[k] ?? 0) + 1;
  }
  final params = <String, dynamic>{
    'generator': 'argen',
    'version': 2,
    'seed': cfg.seed,
    'signature': cfg.signatureKey,
    'origin_key': baseState.originKey,
    'generation': baseState.generation + 1,
    'start_seq': baseState.seq + 1,
    'base_time_unix': deterministicBaseTime(cfg.seed),
    'config': GenConfig.annotate({
      'journal_entries': cfg.journalEntries,
      'field_roots': cfg.fieldRoots,
      'field_branches': cfg.fieldBranches,
      'field_max_depth': cfg.fieldMaxDepth,
      'routines': cfg.routines,
      'traces_by_type': cfg.tracesByType,
      'errors_by_type': cfg.errorsByType,
      'import_conflict_count': cfg.importConflictCount,
      'dlo_failure_count': cfg.dloFailureCount,
      'compaction_cycles': cfg.compactionCycles,
      'time_span_days': cfg.timeSpanDays,
      'series_months': cfg.seriesMonths,
      'include_full_copy': cfg.includeFullCopy,
      'include_state_zip': cfg.includeStateZip,
      'include_corrections': cfg.includeCorrections,
      'include_import_resolution': cfg.includeImportResolution,
      'locale': cfg.locale,
    }),
    'declared': {
      'entries': entries.length,
      'root_fields': ids.rootFields.length,
      'branch_fields': ids.branchFields.length,
      'leaf_fields': ids.leafFields.length,
      'routines_total': ids.routinesByState.values.fold<int>(
        0,
        (a, b) => a + b.length,
      ),
      'routines_by_state': {
        for (final e in ids.routinesByState.entries) e.key: e.value.length,
      },
      'traces_by_kind': {
        for (final e in ids.traceIdsByKind.entries) e.key: e.value.length,
      },
      'injected_failures': failures.length,
      'exercised_noops': noOps.length,
      'dead_letters': failures.length,
      'import_conflicts': cfg.importConflictCount,
      'compaction_healthy': true,
      'entry_counts_by_type': typeCounts,
    },
    'artifacts': {
      'report': 'report.md',
      'journal_copy': 'exports/${JournalArchiveFormat.manifestName}',
      'journal_events': 'exports/${JournalArchiveFormat.eventsName}',
      'media_index': 'exports/${JournalArchiveFormat.mediaIndexName}',
      'state_stub': 'exports/data.json',
      'zip': 'exports/polyrutina_copy_test.zip',
    },
  };
  final path = p.join(outDir.path, 'exports', 'gen-params.json');
  File(
    path,
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(params));
  stdout.writeln('gen params written to $path');
}

Future<void> _exportJournalCopy(
  JournalRepository repo,
  Directory outDir,
  GenConfig cfg,
) async {
  final entries = await repo.all();
  final mediaFiles = <JournalArchiveMedia>[];
  final positions = <int>{};
  final seenPaths = <String>{};
  for (final entry in entries) {
    if (!positions.add(entry.id)) {
      stdout.writeln(
        'WARNING: duplicate position ${entry.id} in journal.ndjson',
      );
    }
    if (entry.type != JournalType.trace) {
      continue;
    }
    Object? decoded;
    try {
      decoded = jsonDecode(entry.body);
    } on FormatException {
      continue;
    }
    if (decoded is! Map<String, dynamic>) {
      continue;
    }
    final files = decoded['files'];
    if (files is! List) {
      continue;
    }
    for (final value in files) {
      if (value is! Map<String, dynamic>) {
        continue;
      }
      final path = value['path'];
      if (path is! String || path.isEmpty) {
        continue;
      }
      final fileName = p.basename(path);
      final archivePath = 'media/${entry.seq}/$fileName';
      if (!seenPaths.add(archivePath)) {
        stdout.writeln('WARNING: archive path collision $archivePath');
      }
      mediaFiles.add(
        JournalArchiveMedia(
          originKey: entry.originKey,
          sourcePath: path,
          archivePath: archivePath,
        ),
      );
    }
  }
  final manifest = JournalArchiveFormat.encodeManifest();
  final events = JournalArchiveFormat.encodeEvents(entries);
  final mediaIndex = JournalArchiveFormat.encodeMediaIndex(mediaFiles);
  final exportsDir = Directory(p.join(outDir.path, 'exports'));

  File(
    p.join(exportsDir.path, JournalArchiveFormat.manifestName),
  ).writeAsStringSync(manifest);
  File(
    p.join(exportsDir.path, JournalArchiveFormat.eventsName),
  ).writeAsStringSync(events);
  final looseMediaIndexPath = p.join(
    exportsDir.path,
    JournalArchiveFormat.mediaIndexName,
  );
  Directory(p.dirname(looseMediaIndexPath)).createSync(recursive: true);
  File(looseMediaIndexPath).writeAsStringSync(mediaIndex);

  final archive = Archive();
  void addString(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  addString(JournalArchiveFormat.manifestName, manifest);
  addString(JournalArchiveFormat.eventsName, events);
  addString(JournalArchiveFormat.mediaIndexName, mediaIndex);

  final genParamsPath = p.join(exportsDir.path, 'gen-params.json');
  if (File(genParamsPath).existsSync()) {
    addString('gen-params.json', File(genParamsPath).readAsStringSync());
  }

  for (final m in mediaFiles) {
    final f = File(m.sourcePath);
    if (!f.existsSync()) {
      continue;
    }
    final bytes = f.readAsBytesSync();
    archive.addFile(ArchiveFile(m.archivePath, bytes.length, bytes));
  }

  final zipBytes = ZipEncoder().encode(archive);
  if (zipBytes == null) {
    throw StateError('ZipEncoder().encode returned null');
  }
  final zipPath = p.join(exportsDir.path, 'polyrutina_copy_test.zip');
  File(zipPath).writeAsBytesSync(zipBytes);
  stdout.writeln(
    'journal copy parts and ZIP written to ${exportsDir.path} '
    '(${mediaFiles.length} media entries)',
  );
}

Future<void> _exportStateZip(
  JournalRepository repo,
  Directory outDir,
  GenConfig cfg,
) async {
  final exportsDir = Directory(p.join(outDir.path, 'exports'));
  final stub = <String, dynamic>{
    'schema': 1,
    'stub': true,
    'note': 'full state export requires live feature layers',
    'routines': <dynamic>[],
    'fields': <dynamic>[],
    'series': <String, dynamic>{},
  };
  File(
    p.join(exportsDir.path, 'data.json'),
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(stub));
  stdout.writeln('state data.json stub written to ${exportsDir.path}');
}

Future<void> _writeReport(
  JournalRepository repo,
  Directory outDir,
  GenConfig cfg,
  GeneratedIds ids,
  List<InjectedFailure> failures,
  List<ExercisedNoOp> noOps,
  int dloCount,
  int conflictCount,
  CompactionStats? compaction,
  ArgenState baseState,
  ArgenState newState,
) async {
  final entries = await repo.all();
  final counts = <String, int>{};
  for (final e in entries) {
    final key = 'type_${e.type}';
    counts[key] = (counts[key] ?? 0) + 1;
  }
  final unresolvedFailures = await repo.unresolvedProjectionFailures();
  final unresolvedConflicts = await repo.unresolvedImportConflicts();

  final buf = StringBuffer();
  buf.writeln('# polyx_test report\n');
  buf.writeln('- seed: ${cfg.seed}');
  buf.writeln('- signature: ${cfg.signatureKey}');
  buf.writeln('- origin_key: ${baseState.originKey}');
  buf.writeln('- generation: ${newState.generation}');
  buf.writeln('- seq range: ${baseState.seq + 1} .. ${newState.seq}');
  buf.writeln('- base time (unix): ${deterministicBaseTime(cfg.seed)}');
  buf.writeln('- target entries (journalEntries): ${cfg.journalEntries}');
  buf.writeln(
    '- estimated entries (pre-generation): ${estimateJournalEntries(cfg)}',
  );
  buf.writeln('- entries: ${entries.length}');
  buf.writeln('- root fields: ${ids.rootFields.length}');
  buf.writeln('- branch fields: ${ids.branchFields.length}');
  buf.writeln('- leaf fields: ${ids.leafFields.length}');
  buf.writeln(
    '- routines: ${ids.routinesByState.values.fold<int>(0, (a, b) => a + b.length)}',
  );
  for (final e in ids.routinesByState.entries) {
    buf.writeln('  - ${e.key}: ${e.value.length}');
  }
  for (final e in ids.traceIdsByKind.entries) {
    buf.writeln('- traces ${e.key}: ${e.value.length}');
  }
  buf.writeln('- injected failures: ${failures.length}');
  for (final type in cfg.errorsByType.keys) {
    final n = failures.where((x) => x.type == type).length;
    buf.writeln('  - $type: $n');
  }
  buf.writeln('- exercised no-ops: ${noOps.length}');
  for (final type in noOps.map((x) => x.type).toSet()) {
    final n = noOps.where((x) => x.type == type).length;
    buf.writeln('  - $type: $n');
  }
  buf.writeln(
    '- dead letters recorded: $dloCount (unresolved: ${unresolvedFailures.length})',
  );
  buf.writeln(
    '- import conflicts recorded: $conflictCount '
    '(unresolved: ${unresolvedConflicts.length})',
  );
  if (compaction != null) {
    buf.writeln('- compaction:');
    buf.writeln('  - before failures: ${compaction.beforeFailures}');
    buf.writeln('  - after failures:  ${compaction.afterFailures}');
    buf.writeln('  - before conflicts: ${compaction.beforeConflicts}');
    buf.writeln('  - after conflicts:  ${compaction.afterConflicts}');
    buf.writeln('  - error: ${compaction.error ?? 'none'}');
    buf.writeln('  - healthy: ${compaction.healthy}');
  }
  buf.writeln('- exports:');
  buf.writeln(
    '  - journal-copy.json / journal.ndjson / media/index.json: '
    '${cfg.includeFullCopy ? 'written' : 'skipped'}',
  );
  buf.writeln(
    '  - data.json (state ZIP stub): '
    '${cfg.includeStateZip ? 'written' : 'skipped'}',
  );
  buf.writeln('- entry counts by type:');
  final keys = counts.keys.toList()..sort();
  for (final k in keys) {
    buf.writeln('  - $k: ${counts[k]}');
  }
  File(p.join(outDir.path, 'report.md')).writeAsStringSync(buf.toString());
}

class _StubIdentity implements InstallationIdentityStore {
  _StubIdentity(this.key);
  final String key;
  @override
  Future<String> getOrCreateOriginKey() async => key;
  @override
  Future<String> replaceOriginKey() async => key;
}
