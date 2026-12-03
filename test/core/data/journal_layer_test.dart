import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';

import '../../support/memory_installation_identity_store.dart';
import '../../support/memory_journal_repository.dart';

class _FailingDeadLetterRepository extends MemoryJournalRepository {
  @override
  Future<void> recordProjectionFailure({
    required JournalEntry entry,
    required String projection,
    required Object error,
  }) async {
    throw StateError('dead-letter storage failed');
  }
}

void main() {
  test(
    'does not project journal entries rolled back by a transaction',
    () async {
      final db = AppDb.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final journal = JournalLayer(
        DriftJournalRepository(
          db,
          identityStore: MemoryInstallationIdentityStore(),
        ),
      );
      addTearDown(journal.dispose);
      var applied = 0;
      journal.register(
        name: 'test',
        types: [JournalType.trace],
        apply: (_) => applied++,
      );

      await expectLater(
        journal.transaction(() async {
          await journal.log(type: JournalType.trace, body: '{}');
          throw StateError('rollback');
        }),
        throwsStateError,
      );

      expect(await journal.countEntries(), 0);
      expect(applied, 0);
    },
  );

  test(
    'remaps imported object references without changing stored bodies',
    () async {
      final repository = MemoryJournalRepository();
      final journal = JournalLayer(repository);
      addTearDown(journal.dispose);
      final projectedBodies = <Map<String, dynamic>>[];
      journal.register(
        name: 'routine_projection',
        types: [JournalType.routine],
        apply: (entry) {
          projectedBodies.add(jsonDecode(entry.body) as Map<String, dynamic>);
        },
      );
      const originKey = 'source-installation';
      const sourceObject = JournalEntry(
        id: 700,
        sourceId: 700,
        originKey: originKey,
        seq: 1,
        time: 100,
        flags: 0,
        type: JournalType.fieldNode,
        body: '{"action":"create"}',
      );
      const sourceRoutine = JournalEntry(
        id: 701,
        sourceId: 701,
        originKey: originKey,
        seq: 2,
        time: 101,
        flags: 0,
        type: JournalType.routine,
        body:
            '{"action":"attach_field","routine":700,"node":700,'
            '"field_parents":[700]}',
      );

      await journal.importEntry(sourceObject);
      await journal.importEntry(sourceRoutine);

      final localObjectId = (await repository.all()).first.id;
      expect(projectedBodies.single['routine'], localObjectId);
      expect(projectedBodies.single['node'], localObjectId);
      expect(projectedBodies.single['field_parents'], [localObjectId]);
      expect((await repository.all()).last.body, sourceRoutine.body);
    },
  );

  test('records new-version conflict choices as replayable local events', () async {
    final repository = MemoryJournalRepository();
    final journal = JournalLayer(repository);
    addTearDown(journal.dispose);
    final bodies = <String>[];
    journal.register(
      name: 'routine_projection',
      types: [JournalType.routine],
      apply: (entry) => bodies.add(entry.body),
      reset: bodies.clear,
    );
    const original = JournalEntry(
      id: 700,
      sourceId: 700,
      originKey: 'source-installation',
      seq: 1,
      time: 100,
      flags: 0,
      type: JournalType.routine,
      body: '{"action":"create","name":"old"}',
    );
    const candidate = JournalEntry(
      id: 701,
      sourceId: 700,
      originKey: 'source-installation',
      seq: 1,
      time: 100,
      flags: 0,
      type: JournalType.routine,
      body: '{"action":"create","name":"new"}',
    );
    await journal.importEntry(original);
    final conflict = await journal.importEntry(candidate);

    await journal.resolveImportConflict(conflict.conflictId!, 'choose_new');

    expect(bodies, [candidate.body]);
    expect((await repository.all()).first.body, original.body);
    expect(
      (await repository.all()).last.type,
      JournalType.importResolution,
    );
    expect(await repository.unresolvedImportConflicts(), isEmpty);
  });

  test(
    'dead-letters a failed projection and pauses only that projection',
    () async {
      final repository = MemoryJournalRepository();
      final journal = JournalLayer(repository);
      addTearDown(journal.dispose);
      var failedProjectionCalls = 0;
      final independentEntries = <int>[];
      journal.register(
        name: 'routine_projection',
        types: [1],
        apply: (_) {
          failedProjectionCalls++;
          throw const FormatException('invalid routine event');
        },
      );
      journal.register(
        name: 'trace_projection',
        types: [2],
        apply: (entry) => independentEntries.add(entry.id),
      );

      await journal.log(type: 1, body: '{}');
      await journal.log(type: 1, body: '{}');
      await journal.log(type: 2, body: '{}');

      expect(failedProjectionCalls, 1);
      expect(independentEntries, [3]);
      expect(journal.degradedProjections, {'routine_projection'});
      expect(
        (await repository.unresolvedProjectionFailures())
            .single
            .sourceJournalId,
        1,
      );

      final restarted = JournalLayer(repository);
      addTearDown(restarted.dispose);
      var retriedCalls = 0;
      restarted.register(
        name: 'routine_projection',
        types: [1],
        apply: (_) => retriedCalls++,
      );
      await restarted.pump();

      expect(retriedCalls, 0);
      expect(restarted.degradedProjections, {'routine_projection'});
    },
  );

  test(
    'restores the last good state and clears DLO after ordered retry',
    () async {
      final repository = MemoryJournalRepository();
      final journal = JournalLayer(repository);
      addTearDown(journal.dispose);
      final projected = <int>[];
      var failSecondEntry = true;
      journal.register(
        name: 'routine_projection',
        types: [1],
        apply: (entry) {
          if (entry.id == 2 && failSecondEntry) {
            projected.add(entry.id);
            throw const FormatException('invalid routine event');
          }
          projected.add(entry.id);
        },
        reset: projected.clear,
      );

      await journal.log(type: 1, body: '{}');
      await journal.log(type: 1, body: '{}');
      expect(projected, [1]);
      expect(journal.degradedProjections, {'routine_projection'});

      failSecondEntry = false;
      await journal.retryProjection('routine_projection');

      expect(projected, [1, 2]);
      expect(journal.degradedProjections, isEmpty);
      expect(await repository.unresolvedProjectionFailures(), isEmpty);
    },
  );

  test('surfaces failure to persist the dead-letter record', () async {
    final journal = JournalLayer(_FailingDeadLetterRepository());
    addTearDown(journal.dispose);
    journal.register(
      name: 'routine_projection',
      types: [1],
      apply: (_) => throw StateError('projection failed'),
    );

    await expectLater(journal.log(type: 1, body: '{}'), throwsStateError);
    expect(journal.lastPumpError, isA<StateError>());
  });
}
