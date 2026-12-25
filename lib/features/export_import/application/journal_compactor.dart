// Rebuilds journal entries from current feature projections and time series.
//
// The rebuild replaces intermediate operation rows with state snapshots,
// which is how compaction frees space. Rows that carry identity —
// entries flagged disputable — are captured before clearEntries() and
// re-imported after the snapshots are written, preserving their
// origin_key and seq. Gaps in the local seq sequence are tolerated: the
// cursor state that the generator keeps only requires monotonicity,
// not contiguity.
//
// Nothing blocks compaction: clearEntries() wipes every journal row
// regardless of disputable rows, noop records, or unresolved import
// conflicts (conflicts are self-sufficient and survive the wipe).
//
// The optional [at] is the historical cursor time supplied by a replay
// harness: it is forwarded to every journal.log() call so the rebuilt
// entries land at that moment instead of wall clock. Production callers
// leave it null and get DateTime.now().
//
// The transaction cannot partially fail: if any preservation re-import
// returns a conflict, the fact is recorded in CompactResult.preserveErrors
// rather than aborting, because the alternative — leaving the compaction
// half-applied — would be worse. importEntry inside journal.transaction
// nests a Drift transaction (savepoint) — supported and used here.
//
// Compaction is a maintenance operation: it runs through
// journal.runMaintenance, exclusively, never while a pump or a write
// transaction is active. Inside it, re-read and reclamation use the
// no-queue variants (rereadNow, reclaimSpaceNow), because it already
// holds the maintenance slot.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:polyrutina/features/fields/application/field_access.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/settings/application/operational_access.dart';
import 'package:polyrutina/features/routines/application/routine_access.dart';
import 'package:polyrutina/features/traces/application/trace_access.dart';

class CompactResult {
  final int entriesBefore;
  final int entriesAfter;
  final int bytesBefore;
  final int bytesAfter;

  /// Number of disputable entries that survived the rebuild with their
  /// origin_key and seq intact.
  final int preservedEntries;

  /// Preservation errors; empty on the happy path. A non-empty list does
  /// not invalidate the compaction, it only records what could not be
  /// kept.
  final List<String> preserveErrors;

  const CompactResult({
    required this.entriesBefore,
    required this.entriesAfter,
    required this.bytesBefore,
    required this.bytesAfter,
    this.preservedEntries = 0,
    this.preserveErrors = const [],
  });

  int get entriesDropped => entriesBefore - entriesAfter;
  int get bytesFreed => bytesBefore - bytesAfter;

  bool get unchanged => entriesDropped <= 0 && bytesFreed <= 0;

  @override
  String toString() =>
      'CompactResult(before=$entriesBefore, after=$entriesAfter, '
      'dropped=$entriesDropped, freed=$bytesFreed, '
      'preserved=$preservedEntries'
      '${preserveErrors.isEmpty ? '' : ', errors: $preserveErrors'})';
}

class JournalCompactor {
  static Future<CompactResult> compact({
    required JournalLayer journal,
    required RoutineAccess routineLayer,
    required TraceAccess traceLayer,
    required FieldAccess fieldLayer,
    required OperationalAccess bort,
    ValueChanged<double>? onProgress,
    int? at,
  }) {
    // Compaction is a maintenance operation: run it exclusively through
    // the journal's maintenance queue.
    return journal.runMaintenance(
      () => _compact(
        journal: journal,
        routineLayer: routineLayer,
        traceLayer: traceLayer,
        fieldLayer: fieldLayer,
        bort: bort,
        onProgress: onProgress,
        at: at,
      ),
    );
  }

  static Future<CompactResult> _compact({
    required JournalLayer journal,
    required RoutineAccess routineLayer,
    required TraceAccess traceLayer,
    required FieldAccess fieldLayer,
    required OperationalAccess bort,
    ValueChanged<double>? onProgress,
    int? at,
  }) async {
    onProgress?.call(0.02);

    final entriesBefore = await journal.countEntries();
    final bytesBefore = await _databaseBytes();

    onProgress?.call(0.05);

    // 1. Capture routine snapshots. Routine.toJson carries the repeat
    // fields (repeat_period_sec, repeat_until, last_answered_tick,
    // snooze_until) verbatim; the compactor does not interpret them.
    final routineSnapshots = <Map<String, dynamic>>[];
    for (final r in routineLayer.routines) {
      routineSnapshots.add(r.toJson());
    }
    onProgress?.call(0.10);

    // 2. Capture field node snapshots.
    final fieldSnapshots = <Map<String, dynamic>>[];
    for (final n in fieldLayer.nodes.values) {
      fieldSnapshots.add(n.toJson());
    }
    onProgress?.call(0.15);

    // 3. Capture trace snapshots (non-deleted only).
    final traceSnapshots = <Map<String, dynamic>>[];
    for (final t in traceLayer.traces.values) {
      if (t.deleted) continue;
      traceSnapshots.add({'id': t.id, ...t.toJson()});
    }
    onProgress?.call(0.18);

    // 4. Capture ALL months for every registered series.
    // The shift is unified under field 0; no per-field enumeration.
    final seriesSnapshots =
        <
          ({String kind, int fieldId, int year, int month, Map<int, int> days})
        >[];
    for (final entry in bort.series.entries) {
      final kind = entry.key;
      final series = entry.value;
      for (final m in series.allMonths(0)) {
        seriesSnapshots.add((
          kind: kind,
          fieldId: 0,
          year: m.year,
          month: m.month,
          days: m.days,
        ));
      }
    }
    onProgress?.call(0.22);

    // 4.5. Capture rows that must survive the rebuild. Disputable rows
    // are the explicit surviving category; their diagnostics stay in
    // journal_dead_letters (not wiped by clearEntries) and need no
    // separate capture. insertWithIdentity allows a null sourceId, so
    // local disputable rows reinstall cleanly.
    final allBefore = await journal.repository.all();
    final disputable = allBefore
        .where((e) => (e.flags & JournalFlag.disputable) != 0)
        .toList();

    onProgress?.call(0.25);

    var preservedEntries = 0;
    final preserveErrors = <String>[];

    // 5. Single transaction.
    await journal.transaction(() async {
      await journal.repository.clearEntries();

      // Write routine snapshots. The repeat fields are inside the
      // snapshot body; no separate set_repeat/answer_tick entries are
      // emitted, and none are needed: the snapshot fully reconstructs
      // the routine.
      for (final s in routineSnapshots) {
        await journal.log(
          type: JournalType.routine,
          body: jsonEncode({'action': 'snapshot', 'routine': s}),
          time: at,
        );
      }

      // Write field snapshots.
      for (final s in fieldSnapshots) {
        final body = Map<String, dynamic>.from(s)
          ..remove('parents')
          ..remove('children');
        await journal.log(
          type: JournalType.field,
          body: jsonEncode({'action': 'create', ...body}),
          time: at,
        );
      }

      // Rebuild links after every node exists so parent ordering is irrelevant.
      for (final s in fieldSnapshots) {
        final childId = (s['id'] as num).toInt();
        final parents =
            (s['parents'] as List?)
                ?.map((value) => (value as num).toInt())
                .toList() ??
            const <int>[];
        for (final parentId in parents) {
          await journal.log(
            type: JournalType.field,
            body: jsonEncode({
              'action': 'attach',
              'id': childId,
              'parent': parentId,
            }),
            time: at,
          );
        }
      }

      // Write trace entries and build id map. `children` is not written
      // in the first pass (it refers to the old ids); the second pass
      // sets the mapped parents/children with a correction entry.
      final idMap = <int, int>{};
      for (final t in traceSnapshots) {
        final oldId = (t['id'] as num).toInt();
        final body = Map<String, dynamic>.from(t)
          ..remove('id')
          ..remove('children');
        final newId = await journal.log(
          type: JournalType.trace,
          body: jsonEncode(body),
          time: at,
        );
        idMap[oldId] = newId;
      }

      // Second pass for trace parents/children.
      for (final t in traceSnapshots) {
        final oldId = (t['id'] as num).toInt();
        final newId = idMap[oldId]!;
        final oldParents =
            (t['parents'] as List?)?.map((e) => (e as num).toInt()).toList() ??
            const <int>[];
        final oldChildren =
            (t['children'] as List?)?.map((e) => (e as num).toInt()).toList() ??
            const <int>[];
        final newParents = oldParents.map((p) => idMap[p] ?? p).toList();
        final newChildren = oldChildren.map((c) => idMap[c] ?? c).toList();
        if (_sameList(oldParents, newParents) &&
            _sameList(oldChildren, newChildren) &&
            oldChildren.isEmpty) {
          // Nothing to correct (no children, parents unchanged).
          continue;
        }
        final body = Map<String, dynamic>.from(t)
          ..remove('id')
          ..['target'] = newId
          ..['parents'] = newParents
          ..['children'] = newChildren;
        await journal.log(
          type: JournalType.trace,
          body: jsonEncode(body),
          flags: JournalFlag.correction,
          time: at,
        );
      }

      // Write ALL monthly records for every series under field 0.
      for (final s in seriesSnapshots) {
        final out = <String, int>{};
        for (final e in s.days.entries) {
          out[e.key.toString()] = e.value;
        }
        await journal.log(
          type: JournalType.actor,
          body: jsonEncode({
            'action': 'period_month',
            'kind': s.kind,
            'field_id': 0,
            'year': s.year,
            'month': s.month,
            'days': out,
          }),
          time: at,
        );
      }

      // 5.5. Re-import the preserved entries. importEntry carries their
      // origin_key and seq; a clean insert is expected because
      // clearEntries removed them. A conflict means the mechanism did
      // not preserve — record and continue, do not abort. importEntry
      // nests a Drift transaction (savepoint) inside journal.transaction
      // — supported.
      for (final e in disputable) {
        try {
          final result = await journal.importEntry(e);
          if (result.status == JournalImportStatus.conflict) {
            preserveErrors.add('preserve: ${e.originKey}.${e.seq} -> conflict');
          } else {
            preservedEntries++;
          }
        } catch (error) {
          preserveErrors.add('preserve: ${e.originKey}.${e.seq} -> $error');
        }
      }
    });
    onProgress?.call(0.55);

    onProgress?.call(0.65);

    // 6. Reread the journal. Rebuilds projections from the rewritten
    // journal; preserved disputable rows are skipped on pump (the
    // disputable flag is set, so they are not re-applied and no fresh
    // diagnostics are written). The re-read uses the no-queue variant:
    // compaction already holds the maintenance slot. A throw here happens
    // after the transaction has committed, so the compaction is already
    // durable; log and continue rather than discard a successful rebuild.
    try {
      await journal.rereadNow();
    } catch (error) {
      preserveErrors.add('reread: $error');
    }
    onProgress?.call(0.75);

    // 7. Reset marks.
    bort.setLastExportId(0);
    bort.setLastRereadId(await journal.lastEntryId());
    onProgress?.call(0.85);

    // 8. Reclaim space. The compaction is already durable; a failed
    // reclaim is reported in preserveErrors instead of being swallowed.
    onProgress?.call(0.90);
    try {
      await journal.reclaimSpaceNow();
      onProgress?.call(0.96);
    } catch (error) {
      preserveErrors.add('reclaim: $error');
    }

    onProgress?.call(1.0);

    final entriesAfter = await journal.countEntries();
    final bytesAfter = await _databaseBytes();

    return CompactResult(
      entriesBefore: entriesBefore,
      entriesAfter: entriesAfter,
      bytesBefore: bytesBefore,
      bytesAfter: bytesAfter,
      preservedEntries: preservedEntries,
      preserveErrors: preserveErrors,
    );
  }

  static Future<int> _databaseBytes() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      var total = 0;
      for (final name in const [
        'polyrutina.sqlite',
        'polyrutina.sqlite-wal',
        'polyrutina.sqlite-shm',
      ]) {
        final f = File(p.join(dir.path, name));
        if (await f.exists()) total += await f.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  static bool _sameList(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}