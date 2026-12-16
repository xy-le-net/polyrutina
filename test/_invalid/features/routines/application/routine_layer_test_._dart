import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/application/routine_repository.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import '../../../support/memory_journal_repository.dart';

void main() {
  Future<void> verifyFailedRoutineEntry({
    required String invalidBody,
    required String expectedError,
  }) async {
    final journalRepository = MemoryJournalRepository();
    final journal = JournalLayer(journalRepository);
    final layer = RoutineLayer(
      repository: _MemoryRoutineRepository(),
      fieldContext: () => (activeFieldId: null, rootId: null),
      copyTraces: (journal, sourceId, targetId, slots) async {},
    );
    addTearDown(journal.dispose);
    addTearDown(layer.dispose);

    await layer.init(journal);
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({'action': 'create', 'routine': 1}),
    );
    final failedId = await journal.log(
      type: JournalType.routine,
      body: invalidBody,
    );

    expect(layer.routines.map((routine) => routine.id), [1]);
    expect(journal.projectionFailures.single.sourceJournalId, failedId);
    expect(journal.projectionFailures.single.error, contains(expectedError));
    expect((await journal.all()).last.body, invalidBody);

    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({'action': 'create', 'routine': 2}),
    );
    expect(layer.routines.map((routine) => routine.id), [1]);
  }

  test(
    'replays journal entries newer than the routine cache checkpoint',
    () async {
      final journalRepository = MemoryJournalRepository();
      await journalRepository.insert(
        type: JournalType.routine,
        body: jsonEncode({'action': 'create', 'routine': 1}),
      );
      await journalRepository.insert(
        type: JournalType.routine,
        body: jsonEncode({'action': 'rename', 'routine': 1, 'name': 'Updated'}),
      );
      final journal = JournalLayer(journalRepository);
      final cached = Routine.create(1, at: 100)..name = 'Cached';
      final repository = _MemoryRoutineRepository(
        RoutineCache(
          routines: [cached],
          lastActiveBlockKind: null,
          needsJournalReplay: false,
          lastJournalId: 1,
        ),
      );
      final layer = RoutineLayer(
        repository: repository,
        fieldContext: () => (activeFieldId: null, rootId: null),
        copyTraces: (journal, sourceId, targetId, slots) async {},
      );
      addTearDown(journal.dispose);
      addTearDown(layer.dispose);

      await layer.init(journal);
      expect(layer.findRoutine(1)?.name, 'Cached');

      await journal.pump();
      await layer.saveNow();

      expect(layer.findRoutine(1)?.name, 'Updated');
      expect(repository.lastJournalId, 2);
    },
  );

  test(
    'dead-letters malformed routine JSON without changing the source',
    () => verifyFailedRoutineEntry(
      invalidBody: '{invalid',
      expectedError: 'FormatException',
    ),
  );

  test(
    'dead-letters unknown routine actions without changing the source',
    () => verifyFailedRoutineEntry(
      invalidBody: jsonEncode({'action': 'future_action', 'routine': 1}),
      expectedError: 'Unknown routine',
    ),
  );

  test('uses injected field context and trace-copy contract', () async {
    final journalRepository = MemoryJournalRepository();
    await journalRepository.insert(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'create',
        'field_parents': [5],
      }),
    );
    final journal = JournalLayer(journalRepository);
    final repository = _MemoryRoutineRepository();
    int? copiedFrom;
    int? copiedTo;
    List<String>? copiedSlots;
    final layer = RoutineLayer(
      repository: repository,
      fieldContext: () => (activeFieldId: 12, rootId: 3),
      copyTraces: (journal, sourceId, targetId, slots) async {
        copiedFrom = sourceId;
        copiedTo = targetId;
        copiedSlots = slots;
      },
    );
    addTearDown(journal.dispose);
    addTearDown(layer.dispose);

    await layer.init(journal);
    expect(layer.routines.single.fieldParents, [5]);
    final source = await layer.createRoutine(journal);
    source.name = 'утренняя';
    final duplicate = await layer.duplicateRoutine(journal, source.id);

    expect(source.fieldParents, [12]);
    expect(duplicate, isNotNull);
    expect(duplicate!.name, "копия 'утренняя'");
    expect(copiedFrom, source.id);
    expect(copiedTo, duplicate.id);
    expect(copiedSlots, ['note', ...RoutineBlock.kinds]);
  });

  test('routinesForNode follows field-link index updates', () async {
    final journal = JournalLayer(MemoryJournalRepository());
    final layer = RoutineLayer(
      repository: _MemoryRoutineRepository(),
      fieldContext: () => (activeFieldId: null, rootId: null),
      copyTraces: (journal, sourceId, targetId, slots) async {},
    );
    addTearDown(journal.dispose);
    addTearDown(layer.dispose);

    await layer.init(journal);
    final routine = await layer.createRoutine(journal, fieldParents: [7]);
    expect(layer.routinesForNode(7), [routine]);

    await layer.detachFromField(journal, routine.id, 7);
    expect(layer.routinesForNode(7), isEmpty);

    await layer.attachToField(journal, routine.id, 9);
    expect(layer.routinesForNode(9), [routine]);
  });

  test(
    'editing routine details leaves activity to creation and tickers',
    () async {
      final journal = JournalLayer(MemoryJournalRepository());
      final layer = RoutineLayer(
        repository: _MemoryRoutineRepository(),
        fieldContext: () => (activeFieldId: null, rootId: null),
        copyTraces: (journal, sourceId, targetId, slots) async {},
      );
      addTearDown(journal.dispose);
      addTearDown(layer.dispose);

      await layer.init(journal);
      final routine = await layer.createRoutine(journal);
      final createdAt = routine.lastActionAt;
      await layer.renameRoutine(journal, routine.id, 'Renamed');
      expect(routine.lastActionAt, createdAt);

      await layer.startBlock(
        journal,
        routine.id,
        RoutineBlock.work,
        mutex: false,
        mutexSlots: false,
      );
      final lastPulseAt = routine.lastPulseAt;
      await layer.setBlockTime(journal, routine.id, RoutineBlock.work, 50);

      expect(routine.blockOf(RoutineBlock.work)!.isRunning, isTrue);
      expect(routine.lastPulseAt, lastPulseAt);
      expect(routine.lastActionAt, lastPulseAt);
    },
  );

  test('block time edit marker survives journal replay', () async {
    final journalRepository = MemoryJournalRepository();
    final journal = JournalLayer(journalRepository);
    final layer = RoutineLayer(
      repository: _MemoryRoutineRepository(),
      fieldContext: () => (activeFieldId: null, rootId: null),
      copyTraces: (journal, sourceId, targetId, slots) async {},
    );
    await layer.init(journal);
    final routine = await layer.createRoutine(journal);
    await layer.setBlockTime(
      journal,
      routine.id,
      RoutineBlock.work,
      50,
      timeEdited: false,
    );
    expect(routine.blockOf(RoutineBlock.work)!.timeEdited, isFalse);

    layer.dispose();
    journal.dispose();

    final replayJournal = JournalLayer(journalRepository);
    final replayLayer = RoutineLayer(
      repository: _MemoryRoutineRepository(),
      fieldContext: () => (activeFieldId: null, rootId: null),
      copyTraces: (journal, sourceId, targetId, slots) async {},
    );
    addTearDown(replayJournal.dispose);
    addTearDown(replayLayer.dispose);
    await replayLayer.init(replayJournal);

    expect(
      replayLayer
          .findRoutine(routine.id)!
          .blockOf(RoutineBlock.work)!
          .timeEdited,
      isFalse,
    );
  });
}

class _MemoryRoutineRepository implements RoutineRepository {
  _MemoryRoutineRepository([
    this.cache = const RoutineCache.empty(needsJournalReplay: true),
  ]);

  RoutineCache cache;
  int? lastJournalId;

  @override
  Future<RoutineCache> load() async => cache;

  @override
  Future<void> save({
    required List<Routine> routines,
    required String? lastActiveBlockKind,
    required int lastJournalId,
  }) async {
    this.lastJournalId = lastJournalId;
  }
}
