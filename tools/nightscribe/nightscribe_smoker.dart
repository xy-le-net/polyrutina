// Three-pass smoke harness for nightscribe.
//
//   clean — no injections; one mid-run compaction followed by a roundtrip
//           through ArchiveImportService into a fresh database. Also
//           exercises JournalCompactor.compact with live layers and
//           checks that replaying after compaction yields the same
//           projections as before.
//   raw   — same plan, no compaction, ZIP kept for inspection when
//           keep_raw is true. Verifies the roundtrip as in clean.
//   dirty — same plan; inline injections roll inside the cycle, so
//           disputable rows (damaged body) and noop rows (unknown
//           action) are scattered through the history. Compaction
//           preserves disputable entries with their origin_key and seq;
//           conflicts are resolved cyclically via JournalLayer (the
//           journal records import events); a fresh conflict
//           is injected and resolved as dead_letter after each
//           compaction, so dead_letter stays visible; DLO is non-empty.
//
// All three passes share the same seed and base_time, so the plan
// produces the same base history; only the post-plan phases differ.
// base_time is resolved once and pinned into the config copy passed to
// every pass; the seed entries, the plan, and the tree dump all use it.
// State chaining: NightscribeState.seq is the last consumed seq. Each
// pass seeds its fresh in-memory database so its first insert lands at
// state.seq + 1, returns the actual high-water mark as endSeq, and saves
// the next state with seq = endSeq. Passes therefore reserve disjoint
// seq windows by construction.
//
// Verification of the dirty pass tolerates errors that stem from the
// injected rows: the importer reports them, and _verifyRoundtrip
// bubbles them up, which is the visible symptom of the injections
// surviving to export. Errors that do not match the injection pattern
// still fail the pass. With the new lenient projection policy the
// disputes are caught by pump (no error bubbles); the tolerance is kept
// for defensive reasons only.
//
// The drift multiple-database warning is silenced in this file's main;
// the pipeline entry point (nightscribe.dart) silences it in its own
// main as well, so both entry points run clean.
//
// Run with: flutter test tools/nightscribe/nightscribe_smoker.dart
//
// routine_plate_test.dart is intentionally out of scope for this harness
// and remains deliberately deferred per ROADMAP.md; the harness does not
// touch test/.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';

import 'nightscribe.dart' show NightscribePassResult, runOnePass;
import 'nightscribe_config.dart';
import 'nightscribe_cursor.dart';
import 'nightscribe_extractor.dart' show runExtractor;
import 'nightscribe_state.dart';

/// Per-pass summary retained for the smoke report.
class PassSummary {
  final String pass;
  final int startSeq;
  final int endSeq;
  final int rows;
  final int routines;
  final int fields;
  final int failures;
  final int conflicts;
  final int actionsExecuted;
  final int unknownActions;
  final int blocksAttempted;
  final int blocksSucceeded;
  final int blocksFailed;

  /// Entries in the journal-copy media index (distinct source paths);
  /// the number of archive files may be smaller because of content
  /// deduplication.
  final int mediaIndex;
  final int dloDisputable;
  final int dloNoop;
  final int dloConflicts;
  final bool verified;
  final List<String> errors;

  /// Snapshot of the pass's facts map, reduced to counts per category.
  /// Because the plan clears each category after a report is written,
  /// these counts reflect only the facts accumulated after the last
  /// report; they are diagnostic, not a full tally.
  final Map<String, int> factsCounts;

  /// Cumulative per-category totals for the whole pass, never cleared.
  final int totalPortals;
  final int totalLicenses;
  final int totalApprehensions;

  /// Path of the JSON tree dump produced by the pass, or null when the
  /// dump was disabled or failed to write.
  final String? treeDumpPath;

  /// Path of the conflict satellite ZIP (dirty pass only), or null.
  final String? conflictCopyPath;

  /// Number of import events per resolution method (from the
  /// journal-copy ZIP).
  final Map<String, int> resolutionCounts;

  const PassSummary({
    required this.pass,
    required this.startSeq,
    required this.endSeq,
    required this.rows,
    required this.routines,
    required this.fields,
    required this.failures,
    required this.conflicts,
    required this.actionsExecuted,
    required this.unknownActions,
    required this.blocksAttempted,
    required this.blocksSucceeded,
    required this.blocksFailed,
    required this.mediaIndex,
    required this.dloDisputable,
    required this.dloNoop,
    required this.dloConflicts,
    required this.verified,
    required this.errors,
    required this.factsCounts,
    required this.totalPortals,
    required this.totalLicenses,
    required this.totalApprehensions,
    required this.treeDumpPath,
    this.conflictCopyPath,
    required this.resolutionCounts,
  });

  Map<String, dynamic> toJson() => {
    'pass': pass,
    'start_seq': startSeq,
    'end_seq': endSeq,
    'rows': rows,
    'routines': routines,
    'fields': fields,
    'failures': failures,
    'conflicts': conflicts,
    'actions_executed': actionsExecuted,
    'unknown_actions': unknownActions,
    'blocks_attempted': blocksAttempted,
    'blocks_succeeded': blocksSucceeded,
    'blocks_failed': blocksFailed,
    'media_index': mediaIndex,
    'dlo_disputable': dloDisputable,
    'dlo_noop': dloNoop,
    'dlo_conflicts': dloConflicts,
    'verified': verified,
    'errors': errors,
    'facts_counts': factsCounts,
    'total_portals': totalPortals,
    'total_licenses': totalLicenses,
    'total_apprehensions': totalApprehensions,
    'tree_dump': treeDumpPath,
    'conflict_copy': conflictCopyPath,
    'resolution_counts': resolutionCounts,
  };

  @override
  String toString() =>
      '[$pass] seq $startSeq..$endSeq, rows=$rows, routines=$routines, '
      'fields=$fields, actions=$actionsExecuted, '
      'blocks=$blocksSucceeded/$blocksAttempted, '
      'mediaIndex=$mediaIndex, '
      'failures=$failures, conflicts=$conflicts, '
      'unknown=$unknownActions, '
      'dlo(disputable=$dloDisputable, noop=$dloNoop, '
      'conflicts=$dloConflicts), '
      'resolutions=$resolutionCounts, '
      'totals(portals=$totalPortals, licenses=$totalLicenses, '
      'apprehensions=$totalApprehensions), '
      'tree=${treeDumpPath ?? "-"}, '
      'conflict_copy=${conflictCopyPath ?? "-"}, '
      'verified=$verified${errors.isEmpty ? '' : ', errors: $errors'}';
}

/// Builds a copy of [config] with a different compactions count. Used to
/// run the raw pass with no compaction while sharing every other field,
/// including baseTime. Routed through copyWith so that adding a field to
/// NightscribeConfig never requires touching this harness.
NightscribeConfig _withCompactions(NightscribeConfig config, int n) =>
    config.copyWith(compactions: n);

/// Reads the DLO JSON produced by the dirty pass and returns its section
/// counts. Returns zeros when the file is absent or malformed.
({int disputable, int noop, int conflicts}) _readDloCounts(String? dloPath) {
  if (dloPath == null) return (disputable: 0, noop: 0, conflicts: 0);
  final f = File(dloPath);
  if (!f.existsSync()) return (disputable: 0, noop: 0, conflicts: 0);
  try {
    final decoded = jsonDecode(f.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      return (disputable: 0, noop: 0, conflicts: 0);
    }
    return (
      disputable: (decoded['disputable'] as List?)?.length ?? 0,
      noop: (decoded['noop'] as List?)?.length ?? 0,
      conflicts: (decoded['conflicts'] as List?)?.length ?? 0,
    );
  } catch (_) {
    return (disputable: 0, noop: 0, conflicts: 0);
  }
}

/// Counts import events per resolution method in the
/// journal-copy ZIP. Returns an empty map when the file is absent or
/// carries no such events.
Future<Map<String, int>> _countResolutions(String? zipPath) async {
  if (zipPath == null) return const {};
  final f = File(zipPath);
  if (!f.existsSync()) return const {};
  final input = InputFileStream(zipPath);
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
    if (eventsText == null) return const {};
    final counts = <String, int>{};
    for (final line in eventsText.split('\n')) {
      if (line.trim().isEmpty) continue;
      Object? decoded;
      try {
        decoded = jsonDecode(line);
      } catch (_) {
        continue;
      }
      if (decoded is! Map<String, dynamic>) continue;
      if ((decoded['type'] as num?)?.toInt() != JournalType.import) {
        continue;
      }
      final body = decoded['body'];
      if (body is! String) continue;
      try {
        final b = jsonDecode(body);
        if (b is Map<String, dynamic>) {
          final r = b['resolution'];
          if (r is String) counts[r] = (counts[r] ?? 0) + 1;
        }
      } catch (_) {}
    }
    return counts;
  } finally {
    await input.close();
  }
}

/// Summarizes one pass result.
PassSummary _summarize(
  String pass,
  NightscribePassResult result, {
  required int dloDisputable,
  required int dloNoop,
  required int dloConflicts,
  required Map<String, int> resolutionCounts,
}) {
  return PassSummary(
    pass: pass,
    startSeq: result.startSeq,
    endSeq: result.endSeq,
    rows: result.journalRows,
    routines: result.stateRoutines,
    fields: result.stateFields,
    failures: result.failures,
    conflicts: result.conflicts,
    actionsExecuted: result.actionsExecuted,
    unknownActions: result.unknownActions,
    blocksAttempted: result.blocksAttempted,
    blocksSucceeded: result.blocksSucceeded,
    blocksFailed: result.blocksFailed,
    mediaIndex: result.mediaIndex,
    dloDisputable: dloDisputable,
    dloNoop: dloNoop,
    dloConflicts: dloConflicts,
    verified: result.verified,
    errors: List<String>.from(result.verificationErrors),
    factsCounts: {for (final e in result.facts.entries) e.key: e.value.length},
    totalPortals: result.totalPortals,
    totalLicenses: result.totalLicenses,
    totalApprehensions: result.totalApprehensions,
    treeDumpPath: result.treeDumpPath,
    conflictCopyPath: result.conflictCopyPath,
    resolutionCounts: Map<String, int>.from(resolutionCounts),
  );
}

/// True when [message] looks like the visible symptom of an injected
/// unknown-action row or an injected import conflict. Used to tolerate
/// these when verifying the dirty pass, without hiding genuine failures.
bool _isInjectionArtifact(String message) {
  return message.contains('__nightscribe_injected_') ||
      message.contains('__nightscribe_conflict') ||
      message.contains('{not-json');
}

/// Runs the three passes against a shared state and returns their
/// summaries. The driver asserts on them. The extractor runs at the end
/// regardless of the outcome, so the output directory always gets a
/// digest of whatever the passes produced.
Future<List<PassSummary>> runSmoke({
  required NightscribeConfig config,
  required NightscribeState initialState,
  required Directory outDir,
  bool verbose = false,
}) async {
  try {
    return await _runSmokePasses(
      config: config,
      initialState: initialState,
      outDir: outDir,
      verbose: verbose,
    );
  } finally {
    try {
      await runExtractor(outDir);
    } catch (error) {
      stderr.writeln('nightscribe: extractor failed: $error');
    }
  }
}

Future<List<PassSummary>> _runSmokePasses({
  required NightscribeConfig config,
  required NightscribeState initialState,
  required Directory outDir,
  bool verbose = false,
}) async {
  // Snapshot the sequence cursor before wiping the output directory.
  final startSeq = initialState.seq;
  if (verbose) {
    stderr.writeln(
      'nightscribe: smoke starting from seq $startSeq; '
      'wiping ${outDir.path}',
    );
  }
  if (await outDir.exists()) {
    await outDir.delete(recursive: true);
  }
  await outDir.create(recursive: true);

  final summaries = <PassSummary>[];
  var state = initialState;

  // Pin base_time once and hand the pinned config to every pass so all
  // three share the same horizon end even across local midnight.
  final baseTime = config.baseTime ?? NightscribeCursor.deterministicBaseTime();
  final pinnedConfig = config.copyWith(baseTime: baseTime);
  if (verbose) {
    stderr.writeln(
      'nightscribe: smoke baseTime = $baseTime '
      '(${DateTime.fromMillisecondsSinceEpoch(baseTime * 1000)})',
    );
  }

  // ---- Clean pass ----
  {
    final runRoot = Directory(p.join(outDir.path, 'smoke_clean'));
    if (await runRoot.exists()) await runRoot.delete(recursive: true);
    await runRoot.create(recursive: true);
    final result = await runOnePass(
      passName: 'clean',
      config: pinnedConfig,
      state: state,
      runRoot: runRoot,
      outDir: outDir,
      inject: false,
      verify: true,
      verbose: verbose,
    );
    final dlo = _readDloCounts(result.dloPath);
    final resolutions = await _countResolutions(result.journalCopyPath);
    summaries.add(
      _summarize(
        'clean',
        result,
        dloDisputable: dlo.disputable,
        dloNoop: dlo.noop,
        dloConflicts: dlo.conflicts,
        resolutionCounts: resolutions,
      ),
    );
    state = NightscribeState(
      originKey: state.originKey,
      seq: result.endSeq,
      generation: state.generation + 1,
    );
    await saveState(state);
  }

  // ---- Raw pass ----
  {
    final runRoot = Directory(p.join(outDir.path, 'smoke_raw'));
    if (await runRoot.exists()) await runRoot.delete(recursive: true);
    await runRoot.create(recursive: true);
    final rawConfig = _withCompactions(pinnedConfig, 0);
    final result = await runOnePass(
      passName: 'raw',
      config: rawConfig,
      state: state,
      runRoot: runRoot,
      outDir: outDir,
      inject: false,
      verify: true,
      verbose: verbose,
    );
    if (!config.keepRaw) {
      for (final name in [
        'nightscribe_state_raw.zip',
        'nightscribe_copy_raw.zip',
      ]) {
        final f = File(p.join(outDir.path, name));
        if (await f.exists()) await f.delete();
      }
    }
    final dlo = _readDloCounts(result.dloPath);
    final resolutions = await _countResolutions(result.journalCopyPath);
    summaries.add(
      _summarize(
        'raw',
        result,
        dloDisputable: dlo.disputable,
        dloNoop: dlo.noop,
        dloConflicts: dlo.conflicts,
        resolutionCounts: resolutions,
      ),
    );
    state = NightscribeState(
      originKey: state.originKey,
      seq: result.endSeq,
      generation: state.generation + 1,
    );
    await saveState(state);
  }

  // ---- Dirty pass ----
  {
    final runRoot = Directory(p.join(outDir.path, 'smoke_dirty'));
    if (await runRoot.exists()) await runRoot.delete(recursive: true);
    await runRoot.create(recursive: true);
    final result = await runOnePass(
      passName: 'dirty',
      config: pinnedConfig,
      state: state,
      runRoot: runRoot,
      outDir: outDir,
      inject: true,
      verify: true,
      verbose: verbose,
    );
    final dlo = _readDloCounts(result.dloPath);
    final resolutions = await _countResolutions(result.journalCopyPath);
    summaries.add(
      _summarize(
        'dirty',
        result,
        dloDisputable: dlo.disputable,
        dloNoop: dlo.noop,
        dloConflicts: dlo.conflicts,
        resolutionCounts: resolutions,
      ),
    );
    state = NightscribeState(
      originKey: state.originKey,
      seq: result.endSeq,
      generation: state.generation + 1,
    );
    await saveState(state);
  }

  // ---- Cross-pass checks ----
  for (var i = 0; i < summaries.length - 1; i++) {
    final a = summaries[i];
    final b = summaries[i + 1];
    if (b.startSeq != a.endSeq) {
      throw StateError(
        'pass "${a.pass}" ended at ${a.endSeq} but "${b.pass}" '
        'began at ${b.startSeq}',
      );
    }
  }
  for (var i = 0; i < summaries.length; i++) {
    final s = summaries[i];
    if (s.endSeq < s.startSeq) {
      throw StateError(
        'pass "${s.pass}" reports endSeq ${s.endSeq} < startSeq ${s.startSeq}',
      );
    }
  }

  for (final s in summaries) {
    if (s.pass == 'clean' || s.pass == 'raw') {
      if (s.failures != 0 || s.conflicts != 0) {
        throw StateError(
          '${s.pass} pass has unexpected injections: '
          '${s.failures} failures, ${s.conflicts} conflicts',
        );
      }
      if (s.dloDisputable != 0 || s.dloNoop != 0 || s.dloConflicts != 0) {
        throw StateError(
          '${s.pass} pass has unexpected DLO entries: '
          'disputable=${s.dloDisputable}, noop=${s.dloNoop}, '
          'conflicts=${s.dloConflicts}',
        );
      }
      if (s.resolutionCounts.isNotEmpty) {
        throw StateError(
          '${s.pass} pass has unexpected resolution events: '
          '${s.resolutionCounts}',
        );
      }
    }
  }

  final dirty = summaries.firstWhere((s) => s.pass == 'dirty');
  if (dirty.dloDisputable == 0 &&
      dirty.dloNoop == 0 &&
      dirty.dloConflicts == 0) {
    throw StateError('dirty pass produced an empty DLO');
  }

  // Resolution methods in the journal copy are not checked: cyclic
  // resolutions are erased by compaction (only dead_letter survives),
  // and the full four-method coverage is verified by the roundtrip's
  // conflict test (printed as "conflict resolution test: ...").

  for (final s in summaries) {
    if (s.verified) continue;
    if (s.pass == 'dirty' && s.errors.every(_isInjectionArtifact)) continue;
    throw StateError('${s.pass} pass did not verify: ${s.errors}');
  }

  for (final s in summaries) {
    if (s.rows == 0) {
      throw StateError('${s.pass} pass produced zero journal rows');
    }
  }

  // Dirty pass must have produced the conflict satellite ZIP (k mutated
  // rows, same identities): it is the manual-conflict material.
  final dirtySat = summaries.firstWhere((s) => s.pass == 'dirty');
  if (dirtySat.conflictCopyPath == null) {
    throw StateError('dirty pass produced no conflict satellite ZIP');
  }
  // ignore: avoid_print
  print(
    'conflict satellite: ${dirtySat.conflictCopyPath} '
    '(k=${pinnedConfig.k})',
  );

  for (final s in summaries) {
    if (s.unknownActions != 0) {
      throw StateError(
        '${s.pass} pass dispatched ${s.unknownActions} unknown action(s)',
      );
    }
  }

  for (final s in summaries) {
    if (s.factsCounts['portals'] != null &&
        s.factsCounts['portals']! > s.totalPortals) {
      throw StateError(
        '${s.pass} pass residual portals ${s.factsCounts['portals']} '
        'exceeds total ${s.totalPortals}',
      );
    }
    if (s.factsCounts['licenses'] != null &&
        s.factsCounts['licenses']! > s.totalLicenses) {
      throw StateError(
        '${s.pass} pass residual licenses ${s.factsCounts['licenses']} '
        'exceeds total ${s.totalLicenses}',
      );
    }
    if (s.factsCounts['apprehensions'] != null &&
        s.factsCounts['apprehensions']! > s.totalApprehensions) {
      throw StateError(
        '${s.pass} pass residual apprehensions '
        '${s.factsCounts['apprehensions']} exceeds total '
        '${s.totalApprehensions}',
      );
    }
  }

  if (baseTime <= 0) {
    throw StateError('baseTime must be positive; got $baseTime');
  }

  final reportFile = File(p.join(outDir.path, 'smoke_report.json'));
  await reportFile.writeAsString(
    const JsonEncoder.withIndent('  ').convert({
      'base_time': baseTime,
      'passes': [for (final s in summaries) s.toJson()],
    }),
    flush: true,
  );

  return summaries;
}

void main() {
  test('nightscribe smoke: clean, raw, dirty', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Every pass opens a fresh in-memory AppDb, and the roundtrip check
    // opens another for the verifier. They share no QueryExecutor, so
    // the drift multiple-database warning is noise here.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final config = await NightscribeConfig.load();
    final state = await loadOrCreateState();
    final summaries = await runSmoke(
      config: config,
      initialState: state,
      outDir: config.out,
      verbose: true,
    );
    for (final s in summaries) {
      // ignore: avoid_print
      print(s.toString());
    }
    expect(summaries, hasLength(3));
    expect(summaries.every((s) => s.rows > 0), isTrue);
    final dirty = summaries.firstWhere((s) => s.pass == 'dirty');
    expect(
      dirty.dloDisputable + dirty.dloNoop + dirty.dloConflicts,
      greaterThan(0),
    );
    for (final s in summaries) {
      if (s.pass == 'dirty') continue;
      expect(s.verified, isTrue, reason: '${s.pass} verification: ${s.errors}');
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}