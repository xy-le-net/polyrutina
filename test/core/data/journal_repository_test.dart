// test/core/data/journal_repository_test.dart
// Integration tests for DriftJournalRepository against an in-memory
// SQLite database. Covers origin bootstrap and mismatch detection,
// transactional sequence allocation, the three imported-entry outcomes
// (inserted / duplicate / conflict), all four conflict resolutions,
// projection-failure recording and clearing, maintenance gates on
// clearEntries and clearAll, sync flag helpers, entry listing, and
// source-id and media-path mappings. Every test opens its own
// in-memory AppDb, so isolation is guaranteed by construction; no file
// on disk is touched.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/installation_identity_store.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;

/// Stub identity store that returns a fixed UUID-shaped key. Two
/// instances with different keys simulate a mismatch against the same
/// database.
class _StubIdentity implements InstallationIdentityStore {
  const _StubIdentity(this.key);
  final String key;
  @override
  Future<String> getOrCreateOriginKey() async => key;
  @override
  Future<String> replaceOriginKey() async => key;
}

/// A stub key of the expected UUID shape. Two constants suffice: they
/// need to be distinct, and non-empty so `sha256.codeUnits` is
/// well-defined.
const _keyA = '11111111-1111-1111-1111-111111111111';
const _keyB = '22222222-2222-2222-2222-222222222222';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDb db;
  late DriftJournalRepository repo;

  setUp(() async {
    db = AppDb.forTesting(NativeDatabase.memory());
    repo = DriftJournalRepository(
      db,
      identityStore: const _StubIdentity(_keyA),
    );
    await repo.initialize();
  });

  tearDown(() async {
    await db.close();
  });

  // ---- initialize ----

  group('initialize', () {
    test('a second initialize on the same repo is a no-op', () async {
      await repo.initialize();
      // If bootstrap ran twice, we would see two local-origin rows; the
      // cached future prevents that.
      final rows = await db
          .customSelect(
            'SELECT COUNT(*) AS c FROM journal_origins WHERE is_local = 1',
          )
          .getSingle();
      expect(rows.read<int>('c'), 1);
    });

    test('a new repo with a different identity is rejected', () async {
      final other = DriftJournalRepository(
        db,
        identityStore: const _StubIdentity(_keyB),
      );
      expect(other.initialize, throwsStateError);
    });

    test('a fresh repo on an empty database creates a local origin', () async {
      final fresh = AppDb.forTesting(NativeDatabase.memory());
      addTearDown(fresh.close);
      final freshRepo = DriftJournalRepository(
        fresh,
        identityStore: const _StubIdentity(_keyA),
      );
      await freshRepo.initialize();
      final row = await fresh
          .customSelect(
            'SELECT is_local, identity_fingerprint, next_seq '
            'FROM journal_origins WHERE is_local = 1',
          )
          .getSingle();
      expect(row.read<bool>('is_local'), isTrue);
      expect(row.read<String>('identity_fingerprint'), isNotEmpty);
      expect(row.read<int>('next_seq'), 1);
    });
  });

  // ---- insert ----

  group('insert', () {
    test('allocates sequential seq values in one origin', () async {
      final ids = <int>[
        await repo.insert(type: JournalType.routine, body: '{}'),
        await repo.insert(type: JournalType.routine, body: '{}'),
        await repo.insert(type: JournalType.routine, body: '{}'),
      ];
      final entries = await repo.all();
      expect(entries.map((e) => e.id).toList(), ids);
      expect(entries.map((e) => e.seq).toList(), [1, 2, 3]);
      for (final e in entries) {
        expect(e.originKey, _keyA);
      }
    });

    test('uses the explicit time when supplied', () async {
      const custom = 1700000000;
      await repo.insert(type: JournalType.routine, body: '{}', time: custom);
      final entry = (await repo.all()).single;
      expect(entry.time, custom);
    });

    test(
      'falls back to the current wall-clock time when time is omitted',
      () async {
        final before = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        await repo.insert(type: JournalType.routine, body: '{}');
        final after = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final entry = (await repo.all()).single;
        expect(entry.time, greaterThanOrEqualTo(before));
        expect(entry.time, lessThanOrEqualTo(after));
      },
    );

    test('stores body, type, and flags exactly', () async {
      await repo.insert(
        type: JournalType.trace,
        body: '{"action":"create"}',
        flags: JournalFlag.urgent | JournalFlag.important,
      );
      final entry = (await repo.all()).single;
      expect(entry.type, JournalType.trace);
      expect(entry.body, '{"action":"create"}');
      expect(entry.flags, JournalFlag.urgent | JournalFlag.important);
    });
  });

  // ---- insertImported ----

  group('insertImported', () {
    test('inserts a new identity for a foreign origin', () async {
      const imported = JournalEntry(
        id: 0,
        originKey: 'other-origin-uuid',
        seq: 5,
        sourceId: 42,
        time: 1700000000,
        flags: 0,
        type: JournalType.routine,
        body: '{"x":1}',
      );
      final result = await repo.insertImported(imported);
      expect(result.status, JournalImportStatus.inserted);
      expect(result.existing, isNull);
      expect(result.incoming.id, greaterThan(0));
      final entries = await repo.all();
      expect(entries, hasLength(1));
      expect(entries.single.originKey, 'other-origin-uuid');
      expect(entries.single.seq, 5);
      expect(entries.single.sourceId, 42);
    });

    test(
      'returns duplicate when the body matches an existing identity',
      () async {
        await repo.insert(type: JournalType.routine, body: '{"x":1}');
        final existing = (await repo.all()).single;
        final imported = JournalEntry(
          id: 0,
          originKey: existing.originKey,
          seq: existing.seq,
          sourceId: 900,
          time: existing.time,
          flags: existing.flags,
          type: existing.type,
          body: existing.body,
        );
        final result = await repo.insertImported(imported);
        expect(result.status, JournalImportStatus.duplicate);
        expect(result.existing!.id, existing.id);
      },
    );

    test(
      'returns conflict when the body differs for the same identity',
      () async {
        await repo.insert(type: JournalType.routine, body: '{"x":1}');
        final existing = (await repo.all()).single;
        final imported = JournalEntry(
          id: 0,
          originKey: existing.originKey,
          seq: existing.seq,
          sourceId: 900,
          time: existing.time,
          flags: existing.flags,
          type: existing.type,
          body: '{"x":2}',
        );
        final result = await repo.insertImported(imported);
        expect(result.status, JournalImportStatus.conflict);
        expect(result.conflictId, isNotNull);
      },
    );

    test(
      'rejects an identity with a non-positive seq or null sourceId',
      () async {
        const badSeq = JournalEntry(
          id: 0,
          originKey: 'other',
          seq: 0,
          sourceId: 1,
          time: 100,
          flags: 0,
          type: 1,
          body: '{}',
        );
        const badSource = JournalEntry(
          id: 0,
          originKey: 'other',
          seq: 1,
          sourceId: null,
          time: 100,
          flags: 0,
          type: 1,
          body: '{}',
        );
        expect(() => repo.insertImported(badSeq), throwsArgumentError);
        expect(() => repo.insertImported(badSource), throwsArgumentError);
      },
    );
  });

  // ---- conflict resolution ----

  group('resolveImportConflict', () {
    Future<({int conflictId, JournalEntry existing})> makeConflict() async {
      await repo.insert(type: JournalType.routine, body: '{"x":1}');
      final existing = (await repo.all()).single;
      final imported = JournalEntry(
        id: 0,
        originKey: existing.originKey,
        seq: existing.seq,
        sourceId: 900,
        time: existing.time,
        flags: existing.flags,
        type: existing.type,
        body: '{"x":2}',
      );
      final result = await repo.insertImported(imported);
      expect(result.status, JournalImportStatus.conflict);
      return (conflictId: result.conflictId!, existing: existing);
    }

    test('keep_existing resolves and clears the conflict', () async {
      final c = await makeConflict();
      await repo.resolveImportConflict(c.conflictId, 'keep_existing');
      expect(await repo.unresolvedImportConflicts(), isEmpty);
      final journal = await repo.all();
      // The resolution is journaled as an importResolution entry.
      expect(
        journal.where((e) => e.type == JournalType.importResolution),
        hasLength(1),
      );
    });

    test('choose_new resolves and clears the conflict', () async {
      final c = await makeConflict();
      await repo.resolveImportConflict(c.conflictId, 'choose_new');
      expect(await repo.unresolvedImportConflicts(), isEmpty);
    });

    test(
      'merge resolves and clears the conflict when a body is provided',
      () async {
        final c = await makeConflict();
        await repo.resolveImportConflict(
          c.conflictId,
          'merge',
          mergedBody: '{"x":3}',
        );
        expect(await repo.unresolvedImportConflicts(), isEmpty);
      },
    );

    test('merge without a body throws ArgumentError', () async {
      final c = await makeConflict();
      expect(
        () => repo.resolveImportConflict(c.conflictId, 'merge'),
        throwsArgumentError,
      );
    });

    test('dead_letter keeps the conflict visible', () async {
      final c = await makeConflict();
      await repo.resolveImportConflict(c.conflictId, 'dead_letter');
      final remaining = await repo.unresolvedImportConflicts();
      expect(remaining, hasLength(1));
      expect(remaining.single.id, c.conflictId);
    });

    test('an unknown resolution string is rejected', () async {
      final c = await makeConflict();
      expect(
        () => repo.resolveImportConflict(c.conflictId, 'not_a_resolution'),
        throwsArgumentError,
      );
    });
  });

  // ---- projection failures ----

  group('projection failures', () {
    Future<JournalEntry> insertOne({int flags = 0}) async {
      await repo.insert(type: JournalType.routine, body: '{}', flags: flags);
      return (await repo.all()).single;
    }

    test('records and lists an unresolved failure', () async {
      final entry = await insertOne();
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'boom',
      );
      final failures = await repo.unresolvedProjectionFailures();
      expect(failures, hasLength(1));
      expect(failures.single.projection, 'routine');
      expect(failures.single.error, 'boom');
      expect(failures.single.stage, 'apply');
    });

    test('duplicate failures on the same identity bump attempts', () async {
      final entry = await insertOne();
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'first',
      );
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'second',
      );
      final failures = await repo.unresolvedProjectionFailures();
      expect(failures, hasLength(1));
      expect(failures.single.error, 'second');
      expect(failures.single.attempts, greaterThanOrEqualTo(2));
    });

    test('markProjectionHealthy clears the failure', () async {
      final entry = await insertOne();
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'boom',
      );
      await repo.markProjectionHealthy('routine');
      expect(await repo.unresolvedProjectionFailures(), isEmpty);
    });

    test('disputed source rows are still listed with disputed true', () async {
      final entry = await insertOne(flags: JournalFlag.disputable);
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'boom',
      );
      final failures = await repo.unresolvedProjectionFailures();
      expect(failures.single.disputed, isTrue);
    });
  });

  // ---- clearEntries / clearAll ----

  group('clearEntries', () {
    test('succeeds on an empty journal', () async {
      await repo.clearEntries();
      expect(await repo.countEntries(), 0);
    });

    test('refuses while an unresolved import conflict exists', () async {
      await repo.insert(type: 1, body: '{"x":1}');
      final existing = (await repo.all()).single;
      await repo.insertImported(
        JournalEntry(
          id: 0,
          originKey: existing.originKey,
          seq: existing.seq,
          sourceId: 900,
          time: existing.time,
          flags: existing.flags,
          type: existing.type,
          body: '{"x":2}',
        ),
      );
      expect(() => repo.clearEntries(), throwsStateError);
    });

    test('refuses while an unresolved non-disputable failure exists', () async {
      await repo.insert(type: 1, body: '{}');
      final entry = (await repo.all()).single;
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'boom',
      );
      expect(() => repo.clearEntries(), throwsStateError);
    });

    test('succeeds when the only failure is on a disputable row', () async {
      await repo.insert(type: 1, body: '{}', flags: JournalFlag.disputable);
      final entry = (await repo.all()).single;
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'boom',
      );
      await repo.clearEntries();
      expect(await repo.countEntries(), 0);
    });
  });

  group('clearAll', () {
    test('removes journal, dead letters, health, and conflicts', () async {
      await repo.insert(type: 1, body: '{}');
      final entry = (await repo.all()).single;
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'boom',
      );
      await repo.clearAll();
      expect(await repo.countEntries(), 0);
      expect(await repo.unresolvedProjectionFailures(), isEmpty);
    });
  });

  // ---- sync flag helpers ----

  group('sync helpers', () {
    test(
      'markSynced, countSynced, and deleteSynced interact as expected',
      () async {
        final id = await repo.insert(type: 1, body: '{}');
        expect(await repo.countSynced(), 0);
        await repo.markSynced(id);
        expect(await repo.countSynced(), 1);
        final deleted = await repo.deleteSynced();
        expect(deleted, 1);
        expect(await repo.countEntries(), 0);
      },
    );

    test('markSynced is idempotent', () async {
      final id = await repo.insert(type: 1, body: '{}');
      await repo.markSynced(id);
      await repo.markSynced(id);
      expect(await repo.countSynced(), 1);
    });

    test('deleteSynced leaves a synced row that still has an unresolved '
        'dead letter', () async {
      final id = await repo.insert(type: 1, body: '{}');
      final entry = (await repo.all()).firstWhere((e) => e.id == id);
      await repo.markSynced(id);
      await repo.recordProjectionFailure(
        entry: entry,
        projection: 'routine',
        error: 'boom',
      );
      final deleted = await repo.deleteSynced();
      expect(deleted, 0);
      expect(await repo.countEntries(), 1);
    });
  });

  // ---- listing ----

  group('listing', () {
    test('lastEntryId and countEntries on an empty journal', () async {
      expect(await repo.lastEntryId(), 0);
      expect(await repo.countEntries(), 0);
    });

    test('entriesAfter returns rows strictly greater than fromId', () async {
      final a = await repo.insert(type: 1, body: '{}');
      final b = await repo.insert(type: 1, body: '{}');
      final c = await repo.insert(type: 1, body: '{}');
      final after = await repo.entriesAfter(a);
      expect(after.map((e) => e.id).toList(), [b, c]);
    });

    test('entriesAfter respects the type filter', () async {
      await repo.insert(type: JournalType.routine, body: '{}');
      final traceId = await repo.insert(type: JournalType.trace, body: '{}');
      final routines = await repo.entriesAfter(0, type: JournalType.routine);
      expect(routines, hasLength(1));
      final traces = await repo.entriesAfter(0, type: JournalType.trace);
      expect(traces.single.id, traceId);
    });
  });

  // ---- mappings ----

  group('mappings', () {
    test('sourceIdMappings reflects an inserted import', () async {
      const imported = JournalEntry(
        id: 0,
        originKey: 'other-origin-uuid',
        seq: 5,
        sourceId: 42,
        time: 1700000000,
        flags: 0,
        type: JournalType.routine,
        body: '{}',
      );
      final result = await repo.insertImported(imported);
      final mappings = await repo.sourceIdMappings();
      expect(mappings['other-origin-uuid']?[42], result.incoming.id);
    });

    test('saveMediaPathMapping persists the mapping', () async {
      await repo.saveMediaPathMapping(
        originKey: 'other-origin-uuid',
        sourcePath: '/src/a.jpg',
        localPath: '/dst/a.jpg',
      );
      final mappings = await repo.mediaPathMappings();
      expect(mappings['other-origin-uuid']?['/src/a.jpg'], '/dst/a.jpg');
    });

    test('saveMediaPathMapping overwrites an existing key', () async {
      await repo.saveMediaPathMapping(
        originKey: 'other-origin-uuid',
        sourcePath: '/src/a.jpg',
        localPath: '/dst/old.jpg',
      );
      await repo.saveMediaPathMapping(
        originKey: 'other-origin-uuid',
        sourcePath: '/src/a.jpg',
        localPath: '/dst/new.jpg',
      );
      final mappings = await repo.mediaPathMappings();
      expect(mappings['other-origin-uuid']?['/src/a.jpg'], '/dst/new.jpg');
    });
  });
}
