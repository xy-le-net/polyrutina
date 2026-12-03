import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/journal_repository.dart';

import '../../support/memory_installation_identity_store.dart';

void main() {
  test('watches the last journal ID and emits appended entries', () async {
    final db = AppDb.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftJournalRepository(
      db,
      identityStore: MemoryInstallationIdentityStore(),
    );

    expect(await repository.watchLastEntryId().first, 0);

    final nextId = repository
        .watchLastEntryId()
        .firstWhere((id) => id > 0)
        .timeout(const Duration(seconds: 2));
    final insertedId = await repository.insert(type: 1, body: '{}');

    expect(await nextId, insertedId);
  });

  test('allocates unique sequence values for concurrent inserts', () async {
    final db = AppDb.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftJournalRepository(
      db,
      identityStore: MemoryInstallationIdentityStore(),
    );

    await Future.wait([
      for (var index = 0; index < 20; index++)
        repository.insert(type: 1, body: '{}'),
    ]);

    final entries = await repository.all();
    expect(entries.map((entry) => entry.seq).toSet().length, 20);
    expect(
      entries.map((entry) => entry.seq).toList(),
      List.generate(20, (i) => i + 1),
    );
    expect(entries.first.key, endsWith('.00000000000000000001'));
  });

  test('rolls back sequence allocation with the journal insert', () async {
    final db = AppDb.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftJournalRepository(
      db,
      identityStore: MemoryInstallationIdentityStore(),
    );

    await expectLater(
      repository.transaction(() async {
        await repository.insert(type: 1, body: '{}');
        throw StateError('rollback');
      }),
      throwsStateError,
    );

    expect(await repository.countEntries(), 0);
    await repository.insert(type: 1, body: '{}');
    expect((await repository.all()).single.seq, 1);
  });

  test('does not reuse sequence values after journal compaction', () async {
    final db = AppDb.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftJournalRepository(
      db,
      identityStore: MemoryInstallationIdentityStore(),
    );

    await repository.insert(type: 1, body: '{}');
    await repository.clearEntries();
    await repository.insert(type: 1, body: '{}');

    expect((await repository.all()).single.seq, 2);
  });

  test(
    'rejects a protected identity that changed for an existing database',
    () async {
      final db = AppDb.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final identityStore = MemoryInstallationIdentityStore();
      final repository = DriftJournalRepository(
        db,
        identityStore: identityStore,
      );
      await repository.insert(type: 1, body: '{}');

      identityStore.currentKey = '00000000-0000-4000-8000-000000000099';
      final reopened = DriftJournalRepository(db, identityStore: identityStore);

      await expectLater(reopened.initialize(), throwsStateError);
    },
  );

  test(
    'keeps the database origin and repairs the counter on restart',
    () async {
      final db = AppDb.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final identityStore = MemoryInstallationIdentityStore();
      final firstRepository = DriftJournalRepository(
        db,
        identityStore: identityStore,
      );
      await firstRepository.insert(type: 1, body: '{}');
      final firstKey = (await firstRepository.all()).single.originKey;
      await db.customStatement(
        'UPDATE journal_origins SET next_seq = 1 WHERE is_local = 1',
      );

      final reopened = DriftJournalRepository(db, identityStore: identityStore);
      await reopened.initialize();
      await reopened.insert(type: 1, body: '{}');

      final entries = await reopened.all();
      expect(entries.map((entry) => entry.originKey).toSet(), {firstKey});
      expect(entries.map((entry) => entry.seq), [1, 2]);
    },
  );

  test(
    'persists projection failure and clears it with all journal data',
    () async {
      final db = AppDb.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = DriftJournalRepository(
        db,
        identityStore: MemoryInstallationIdentityStore(),
      );
      await repository.insert(type: 1, body: '{}');
      final source = (await repository.all()).single;

      await repository.recordProjectionFailure(
        entry: source,
        projection: 'routine_projection',
        error: const FormatException('invalid routine event'),
      );

      final failures = await repository.unresolvedProjectionFailures();
      expect(failures, hasLength(1));
      expect(failures.single.sourceKey, source.key);
      expect(failures.single.sourceJournalId, source.id);
      expect(failures.single.stage, 'apply');
      final health = await db.select(db.journalProjectionHealth).getSingle();
      expect(health.isDegraded, isTrue);
      expect(health.failedJournalId, source.id);

      await repository.clearAll();
      expect(await repository.unresolvedProjectionFailures(), isEmpty);
      expect(await db.select(db.journalProjectionHealth).get(), isEmpty);
      await repository.insert(type: 1, body: '{}');
      expect((await repository.all()).single.seq, 2);
    },
  );

  test('unresolved failures protect source entries from maintenance', () async {
    final db = AppDb.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftJournalRepository(
      db,
      identityStore: MemoryInstallationIdentityStore(),
    );
    final sourceId = await repository.insert(type: 1, body: '{}');
    final source = (await repository.all()).single;
    await repository.recordProjectionFailure(
      entry: source,
      projection: 'routine_projection',
      error: const FormatException('invalid routine event'),
    );
    await repository.markSynced(sourceId);

    await expectLater(repository.clearEntries(), throwsStateError);
    expect(await repository.deleteSynced(), 0);
    expect((await repository.all()).single.body, '{}');

    await repository.markProjectionHealthy('routine_projection');
    expect(await repository.deleteSynced(), 1);
    expect(await repository.countEntries(), 0);
  });
}
