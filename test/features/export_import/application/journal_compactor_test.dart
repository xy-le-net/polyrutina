import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/features/export_import/application/journal_compactor.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/fields/application/field_repository.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/application/routine_repository.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/settings/application/operational_access.dart';
import 'package:polyrutina/features/settings/domain/time_series.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/traces/application/trace_repository.dart';
import '../../../support/memory_journal_repository.dart';

void main() {
  test(
    'compaction restores links to fields created later in the journal',
    () async {
      final journal = JournalLayer(MemoryJournalRepository());
      final fields = FieldLayer(_MemoryFieldRepository());
      final routines = RoutineLayer(
        repository: _MemoryRoutineRepository(),
        fieldContext: () =>
            (activeFieldId: fields.activeFieldId, rootId: fields.rootId),
        copyTraces: (journal, sourceId, targetId, slots) async {},
      );
      final traces = TraceLayer(_MemoryTraceRepository());
      final settings = _MemoryOperationalAccess();
      addTearDown(journal.dispose);
      addTearDown(fields.dispose);
      addTearDown(routines.dispose);
      addTearDown(traces.dispose);

      await fields.init(journal);
      await routines.init(journal);
      await traces.init(journal);

      final root = await fields.createRootIfNeeded(journal, name: 'Root');
      final child = await fields.createNode(
        journal,
        name: 'Child',
        parentId: root.id,
      );
      final laterParent = await fields.createNode(
        journal,
        name: 'Later parent',
        parentId: root.id,
      );
      await fields.attachNode(journal, child.id, laterParent.id);

      await JournalCompactor.compact(
        journal: journal,
        routineLayer: routines,
        traceLayer: traces,
        fieldLayer: fields,
        bort: settings,
      );

      expect(fields.nodes[child.id]?.parents, [root.id, laterParent.id]);
      expect(fields.nodes[laterParent.id]?.children, contains(child.id));
    },
  );
}

class _MemoryFieldRepository implements FieldRepository {
  @override
  Future<FieldCache> load() async =>
      const FieldCache.empty(needsJournalReplay: true);

  @override
  Future<void> save({
    required int? activeFieldId,
    required List<FieldNode> nodes,
    required int lastJournalId,
  }) async {}
}

class _MemoryRoutineRepository implements RoutineRepository {
  @override
  Future<RoutineCache> load() async =>
      const RoutineCache.empty(needsJournalReplay: true);

  @override
  Future<void> save({
    required List<Routine> routines,
    required String? lastActiveBlockKind,
    required int lastJournalId,
  }) async {}
}

class _MemoryTraceRepository implements TraceRepository {
  @override
  Future<TraceCache> load() async =>
      const TraceCache.empty(needsJournalReplay: true);

  @override
  Future<void> save({
    required List<Trace> traces,
    required int lastJournalId,
  }) async {}
}

class _MemoryOperationalAccess implements OperationalAccess {
  @override
  String get deviceId => 'test';

  @override
  int get firstRunUnixSec => 1;

  @override
  final Map<String, TimeSeries> series = {};

  @override
  int nextExportIndex(String objectKey) => 0;

  @override
  int nextMediaIndex() => 0;

  @override
  void applySeriesMonth(
    String kind,
    int fieldId,
    int year,
    int month,
    Map<int, int> days, {
    int? at,
  }) {}

  @override
  void setLastExportId(int id) {}

  @override
  void setLastRereadId(int id) {}
}
