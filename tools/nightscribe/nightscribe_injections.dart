// tools/nightscribe/nightscribe_injections.dart
// Failure, dead-letter, and import-conflict injections for the dirty
// pass. Failures are written as disputable journal entries with bodies
// that a projection may throw on; the journal layer records a dead
// letter automatically for each thrown failure and advances the
// projection cursor (disputable rows do not block). Explicit dead
// letters are written for kinds whose projections are either lenient
// (trace: unknown actions are a no-op) or absent (template: no
// registered projection). Import conflicts are created by cloning an
// existing row's identity with a divergent body through
// JournalLayer.importEntry; the repository records them for review.
// writeDlo captures unresolved projection failures and import
// conflicts into a single JSON document.
//
// Injections run AFTER the last mid-run compaction of the dirty pass,
// so source rows and dead letters are both present at export time. No
// compaction follows them; import conflicts may stay unresolved unless
// the pipeline asks otherwise.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/dlo_archive.dart';

import 'nightscribe_plan.dart' show NightscribeLayers;

/// One injected failure, retained for reports and golden files.
class InjectedFailure {
  final int journalId;
  final String kind;
  final String body;
  const InjectedFailure({
    required this.journalId,
    required this.kind,
    required this.body,
  });
}

/// One injected import conflict, retained so the pipeline can resolve it
/// if it needs to compact again.
class InjectedConflict {
  final int conflictId;
  final String existingKey;
  const InjectedConflict({required this.conflictId, required this.existingKey});
}

/// Result of a full injection pass.
class NightscribeInjectionReport {
  final List<InjectedFailure> failures;
  final int deadLetters;
  final List<InjectedConflict> conflicts;
  final String? dloPath;
  final int dloFailures;
  final int dloConflicts;

  const NightscribeInjectionReport({
    required this.failures,
    required this.deadLetters,
    required this.conflicts,
    required this.dloPath,
    required this.dloFailures,
    required this.dloConflicts,
  });

  @override
  String toString() =>
      'injections(failures: ${failures.length}, deadLetters: $deadLetters, '
      'conflicts: ${conflicts.length}, dlo: $dloPath '
      '[failures: $dloFailures, conflicts: $dloConflicts])';
}

/// Configuration for the dirty pass. `forK` scales the counts with k.
class NightscribeInjectionConfig {
  /// Injected failures per kind; kinds are routine, trace, field,
  /// template. Routine and field entries auto-produce dead letters
  /// because their projections throw on unknown actions; trace and
  /// template need explicit dead letters.
  final int routineFailures;
  final int traceFailures;
  final int fieldFailures;
  final int templateFailures;

  /// How many explicit dead letters per kind. Ensures DLO carries a
  /// dead letter even when the projection is lenient or absent.
  final int explicitDeadLetters;

  /// How many import conflicts to create.
  final int importConflicts;

  const NightscribeInjectionConfig({
    this.routineFailures = 1,
    this.traceFailures = 1,
    this.fieldFailures = 1,
    this.templateFailures = 1,
    this.explicitDeadLetters = 1,
    this.importConflicts = 1,
  });

  /// Pre-packaged set by coefficient k.
  factory NightscribeInjectionConfig.forK(int k) {
    final scale = k.clamp(1, 10);
    return NightscribeInjectionConfig(
      routineFailures: scale,
      traceFailures: scale,
      fieldFailures: scale,
      templateFailures: scale,
      explicitDeadLetters: 1,
      importConflicts: scale,
    );
  }
}

/// Writes a disputable journal row of [type] with an unknown-action body.
/// The journal layer tries to apply it to any projection registered for
/// [type]; a throw is recorded as a dead letter automatically, and since
/// the row is disputable the projection cursor advances. Kinds whose
/// projection is lenient (trace) or absent (template) stay inert.
Future<InjectedFailure> _injectOne(
  NightscribeLayers layers,
  int type,
  String kind,
  int at,
) async {
  final body = jsonEncode({
    'action': '__nightscribe_injected_$kind',
    'payload': 'injected row of kind $kind',
  });
  final id = await layers.journal.log(
    type: type,
    body: body,
    flags: JournalFlag.disputable,
    time: at,
  );
  return InjectedFailure(journalId: id, kind: kind, body: body);
}

/// Writes an explicit dead letter for the given failure on [projection].
/// Useful when the projection for the entry's type is lenient or absent,
/// so no automatic dead letter would exist for it.
Future<void> _recordOneDeadLetter(
  NightscribeLayers layers,
  InjectedFailure failure,
  String projection,
) async {
  final all = await layers.journal.repository.all();
  JournalEntry? found;
  for (final e in all) {
    if (e.id == failure.journalId) {
      found = e;
      break;
    }
  }
  if (found == null) return;
  await layers.journal.repository.recordProjectionFailure(
    entry: found,
    projection: projection,
    error: 'nightscribe: explicit dead letter for ${failure.kind}',
  );
}

/// Clones an existing row's identity with a divergent body and pushes it
/// through JournalLayer.importEntry, which records a conflict in the
/// database for review.
Future<List<InjectedConflict>> _injectConflicts(
  NightscribeLayers layers,
  int count,
) async {
  final all = await layers.journal.repository.all();
  if (all.isEmpty) return const [];
  final pool = List<JournalEntry>.from(all)
    ..removeWhere((e) => e.sourceId != null);
  if (pool.isEmpty) return const [];
  pool.shuffle();
  final out = <InjectedConflict>[];
  for (var i = 0; i < count && i < pool.length; i++) {
    final existing = pool[i];
    final divergent = JournalEntry(
      id: existing.id,
      originKey: existing.originKey,
      seq: existing.seq,
      sourceId: 900000 + i,
      time: existing.time + 1,
      flags: existing.flags,
      type: existing.type,
      body: jsonEncode({
        '__nightscribe_conflict': true,
        'original_body': existing.body,
      }),
    );
    final result = await layers.journal.importEntry(divergent);
    if (result.status == JournalImportStatus.conflict &&
        result.conflictId != null) {
      out.add(
        InjectedConflict(
          conflictId: result.conflictId!,
          existingKey: existing.key,
        ),
      );
    }
  }
  return out;
}

/// Writes the DLO document to [outDir]/dlo.json and returns its path.
/// Captures whatever the repository reports as unresolved projection
/// failures and unresolved import conflicts at the moment of the call.
Future<String> writeDlo(NightscribeLayers layers, Directory outDir) async {
  final failures = await layers.journal.repository
      .unresolvedProjectionFailures();
  final conflicts = await layers.journal.repository.unresolvedImportConflicts();
  final payload = DloArchive.encode(failures: failures, conflicts: conflicts);
  await outDir.create(recursive: true);
  final file = File(p.join(outDir.path, 'dlo.json'));
  await file.writeAsString(payload, flush: true);
  return file.path;
}

/// Runs the whole injection pass and returns the report. Called AFTER the
/// last compaction of the dirty pass. Writes the DLO document, counts
/// what was produced, but does not resolve import conflicts unless the
/// caller chooses to; the pipeline decides whether resolution is needed.
Future<NightscribeInjectionReport> runInjections({
  required NightscribeLayers layers,
  required NightscribeInjectionConfig config,
  required int at,
  required Directory outDir,
}) async {
  final failures = <InjectedFailure>[];
  for (var i = 0; i < config.routineFailures; i++) {
    failures.add(await _injectOne(layers, JournalType.routine, 'routine', at));
  }
  for (var i = 0; i < config.traceFailures; i++) {
    failures.add(await _injectOne(layers, JournalType.trace, 'trace', at));
  }
  for (var i = 0; i < config.fieldFailures; i++) {
    failures.add(await _injectOne(layers, JournalType.fieldNode, 'field', at));
  }
  for (var i = 0; i < config.templateFailures; i++) {
    failures.add(
      await _injectOne(layers, JournalType.template, 'template', at),
    );
  }

  // Per-kind explicit dead letters. Ensure lenient (trace) and absent
  // (template) projections still leave a trace in DLO.
  final perKind = <String, List<InjectedFailure>>{};
  for (final f in failures) {
    perKind.putIfAbsent(f.kind, () => []).add(f);
  }
  var deadLetters = 0;
  for (final entry in perKind.entries) {
    final list = entry.value;
    final take = list.length < config.explicitDeadLetters
        ? list.length
        : config.explicitDeadLetters;
    for (var i = 0; i < take; i++) {
      final f = list[i];
      await _recordOneDeadLetter(layers, f, 'nightscribe-${f.kind}');
      deadLetters++;
    }
  }

  final conflicts = await _injectConflicts(layers, config.importConflicts);

  final dloPath = await writeDlo(layers, outDir);
  final dloFailures = await layers.journal.repository
      .unresolvedProjectionFailures();
  final dloConflicts = await layers.journal.repository
      .unresolvedImportConflicts();

  return NightscribeInjectionReport(
    failures: failures,
    deadLetters: deadLetters,
    conflicts: conflicts,
    dloPath: dloPath,
    dloFailures: dloFailures.length,
    dloConflicts: dloConflicts.length,
  );
}
