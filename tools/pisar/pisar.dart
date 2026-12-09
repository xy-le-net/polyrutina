// tools/pisar/pisar.dart
// Entry point for the pisar generator. Boots layers, walks the historical
// cursor through them, injects failures, records DLO, compacts, exports,
// and verifies that the exported ZIP imports cleanly into a fresh DB.
//
// Run with:
//   flutter test tools/pisar/pisar.dart
// Arguments come from PISAR_ARGS in the environment, matching argen's
// convention, so the tool works from an IDE run configuration without
// touching the file.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/installation_identity_store.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/import_archive_reader.dart';
import 'package:polyrutina/features/export_import/application/import_media_repository.dart';
import 'package:polyrutina/features/export_import/application/import_service.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';
import 'package:polyrutina/features/export_import/application/journal_compactor.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/fields/data/json_field_repository.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/data/json_routine_repository.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/traces/data/json_trace_repository.dart';

import 'pisar_actions.dart';
import 'pisar_config.dart';
import 'pisar_cursor.dart';
import 'pisar_export.dart';
import 'pisar_injections.dart';
import 'pisar_plan.dart';
import 'pisar_state.dart';

/// Overrides the Flutter documents directory so every run writes its
/// snapshots and its SQLite database under a per-run directory instead of
/// the developer's real Documents folder. Set once per process.
String? _documentsDirOverride;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _PisarPathProvider();
  test(
    'pisar generation',
    () => runGenerator(resolveArgs()),
    timeout: const Timeout(Duration(minutes: 60)),
  );
}

/// Resolves arguments from PISAR_ARGS, matching argen's convention.
List<String> resolveArgs() {
  final runtime = Platform.environment['PISAR_ARGS'];
  if (runtime != null && runtime.isNotEmpty) {
    return runtime.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
  }
  const compileTime = String.fromEnvironment('PISAR_ARGS');
  if (compileTime.isNotEmpty) {
    return compileTime
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return const [];
}

/// Full generation pipeline.
Future<void> runGenerator(List<String> args) async {
  // -- Configuration. --------------------------------------------------
  var cfg = PisarConfig.parse(args);
  final baseState = loadOrCreateState(cfg.coefficientsJson());

  if (baseState.coefficients.isNotEmpty) {
    cfg = PisarConfig.fromCoefficients(
      baseState.coefficients,
      outputDir: cfg.outputDir,
      clean: cfg.clean,
      verbose: cfg.verbose,
    );
  }
  if (cfg.journalEntries > 0) {
    cfg = scaleConfigToTarget(cfg, cfg.journalEntries);
  }

  // -- Output directory. ----------------------------------------------
  final outDir = Directory(cfg.outputDir);
  if (cfg.clean && outDir.existsSync()) {
    if (!_looksLikePisarOutput(outDir)) {
      stderr.writeln(
        'refusing to clean ${outDir.absolute.path}: it does not look like '
        'a pisar output directory. pass --keep to write into it as-is.',
      );
      exit(2);
    }
    outDir.deleteSync(recursive: true);
  }
  if (!outDir.existsSync()) outDir.createSync(recursive: true);
  final mediaDir = Directory(p.join(outDir.path, 'media'));
  if (!mediaDir.existsSync()) mediaDir.createSync(recursive: true);
  final exportsDir = Directory(p.join(outDir.path, 'exports'));
  if (!exportsDir.existsSync()) exportsDir.createSync(recursive: true);
  final genDir = Directory(p.join(outDir.path, 'gen'));
  if (!genDir.existsSync()) genDir.createSync(recursive: true);
  _documentsDirOverride = genDir.path;

  // -- Database and layers. -------------------------------------------
  final dbFile = File(p.join(genDir.path, 'polyrutina.sqlite'));
  if (dbFile.existsSync()) dbFile.deleteSync();
  final db = AppDb.forTesting(NativeDatabase(dbFile));
  final repository = DriftJournalRepository(
    db,
    identityStore: _StubIdentity(baseState.originKey),
  );
  await repository.initialize();
  await db.customStatement(
    'UPDATE journal_origins SET next_seq = ? WHERE is_local = 1',
    [baseState.seq + 1],
  );

  final journal = JournalLayer(repository);
  await journal.init();

  final fieldLayer = FieldLayer(JsonFieldRepository());
  final traceLayer = TraceLayer(JsonTraceRepository());
  final routineLayer = RoutineLayer(
    repository: JsonRoutineRepository(),
    fieldContext: () =>
        (activeFieldId: fieldLayer.activeFieldId, rootId: fieldLayer.rootId),
    copyTraces: (journal, sourceId, targetId, slots) async {
      await traceLayer.copyForParent(
        journal,
        sourceId: sourceId,
        targetId: targetId,
        slots: slots,
      );
    },
  );
  final settings = OperationalLayer();

  await fieldLayer.init(journal);
  await traceLayer.init(journal);
  await routineLayer.init(journal);
  await settings.init(Brightness.light);
  settings.attachJournal(journal);

  // -- Plan. -----------------------------------------------------------
  final cursorRng = Random(cfg.seed);
  final planRng = Random(cfg.seed ^ 0xCAFE);
  final baseTime = currentBaseTime();
  final cursor = PisarCursor(
    rng: cursorRng,
    baseTime: baseTime,
    spanDays: cfg.timeSpanDays,
    tapSec: cfg.userTapSec,
    shiftMin: cfg.userShiftMin,
    offMin: cfg.userOffMin,
  );
  final planState = PisarPlanState();
  final plan = PisarPlan(
    rng: planRng,
    cursor: cursor,
    config: cfg,
    journal: journal,
    fieldLayer: fieldLayer,
    routineLayer: routineLayer,
    traceLayer: traceLayer,
    settings: settings,
    state: planState,
    mediaDir: mediaDir,
  );

  if (cfg.verbose) {
    stdout.writeln(
      'pisar: origin=${baseState.originKey} gen=${baseState.generation + 1} '
      'start_seq=${baseState.seq + 1} base_time=$baseTime',
    );
    stdout.writeln('== plan ==');
  }
  await plan.run();
  if (cfg.verbose) {
    stdout.writeln(
      'plan done: ${await journal.countEntries()} rows, '
      '${planState.routines.length} routines, '
      '${planState.traces.length} traces',
    );
  }

  // -- Flush snapshots. ------------------------------------------------
  await fieldLayer.saveNow();
  await traceLayer.saveNow();
  await routineLayer.saveNow();
  await journal.saveNow();
  await settings.saveNow();

  // -- Injections and DLO. --------------------------------------------
  if (cfg.verbose) stdout.writeln('== injections ==');
  final injectionReport = await runInjections(
    journal: journal,
    repository: repository,
    cfg: cfg,
    rng: planRng,
    outDir: outDir,
  );
  if (cfg.verbose) {
    stdout.writeln(
      'injected ${injectionReport.injectedByType.length} kinds, '
      '${injectionReport.deadLettersRecorded} dead letters, '
      '${injectionReport.conflictsRecorded} conflicts',
    );
  }

  // -- Compaction. -----------------------------------------------------
  if (cfg.verbose) stdout.writeln('== compaction ==');
  CompactResult? lastCompact;
  var idempotent = true;
  for (var i = 0; i < cfg.compactionCycles; i++) {
    final result = await JournalCompactor.compact(
      journal: journal,
      routineLayer: routineLayer,
      traceLayer: traceLayer,
      fieldLayer: fieldLayer,
      bort: settings,
    );
    if (lastCompact != null &&
        result.entriesAfter != lastCompact.entriesAfter) {
      idempotent = false;
    }
    lastCompact = result;
  }
  if (cfg.verbose && lastCompact != null) {
    stdout.writeln(
      'compaction: ${lastCompact.entriesBefore} -> ${lastCompact.entriesAfter}',
    );
  }

  // -- State save. -----------------------------------------------------
  final maxSeqRow = await db
      .customSelect('SELECT MAX(seq) AS max_seq FROM journal')
      .getSingle();
  final maxSeq = maxSeqRow.read<int?>('max_seq') ?? baseState.seq;
  final newState = baseState.nextGeneration(cfg.coefficientsJson(), maxSeq);
  saveState(newState);

  // -- gen-params.json. ------------------------------------------------
  final genParams = _buildGenParams(
    cfg: cfg,
    baseState: baseState,
    newState: newState,
    state: planState,
    injectionReport: injectionReport,
    compact: lastCompact,
    idempotent: idempotent,
    baseTime: baseTime,
  );
  File(
    p.join(exportsDir.path, 'gen-params.json'),
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(genParams));

  // -- Export. ---------------------------------------------------------
  if (cfg.verbose) stdout.writeln('== export ==');
  final exportReport = await exportJournalCopy(
    journal: journal,
    outDir: outDir,
    exportsDir: exportsDir,
    includeStateZip: cfg.includeStateZip,
  );
  if (cfg.verbose) {
    stdout.writeln(
      'export: ${exportReport.entryCount} entries, '
      '${exportReport.mediaCount} media, '
      '${exportReport.warnings.length} warnings',
    );
  }

  // -- Verify import. --------------------------------------------------
  // The roundtrip confirms that the ZIP the generator produced can be
  // reimported through the application's own ArchiveImportService. It
  // also checks that names survived (routines with an empty name usually
  // mean a rename event did not apply) and that traces are present.
  if (!cfg.validateOnly && exportReport.zipPath != null) {
    if (cfg.verbose) stdout.writeln('== verify import ==');
    await _verifyImport(
      zipPath: exportReport.zipPath!,
      originKey: baseState.originKey,
      verifyDir: Directory(p.join(outDir.path, 'verify')),
      verbose: cfg.verbose,
    );
  }

  // -- golden.json. ----------------------------------------------------
  final golden = _buildGolden(
    cfg: cfg,
    state: planState,
    injectionReport: injectionReport,
    compact: lastCompact,
    idempotent: idempotent,
    exportReport: exportReport,
  );
  File(
    p.join(outDir.path, 'golden.json'),
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(golden));

  // -- report.md. ------------------------------------------------------
  final report = _buildReport(
    cfg: cfg,
    baseState: baseState,
    newState: newState,
    state: planState,
    injectionReport: injectionReport,
    compact: lastCompact,
    idempotent: idempotent,
    exportReport: exportReport,
    baseTime: baseTime,
  );
  File(p.join(outDir.path, 'report.md')).writeAsStringSync(report);

  // -- Teardown. -------------------------------------------------------
  // Projections must be disposed before the journal they subscribe to,
  // otherwise a late pump can call into a disposed layer.
  routineLayer.dispose();
  traceLayer.dispose();
  fieldLayer.dispose();
  settings.dispose();
  journal.dispose();
  await db.close();

  if (cfg.verbose) {
    stdout.writeln('done: ${outDir.absolute.path}');
    stdout.writeln(
      'next: origin=${newState.originKey} gen=${newState.generation} '
      'next_seq=${maxSeq + 1}',
    );
  }
}

// -- Import verification. ----------------------------------------------

/// Imports the produced ZIP into a fresh database and checks the result.
/// Fails the run if import errors occur, if row counts disagree, if any
/// routine ended up without a name, or if no traces were imported.
Future<void> _verifyImport({
  required String zipPath,
  required String originKey,
  required Directory verifyDir,
  required bool verbose,
}) async {
  if (verifyDir.existsSync()) verifyDir.deleteSync(recursive: true);
  verifyDir.createSync(recursive: true);

  final previousOverride = _documentsDirOverride;
  _documentsDirOverride = verifyDir.path;
  final dbFile = File(p.join(verifyDir.path, 'polyrutina.sqlite'));
  final db = AppDb.forTesting(NativeDatabase(dbFile));
  final repository = DriftJournalRepository(
    db,
    identityStore: _StubIdentity(originKey),
  );
  await repository.initialize();
  final journal = JournalLayer(repository);
  await journal.init();
  final fieldLayer = FieldLayer(JsonFieldRepository());
  final traceLayer = TraceLayer(JsonTraceRepository());
  final routineLayer = RoutineLayer(
    repository: JsonRoutineRepository(),
    fieldContext: () =>
        (activeFieldId: fieldLayer.activeFieldId, rootId: fieldLayer.rootId),
    copyTraces: (journal, sourceId, targetId, slots) async {
      await traceLayer.copyForParent(
        journal,
        sourceId: sourceId,
        targetId: targetId,
        slots: slots,
      );
    },
  );
  final settings = OperationalLayer();
  await fieldLayer.init(journal);
  await traceLayer.init(journal);
  await routineLayer.init(journal);
  await settings.init(Brightness.light);
  settings.attachJournal(journal);

  try {
    final mediaRepo = _TempMediaRepo(
      Directory(p.join(verifyDir.path, 'media'))..createSync(recursive: true),
    );
    final service = ArchiveImportService(
      archiveReader: _ZipReader(),
      mediaRepository: mediaRepo,
    );
    final context = ExportContext(
      journal: journal,
      fieldLayer: fieldLayer,
      routineLayer: routineLayer,
      settings: settings,
      traceLayer: traceLayer,
    );
    final result = await service.importArchives(app: context, paths: [zipPath]);
    if (result.errors.isNotEmpty) {
      throw StateError('import errors: ${result.errors.join('; ')}');
    }
    final zipEntries = _countZipEntries(zipPath);
    if (result.journalRows != zipEntries) {
      throw StateError(
        'roundtrip rows ${result.journalRows} != zip entries $zipEntries',
      );
    }

    // Routine names must survive the roundtrip. A blank name usually
    // means a rename event did not apply, which is what the UI shows as
    // a field name fallback.
    final blankNames = routineLayer.routines.where((r) => r.name.isEmpty);
    if (blankNames.isNotEmpty) {
      throw StateError(
        '${blankNames.length} routine(s) have an empty name after import',
      );
    }

    // Traces must be present. A zero trace count means the projection
    // dropped every trace row, which would be a silent data loss.
    if (traceLayer.traces.isEmpty) {
      throw StateError('no traces imported');
    }

    if (verbose) {
      stdout.writeln(
        'verify OK: ${result.journalRows} rows, '
        '${routineLayer.routines.length} routines, '
        '${traceLayer.traces.length} traces',
      );
    }
  } finally {
    routineLayer.dispose();
    traceLayer.dispose();
    fieldLayer.dispose();
    settings.dispose();
    journal.dispose();
    await db.close();
    _documentsDirOverride = previousOverride;
  }
}

// -- Helpers. -----------------------------------------------------------

bool _looksLikePisarOutput(Directory dir) {
  final entries = dir.listSync(followLinks: false);
  if (entries.isEmpty) return true;
  const markers = <String>{
    'polyrutina.sqlite',
    'gen',
    'exports',
    'media',
    'report.md',
    'golden.json',
  };
  for (final e in entries) {
    if (markers.contains(p.basename(e.path))) return true;
  }
  return false;
}

Map<String, Object?> _buildGenParams({
  required PisarConfig cfg,
  required PisarState baseState,
  required PisarState newState,
  required PisarPlanState state,
  required PisarInjectionReport injectionReport,
  required CompactResult? compact,
  required bool idempotent,
  required int baseTime,
}) => {
  'generator': 'pisar',
  'version': 1,
  'k': cfg.k,
  'seed': cfg.seed,
  'origin_key': baseState.originKey,
  'generation': newState.generation,
  'start_seq': baseState.seq + 1,
  'end_seq': newState.seq,
  'base_time_unix': baseTime,
  'config': PisarConfig.annotate(cfg.coefficientsJson()),
  'declared': {
    'root_fields': state.rootFields.length,
    'leaf_fields': state.leafFields.length,
    'routines': state.routines.length,
    'traces': state.traces.length,
    'injected_by_type': injectionReport.injectedByType,
    'dead_letters_recorded': injectionReport.deadLettersRecorded,
    'conflicts_recorded': injectionReport.conflictsRecorded,
    'compaction_idempotent': idempotent,
    if (compact != null) ...{
      'entries_before': compact.entriesBefore,
      'entries_after': compact.entriesAfter,
    },
    if (state.actionFailures.isNotEmpty)
      'action_failures': {
        for (final e in state.actionFailures.entries) e.key.name: e.value,
      },
  },
};

Map<String, Object?> _buildGolden({
  required PisarConfig cfg,
  required PisarPlanState state,
  required PisarInjectionReport injectionReport,
  required CompactResult? compact,
  required bool idempotent,
  required PisarExportReport exportReport,
}) => {
  'k': cfg.k,
  'seed': cfg.seed,
  'routines': state.routines.length,
  'traces': state.traces.length,
  'root_fields': state.rootFields.length,
  'leaf_fields': state.leafFields.length,
  'injected_by_type': injectionReport.injectedByType,
  'dead_letters_recorded': injectionReport.deadLettersRecorded,
  'conflicts_recorded': injectionReport.conflictsRecorded,
  'compaction_idempotent': idempotent,
  if (compact != null) 'entries_after_compaction': compact.entriesAfter,
  'export_entries': exportReport.entryCount,
  'export_media': exportReport.mediaCount,
  'export_warnings': exportReport.warnings,
  if (state.actionFailures.isNotEmpty)
    'action_failures': {
      for (final e in state.actionFailures.entries) e.key.name: e.value,
    },
};

String _buildReport({
  required PisarConfig cfg,
  required PisarState baseState,
  required PisarState newState,
  required PisarPlanState state,
  required PisarInjectionReport injectionReport,
  required CompactResult? compact,
  required bool idempotent,
  required PisarExportReport exportReport,
  required int baseTime,
}) {
  final buf = StringBuffer();
  buf.writeln('# pisar report\n');
  buf.writeln('- k: ${cfg.k}');
  buf.writeln('- seed: ${cfg.seed}');
  buf.writeln('- origin_key: ${baseState.originKey}');
  buf.writeln('- generation: ${newState.generation}');
  buf.writeln('- seq range: ${baseState.seq + 1} .. ${newState.seq}');
  buf.writeln('- base time (unix): $baseTime');
  buf.writeln('- root fields: ${state.rootFields.length}');
  buf.writeln('- leaf fields: ${state.leafFields.length}');
  buf.writeln('- routines: ${state.routines.length}');
  buf.writeln('- traces: ${state.traces.length}');
  buf.writeln('- injected by type:');
  for (final e in injectionReport.injectedByType.entries) {
    buf.writeln('  - ${e.key}: ${e.value}');
  }
  buf.writeln('- dead letters: ${injectionReport.deadLettersRecorded}');
  buf.writeln('- import conflicts: ${injectionReport.conflictsRecorded}');
  if (state.actionFailures.isNotEmpty) {
    buf.writeln('- action failures:');
    for (final e in state.actionFailures.entries) {
      buf.writeln('  - ${e.key.name}: ${e.value}');
    }
  }
  if (compact != null) {
    buf.writeln(
      '- compaction: ${compact.entriesBefore} -> '
      '${compact.entriesAfter}',
    );
    buf.writeln('- compaction idempotent: $idempotent');
  }
  buf.writeln('- export entries: ${exportReport.entryCount}');
  buf.writeln('- export media: ${exportReport.mediaCount}');
  if (exportReport.zipPath != null) {
    buf.writeln('- zip: ${exportReport.zipPath}');
  }
  if (injectionReport.dloPath != null) {
    buf.writeln('- dlo: ${injectionReport.dloPath}');
  }
  if (exportReport.warnings.isNotEmpty) {
    buf.writeln('- export warnings:');
    for (final w in exportReport.warnings) {
      buf.writeln('  - $w');
    }
  }
  return buf.toString();
}

int _countZipEntries(String zipPath) {
  final archive = ZipDecoder().decodeBytes(File(zipPath).readAsBytesSync());
  for (final f in archive.files) {
    if (f.name != JournalArchiveFormat.eventsName) continue;
    final content = f.content;
    final bytes = content is List<int> ? content : <int>[];
    final text = utf8.decode(bytes);
    return text.split('\n').where((l) => l.trim().isNotEmpty).length;
  }
  throw StateError('${JournalArchiveFormat.eventsName} missing from $zipPath');
}

class _ZipReader implements ImportArchiveReader {
  @override
  Future<List<ImportArchiveEntry>> read(String path) async {
    final bytes = await File(path).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    return [
      for (final f in archive.files)
        ImportArchiveEntry(
          name: f.name,
          isFile: f.isFile,
          content: f.isFile ? List<int>.from(f.content as List<int>) : <int>[],
        ),
    ];
  }
}

class _TempMediaRepo implements ImportMediaRepository {
  _TempMediaRepo(this.dir);
  final Directory dir;
  @override
  Future<String> save(String name, List<int> bytes) async {
    final f = File(p.join(dir.path, name));
    await f.writeAsBytes(bytes);
    return f.path;
  }

  @override
  Future<void> delete(String path) async {
    final f = File(path);
    if (await f.exists()) await f.delete();
  }
}

// -- Platform stubs. ----------------------------------------------------

class _PisarPathProvider extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;

  @override
  Future<String?> getApplicationSupportPath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;

  @override
  Future<String?> getTemporaryPath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;

  @override
  Future<String?> getApplicationCachePath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;

  @override
  Future<String?> getDownloadsPath() async =>
      _documentsDirOverride ?? Directory.systemTemp.path;
}

class _StubIdentity implements InstallationIdentityStore {
  _StubIdentity(this.key);
  final String key;

  @override
  Future<String> getOrCreateOriginKey() async => key;

  @override
  Future<String> replaceOriginKey() async => key;
}