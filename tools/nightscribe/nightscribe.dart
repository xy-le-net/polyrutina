// tools/nightscribe/nightscribe.dart
// Pipeline entry point and reusable per-pass runner. A pass boots a
// fresh in-memory SQLite database and a fresh documents directory,
// seeds the database sequence from the shared state, runs the plan
// (which also fires distributed mid-run compactions through the
// onCompaction callback), writes the DLO, exports the state ZIP and
// the journal-copy ZIP directly through the application encoders, then
// optionally verifies a clean import of the journal copy into another
// fresh database.
//
// Compaction callbacks receive the historical cursor time (at) from the
// plan, so the dead-letter injection, the compactor's snapshot
// timestamps and the conflict satellite are deterministic and do not
// depend on wall clock.
//
// In the dirty pass an additional "conflict satellite" ZIP is written:
// the same journal copy with `k` entries' bodies mutated (the mutations
// are injected bypassing log(), directly into the archive). Importing
// the dirty copy and then the satellite into the app yields `k` import
// conflicts, ready for manual resolution in Rubka.
//
// Verification with conflicts: after the clean import, eight fresh
// conflicts are created by re-importing mutated copies of eight random
// entries (bypassing log()); they are resolved cyclically so every
// resolution method (keep_existing, choose_new, merge, dead_letter) is
// exercised twice; the check confirms six resolved, two dead_letter
// remain unresolved, and the import events for each method
// appear exactly twice.
//
// The horizon end (base time) is resolved once at pass start and pinned
// into a config copy, so the plan, the tree dump, and any other
// consumer agree on the same value even if the run crosses local
// midnight.
//
// Compaction happens inside the plan: `effectiveCompactions = compactions
// * k` milestones at i/(N+1) plus one at the end. The callback here
// snapshots unresolved conflicts before resolution, resolves them
// cyclically through JournalLayer.resolveImportConflict (methods
// keep_existing, choose_new, merge — merge builds a body with the new
// content and the old one marked ⏮), calls JournalCompactor.compact
// with the same `at`, and (for injecting passes) injects a fresh
// conflict and resolves it as dead_letter so dead_letter stays visible
// and is exercised after each compaction.
//
// Injections are inline and of two kinds: an unknown action (noop,
// reported by the projection) or a damaged body (pump marks the row
// disputable). Both are handled by the projection / pump; the pass does
// not write dead letters itself.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart' show sha256;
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
import 'package:polyrutina/core/domain/journal_entry.dart';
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
import 'nightscribe_cursor.dart';
import 'nightscribe_dump.dart';
import 'nightscribe_export.dart';
import 'nightscribe_injections.dart' show writeDlo, injectOneConflict;
import 'nightscribe_plan.dart';
import 'nightscribe_state.dart';

/// Previous-version mark placed before old content in a merged body.
const String _previousVersionMark = '\u23EE';

/// Marker key added to a journal body to produce a conflicting incoming
/// copy. The action field is preserved so projections can still apply
/// the body when the conflict is resolved as choose_new or merge.
const String _conflictMarkerKey = '__dirty_conflict';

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

  /// Entries in the journal-copy media index: distinct source paths,
  /// which may share one content-addressed archive file.
  final int mediaIndex;
  final int stateRoutines;
  final int stateFields;
  final int failures;
  final int conflicts;
  final int actionsExecuted;
  final int unknownActions;
  final int blocksAttempted;
  final int blocksSucceeded;
  final int blocksFailed;
  final Map<String, List<String>> facts;
  final int totalPortals;
  final int totalLicenses;
  final int totalApprehensions;
  final String? stateZipPath;
  final String? journalCopyPath;
  final String? conflictCopyPath;
  final String? dloPath;
  final String? treeDumpPath;
  final bool verified;
  final List<String> verificationErrors;

  const NightscribePassResult({
    required this.passName,
    required this.startSeq,
    required this.endSeq,
    required this.journalRows,
    required this.journalMedia,
    required this.mediaIndex,
    required this.stateRoutines,
    required this.stateFields,
    required this.failures,
    required this.conflicts,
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
    required this.conflictCopyPath,
    required this.dloPath,
    required this.treeDumpPath,
    required this.verified,
    required this.verificationErrors,
  });

  Map<String, dynamic> toJson() => {
    'pass': passName,
    'start_seq': startSeq,
    'end_seq': endSeq,
    'journal_rows': journalRows,
    'journal_media': journalMedia,
    'media_index': mediaIndex,
    'state_routines': stateRoutines,
    'state_fields': stateFields,
    'failures': failures,
    'conflicts': conflicts,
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
    'conflict_copy': conflictCopyPath,
    'dlo': dloPath,
    'tree_dump': treeDumpPath,
    'verified': verified,
    'verification_errors': verificationErrors,
  };

  @override
  String toString() =>
      'NightscribePassResult($passName, seq $startSeq..$endSeq, '
      'rows=$journalRows, journalMedia=$journalMedia, '
      'mediaIndex=$mediaIndex, routines=$stateRoutines, fields=$stateFields, '
      'actions=$actionsExecuted, blocks=$blocksSucceeded/$blocksAttempted, '
      'failures=$failures, conflicts=$conflicts, '
      'conflict_copy=${conflictCopyPath ?? "-"}, '
      'totals(portals=$totalPortals, licenses=$totalLicenses, '
      'apprehensions=$totalApprehensions), '
      'tree=${treeDumpPath ?? "-"}, verified=$verified)';
}

/// Runs one full pass against a fresh fixture and returns its result.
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

  final resolvedBaseTime =
      config.baseTime ?? NightscribeCursor.deterministicBaseTime();
  final passConfig = config.copyWith(baseTime: resolvedBaseTime);

  final wallStart = DateTime.now();

  final fixture = await _NightscribeFixture.create(
    originKey: state.originKey,
    root: runRoot.path,
    seedNextSeq: startSeq + 1,
  );

  final mediaDir = Directory(p.join(runRoot.path, 'media'));
  await mediaDir.create(recursive: true);

  String? stateZipPath;
  String? journalCopyPath;
  String? conflictCopyPath;
  String? dloPath;
  String? treeDumpPath;

  final capturedConflicts = <JournalImportConflict>[];
  var resolutionCycleIndex = 0;
  final conflictRng = Random(passConfig.seed ^ 0xC0FFEE);

  try {
    final errors = <String>[];

    final rng = Random(passConfig.seed);
    final planState = NightscribePlanState(
      targetFields: passConfig.targetFields,
      targetBranches: passConfig.targetBranches,
      targetDepth: passConfig.targetDepth,
      targetRoutines: passConfig.targetRoutines,
      targetTraces: passConfig.targetTraces,
      targetPhoto: passConfig.targetPhoto,
      targetAudio: passConfig.targetAudio,
      targetVideo: passConfig.targetVideo,
      targetGeo: passConfig.targetGeo,
      targetFile: passConfig.targetFile,
      targetOthers: passConfig.targetOthers,
      targetThreads: passConfig.targetThreads,
    );
    final plan = NightscribePlan(
      layers: fixture.layers,
      config: passConfig,
      state: planState,
      rng: rng,
      mediaDir: mediaDir,
      injectionsEnabled: inject,
      verbose: verbose,
      onCompaction: (int at) async {
        // 1. Snapshot unresolved conflicts before any resolution, so
        // the DLO sees what was pending at compaction time.
        try {
          final pending = await fixture.layers.journal.repository
              .unresolvedImportConflicts();
          capturedConflicts.addAll(pending);
        } catch (error) {
          errors.add('snapshot conflicts failed: $error');
        }

        // 2. Resolve conflicts cyclically through the layer
        // (keep_existing / choose_new / merge).
        resolutionCycleIndex = await _resolveAllConflicts(
          fixture.layers.journal,
          errors,
          resolutionCycleIndex,
        );

        // 3. Compact, stamping snapshots at the historical cursor time.
        try {
          await JournalCompactor.compact(
            journal: fixture.journal,
            routineLayer: fixture.routineLayer,
            traceLayer: fixture.traceLayer,
            fieldLayer: fixture.fieldLayer,
            bort: fixture.operationalLayer,
            at: at,
          );
        } catch (error) {
          errors.add('compaction failed: $error');
          if (verbose) {
            stderr.writeln('nightscribe: compaction failed: $error');
          }
        }

        // 4. After each compaction, inject a fresh conflict and resolve
        // it as dead_letter (injecting passes only); stamped at the
        // same historical cursor time.
        if (inject) {
          try {
            final conflict = await injectOneConflict(
              fixture.layers,
              conflictRng,
              at,
            );
            if (conflict != null) {
              await fixture.layers.journal.resolveImportConflict(
                conflict.conflictId,
                'dead_letter',
                resolvedBy: 'nightscribe',
              );
            }
          } catch (error) {
            errors.add('dead_letter injection failed: $error');
          }
        }
      },
    );
    await plan.run();

    if (inject) {
      try {
        dloPath = await writeDlo(
          fixture.layers,
          outDir,
          accumulatedConflicts: capturedConflicts,
        );
      } catch (error) {
        errors.add('writeDlo failed: $error');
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

    // Conflict satellite: only in the dirty pass. The archive carries the
    // same identities as the dirty copy, but `k` entries' bodies are
    // mutated (bypassing log()): importing it after the dirty copy yields
    // k import conflicts for manual resolution in Rubka.
    if (inject) {
      try {
        conflictCopyPath = await _exportConflictSatellite(
          layers: fixture.layers,
          outDir: outDir,
          name: 'nightscribe_copy_${passName}_conflict.zip',
          count: passConfig.conflictSatelliteRows,
          rng: Random(passConfig.seed ^ 0xD1CE),
        );
      } catch (error) {
        errors.add('exportConflictSatellite failed: $error');
        if (verbose) {
          stderr.writeln('nightscribe: exportConflictSatellite failed: $error');
        }
      }
    }

    if (passConfig.dumpTree) {
      try {
        treeDumpPath = await writeTreeDump(
          passName: passName,
          layers: fixture.layers,
          state: planState,
          facts: plan.facts,
          config: passConfig,
          outDir: outDir,
          baseTime: resolvedBaseTime,
          startSeq: startSeq,
          endSeq: endSeq,
          wallSeconds: DateTime.now().difference(wallStart).inSeconds,
        );
      } catch (error) {
        errors.add('writeTreeDump failed: $error');
      }
    }

    var verified = false;
    if (verify && journalCopyPath != null) {
      final verifyRoot = Directory(p.join(runRoot.path, 'verify'));
      final verifyResult = await _verifyRoundtrip(
        journalCopyPath: journalCopyPath,
        originKey: state.originKey,
        verifyRoot: verifyRoot,
        expectedMinSeq: startSeq + 1,
        expectedMaxSeq: endSeq,
        testConflicts: inject,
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
      mediaIndex: export.mediaIndex,
      stateRoutines: export.stateRoutines,
      stateFields: export.stateFields,
      failures: plan.injectedFailures,
      conflicts: plan.injectedConflicts,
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
      conflictCopyPath: conflictCopyPath,
      dloPath: dloPath,
      treeDumpPath: treeDumpPath,
      verified: verified,
      verificationErrors: errors,
    );
  } finally {
    await fixture.dispose();
  }
}

/// Resolves every unresolved import conflict cyclically through the
/// layer (keep_existing / choose_new / merge). Returns the updated cycle
/// index.
Future<int> _resolveAllConflicts(
  JournalLayer journal,
  List<String> errors,
  int cycleStart,
) async {
  const cycle = ['keep_existing', 'choose_new', 'merge'];
  List<JournalImportConflict> conflicts;
  try {
    conflicts = await journal.repository.unresolvedImportConflicts();
  } catch (error) {
    errors.add('resolveConflicts: list failed: $error');
    return cycleStart;
  }
  var index = cycleStart;
  for (final conflict in conflicts) {
    // A conflict already resolved as dead_letter stays visible for
    // manual review; the cyclic auto-resolution does not touch it.
    if (conflict.resolution == 'dead_letter') continue;
    final resolution = cycle[index % cycle.length];
    index++;
    try {
      String? mergedBody;
      if (resolution == 'merge') {
        mergedBody = _buildMergedBody(conflict);
      }
      await journal.resolveImportConflict(
        conflict.id,
        resolution,
        mergedBody: mergedBody,
        resolvedBy: 'nightscribe',
      );
    } catch (error) {
      errors.add('resolveConflicts: id=${conflict.id} failed: $error');
    }
  }
  return index;
}

/// Builds a merged body for a merge resolution: incoming content wins;
/// for text fields the new text is followed by the ⏮ mark and the old
/// text; for items lists the new items come first, then the old items
/// with their text marked.
String _buildMergedBody(JournalImportConflict conflict) {
  final oldBody = conflict.existing.body;
  final newBody = conflict.incoming.body;
  Map<String, dynamic>? oldMap;
  Map<String, dynamic>? newMap;
  try {
    final ov = jsonDecode(oldBody);
    if (ov is Map<String, dynamic>) oldMap = ov;
  } catch (_) {}
  try {
    final nv = jsonDecode(newBody);
    if (nv is Map<String, dynamic>) newMap = nv;
  } catch (_) {}

  if (newMap == null) {
    return jsonEncode({
      if (oldMap != null) ...oldMap,
      'previous_version': oldBody,
    });
  }

  final merged = <String, dynamic>{...newMap};

  final oldText = oldMap?['text'];
  final newText = newMap['text'];
  if (oldText is String && oldText.isNotEmpty) {
    if (newText is String && newText.isNotEmpty) {
      merged['text'] = '$newText $_previousVersionMark $oldText';
    } else {
      merged['text'] = '$_previousVersionMark $oldText';
    }
  }

  final oldItems = oldMap?['items'];
  final newItems = newMap['items'];
  if (oldItems is List || newItems is List) {
    final combined = <dynamic>[];
    if (newItems is List) combined.addAll(newItems);
    if (oldItems is List) {
      for (final it in oldItems) {
        if (it is Map<String, dynamic>) {
          final t = it['text'];
          combined.add({
            ...it,
            if (t is String) 'text': '$_previousVersionMark $t',
          });
        } else if (it is String) {
          combined.add('$_previousVersionMark $it');
        } else {
          combined.add(it);
        }
      }
    }
    merged['items'] = combined;
  }

  return jsonEncode(merged);
}

/// Mutates a journal body: parses as JSON object and adds the conflict
/// marker, preserving the action and all other fields.
String _mutateJournalBody(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      return jsonEncode({...decoded, _conflictMarkerKey: true});
    }
  } catch (_) {}
  return jsonEncode({_conflictMarkerKey: true, '__original_damaged': true});
}

/// Exports a "conflict satellite" ZIP: `count` random entries from the
/// journal, with the same origin_key.seq as the main journal copy, but
/// with mutated bodies (inserted bypassing log()).
Future<String> _exportConflictSatellite({
  required NightscribeLayers layers,
  required Directory outDir,
  required String name,
  required int count,
  required Random rng,
}) async {
  if (count <= 0) {
    throw StateError('Conflict satellite count must be positive.');
  }
  final all = await layers.journal.repository.all();
  final candidates = all
      .where(
        (e) =>
            e.type != JournalType.import &&
            (e.flags & JournalFlag.disputable) == 0,
      )
      .toList();
  if (candidates.length < count) {
    throw StateError(
      'Not enough journal candidates for satellite: '
      '${candidates.length} < $count',
    );
  }
  final shuffled = List<JournalEntry>.from(candidates)..shuffle(rng);
  final selected = shuffled.take(count).toList();

  final mutatedEntries = <JournalEntry>[];
  for (final e in selected) {
    mutatedEntries.add(
      JournalEntry(
        id: e.id,
        originKey: e.originKey,
        seq: e.seq,
        sourceId: e.sourceId,
        time: e.time,
        flags: e.flags,
        type: e.type,
        body: _mutateJournalBody(e.body),
      ),
    );
  }

  final mediaBySource = <String, JournalArchiveMedia>{};
  final mediaFiles = <({String archiveName, String sourcePath})>[];
  for (final entry in mutatedEntries) {
    if (entry.type != JournalType.trace) continue;
    Object? decoded;
    try {
      decoded = jsonDecode(entry.body);
    } catch (_) {
      continue;
    }
    if (decoded is! Map<String, dynamic>) continue;
    final files = decoded['files'];
    if (files is! List) continue;
    for (final value in files) {
      if (value is! Map<String, dynamic>) continue;
      final sourcePath = value['path'];
      if (sourcePath is! String || sourcePath.isEmpty) continue;
      final key = '${entry.originKey}\n$sourcePath';
      if (mediaBySource.containsKey(key)) continue;
      final file = File(sourcePath);
      if (!await file.exists()) continue;
      var ext = p.extension(sourcePath);
      if (!RegExp(r'^\.[A-Za-z0-9]{1,10}$').hasMatch(ext)) ext = '';
      final digest = sha256.convert(utf8.encode(key)).toString();
      final archivePath = 'media/${digest.substring(0, 40)}$ext';
      mediaBySource[key] = JournalArchiveMedia(
        originKey: entry.originKey,
        sourcePath: sourcePath,
        archivePath: archivePath,
      );
      mediaFiles.add((archiveName: archivePath, sourcePath: sourcePath));
    }
  }

  await outDir.create(recursive: true);
  final zipPath = p.join(outDir.path, name);
  final encoder = ZipFileEncoder();
  encoder.create(zipPath);
  final tmpDir = Directory(
    '${outDir.path}/tmp_sat_${DateTime.now().microsecondsSinceEpoch}',
  );
  await tmpDir.create();
  try {
    final manifestFile = File(p.join(tmpDir.path, 'journal-copy.json'));
    await manifestFile.writeAsString(JournalArchiveFormat.encodeManifest());
    encoder.addFile(manifestFile, JournalArchiveFormat.manifestName);

    final eventsFile = File(p.join(tmpDir.path, 'journal.ndjson'));
    await eventsFile.writeAsString(
      JournalArchiveFormat.encodeEvents(mutatedEntries),
    );
    encoder.addFile(eventsFile, JournalArchiveFormat.eventsName);

    final mediaIndexFile = File(p.join(tmpDir.path, 'media-index.json'));
    await mediaIndexFile.writeAsString(
      JournalArchiveFormat.encodeMediaIndex(mediaBySource.values),
    );
    encoder.addFile(mediaIndexFile, JournalArchiveFormat.mediaIndexName);

    for (final m in mediaFiles) {
      encoder.addFile(File(m.sourcePath), m.archiveName);
    }
  } finally {
    encoder.close();
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
  }
  return zipPath;
}

/// Verifies the journal-copy ZIP by importing it into a second fresh
/// database and checking invariants.
Future<({bool verified, List<String> errors, Map<String, int> conflictCounts})>
_verifyRoundtrip({
  required String journalCopyPath,
  required String originKey,
  required Directory verifyRoot,
  required int expectedMinSeq,
  required int expectedMaxSeq,
  bool testConflicts = false,
}) async {
  final errors = <String>[];
  final file = File(journalCopyPath);
  if (!await file.exists()) {
    return (
      verified: false,
      errors: ['journal copy ZIP is missing'],
      conflictCounts: const <String, int>{},
    );
  }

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
      return (
        verified: false,
        errors: ['journal.ndjson missing from ZIP'],
        conflictCounts: const <String, int>{},
      );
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
    return (
      verified: false,
      errors: errors,
      conflictCounts: const <String, int>{},
    );
  }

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
      return (
        verified: false,
        errors: errors,
        conflictCounts: const <String, int>{},
      );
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

    if (importedRows != importResult.journalRows) {
      errors.add(
        'imported row count mismatch: DB has $importedRows, '
        'reported ${importResult.journalRows} '
        '($disputableCount disputable in archive)',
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
    final allowedEmpty = (routineCount * 0.1).ceil();
    if (emptyRoutineNames > allowedEmpty) {
      errors.add(
        '$emptyRoutineNames routine(s) have empty names after import '
        '(allowed: $allowedEmpty of $routineCount)',
      );
    }

    final fieldCount = verifier.fieldLayer.nodes.length;
    if (fieldCount < 2) {
      errors.add(
        'field projection is degenerate after import: $fieldCount node(s)',
      );
    }

    Map<String, int> conflictCounts = const {};
    if (testConflicts && errors.isEmpty) {
      final conflictTest = await _testConflictResolution(verifier);
      errors.addAll(conflictTest.errors);
      conflictCounts = conflictTest.counts;
      if (conflictCounts.isNotEmpty) {
        // ignore: avoid_print
        print('conflict resolution test: ${_fmtCounts(conflictCounts)}');
      }
    }

    if (errors.isEmpty) {
      try {
        final beforeMax = await verifier.currentMaxSeq(fallback: 0);
        await verifier.journal.log(
          type: JournalType.template,
          body: jsonEncode({
            'action': 'import_completed',
            'rows': importedRows,
            'routines': importResult.routines,
            'media': importResult.media,
          }),
        );
        final trialRow = await verifier.db
            .customSelect('SELECT seq FROM journal ORDER BY id DESC LIMIT 1')
            .getSingle();
        final trialSeq = trialRow.read<int>('seq');
        if (trialSeq != beforeMax + 1) {
          errors.add(
            'sequence allocator: expected ${beforeMax + 1}, got $trialSeq',
          );
        }
      } catch (error) {
        errors.add('trial write failed: $error');
      }
    }

    return (
      verified: errors.isEmpty,
      errors: errors,
      conflictCounts: conflictCounts,
    );
  } finally {
    await verifier.dispose();
  }
}

/// Creates eight fresh conflicts in [verifier] by re-importing mutated
/// copies of eight random entries, then resolves them cyclically so
/// each of keep_existing / choose_new / merge / dead_letter is used
/// twice.
Future<({List<String> errors, Map<String, int> counts})>
_testConflictResolution(_NightscribeFixture verifier) async {
  final errors = <String>[];
  final entries = await verifier.journal.repository.all();
  final candidates = entries
      .where(
        (e) =>
            e.type != JournalType.import &&
            (e.flags & JournalFlag.disputable) == 0,
      )
      .toList();
  if (candidates.length < 8) {
    errors.add(
      'conflict test: not enough candidates (${candidates.length} < 8)',
    );
    return (errors: errors, counts: const <String, int>{});
  }

  final rng = Random(0xBEEF);
  final shuffled = List<JournalEntry>.from(candidates)..shuffle(rng);
  final selected = shuffled.take(8).toList();

  final methods = <String>[
    'keep_existing',
    'keep_existing',
    'choose_new',
    'choose_new',
    'merge',
    'merge',
    'dead_letter',
    'dead_letter',
  ]..shuffle(rng);

  final before = await _countResolutionMethods(verifier.journal);
  final counts = <String, int>{};

  final conflictIds = <int>[];
  final conflictMethods = <String>[];
  for (var i = 0; i < selected.length; i++) {
    final e = selected[i];
    final mutated = JournalEntry(
      id: e.id,
      originKey: e.originKey,
      seq: e.seq,
      sourceId: e.sourceId,
      time: e.time,
      flags: e.flags,
      type: e.type,
      body: _mutateJournalBody(e.body),
    );
    final result = await verifier.journal.importEntry(mutated);
    if (result.status == JournalImportStatus.conflict &&
        result.conflictId != null) {
      conflictIds.add(result.conflictId!);
      conflictMethods.add(methods[i]);
    } else {
      errors.add(
        'conflict test: entry ${e.key} did not conflict '
        '(status=${result.status})',
      );
    }
  }

  for (var i = 0; i < conflictIds.length; i++) {
    final id = conflictIds[i];
    final method = conflictMethods[i];
    try {
      String? mergedBody;
      if (method == 'merge') {
        final unresolved = await verifier.journal.repository
            .unresolvedImportConflicts();
        final match = unresolved.where((c) => c.id == id).toList();
        if (match.isEmpty) {
          errors.add('conflict test: conflict $id vanished before merge');
          continue;
        }
        mergedBody = _buildMergedBody(match.first);
      }
      await verifier.journal.resolveImportConflict(
        id,
        method,
        mergedBody: mergedBody,
        resolvedBy: 'nightscribe-verifier',
      );
    } catch (e) {
      errors.add('conflict test: resolve $id as $method failed: $e');
    }
  }

  final unresolved = await verifier.journal.repository
      .unresolvedImportConflicts();
  if (unresolved.length != 2) {
    errors.add(
      'conflict test: expected 2 unresolved (dead_letter), '
      'got ${unresolved.length}',
    );
  }

  final after = await _countResolutionMethods(verifier.journal);
  for (final m in const [
    'keep_existing',
    'choose_new',
    'merge',
    'dead_letter',
  ]) {
    final delta = (after[m] ?? 0) - (before[m] ?? 0);
    counts[m] = delta;
    if (delta != 2) {
      errors.add('conflict test: expected 2 new "$m" resolutions, got $delta');
    }
  }

  return (errors: errors, counts: counts);
}

/// Formats a per-method count map for the console line.
String _fmtCounts(Map<String, int> counts) {
  final keys = counts.keys.toList()..sort();
  return keys.map((k) => '$k=${counts[k]}').join(', ');
}

/// Counts import events by method in [journal].
Future<Map<String, int>> _countResolutionMethods(JournalLayer journal) async {
  final all = await journal.repository.all();
  final counts = <String, int>{};
  for (final e in all) {
    if (e.type != JournalType.import) continue;
    try {
      final decoded = jsonDecode(e.body);
      if (decoded is Map<String, dynamic>) {
        final r = decoded['resolution'];
        if (r is String) counts[r] = (counts[r] ?? 0) + 1;
      }
    } catch (_) {}
  }
  return counts;
}

/// Single-run pipeline entry point.
Future<void> runPipeline({String? configPath}) async {
  final config = await NightscribeConfig.load(configPath);

  final state = await loadOrCreateState();
  stderr.writeln(
    'nightscribe: resuming from seq ${state.seq}; wiping ${config.out.path}',
  );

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
/// Timeout is 30 minutes: with a yearly horizon and three passes in the
/// smoke harness a 10-minute cap is too tight.
void main() {
  test('nightscribe pipeline', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await runPipeline();
  }, timeout: const Timeout(Duration(minutes: 30)));
}
