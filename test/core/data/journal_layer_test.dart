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
