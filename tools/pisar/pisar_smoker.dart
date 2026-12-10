// tools/pisar/pisar_smoker.dart
// Three-pass smoke harness for pisar.
//
// Each pass boots a fresh layer stack in its own directory, runs a
// PisarPlan against it, and either verifies the export roundtrip,
// checks compaction idempotency, or exercises DLO. State is shared with
// pisar.dart through pisar_state.json, so passes reserve non-overlapping
// seq windows and never collide on the same identity.
//
// The three passes:
//   clean  - no injections, compaction + roundtrip through the app's
//            ArchiveImportService. Verifies that the exported ZIP
//            imports cleanly and every ZIP row becomes a new entry.
//   raw    - same plan as clean, no compaction, ZIP kept for inspection.
//            Optional via PISAR_KEEP_RAW, off by default because CI
//            rarely needs to inspect the uncompacted state.
//   dirty  - same plan, with injections. Verifies DLO is produced and
//            compaction does not abort on disputed failures.
//
// Scale is driven by PISAR_K (log-linear: 1, 10, 100, 1000), which
// shapes both horizon and density. PISAR_ENTRIES, when set, is a hard
// target on total rows after k-derived scaling; leaving it unset lets
// the k-derived quotas determine the fixture size.
//
// Defaults for the PISAR_* environment variables come from PisarTuning
// (the smoker section), and file and directory names come from
// PisarArtifacts. The tool's own defaults and the tuning file cannot
// drift apart, and a rename touches one file rather than this one.
//
// Run with:
//   PISAR_K=10 flutter test tools/pisar/pisar_smoker.dart
//   PISAR_SEED=7 PISAR_ENTRIES=77 flutter test tools/pisar/pisar_smoker.dart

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
import 'pisar_tuning.dart';

/// Global override for the path provider. Every fixture redirects its
/// Documents directory here; each _boot call reassigns it, so fixtures
/// stay isolated even though the setting is process-global.
String? _documentsDirOverride;

void ensureSmokeEnvironment() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _SmokePathProvider();
}

class _SmokePathProvider extends PathProviderPlatform {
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

/// Identity stub: hands back the origin_key carried by the shared state.
/// Both pisar and the smoker use the same origin across generations;
/// only seq advances.
class _StubIdentity implements InstallationIdentityStore {
  _StubIdentity(this.key);
  final String key;
  @override
  Future<String> getOrCreateOriginKey() async => key;
  @override
  Future<String> replaceOriginKey() async => key;
}

/// One live layer stack. Concrete layers are kept so actions that live
/// only on implementations (startBlock, createNode) remain reachable.
class _PisarFixture {
  _PisarFixture({
    required this.db,
    required this.repository,
    required this.journal,
    required this.fieldLayer,
    required this.traceLayer,
    required this.routineLayer,
    required this.settings,
  });
  final AppDb db;
  final DriftJournalRepository repository;
  final JournalLayer journal;
  final FieldLayer fieldLayer;
  final TraceLayer traceLayer;
  final RoutineLayer routineLayer;
  final OperationalLayer settings;

  Future<void> dispose() async {
    journal.dispose();
    routineLayer.dispose();
    traceLayer.dispose();
    fieldLayer.dispose();
    settings.dispose();
    await db.close();
  }
}

/// Boots a full fixture in [root]. Creates the directory, redirects the
/// path provider there, opens a fresh DB, initializes layers in
/// dependency order, and attaches the operational layer to the journal.
Future<_PisarFixture> _boot(Directory root, String originKey) async {
  await root.create(recursive: true);
  _documentsDirOverride = root.path;
  final dbFile = File(p.join(root.path, PisarArtifacts.databaseFile));
  if (dbFile.existsSync()) dbFile.deleteSync();
  final db = AppDb.forTesting(NativeDatabase(dbFile));
  final repository = DriftJournalRepository(
    db,
    identityStore: _StubIdentity(originKey),
  );
  await repository.initialize();
  final journal = JournalLayer(repository);
  await journal.init();
  // No journal.start(): the plan drives every write synchronously, so
  // log()/transaction() already await the pump. A background subscription
  // would race with dispose() and produce "used after disposed" during
  // teardown, and could also delay projection application past log()'s
  // return, breaking FieldLayer.createNode's non-null return.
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
  return _PisarFixture(
    db: db,
    repository: repository,
    journal: journal,
    fieldLayer: fieldLayer,
    traceLayer: traceLayer,
    routineLayer: routineLayer,
    settings: settings,
  );
}

/// Result of one pass. Carries only what the outer driver needs to save
/// state and print a summary; details live in the pass directory.
class _PassResult {
  const _PassResult({
    required this.maxSeq,
    this.zipPath,
    this.dloPath,
    this.entriesAfter = 0,
    this.idempotent = true,
  });
  final int maxSeq;
  final String? zipPath;
  final String? dloPath;
  final int entriesAfter;
  final bool idempotent;
}

/// Runs one pass end to end: boot fixture, reserve seq, plan, save
/// snapshots, optionally inject, optionally compact, export, write
/// golden, and (if requested) verify roundtrip in a fresh fixture.
Future<_PassResult> _runPass({
  required Directory passDir,
  required PisarConfig cfg,
  required PisarState baseState,
  required int compactions,
  required bool withInjections,
  required bool withCompaction,
  required bool withRoundtrip,
  required int baseTime,
}) async {
  if (passDir.existsSync()) passDir.deleteSync(recursive: true);
  await passDir.create(recursive: true);
  final genDir = Directory(p.join(passDir.path, PisarArtifacts.genDirName))
    ..createSync(recursive: true);
  final mediaDir = Directory(p.join(passDir.path, PisarArtifacts.mediaDirName))
    ..createSync(recursive: true);
  final exportsDir = Directory(
    p.join(passDir.path, PisarArtifacts.exportsDirName),
  )..createSync(recursive: true);

  final fixture = await _boot(genDir, baseState.originKey);
  await fixture.db.customStatement(
    'UPDATE journal_origins SET next_seq = MAX(next_seq, ?) WHERE is_local = 1',
    [baseState.seq + 1],
  );

  try {
    // -- Plan. -----------------------------------------------------
    //
    // Two independent RNG streams: cursor and action choice. Both are
    // seeded from cfg.seed so that every pass produces the same plan;
    // the *only* difference between clean and raw is what happens after
    // planning (compaction vs. none), and dirty adds injections on top.
    final cursorRng = Random(cfg.seed);
    final planRng = Random(cfg.seed ^ PisarTuning.planSeedXor);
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
      journal: fixture.journal,
      fieldLayer: fixture.fieldLayer,
      routineLayer: fixture.routineLayer,
      traceLayer: fixture.traceLayer,
      settings: fixture.settings,
      state: planState,
      mediaDir: mediaDir,
    );
    await plan.run();

    // -- Flush snapshots. -----------------------------------------
    // Save before any injections or compaction so the layer snapshots
    // represent the clean base. Injections that follow are journal-only;
    // they do not touch snapshots, so a re-read after injection would
    // still see the clean state plus the injected rows.
    await fixture.fieldLayer.saveNow();
    await fixture.traceLayer.saveNow();
    await fixture.routineLayer.saveNow();
    await fixture.journal.saveNow();
    await fixture.settings.saveNow();

    // -- Injections. ---------------------------------------------
    PisarInjectionReport? injectionReport;
    if (withInjections) {
      injectionReport = await runInjections(
        journal: fixture.journal,
        repository: fixture.repository,
        cfg: cfg,
        rng: Random(cfg.seed ^ PisarTuning.injectionSeedXor),
        outDir: passDir,
      );
    }

    // -- Compaction. ---------------------------------------------
    //
    // Compaction goes through JournalCompactor, the same path the app
    // uses. Running it more than once checks idempotency: the second
    // pass must not change the entry count, otherwise the compaction
    // is not a fixed point.
    CompactResult? compact;
    var idempotent = true;
    if (withCompaction && compactions > 0) {
      CompactResult? prev;
      for (var i = 0; i < compactions; i++) {
        final r = await JournalCompactor.compact(
          journal: fixture.journal,
          routineLayer: fixture.routineLayer,
          traceLayer: fixture.traceLayer,
          fieldLayer: fixture.fieldLayer,
          bort: fixture.settings,
        );
        if (prev != null && r.entriesAfter != prev.entriesAfter) {
          idempotent = false;
        }
        prev = r;
      }
      compact = prev;
    }
    _check(
      idempotent,
      'compaction must be idempotent (was not on ${passDir.path})',
    );

    // -- Export. -------------------------------------------------
    final exportReport = await exportJournalCopy(
      journal: fixture.journal,
      outDir: passDir,
      exportsDir: exportsDir,
      includeStateZip: true,
    );
    _check(exportReport.zipPath != null, 'export produced no ZIP');

    // -- Max seq for state. --------------------------------------
    final maxSeqRow = await fixture.db
        .customSelect('SELECT MAX(seq) AS max_seq FROM journal')
        .getSingle();
    final maxSeq = maxSeqRow.read<int?>('max_seq') ?? baseState.seq;

    // -- Golden. -------------------------------------------------
    _writePassGolden(
      passDir: passDir,
      cfg: cfg,
      planState: planState,
      injectionReport: injectionReport,
      compact: compact,
      idempotent: idempotent,
      exportReport: exportReport,
    );

    // -- Roundtrip (clean only). ---------------------------------
    if (withRoundtrip) {
      await _verifyRoundtrip(
        passDir: passDir,
        zipPath: exportReport.zipPath!,
        originKey: baseState.originKey,
      );
    }

    return _PassResult(
      maxSeq: maxSeq,
      zipPath: exportReport.zipPath,
      dloPath: injectionReport?.dloPath,
      entriesAfter: compact?.entriesAfter ?? exportReport.entryCount,
      idempotent: idempotent,
    );
  } finally {
    await fixture.dispose();
  }
}

/// Imports the produced ZIP into a fresh DB and checks that every entry
/// lands as a new row. Uses the app's own ArchiveImportService, so the
/// roundtrip exercises the real import path rather than a stub.
Future<void> _verifyRoundtrip({
  required Directory passDir,
  required String zipPath,
  required String originKey,
}) async {
  final importDir = Directory(
    p.join(passDir.path, PisarArtifacts.importDirName),
  )..createSync(recursive: true);
  final fixture = await _boot(importDir, originKey);
  try {
    final mediaRepo = _TempMediaRepo(
      Directory(p.join(importDir.path, PisarArtifacts.mediaDirName))
        ..createSync(recursive: true),
    );
    final service = ArchiveImportService(
      archiveReader: _ZipReader(),
      mediaRepository: mediaRepo,
    );
    final context = ExportContext(
      journal: fixture.journal,
      fieldLayer: fixture.fieldLayer,
      routineLayer: fixture.routineLayer,
      settings: fixture.settings,
      traceLayer: fixture.traceLayer,
    );
    final result = await service.importArchives(app: context, paths: [zipPath]);
    _check(result.errors.isEmpty, 'roundtrip import errors: ${result.errors}');
    final zipEntries = _countZipEntries(zipPath);
    _check(
      result.journalRows == zipEntries,
      'roundtrip rows ${result.journalRows} != zip entries $zipEntries',
    );
  } finally {
    await fixture.dispose();
  }
}

/// Writes a per-pass golden.json. Format matches what pisar.dart writes
/// for a direct run, minus the state-seed and base-time fields that only
/// make sense in a generation context. The file is a stable reference:
/// counts, DLO totals, compaction outcome, export totals. Nothing
/// timestamp-like enters it.
void _writePassGolden({
  required Directory passDir,
  required PisarConfig cfg,
  required PisarPlanState planState,
  required PisarInjectionReport? injectionReport,
  required CompactResult? compact,
  required bool idempotent,
  required PisarExportReport exportReport,
}) {
  final golden = <String, Object?>{
    'k': cfg.k,
    'seed': cfg.seed,
    'routines': planState.routines.length,
    'traces': planState.traces.length,
    'root_fields': planState.rootFields.length,
    'leaf_fields': planState.leafFields.length,
    if (injectionReport != null) ...{
      'injected_by_type': injectionReport.injectedByType,
      'dead_letters_recorded': injectionReport.deadLettersRecorded,
      'conflicts_recorded': injectionReport.conflictsRecorded,
    },
    'compaction_idempotent': idempotent,
    if (compact != null) 'entries_after_compaction': compact.entriesAfter,
    'export_entries': exportReport.entryCount,
    'export_media': exportReport.mediaCount,
    'export_warnings': exportReport.warnings,
  };
  File(
    p.join(passDir.path, PisarArtifacts.goldenFile),
  ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(golden));
}

/// Counts non-empty lines in journal.ndjson inside the ZIP. Used by the
/// roundtrip check to compare against imported row count.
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

/// Reads a ZIP into ImportArchiveEntry list. Same shape as the app's
/// ZipImportArchiveReader; inlined here to avoid the file-dependency on
/// the app's own implementation (which is a data-layer detail).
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

/// Media repository that writes to a per-fixture directory. Same shape as
/// argen_smoker's temp media repo; the point is to keep the fixture
/// self-contained and tearable without touching the developer's real
/// media directory.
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

void _check(bool cond, String msg) {
  if (!cond) fail('pisar smoke: $msg');
}

int? _envInt(String name) => int.tryParse(Platform.environment[name] ?? '');

double? _envDouble(String name) =>
    double.tryParse(Platform.environment[name] ?? '');

bool? _readEnvBool(String name) {
  final v = Platform.environment[name]?.toLowerCase().trim();
  if (v == null || v.isEmpty) return null;
  if (v == '1' || v == 'true' || v == 'yes') return true;
  if (v == '0' || v == 'false' || v == 'no') return false;
  return null;
}

/// Shared driver: three passes, each reserving a non-overlapping seq
/// window in the shared state file. Clean runs first (so the base is
/// known and checked via roundtrip), raw second (same base, kept for
/// inspection, optional), dirty last (same base, with injections).
///
/// The scale factor comes from PISAR_K; PISAR_ENTRIES, when set, is a
/// hard target applied after k-derived scaling. With neither, k defaults
/// to the tuning value (a small week-long fixture) and the derived
/// quotas define the run.
///
/// Configuration comes entirely from the code defaults plus PISAR_*
/// environment variables; state carries identity only (origin, seq,
/// generation). This is the same separation pisar.dart uses.
Future<void> runSmoke() async {
  final k = _envDouble('PISAR_K') ?? PisarTuning.smokerDefaultK;
  final seed = _envInt('PISAR_SEED') ?? PisarTuning.smokerDefaultSeed;
  final entries = _envInt('PISAR_ENTRIES') ?? PisarTuning.smokerDefaultEntries;
  final outDirPath =
      Platform.environment['PISAR_OUT'] ?? PisarTuning.smokerDefaultOut;
  final keepRaw =
      _readEnvBool('PISAR_KEEP_RAW') ?? PisarTuning.smokerDefaultKeepRaw;

  final args = <String>[
    '--seed=$seed',
    '--k=$k',
    if (entries > 0) '--journal-entries=$entries',
  ];
  var cfg = PisarConfig.parse(args);
  if (entries > 0) {
    cfg = scaleConfigToTarget(cfg, entries);
  }
  final compactions = _envInt('PISAR_COMPACTIONS') ?? cfg.compactionCycles;

  final outDir = Directory(outDirPath);
  await outDir.create(recursive: true);

  // Capture baseTime once so all three passes use the exact same horizon
  // end. Without this, seconds drift between passes could alter the very
  // last event and cause golden mismatches.
  final baseTime = DateTime.now().millisecondsSinceEpoch ~/ 1000;

  // The state file carries origin_key, seq and generation. Loading it
  // here is what makes the smoker and the direct generator share one
  // monotone seq range; without it, both tools would fight over the same
  // identity. Configuration is NOT read from state.
  var state = loadOrCreateState();

  // -- Clean pass. -------------------------------------------------
  final cleanResult = await _runPass(
    passDir: Directory(p.join(outDir.path, PisarArtifacts.cleanPassDir)),
    cfg: cfg,
    baseState: state,
    compactions: compactions,
    withInjections: false,
    withCompaction: true,
    withRoundtrip: true,
    baseTime: baseTime,
  );
  state = state.nextGeneration(cleanResult.maxSeq);
  saveState(state);
  stdout.writeln('clean pass OK (zip=${cleanResult.zipPath})');

  // -- Raw pass. ---------------------------------------------------
  if (keepRaw) {
    final rawResult = await _runPass(
      passDir: Directory(p.join(outDir.path, PisarArtifacts.rawPassDir)),
      cfg: cfg,
      baseState: state,
      compactions: 0,
      withInjections: false,
      withCompaction: false,
      withRoundtrip: false,
      baseTime: baseTime,
    );
    state = state.nextGeneration(rawResult.maxSeq);
    saveState(state);
    stdout.writeln('raw pass OK (zip=${rawResult.zipPath})');
  }

  // -- Dirty pass. -------------------------------------------------
  final dirtyResult = await _runPass(
    passDir: Directory(p.join(outDir.path, PisarArtifacts.dirtyPassDir)),
    cfg: cfg,
    baseState: state,
    compactions: compactions,
    withInjections: true,
    withCompaction: true,
    withRoundtrip: false,
    baseTime: baseTime,
  );
  _check(dirtyResult.dloPath != null, 'dirty pass must produce DLO');
  state = state.nextGeneration(dirtyResult.maxSeq);
  saveState(state);
  stdout.writeln(
    'dirty pass OK (zip=${dirtyResult.zipPath}, dlo=${dirtyResult.dloPath})',
  );

  stdout.writeln(
    'pisar smoke OK (k=$k, seed=$seed, '
    'origin=${state.originKey}, next_seq=${state.seq + 1})',
  );
}

void main() {
  ensureSmokeEnvironment();
  final k = _envDouble('PISAR_K') ?? PisarTuning.smokerDefaultK;
  final seed = _envInt('PISAR_SEED') ?? PisarTuning.smokerDefaultSeed;
  final entries = _envInt('PISAR_ENTRIES') ?? PisarTuning.smokerDefaultEntries;
  final label = entries > 0
      ? 'k=$k, seed=$seed, entries=$entries'
      : 'k=$k, seed=$seed';
  test(
    'pisar smoke ($label)',
    runSmoke,
    timeout: const Timeout(Duration(minutes: 30)),
  );
}
