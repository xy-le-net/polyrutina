// tools/pisar/pisar_injections.dart
// Injects disputable failures and synthetic import conflicts, records
// dead letters, and writes the DLO document before compaction.
//
// Every injected failure carries JournalFlag.disputable: the projection
// records the dead letter but does not block, the cursor advances past the
// failed row, and DLO keeps the record for later review. Non-disputed
// failures would block the projection and stall the run, which is the
// opposite of what a fixture generator needs.
//
// The DLO is written before compaction because compaction may drop source
// rows protected only by disputed dead letters; capturing after would see
// orphans. This ordering matches the rule argen learned the hard way.
//
// Injection constants (the dangling-target base id and the conflict-name
// prefix) and the DLO file name come from PisarTuning and PisarArtifacts
// respectively, so the injector carries no bare numbers or filenames.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/dlo_archive.dart';

import 'pisar_config.dart';
import 'pisar_tuning.dart';

/// One injected failure, as created by [injectFailures]. Carries the
/// journal row id, the projection it targets, and the failure kind used
/// in reports and the DLO.
class InjectedFailure {
  const InjectedFailure({
    required this.journalId,
    required this.type,
    required this.projection,
  });

  final int journalId;
  final String type;
  final String projection;
}

/// Aggregate report of what the injection pass did. Counts are actual,
/// not requested: a quota may be clipped by a missing parent (no routine
/// to point at, no trace to correct), and the report reflects what
/// actually landed, not what was asked for.
class PisarInjectionReport {
  const PisarInjectionReport({
    required this.injectedByType,
    required this.deadLettersRecorded,
    required this.conflictsRecorded,
    required this.dloPath,
  });

  /// Number of failures actually injected, keyed by failure kind.
  final Map<String, int> injectedByType;

  /// Number of dead letters actually written. Bounded by the number of
  /// injected failures; a larger dloFailureCount is silently clipped.
  final int deadLettersRecorded;

  /// Number of import conflicts actually recorded. Bounded by the number
  /// of existing journal rows usable as sources.
  final int conflictsRecorded;

  /// Absolute path of the DLO file written before compaction, or null
  /// when nothing was injected.
  final String? dloPath;

  Map<String, Object?> toJson() => {
    'injected_by_type': injectedByType,
    'dead_letters_recorded': deadLettersRecorded,
    'conflicts_recorded': conflictsRecorded,
    'dlo_path': dloPath,
  };
}

/// Injects one failure per unit in cfg.errorsByType. Unknown keys are
/// ignored. Each injection is a journal row marked disputable, so the
/// projection records the dead letter and advances past it.
///
/// Every kind needs an anchor to be meaningful: a routine to point an
/// unknown action at, a field to rename, a trace to correct. When the
/// anchor is missing the injection still lands — the row exists, the
/// failure is recorded — but it lands against a dummy target. This is
/// deliberate: a small fixture may not have enough of any one entity to
/// hit every anchor, and the failure must still be observable.
Future<List<InjectedFailure>> injectFailures({
  required JournalLayer journal,
  required PisarConfig cfg,
  required Random rng,
  required List<JournalEntry> existing,
}) async {
  const flags = JournalFlag.disputable;
  final out = <InjectedFailure>[];

  // Routines and traces are picked from the existing journal rows, which
  // is the only place the injector can look without reaching into the
  // layers. Missing kinds simply mean the dummy target is used.
  final routineIds = _idsOfType(existing, JournalType.routine);
  final fieldIds = _idsOfType(existing, JournalType.fieldNode);
  final traceIds = _idsOfType(existing, JournalType.trace);

  for (final entry in cfg.errorsByType.entries) {
    final kind = entry.key;
    final count = entry.value;
    for (var i = 0; i < count; i++) {
      final id = await _injectOne(
        journal: journal,
        kind: kind,
        i: i,
        rng: rng,
        routineIds: routineIds,
        fieldIds: fieldIds,
        traceIds: traceIds,
        flags: flags,
      );
      if (id == null) continue;
      out.add(
        InjectedFailure(
          journalId: id,
          type: kind,
          projection: _projectionForKind(kind),
        ),
      );
    }
  }
  return out;
}

/// Injects a single failure of the given kind and returns its journal id,
/// or null when the kind is unknown and nothing should be injected.
///
/// The body shapes mirror what the projection applies: routine bodies are
/// read by RoutineLayer, field bodies by FieldLayer, trace bodies by
/// TraceLayer. A malformed body fails at jsonDecode in all three; an
/// unknown action is a hard failure for routines and fields, and a
/// deliberate no-op for traces (trace projection is forward-compatible
/// and silently ignores unknown actions), so trace injections use a
/// malformed body rather than an unknown action to ensure a failure is
/// recorded.
Future<int?> _injectOne({
  required JournalLayer journal,
  required String kind,
  required int i,
  required Random rng,
  required List<int> routineIds,
  required List<int> fieldIds,
  required List<int> traceIds,
  required int flags,
}) async {
  switch (kind) {
    case 'malformed_json':
      return journal.log(
        type: JournalType.routine,
        flags: flags,
        body: '{not valid json',
      );
    case 'unknown_routine_action':
      final target = routineIds.isEmpty
          ? 1
          : routineIds[rng.nextInt(routineIds.length)];
      return journal.log(
        type: JournalType.routine,
        flags: flags,
        body: jsonEncode({
          'action': 'unknown_routine_action_$i',
          'routine': target,
        }),
      );
    case 'unknown_field_action':
      final target = fieldIds.isEmpty
          ? 1
          : fieldIds[rng.nextInt(fieldIds.length)];
      return journal.log(
        type: JournalType.fieldNode,
        flags: flags,
        body: jsonEncode({'action': 'unknown_field_action_$i', 'id': target}),
      );
    case 'unknown_trace_action':
      // TraceLayer treats unknown actions as a no-op, so a malformed body
      // is used to force a failure that reaches DLO.
      return journal.log(
        type: JournalType.trace,
        flags: flags,
        body: '{not valid json',
      );
    case 'wrong_type':
      return journal.log(
        type: JournalType.routine,
        flags: flags,
        body: jsonEncode({
          'action': 'rename',
          'routine': 'not_an_int',
          'name': 12345,
        }),
      );
    case 'dangling_target':
      // A correction pointing at a nonexistent trace id. TraceLayer treats
      // corrections with a missing target as a no-op by design, so this
      // counts as an exercised no-op, not a dead letter; the injector
      // still creates the row so downstream tooling can see it.
      return journal.log(
        type: JournalType.trace,
        flags: flags | JournalFlag.correction,
        body: jsonEncode({
          'target': PisarTuning.danglingTargetBase + i,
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
    default:
      return null;
  }
}

/// Maps an injection kind to the projection name the dead letter should
/// carry. Matches the projection names registered by the layers.
String _projectionForKind(String kind) {
  switch (kind) {
    case 'unknown_field_action':
      return 'field';
    case 'unknown_trace_action':
    case 'dangling_target':
      return 'trace';
    default:
      return 'routine';
  }
}

/// Returns journal ids for entries of the given type. Used by the
/// injector to pick a target that the projection can actually fail on.
List<int> _idsOfType(List<JournalEntry> entries, int type) => [
  for (final e in entries)
    if (e.type == type) e.id,
];

/// Records dead letters for the first dloFailureCount injected failures.
/// A dead letter duplicates the (origin_id, seq, projection) triple; the
/// repository upserts, so repeated runs against the same journal do not
/// multiply letters. Returns the number actually written.
///
/// Disputed failures are already recorded by JournalLayer.pump at apply
/// time; this pass re-records them through the repository only to guarantee
/// that DLO sees them even if the pump has not run yet. The upsert makes
/// re-recording idempotent.
Future<int> recordDeadLetters({
  required JournalRepository repository,
  required PisarConfig cfg,
  required List<InjectedFailure> failures,
}) async {
  if (failures.isEmpty) return 0;
  final byId = {for (final e in await repository.all()) e.id: e};
  var count = 0;
  for (var i = 0; i < cfg.dloFailureCount; i++) {
    final f = failures[i % failures.length];
    final entry = byId[f.journalId];
    if (entry == null) continue;
    await repository.recordProjectionFailure(
      entry: entry,
      projection: f.projection,
      error: 'injected ${f.type}',
    );
    count++;
  }
  return count;
}

/// Records synthetic import conflicts. Each conflict takes an existing
/// journal row, clones its identity (origin_key.seq), and submits a
/// different body through insertImported. The repository sees the
/// identity already present with a divergent body and records a conflict
/// rather than replacing the source, which is exactly the state the DLO
/// export needs to surface.
///
/// Without existing rows there is nothing to conflict with, so the
/// function returns zero; a fixture generator can only manufacture a
/// conflict against a row it has already produced.
Future<int> injectImportConflicts({
  required JournalRepository repository,
  required PisarConfig cfg,
  required Random rng,
}) async {
  if (cfg.importConflictCount <= 0) return 0;
  final entries = await repository.all();
  if (entries.isEmpty) return 0;
  var count = 0;
  for (var i = 0; i < cfg.importConflictCount; i++) {
    final source = entries[rng.nextInt(entries.length)];
    // insertImported requires a positive source_id and seq; an
    // origin-registered row carries both, but an entry produced by the
    // local insertion path has a null sourceId. Fall back to the row's
    // own id, which is positive and unique within the run.
    final sourceId = source.sourceId ?? source.id;
    if (source.seq <= 0 || sourceId <= 0) continue;
    final candidate = JournalEntry(
      id: source.id,
      originKey: source.originKey,
      seq: source.seq,
      sourceId: sourceId,
      time: source.time,
      flags: source.flags,
      type: source.type,
      body: jsonEncode({
        'action': 'rename',
        'routine': source.id,
        'name': '${PisarTuning.conflictNamePrefix}$i',
      }),
    );
    try {
      final result = await repository.insertImported(candidate);
      if (result.status == JournalImportStatus.conflict) count++;
    } catch (_) {
      // A missing origin or exhausted sequence should not abort the run;
      // the conflict is simply not manufactured.
    }
  }
  return count;
}

/// Writes the DLO document for unresolved projection failures and import
/// conflicts into [outDir]/dlo.json. Returns the path, or null when there
/// is nothing to write. Called before compaction so that disputed letters
/// and unresolved conflicts are captured while their source rows exist.
Future<String?> writeDlo({
  required JournalRepository repository,
  required Directory outDir,
}) async {
  final failures = await repository.unresolvedProjectionFailures();
  final conflicts = await repository.unresolvedImportConflicts();
  if (failures.isEmpty && conflicts.isEmpty) return null;
  final file = File(p.join(outDir.path, PisarArtifacts.dloFile));
  file.writeAsStringSync(
    DloArchive.encode(failures: failures, conflicts: conflicts),
  );
  return file.path;
}

/// Runs the whole injection pass: failures, dead letters, conflicts, and
/// DLO. Returns a single report whose counts are what actually landed,
/// not what was requested. Callers run this after generation and before
/// compaction, so the DLO captures state while it is still complete.
Future<PisarInjectionReport> runInjections({
  required JournalLayer journal,
  required JournalRepository repository,
  required PisarConfig cfg,
  required Random rng,
  required Directory outDir,
}) async {
  final existing = await repository.all();
  final failures = await injectFailures(
    journal: journal,
    cfg: cfg,
    rng: rng,
    existing: existing,
  );
  final deadLetters = await recordDeadLetters(
    repository: repository,
    cfg: cfg,
    failures: failures,
  );
  final conflicts = await injectImportConflicts(
    repository: repository,
    cfg: cfg,
    rng: rng,
  );
  final dloPath = await writeDlo(repository: repository, outDir: outDir);

  // Resolve injected conflicts as keep_existing so compaction is not
  // blocked. The application refuses to compact while unresolved
  // conflicts exist (clearEntries guards source rows); the DLO above
  // has already captured the conflicts while unresolved, so the
  // diagnostic record is intact and compaction can now proceed. The
  // resolution writes JournalType.importResolution rows, which the
  // compactor rewrites through the ordinary projection path.
  if (conflicts > 0) {
    final unresolved = await repository.unresolvedImportConflicts();
    for (final c in unresolved) {
      try {
        await repository.resolveImportConflict(c.id, 'keep_existing');
      } catch (_) {
        // A concurrent failure here leaves the conflict visible and
        // the standard compaction refusal surfaces downstream; the
        // pass is not aborted to avoid masking the real cause.
      }
    }
  }

  final byType = <String, int>{};
  for (final f in failures) {
    byType[f.type] = (byType[f.type] ?? 0) + 1;
  }
  return PisarInjectionReport(
    injectedByType: byType,
    deadLettersRecorded: deadLetters,
    conflictsRecorded: conflicts,
    dloPath: dloPath,
  );
}
