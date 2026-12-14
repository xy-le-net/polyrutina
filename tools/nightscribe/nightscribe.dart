// tools/nightscribe/nightscribe.dart
// Pipeline entry point and reusable per-pass runner. A pass boots a
// fresh in-memory SQLite database and a fresh documents directory,
// seeds the database sequence from the shared state, runs the plan,
// optionally compacts and injects failures, exports the state ZIP and
// the journal-copy ZIP directly through the application encoders, then
// optionally verifies a clean import of the journal copy into another
// fresh database.
//
// State semantics: NightscribeState.seq is the last consumed sequence
// value before the pass. The pass seeds the database so its first
// insert lands at state.seq + 1. After the pass the caller saves a new
// state with seq = endSeq (the actual high-water mark). No reservation
// is needed: the DB is in-memory and destroyed after each pass, so
// passes cannot overlap in storage; the state file only orders passes.
//
// Injections are inline: the plan rolls small per-step probabilities
// and writes disputable rows itself. The pass therefore writes the DLO
// document after compaction, capturing whatever survived; there is no
// separate post-plan injection phase. A failure of the DLO write is
// recorded in the verification error list, not thrown, so the export
// and roundtrip checks still run.
//
// The path provider is overridden per pass so that snapshots and media
// land under the pass's own root. The shared origin key is provided by
// a stub identity store; the SQLite database never touches the
// platform keystore or Credential Manager.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:polyrutina/core/data/database.dart' hide JournalImportConflict;
import 'package:polyrutina/core/data/installation_identity_store.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/import_service.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';
import 'package:polyrutina/features/export_import/application/journal_compactor.dart';
import 'package:polyrutina/features/export_import/data/local_import_media_repository.dart';
import 'package:polyrutina/features/export_import/data/zip_import_archive_reader.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/fields/data/json_field_repository.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/data/json_routine_repository.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/traces/data/json_trace_repository.dart';

import 'nightscribe_actions.dart' show NightscribePlanState;
import 'nightscribe_config.dart';
import 'nightscribe_export.dart';
import 'nightscribe_injections.dart' show writeDlo;
import 'nightscribe_plan.dart';
import 'nightscribe_state.dart';

/// Path provider that redirects getApplicationDocumentsDirectory() to a
/// per-pass root. All other platform channels keep their defaults.
class _NightscribePathProvider extends PathProviderPlatform {
  _NightscribePathProvider(this.root);
  final String root;
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

/// Stub installation identity that returns the shared origin key for
/// both fresh and existing lookups; no platform channel is invoked.
class _StubIdentity implements InstallationIdentityStore {
  _StubIdentity(this.originKey);
  final String originKey;
  @override
  Future<String> getOrCreateOriginKey() async => originKey;
  @override
  Future<String> replaceOriginKey() async => originKey;
}

/// One fixture: a fresh AppDb over an in-memory database, layers wired
/// against it, and the pass's own documents directory.
class _NightscribeFixture {
  final AppDb db;
  final JournalLayer journal;
  final RoutineLayer routineLayer;
  final FieldLayer fieldLayer;
  final TraceLayer traceLayer;
  final OperationalLayer operationalLayer;

  _NightscribeFixture._({
    required this.db,
    required this.journal,
    required this.routineLayer,
    required this.fieldLayer,
    required this.traceLayer,
    required this.operationalLayer,
  });

  /// Boots a fresh fixture. When [seedNextSeq] is non-null, the local
  /// origin's next_seq is set to that value immediately after init.
  /// The insert runs `UPDATE next_seq = next_seq + 1 RETURNING
  /// next_seq - 1`, so a seed of `S` produces an allocation of `S`.
  /// The caller passes `startSeq + 1`, so the first entry has
  /// `seq = startSeq + 1`.
  static Future<_NightscribeFixture> create({
    required String originKey,
    required String root,
    int? seedNextSeq,
  }) async {
    Directory(root).createSync(recursive: true);
    PathProviderPlatform.instance = _NightscribePathProvider(root);

    final db = AppDb.forTesting(NativeDatabase.memory());
    final identity = _StubIdentity(originKey);
    final journal = JournalLayer(
      DriftJournalRepository(db, identityStore: identity),
    );
    await journal.init();
    if (seedNextSeq != null) {
      await db.customStatement(
        'UPDATE journal_origins SET next_seq = ? WHERE is_local = 1',
        [seedNextSeq],
      );
    }

    final operationalLayer = OperationalLayer();
    try {
      await operationalLayer
          .init(Brightness.light)
          .timeout(const Duration(seconds: 15));
    } catch (error) {
      // init touches device_info_plus and the asset bundle; in a bare
      // test context some of those may be unavailable. The plan only
      // needs `shifts` (created on first access) and an empty `series`,
      // both of which exist regardless of init's success.
      stderr.writeln('nightscribe: operational init incomplete: $error');
    }

    final traceLayer = TraceLayer(JsonTraceRepository());
    final fieldLayer = FieldLayer(JsonFieldRepository());
    final routineLayer = RoutineLayer(
      repository: JsonRoutineRepository(),
      fieldContext: () =>
          (activeFieldId: fieldLayer.activeFieldId, rootId: fieldLayer.rootId),
      copyTraces: (journal, sourceId, targetId, slots) =>
          traceLayer.copyForParent(
            journal,
            sourceId: sourceId,
            targetId: targetId,
            slots: slots,
          ),
    );

    await traceLayer.init(journal);
    await fieldLayer.init(journal);
    await routineLayer.init(journal);
    operationalLayer.attachJournal(journal);

    return _NightscribeFixture._(
      db: db,
      journal: journal,
      routineLayer: routineLayer,
      fieldLayer: fieldLayer,
      traceLayer: traceLayer,
      operationalLayer: operationalLayer,
    );
  }

  NightscribeLayers get layers => NightscribeLayers(
    journal: journal,
    routineLayer: routineLayer,
    fieldLayer: fieldLayer,
    traceLayer: traceLayer,
    operationalLayer: operationalLayer,
  );

  ExportContext get exportContext => ExportContext(
    journal: journal,
    fieldLayer: fieldLayer,
    routineLayer: routineLayer,
    settings: operationalLayer,
    traceLayer: traceLayer,
  );

  /// MAX(seq) of the local origin, or [fallback] when the journal is
  /// empty. The caller passes its own startSeq as fallback so a pass
  /// that consumed no entries returns endSeq == startSeq.
  Future<int> currentMaxSeq({int fallback = 0}) async {
    final row = await db
        .customSelect(
          'SELECT MAX(seq) AS max_seq FROM journal '
          'WHERE origin_id = '
          '(SELECT id FROM journal_origins WHERE is_local = 1)',
        )
        .getSingle();
    return row.read<int?>('max_seq') ?? fallback;
  }

  /// Disposes the fixture. The database close is guaranteed through a
  /// finally block even if an earlier dispose throws, so an in-memory
  /// database is never leaked to a following fixture. Snapshots are
  /// not saved: the database is in-memory and the explicit exports
  /// already wrote the ZIPs.
  Future<void> dispose() async {
    try {
      operationalLayer.dispose();
      routineLayer.dispose();
      fieldLayer.dispose();
      traceLayer.dispose();
      journal.dispose();
    } finally {
      await db.close();
    }
  }
}

/// Result of a single pass.
class NightscribePassResult {
  final String passName;
  final int startSeq;
  final int endSeq;
  final int journalRows;
  final int journalMedia;
  final int stateRoutines;
  final int stateFields;

  /// Number of injected failures written through the plan's inline path.
  final int failures;

  /// Number of injected import conflicts written through the plan.
  final int conflicts;

  /// Number of explicit dead letters written for lenient or absent
  /// projections. Automatic dead letters are not counted here.
  final int injectedDeadLetters;

  final int actionsExecuted;
  final int unknownActions;
  final int blocksAttempted;
  final int blocksSucceeded;
  final int blocksFailed;

  /// Facts accumulated by the plan: portals, licenses, apprehensions.
  /// Snapshot of the plan's map at pass end. This map is cleared by the
  /// plan after each report, so its contents are residual.
  final Map<String, List<String>> facts;

  /// Cumulative counts per fact category, never cleared by a report.
  /// These give the full pass total regardless of report timing.
  final int totalPortals;
  final int totalLicenses;
  final int totalApprehensions;

  final String? stateZipPath;
  final String? journalCopyPath;
  final String? dloPath;
  final bool verified;

  /// Verification errors, plus any non-fatal failure that occurred
  /// during the export phase (for example, the DLO write).
  final List<String> verificationErrors;

  const NightscribePassResult({
    required this.passName,
    required this.startSeq,
    required this.endSeq,
    required this.journalRows,
    required this.journalMedia,
    required this.stateRoutines,
    required this.stateFields,
    required this.failures,
    required this.conflicts,
    required this.injectedDeadLetters,
    required this.actionsExecuted,
    required this.unknownActions,
    required this.blocksAttempted,
    required this.blocksSucceeded,
    required this.blocksFailed,
    required this.facts,
    required this.totalPortals,
    required this.totalLicenses,
    required this.totalApprehensions,
    required this.stateZipPath,
    required this.journalCopyPath,
    required this.dloPath,
    required this.verified,
    required this.verificationErrors,
  });

  Map<String, dynamic> toJson() => {
    'pass': passName,
    'start_seq': startSeq,
    'end_seq': endSeq,
    'journal_rows': journalRows,
    'journal_media': journalMedia,
    'state_routines': stateRoutines,
    'state_fields': stateFields,
    'failures': failures,
    'conflicts': conflicts,
    'injected_dead_letters': injectedDeadLetters,
    'actions_executed': actionsExecuted,
    'unknown_actions': unknownActions,
    'blocks_attempted': blocksAttempted,
    'blocks_succeeded': blocksSucceeded,
    'blocks_failed': blocksFailed,
    'facts': facts,
    'total_portals': totalPortals,
    'total_licenses': totalLicenses,
    'total_apprehensions': totalApprehensions,
    'state_zip': stateZipPath,
    'journal_copy': journalCopyPath,
    'dlo': dloPath,
    'verified': verified,
    'verification_errors': verificationErrors,
  };

  @override
  String toString() =>
      'NightscribePassResult($passName, seq $startSeq..$endSeq, '
      'rows=$journalRows, routines=$stateRoutines, fields=$stateFields, '
      'actions=$actionsExecuted, blocks=$blocksSucceeded/$blocksAttempted, '
      'failures=$failures, conflicts=$conflicts, '
      'totals(portals=$totalPortals, licenses=$totalLicenses, '
      'apprehensions=$totalApprehensions), verified=$verified)';
}

/// Runs one full pass against a fresh fixture and returns its result.
/// [state] carries the last consumed seq from prior passes; the first
/// insert of this pass lands at state.seq + 1. When [inject] is true,
/// the plan enables inline injections; the DLO is written after
/// compaction and captures whatever survived.
Future<NightscribePassResult> runOnePass({
  required String passName,
  required NightscribeConfig config,
  required NightscribeState state,
  required Directory runRoot,
  required Directory outDir,
  required bool inject,
  required bool verify,
  bool verbose = false,
}) async {
  final startSeq = state.seq;
  if (verbose) {
    stderr.writeln('nightscribe: $passName starting from seq $startSeq');
  }

  final fixture = await _NightscribeFixture.create(
    originKey: state.originKey,
    root: runRoot.path,
    seedNextSeq: startSeq + 1,
  );

  final mediaDir = Directory(p.join(runRoot.path, 'media'));
  await mediaDir.create(recursive: true);

  String? stateZipPath;
  String? journalCopyPath;
  String? dloPath;

  try {
    // Accumulator for non-fatal diagnostics shared by the conflict
    // resolution, the DLO write, and the roundtrip verification. A
    // failure in any of these is recorded here rather than thrown, so
    // the pass can still return a result.
    final errors = <String>[];

    final rng = Random(config.seed);
    final planState = NightscribePlanState(
      targetFields: config.targetFields,
      targetBranches: config.targetBranches,
      targetRoutines: config.targetRoutines,
      targetTraces: config.targetTraces,
      targetPhoto: config.targetPhoto,
      targetAudio: config.targetAudio,
      targetVideo: config.targetVideo,
      targetGeo: config.targetGeo,
      targetFile: config.targetFile,
      targetOthers: config.targetOthers,
      targetThreads: config.targetThreads,
    );
    final plan = NightscribePlan(
      layers: fixture.layers,
      config: config,
      state: planState,
      rng: rng,
      mediaDir: mediaDir,
      injectionsEnabled: inject,
      verbose: verbose,
    );
    await plan.run();

    // Resolve every unresolved import conflict as "choose_new" before
    // compaction. The compactor refuses to clear the journal while a
    // conflict is unresolved, and the inline injection path creates
    // conflicts throughout the plan. Resolving them here keeps the
    // disputed rows and the injected bodies in the history instead of
    // aborting the pass.
    if (inject) {
      await _resolveAllConflicts(fixture.layers.journal.repository, errors);
    }

    if (config.compactions > 0) {
      for (var i = 0; i < config.compactions; i++) {
        await JournalCompactor.compact(
          journal: fixture.journal,
          routineLayer: fixture.routineLayer,
          traceLayer: fixture.traceLayer,
          fieldLayer: fixture.fieldLayer,
          bort: fixture.operationalLayer,
        );
      }
    }

    // Write DLO after compaction so it reflects surviving failures and
    // conflicts. Only the injecting pass needs a DLO; the clean pass
    // would write an empty one and the smoker treats a missing DLO as
    // (0, 0), which is the same outcome.
    if (inject) {
      try {
        dloPath = await writeDlo(fixture.layers, outDir);
      } catch (error) {
        errors.add('writeDlo failed: $error');
        if (verbose) {
          stderr.writeln('nightscribe: writeDlo failed: $error');
        }
      }
    }

    final export = await exportBoth(
      layers: fixture.layers,
      outDir: outDir,
      stateName: 'nightscribe_state_$passName.zip',
      copyName: 'nightscribe_copy_$passName.zip',
    );
    stateZipPath = export.stateZipPath;
    journalCopyPath = export.journalCopyPath;

    final endSeq = await fixture.currentMaxSeq(fallback: startSeq);

    var verified = false;
    if (verify && journalCopyPath != null) {
      final verifyRoot = Directory(p.join(runRoot.path, 'verify'));
      final verifyResult = await _verifyRoundtrip(
        journalCopyPath: journalCopyPath,
        originKey: state.originKey,
        verifyRoot: verifyRoot,
        expectedMinSeq: startSeq + 1,
        expectedMaxSeq: endSeq,
      );
      verified = verifyResult.verified;
      errors.addAll(verifyResult.errors);
    }

    return NightscribePassResult(
      passName: passName,
      startSeq: startSeq,
      endSeq: endSeq,
      journalRows: export.journalEntries,
      journalMedia: export.journalMedia,
      stateRoutines: export.stateRoutines,
      stateFields: export.stateFields,
      failures: plan.injectedFailures,
      conflicts: plan.injectedConflicts,
      injectedDeadLetters: plan.injectedDeadLetters,
      actionsExecuted: plan.actionsExecuted,
      unknownActions: plan.unknownActions,
      blocksAttempted: plan.blocksAttempted,
      blocksSucceeded: plan.blocksSucceeded,
      blocksFailed: plan.blocksFailed,
      facts: {
        for (final e in plan.facts.entries) e.key: List<String>.from(e.value),
      },
      totalPortals: plan.state.totalPortals,
      totalLicenses: plan.state.totalLicenses,
      totalApprehensions: plan.state.totalApprehensions,
      stateZipPath: stateZipPath,
      journalCopyPath: journalCopyPath,
      dloPath: dloPath,
      verified: verified,
      verificationErrors: errors,
    );
  } finally {
    await fixture.dispose();
  }
}

/// Resolves every unresolved import conflict as "choose_new" so that
/// the compactor can clear the journal. Failures are recorded in
/// [errors] and do not abort the pass: a resolution that fails leaves
/// the conflict in place, and the pass can proceed without compaction.
Future<void> _resolveAllConflicts(
  JournalRepository repository,
  List<String> errors,
) async {
  List<JournalImportConflict> conflicts;
  try {
    conflicts = await repository.unresolvedImportConflicts();
  } catch (error) {
    errors.add('resolveConflicts: list failed: $error');
    return;
  }
  for (final conflict in conflicts) {
    try {
      await repository.resolveImportConflict(conflict.id, 'choose_new');
    } catch (error) {
      errors.add('resolveConflicts: id=${conflict.id} failed: $error');
    }
  }
}

/// Verifies the journal-copy ZIP by importing it into a second fresh
/// database and checking invariants. Returns verified + error list.
Future<({bool verified, List<String> errors})> _verifyRoundtrip({
  required String journalCopyPath,
  required String originKey,
  required Directory verifyRoot,
  required int expectedMinSeq,
  required int expectedMaxSeq,
}) async {
  final errors = <String>[];
  final file = File(journalCopyPath);
  if (!await file.exists()) {
    return (verified: false, errors: ['journal copy ZIP is missing']);
  }

  // Pre-scan the NDJSON for duplicate positions and identities before
  // importing. JournalArchiveFormat.decode does not reject duplicate
  // positions today, so this invariant is checked here, independent of
  // the library fix. The scan also counts disputable rows: the importer
  // does not project them, so the expected row count in the target
  // database is the reported total minus the disputable rows.
  var disputableCount = 0;
  final input = InputFileStream(journalCopyPath);
  try {
    final archive = ZipDecoder().decodeBuffer(input);
    String? eventsText;
    for (final e in archive.files) {
      if (!e.isFile) continue;
      if (e.name == JournalArchiveFormat.eventsName) {
        eventsText = utf8.decode(e.content as List<int>);
        break;
      }
    }
    if (eventsText == null) {
      return (verified: false, errors: ['journal.ndjson missing from ZIP']);
    }
    final positions = <int>{};
    final identities = <String>{};
    var minSeq = 1 << 62;
    var maxSeq = -1;
    for (final line in eventsText.split('\n')) {
      if (line.trim().isEmpty) continue;
      Object? decoded;
      try {
        decoded = jsonDecode(line);
      } on FormatException catch (e) {
        errors.add('journal.ndjson: malformed line: $e');
        continue;
      }
      if (decoded is! Map<String, dynamic>) continue;
      final position = (decoded['position'] as num?)?.toInt();
      final seq = (decoded['seq'] as num?)?.toInt();
      final flagsRaw = (decoded['flags'] as num?)?.toInt() ?? 0;
      final originKeyRaw = decoded['origin_key'];
      final key = originKeyRaw is String && seq != null
          ? '$originKeyRaw.${seq.toString().padLeft(20, '0')}'
          : null;
      if (position == null) {
        errors.add('journal.ndjson: entry missing position');
        continue;
      }
      if (!positions.add(position)) {
        errors.add('journal.ndjson: duplicate position $position');
      }
      if (key != null && !identities.add(key)) {
        errors.add('journal.ndjson: duplicate identity $key');
      }
      if ((flagsRaw & JournalFlag.disputable) != 0) {
        disputableCount++;
      }
      if (seq != null) {
        if (seq < minSeq) minSeq = seq;
        if (seq > maxSeq) maxSeq = seq;
      }
    }
    if (maxSeq >= 0 && maxSeq < expectedMinSeq) {
      errors.add(
        'journal.ndjson: max seq $maxSeq < expected minimum $expectedMinSeq',
      );
    }
    if (maxSeq >= 0 && maxSeq > expectedMaxSeq) {
      errors.add(
        'journal.ndjson: max seq $maxSeq > expected maximum $expectedMaxSeq',
      );
    }
    if (maxSeq >= 0 && minSeq < expectedMinSeq) {
      errors.add(
        'journal.ndjson: min seq $minSeq < expected minimum $expectedMinSeq',
      );
    }
  } on FormatException catch (e) {
    errors.add('journal.ndjson decode failed: $e');
  } finally {
    await input.close();
  }
  if (errors.isNotEmpty) {
    return (verified: false, errors: errors);
  }

  // Now import into a fresh fixture.
  final verifier = await _NightscribeFixture.create(
    originKey: originKey,
    root: verifyRoot.path,
  );
  try {
    final importService = ArchiveImportService(
      archiveReader: ZipImportArchiveReader(),
      mediaRepository: LocalImportMediaRepository(),
    );
    ImportResult importResult;
    try {
      importResult = await importService.importArchives(
        app: verifier.exportContext,
        paths: [journalCopyPath],
      );
    } catch (e) {
      errors.add('import failed: $e');
      return (verified: false, errors: errors);
    }
    if (importResult.errors.isNotEmpty) {
      errors.addAll(importResult.errors);
    }
    if (importResult.skipped > 0) {
      errors.add('import skipped ${importResult.skipped} file(s)');
    }
    if (importResult.journalRows == 0) {
      errors.add('import produced zero journal rows');
    }

    final importedRows = await verifier.db
        .customSelect('SELECT COUNT(*) AS c FROM journal')
        .getSingle()
        .then((r) => r.read<int>('c'));

    // Disputable rows are not projected: they are not expected to land
    // as ordinary rows. The expected count is therefore the reported
    // total minus the disputable rows observed in the NDJSON.
    final expectedRows = max(0, importResult.journalRows - disputableCount);
    if (importedRows != expectedRows) {
      errors.add(
        'imported row count mismatch: DB has $importedRows, '
        'expected $expectedRows '
        '(${importResult.journalRows} reported - $disputableCount disputable)',
      );
    }

    final traceCount = verifier.traceLayer.traces.length;
    if (traceCount == 0) {
      errors.add('trace projection is empty after import');
    }

    final routineCount = verifier.routineLayer.routines.length;
    if (routineCount == 0) {
      errors.add('routine projection is empty after import');
    }

    final emptyRoutineNames = verifier.routineLayer.routines
        .where((r) => r.name.isEmpty)
        .length;
    if (emptyRoutineNames > 0) {
      errors.add('$emptyRoutineNames routine(s) have empty names after import');
    }

    // The field graph must survive the roundtrip: more than the single
    // root node means createFieldNode and attachNode actually produced
    // a tree, not a fan of one. A flat tree is a plan-side signal that
    // the weight balance is wrong; a flat tree after import is a real
    // bug and should fail verification.
    final fieldCount = verifier.fieldLayer.nodes.length;
    if (fieldCount < 2) {
      errors.add(
        'field projection is degenerate after import: $fieldCount node(s)',
      );
    }

    return (verified: errors.isEmpty, errors: errors);
  } finally {
    await verifier.dispose();
  }
}

/// Single-run pipeline entry point. Loads config and state, runs one
/// pass, saves state with the actual consumed seq. Intended for
/// `flutter test tools/nightscribe/nightscribe.dart` or a small
/// `flutter pub run` wrapper; see the smoke harness for the three-pass
/// driver.
Future<void> runPipeline({String? configPath}) async {
  final config = await NightscribeConfig.load(configPath);

  // Read the shared state first so the sequence cursor is captured
  // before any destructive filesystem action. The state file lives
  // outside `out`, but taking the snapshot here keeps the pipeline
  // correct even if that layout ever changes.
  final state = await loadOrCreateState();
  stderr.writeln(
    'nightscribe: resuming from seq ${state.seq}; wiping ${config.out.path}',
  );

  // Fresh output directory for this run: delete `out` entirely, then
  // recreate it. Any prior zips, DLO, and reports are discarded; the
  // new ones are written into the empty directory during the pass.
  if (await config.out.exists()) {
    await config.out.delete(recursive: true);
  }
  await config.out.create(recursive: true);

  final stamp = DateTime.now().millisecondsSinceEpoch;
  final runRoot = Directory(p.join(config.out.path, 'run_$stamp'));
  await runRoot.create(recursive: true);

  final result = await runOnePass(
    passName: 'pipeline',
    config: config,
    state: state,
    runRoot: runRoot,
    outDir: config.out,
    inject: false,
    verify: true,
    verbose: true,
  );

  final finalState = NightscribeState(
    originKey: state.originKey,
    seq: result.endSeq,
    coefficients: state.coefficients,
    generation: state.generation + 1,
  );
  await saveState(finalState);

  final reportFile = File(p.join(config.out.path, 'pipeline_result.json'));
  await reportFile.writeAsString(
    const JsonEncoder.withIndent('  ').convert(result.toJson()),
    flush: true,
  );

  stderr.writeln('nightscribe: $result');
  stderr.writeln('nightscribe: state saved at seq ${result.endSeq}');
}

/// Test entry point, so the file runs under
/// `flutter test tools/nightscribe/nightscribe.dart`.
/// Arguments come from nightscribe_config.json; the CLI takes none.
/// The smoke harness is the primary driver; this is the single-run
/// pipeline for a quick check.
void main() {
  test('nightscribe pipeline', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Every pass opens a fresh in-memory AppDb, and the roundtrip check
    // opens another for the verifier. They share no QueryExecutor (each
    // is NativeDatabase.memory()), so the drift multiple-database
    // warning is noise in this harness; silence it.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await runPipeline();
  }, timeout: const Timeout(Duration(minutes: 10)));
}
