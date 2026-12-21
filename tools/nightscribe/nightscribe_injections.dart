// Failure, diagnostic, and import-conflict injections.
//
// Two kinds of injected failure:
//   - noop: a valid JSON body with an unknown action. The owning
//     projection reports it via JournalLayer.reportNoop; the row is
//     NOT marked (the projection keeps working, the cursor advances).
//   - disputable: a damaged body (invalid JSON). The projection throws
//     on decode; JournalLayer.pump catches it, marks the row with
//     JournalFlag.disputable, and records a diagnostic.
//
// Both kinds are handled by the projection / pump; the injector does
// not mark rows itself and does not call recordDeadLetter — that path
// is retired.
//
// Import conflicts are produced by cloning a random existing row with a
// divergent body and routing it through JournalLayer.importEntry; the
// repository records the conflict in journal_import_conflicts.
//
// writeDlo serializes the current diagnostics (disputable + noop) and
// the accumulated import conflicts into one JSON document with three
// sections; conflicts captured before resolution may be passed in.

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

  /// Target kind: 'routine' | 'trace' | 'field'.
  final String kind;

  /// 'noop' (unknown action) or 'disputable' (damaged body).
  final String mode;

  final String body;

  const InjectedFailure({
    required this.journalId,
    required this.kind,
    required this.mode,
    required this.body,
  });

  @override
  String toString() => 'InjectedFailure($kind/$mode, id=$journalId)';
}

/// One injected import conflict, retained so the pipeline can resolve it
/// if it needs to compact again.
class InjectedConflict {
  final int conflictId;
  final String existingKey;

  const InjectedConflict({required this.conflictId, required this.existingKey});
}

/// Result of a full injection pass (batch helper).
class NightscribeInjectionReport {
  final List<InjectedFailure> failures;
  final List<InjectedConflict> conflicts;
  final String? dloPath;
  final int dloDisputable;
  final int dloNoop;
  final int dloConflicts;

  const NightscribeInjectionReport({
    required this.failures,
    required this.conflicts,
    required this.dloPath,
    required this.dloDisputable,
    required this.dloNoop,
    required this.dloConflicts,
  });

  @override
  String toString() =>
      'injections(failures: ${failures.length}, '
      'conflicts: ${conflicts.length}, dlo: $dloPath '
      '[disputable: $dloDisputable, noop: $dloNoop, '
      'conflicts: $dloConflicts])';
}

/// Configuration for the batch injection helper. `forK` scales the
/// counts with k. The inline path does not use these fields.
class NightscribeInjectionConfig {
  final int routineFailures;
  final int traceFailures;
  final int fieldFailures;
  final int importConflicts;

  const NightscribeInjectionConfig({
    this.routineFailures = 1,
    this.traceFailures = 1,
    this.fieldFailures = 1,
    this.importConflicts = 1,
  });

  factory NightscribeInjectionConfig.forK(int k) {
    final scale = k.clamp(1, 10);
    return NightscribeInjectionConfig(
      routineFailures: scale,
      traceFailures: scale,
      fieldFailures: scale,
      importConflicts: scale,
    );
  }
}


/// Writes one injected failure row of [type] and [kind] in [mode],
/// stamped at [at]. The row is stamped with [at] via `log(time: at)`,
/// which marks it `nightscribe`.
Future<InjectedFailure> _injectOne(
  NightscribeLayers layers,
  int type,
  String kind,
  String mode,
  int at,
) async {
  final String body;
  if (mode == 'noop') {
    body = jsonEncode({
      'action': '__nightscribe_injected_$kind',
      'payload': 'injected noop row of kind $kind',
    });
  } else {
    // Damaged body: invalid JSON, so jsonDecode throws in the
    // projection, and pump marks the row disputable.
    body = '{not-json';
  }
  final id = await layers.journal.log(type: type, body: body, time: at);
  return InjectedFailure(journalId: id, kind: kind, mode: mode, body: body);
}

/// Injects one failure at [at], choosing the target kind and mode
/// uniformly. Returns the failure record for the caller to collect.
/// Both modes are handled by the projection / pump — no explicit dead
/// letter is needed.
Future<InjectedFailure?> injectOneFailure(
  NightscribeLayers layers,
  Random rng,
  int at,
) async {
  const kinds = <(int, String)>[
    (JournalType.routine, 'routine'),
    (JournalType.trace, 'trace'),
    (JournalType.fieldNode, 'field'),
  ];
  final (type, kind) = kinds[rng.nextInt(kinds.length)];
  final mode = rng.nextBool() ? 'noop' : 'disputable';
  return _injectOne(layers, type, kind, mode, at);
}

/// Injects one import conflict at [at]: clones a random existing row
/// with a divergent body, routes it through JournalLayer.importEntry,
/// and returns the conflict record on success or null when nothing was
/// available to clone or the import did not conflict.
Future<InjectedConflict?> injectOneConflict(
  NightscribeLayers layers,
  Random rng,
  int at,
) async {
  // Pick a random local-origin entry with no source id (imported rows
  // carry one) in a single SQL query, instead of loading the whole
  // journal and shuffling in memory. The row is picked with a random
  // offset on the id-ordered list, which is deterministic given the
  // same rng seed and the same journal.
  final repo = layers.journal.repository;
  final total = await repo.countEntries();
  if (total == 0) return null;
  final startOffset = rng.nextInt(total);
  JournalEntry? picked;
  for (var i = 0; i < total && picked == null; i++) {
    final offset = (startOffset + i) % total;
    final rows = await repo.localEntryAtOffset(offset);
    if (rows == null) continue;
    picked = rows;
  }
  if (picked == null) return null;
  final existing = picked;
  final divergent = JournalEntry(
    id: existing.id,
    originKey: existing.originKey,
    seq: existing.seq,
    sourceId: 900000 + rng.nextInt(100000),
    time: at,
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

/// Writes the DLO document to [outDir]/dlo.json and returns its path.
/// Serializes current diagnostics (disputable + noop) together with
/// [accumulatedConflicts] (snapshotted before they were resolved) and
/// the still-unresolved conflicts, deduped by conflict id.
Future<String> writeDlo(
  NightscribeLayers layers,
  Directory outDir, {
  List<JournalImportConflict> accumulatedConflicts = const [],
}) async {
  final diagnostics = layers.journal.diagnostics;
  final unresolved = await layers.journal.repository
      .unresolvedImportConflicts();
  final byId = <int, JournalImportConflict>{};
  for (final c in accumulatedConflicts) {
    byId[c.id] = c;
  }
  for (final c in unresolved) {
    byId.putIfAbsent(c.id, () => c);
  }
  final combined = byId.values.toList()..sort((a, b) => a.id.compareTo(b.id));

  final payload = DloArchive.encode(
    diagnostics: diagnostics,
    conflicts: combined,
  );
  await outDir.create(recursive: true);
  final file = File(p.join(outDir.path, 'dlo.json'));
  await file.writeAsString(payload, flush: true);
  return file.path;
}

/// Batch pass: writes one failure of each kind in each mode, plus N
/// import conflicts, all stamped at one moment, then writes the DLO.
/// The plan does not call this; it is retained for callers that want a
/// concentrated burst instead of inline injection.
Future<NightscribeInjectionReport> runInjections({
  required NightscribeLayers layers,
  required NightscribeInjectionConfig config,
  required int at,
  required Directory outDir,
}) async {
  final failures = <InjectedFailure>[];
  for (var i = 0; i < config.routineFailures; i++) {
    failures.add(
      await _injectOne(
        layers,
        JournalType.routine,
        'routine',
        i.isEven ? 'noop' : 'disputable',
        at,
      ),
    );
  }
  for (var i = 0; i < config.traceFailures; i++) {
    failures.add(
      await _injectOne(
        layers,
        JournalType.trace,
        'trace',
        i.isEven ? 'noop' : 'disputable',
        at,
      ),
    );
  }
  for (var i = 0; i < config.fieldFailures; i++) {
    failures.add(
      await _injectOne(
        layers,
        JournalType.fieldNode,
        'field',
        i.isEven ? 'noop' : 'disputable',
        at,
      ),
    );
  }

  final rng = Random(0);
  final conflicts = <InjectedConflict>[];
  for (var i = 0; i < config.importConflicts; i++) {
    final c = await injectOneConflict(layers, rng, at);
    if (c != null) conflicts.add(c);
  }

  final dloPath = await writeDlo(layers, outDir);
  final diagnostics = layers.journal.diagnostics;
  final dispCount = diagnostics
      .where((d) => d.kind == JournalDiagnosticKind.disputable)
      .length;
  final noopCount = diagnostics
      .where((d) => d.kind == JournalDiagnosticKind.noop)
      .length;
  final unresolved = await layers.journal.repository
      .unresolvedImportConflicts();

  return NightscribeInjectionReport(
    failures: failures,
    conflicts: conflicts,
    dloPath: dloPath,
    dloDisputable: dispCount,
    dloNoop: noopCount,
    dloConflicts: unresolved.length,
  );
}
