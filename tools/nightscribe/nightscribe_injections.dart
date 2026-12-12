// tools/nightscribe/nightscribe_injections.dart
// Failure, dead-letter, and import-conflict injections. Two families of
// entry points are provided.
//
// Inline path (used by the plan cycle):
//   injectOneFailure — writes one disputable journal row of a randomly
//     chosen kind (routine, trace, field, template) at the given time.
//     Routine and field projections throw on unknown actions, which the
//     journal layer records as a dead letter automatically; trace
//     (lenient) and template (absent) need an explicit dead letter.
//   recordDeadLetter — writes the explicit dead letter for a failure
//     whose projection would not have produced one.
//   injectOneConflict — clones a random existing row with a divergent
//     body and routes it through JournalLayer.importEntry, producing
//     an import conflict on success.
//
// Batch path (retained for a post-plan bulk pass, not used by the plan):
//   runInjections — writes one failure per kind, an explicit dead letter
//     per kind, and N import conflicts, all stamped at one moment.
//
// writeDlo captures unresolved projection failures and import conflicts
// into a single JSON document; the runner calls it after the plan
// finishes.
//
// Automatic dead letters appear at the moment of injection, long before
// any compaction. Compaction must therefore preserve disputable rows
// and their dead letters; see journal_compactor.dart.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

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

/// Configuration for the batch injection helper. `forK` scales the
/// counts with k. The inline path does not use these fields.
class NightscribeInjectionConfig {
  final int routineFailures;
  final int traceFailures;
  final int fieldFailures;
  final int templateFailures;
  final int explicitDeadLetters;
  final int importConflicts;

  const NightscribeInjectionConfig({
    this.routineFailures = 1,
    this.traceFailures = 1,
    this.fieldFailures = 1,
    this.templateFailures = 1,
    this.explicitDeadLetters = 1,
    this.importConflicts = 1,
  });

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
/// projection is lenient (trace) or absent (template) stay inert and
/// need an explicit dead letter through recordDeadLetter.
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

/// Explicit dead letter for [failure] on [projection]. Needed when the
/// projection for the entry's type is lenient or absent, so no automatic
/// dead letter would exist for it.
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

// ---- Inline entry points ----

/// Injects one disputable failure at [at], choosing the kind uniformly.
/// Returns the failure record for the caller to collect. The automatic
/// dead letter for routine and field kinds is produced by the journal
/// layer at the moment of this call; trace and template kinds need a
/// follow-up recordDeadLetter.
Future<InjectedFailure?> injectOneFailure(
  NightscribeLayers layers,
  Random rng,
  int at,
) async {
  const choices = <(int, String)>[
    (JournalType.routine, 'routine'),
    (JournalType.trace, 'trace'),
    (JournalType.fieldNode, 'field'),
    (JournalType.template, 'template'),
  ];
  final (type, kind) = choices[rng.nextInt(choices.length)];
  return _injectOne(layers, type, kind, at);
}

/// Records the explicit dead letter for [failure]. Public wrapper over
/// the private helper so the plan can call it from the cycle.
Future<void> recordDeadLetter(
  NightscribeLayers layers,
  InjectedFailure failure,
  String projection,
) => _recordOneDeadLetter(layers, failure, projection);

/// Injects one import conflict at [at]: clones a random existing row
/// with a divergent body, routes it through JournalLayer.importEntry,
/// and returns the conflict record on success or null when nothing was
/// available to clone or the import did not conflict.
Future<InjectedConflict?> injectOneConflict(
  NightscribeLayers layers,
  Random rng,
  int at,
) async {
  final all = await layers.journal.repository.all();
  if (all.isEmpty) return null;
  final pool = List<JournalEntry>.from(all)
    ..removeWhere((e) => e.sourceId != null);
  if (pool.isEmpty) return null;
  final existing = pool[rng.nextInt(pool.length)];
  final divergent = JournalEntry(
    id: existing.id,
    originKey: existing.originKey,
    seq: existing.seq,
    sourceId: 900000 + rng.nextInt(100000),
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
    return InjectedConflict(
      conflictId: result.conflictId!,
      existingKey: existing.key,
    );
  }
  return null;
}

// ---- Batch entry point ----

/// Clones an existing row's identity with a divergent body and pushes it
/// through JournalLayer.importEntry, which records a conflict in the
/// database for review. Batch helper; the plan uses injectOneConflict.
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

/// Batch pass: writes one failure per kind, an explicit dead letter per
/// kind, and N import conflicts, all stamped at one moment, then writes
/// the DLO. The plan does not call this; it is retained for callers that
/// want a single concentrated burst instead of inline injection.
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
