// Journal storage port and Drift adapter; allocates immutable origin/sequence
// identities atomically with local journal rows.

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:crypto/crypto.dart';
import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/installation_identity_store.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';

/// Kind of a diagnostic record: a row marked disputable (projection threw)
/// or a noop (unknown action, deliberately skipped).
enum JournalDiagnosticKind { disputable, noop }

/// A diagnostic record for a row marked disputable or a noop record.
class JournalDiagnostic {
  final int id;
  final int sourceJournalId;
  final String sourceKey;
  final String projection;
  final JournalDiagnosticKind kind;
  final String stage;
  final String error;
  final int failedAt;
  final int attempts;
  final int type;
  final String body;

  // Unknown action value for a noop diagnostic; empty for disputable.
  final String action;

  // Flags of the source journal row (for the correction mark).
  final int flags;

  const JournalDiagnostic({
    required this.id,
    required this.sourceJournalId,
    required this.sourceKey,
    required this.projection,
    required this.kind,
    required this.stage,
    required this.error,
    required this.failedAt,
    required this.attempts,
    required this.type,
    required this.body,
    required this.action,
    required this.flags,
  });
}

enum JournalImportStatus { inserted, duplicate, conflict }

class JournalImportResult {
  const JournalImportResult({
    required this.status,
    required this.existing,
    required this.incoming,
    this.conflictId,
  });

  final JournalImportStatus status;
  final JournalEntry? existing;
  final JournalEntry incoming;
  final int? conflictId;
}

class JournalImportConflict {
  const JournalImportConflict({
    required this.id,
    required this.existing,
    required this.incoming,
    required this.createdAt,
    required this.resolution,
  });

  final int id;
  final JournalEntry existing;
  final JournalEntry incoming;
  final int createdAt;
  final String? resolution;
}

abstract interface class JournalRepository {
  Future<void> initialize();
  Future<T> transaction<T>(Future<T> Function() action);

  // Appends a journal entry. The optional [time] overrides the wall-clock
  // timestamp: callers that replay a historical sequence pass their own
  // cursor, production callers leave it null and get DateTime.now().
  Future<int> insert({
    required int type,
    required String body,
    int flags = 0,
    int? time,
  });

  /// Inserts an entry with a known identity. Used for foreign imports and
  /// for reinstalling local rows (disputable, busted) during compaction;
  /// a null sourceId is allowed (local rows have none). A mismatch on the
  /// same (origin, seq) yields a conflict.
  Future<JournalImportResult> insertWithIdentity(JournalEntry entry);

  Future<List<JournalImportConflict>> unresolvedImportConflicts();
  Future<void> resolveImportConflict(
    int id,
    String resolution, {
    String? mergedBody,
    String? resolvedBy,
  });
  Future<Map<String, Map<int, int>>> sourceIdMappings();
  Future<Map<String, Map<String, String>>> mediaPathMappings();
  Future<void> saveMediaPathMapping({
    required String originKey,
    required String sourcePath,
    required String localPath,
  });
  Future<void> deleteMediaPathMapping({
    required String originKey,
    required String sourcePath,
  });

  /// Records a diagnostic (disputable or noop) for a journal row.
  Future<void> recordDiagnostic({
    required JournalEntry entry,
    required String projection,
    required JournalDiagnosticKind kind,
    required String stage,
    required String error,
    String? action,
  });

  Future<List<JournalDiagnostic>> listDiagnostics();

  /// Marks a journal row `disputable` so it is skipped on later pumps.
  Future<void> markDisputable(int journalId);

  Stream<int> watchLastEntryId();
  Future<List<JournalEntry>> entriesAfter(int fromId, {int? type});
  Future<List<JournalEntry>> all();

  /// Returns the local-origin journal entry with no source id at the
  /// given offset in the id-ordered list, or null when the offset is
  /// past the end. Used by the test harness for conflict injection so
  /// it does not have to load the whole journal.
  Future<JournalEntry?> localEntryAtOffset(int offset);
  Future<void> clearEntries();
  Future<void> clearAll();
  Future<int> deleteAnchored();
  Future<int> countAnchored();
  Future<void> markAnchored(int id);
  Future<int> countEntries();
  Future<int> lastEntryId();
  Future<void> reclaimSpace();
}

class DriftJournalRepository implements JournalRepository {
  static const _maxSequence = 0x7fffffffffffffff;

  final AppDb _db;
  final InstallationIdentityStore _identityStore;

  DriftJournalRepository(this._db, {InstallationIdentityStore? identityStore})
    : _identityStore =
          identityStore ?? const MethodChannelInstallationIdentityStore();

  Future<void>? _initialization;
  int? _localOriginId;
  String? _localOriginKey;

  @override
  Future<void> initialize() {
    final pending = _initialization;
    if (pending != null) return pending;
    final initialization = _initialize();
    _initialization = initialization;
    return initialization;
  }

  Future<void> _initialize() async {
    final localOrigins = await (_db.select(
      _db.journalOrigins,
    )..where((origin) => origin.isLocal.equals(true))).get();
    if (localOrigins.length > 1) {
      throw StateError('The database contains multiple local journal origins.');
    }

    final fingerprintKey = localOrigins.isEmpty
        ? await _identityStore.replaceOriginKey()
        : await _identityStore.getOrCreateOriginKey();
    final fingerprint = sha256.convert(fingerprintKey.codeUnits).toString();

    if (localOrigins.isEmpty) {
      final orphanCount = await _db
          .customSelect(
            'SELECT COUNT(*) AS count FROM journal j '
            'LEFT JOIN journal_origins o ON o.id = j.origin_id '
            'WHERE o.id IS NULL',
          )
          .getSingle()
          .then((row) => row.read<int>('count'));
      if (orphanCount > 0) {
        throw StateError(
          'Journal entries reference a missing origin registry row.',
        );
      }

      _localOriginId = await _db
          .into(_db.journalOrigins)
          .insert(
            JournalOriginsCompanion.insert(
              isLocal: const Value(true),
              identityFingerprint: Value(fingerprint),
            ),
          );
      _localOriginKey = fingerprintKey;
    } else {
      final localOrigin = localOrigins.single;
      if (localOrigin.identityFingerprint != null &&
          localOrigin.identityFingerprint != fingerprint) {
        throw StateError(
          'The protected journal identity does not match this database. '
          'Restore the database and identity together or create a new database.',
        );
      }
      if (localOrigin.originKey != null &&
          localOrigin.originKey != fingerprintKey) {
        throw StateError(
          'The local journal origin does not match its protected identity.',
        );
      }
      if (localOrigin.identityFingerprint == null) {
        await (_db.update(
          _db.journalOrigins,
        )..where((origin) => origin.id.equals(localOrigin.id))).write(
          JournalOriginsCompanion(identityFingerprint: Value(fingerprint)),
        );
      }
      _localOriginId = localOrigin.id;
      _localOriginKey = fingerprintKey;
    }

    await _repairSequenceCounter();
  }

  Future<void> _repairSequenceCounter() async {
    final originId = _localOriginId!;
    await _db.transaction(() async {
      final current = await (_db.select(
        _db.journalOrigins,
      )..where((origin) => origin.id.equals(originId))).getSingle();
      final maxRow = await _db
          .customSelect(
            'SELECT MAX(seq) AS max_seq FROM journal WHERE origin_id = ?',
            variables: [Variable<int>(originId)],
          )
          .getSingle();
      final maxSeq = maxRow.read<int?>('max_seq') ?? 0;
      if (maxSeq >= _maxSequence) {
        throw StateError('The local journal sequence is exhausted.');
      }
      final minimumNextSeq = maxSeq + 1;
      if (current.nextSeq < minimumNextSeq) {
        await (_db.update(_db.journalOrigins)
              ..where((origin) => origin.id.equals(originId)))
            .write(JournalOriginsCompanion(nextSeq: Value(minimumNextSeq)));
      }
    });
  }

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    await initialize();
    return _db.transaction(action);
  }

  @override
  Future<int> insert({
    required int type,
    required String body,
    int flags = 0,
    int? time,
  }) async {
    await initialize();
    final originId = _localOriginId!;
    return _db.transaction(() async {
      final allocation = await _db
          .customSelect(
            'UPDATE journal_origins SET next_seq = next_seq + 1 '
            'WHERE id = ? AND next_seq < ? '
            'RETURNING next_seq - 1 AS allocated_seq',
            variables: [
              Variable<int>(originId),
              const Variable<int>(_maxSequence),
            ],
          )
          .getSingleOrNull();
      if (allocation == null) {
        throw StateError('The local journal sequence is exhausted.');
      }
      final seq = allocation.read<int>('allocated_seq');
      // Respect an explicit historical timestamp supplied by replay
      // harnesses; fall back to wall-clock time for production callers.
      final timestamp = time ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return _db
          .into(_db.journal)
          .insert(
            JournalCompanion.insert(
              originId: Value(originId),
              seq: Value(seq),
              time: timestamp,
              flags: Value(flags),
              type: type,
              body: body,
            ),
          );
    });
  }

  @override
  Future<JournalImportResult> insertWithIdentity(JournalEntry entry) async {
    await initialize();
    final sourceId = entry.sourceId;
    if (entry.seq <= 0 || entry.seq >= _maxSequence) {
      throw ArgumentError('A journal entry has an invalid identity.');
    }
    if (sourceId != null && sourceId <= 0) {
      throw ArgumentError('A source journal ID must be positive.');
    }
    return _db.transaction(() async {
      final originId = await _originIdFor(entry.originKey);
      final existingRow = await _db
          .customSelect(
            'SELECT * FROM journal WHERE origin_id = ? AND seq = ?',
            variables: [Variable<int>(originId), Variable<int>(entry.seq)],
          )
          .getSingleOrNull();
      if (existingRow != null) {
        final existing = await _entryById(existingRow.read<int>('id'));
        if (existing.type == entry.type &&
            existing.time == entry.time &&
            existing.flags == entry.flags &&
            existing.body == entry.body) {
          if (sourceId != null) {
            await _attachSourceId(originId, existing.id, sourceId);
          }
          return JournalImportResult(
            status: JournalImportStatus.duplicate,
            existing: existing,
            incoming: entry,
          );
        }
        final conflictId = await _recordImportConflict(
          originId: originId,
          existing: existing,
          incoming: entry,
        );
        return JournalImportResult(
          status: JournalImportStatus.conflict,
          existing: existing,
          incoming: entry,
          conflictId: conflictId,
        );
      }

      if (sourceId != null) {
        final existingSource = await _db
            .customSelect(
              'SELECT id FROM journal WHERE origin_id = ? AND source_id = ?',
              variables: [Variable<int>(originId), Variable<int>(sourceId)],
            )
            .getSingleOrNull();
        if (existingSource != null) {
          throw StateError(
            'Source journal ID $sourceId is already mapped for '
            '${entry.originKey}.',
          );
        }
      }

      final id = await _db
          .into(_db.journal)
          .insert(
            JournalCompanion.insert(
              originId: Value(originId),
              seq: Value(entry.seq),
              sourceId: Value(sourceId),
              time: entry.time,
              flags: Value(entry.flags),
              type: entry.type,
              body: entry.body,
            ),
          );
      await _advanceOriginCounter(originId, entry.seq);
      final inserted = JournalEntry(
        id: id,
        originKey: entry.originKey,
        seq: entry.seq,
        sourceId: sourceId,
        time: entry.time,
        flags: entry.flags,
        type: entry.type,
        body: entry.body,
      );
      return JournalImportResult(
        status: JournalImportStatus.inserted,
        existing: null,
        incoming: inserted,
      );
    });
  }

  Future<int> _originIdFor(String originKey) async {
    if (originKey == _localOriginKey) return _localOriginId!;
    final existing = await (_db.select(
      _db.journalOrigins,
    )..where((origin) => origin.originKey.equals(originKey))).getSingleOrNull();
    if (existing != null) return existing.id;
    return _db
        .into(_db.journalOrigins)
        .insert(JournalOriginsCompanion(originKey: Value(originKey)));
  }

  Future<void> _attachSourceId(
    int originId,
    int journalId,
    int sourceId,
  ) async {
    if (sourceId == journalId) return;
    final mapped = await _db
        .customSelect(
          'SELECT id FROM journal WHERE origin_id = ? AND source_id = ?',
          variables: [Variable<int>(originId), Variable<int>(sourceId)],
        )
        .getSingleOrNull();
    if (mapped != null) {
      if (mapped.read<int>('id') != journalId) {
        throw StateError(
          'Source journal ID $sourceId is already mapped to another entry.',
        );
      }
      return;
    }
    await _db.customUpdate(
      'UPDATE journal SET source_id = ? WHERE id = ? AND source_id IS NULL',
      variables: [Variable<int>(sourceId), Variable<int>(journalId)],
      updates: {_db.journal},
    );
  }

  Future<int> _recordImportConflict({
    required int originId,
    required JournalEntry existing,
    required JournalEntry incoming,
  }) async {
    final candidateHash = sha256
        .convert(
          [
            incoming.sourceId ?? 0,
            incoming.time,
            incoming.flags,
            incoming.type,
            incoming.body,
          ].join('\n').codeUnits,
        )
        .toString();
    final createdAt = DateTime.now().millisecondsSinceEpoch;
    await _db.customInsert(
      'INSERT OR IGNORE INTO journal_import_conflicts '
      '(origin_id, seq, existing_journal_id, candidate_source_id, '
      'candidate_time, candidate_flags, candidate_type, candidate_body, '
      'candidate_hash, created_at, resolution, resolved_at, '
      'existing_body, existing_type, existing_time, existing_flags, '
      'existing_source_id) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, NULL, ?, ?, ?, ?, ?)',
      variables: [
        Variable<int>(originId),
        Variable<int>(incoming.seq),
        Variable<int>(existing.id),
        Variable<int>(incoming.sourceId ?? 0),
        Variable<int>(incoming.time),
        Variable<int>(incoming.flags),
        Variable<int>(incoming.type),
        Variable<String>(incoming.body),
        Variable<String>(candidateHash),
        Variable<int>(createdAt),
        Variable<String>(existing.body),
        Variable<int>(existing.type),
        Variable<int>(existing.time),
        Variable<int>(existing.flags),
        // Null source_id is stored as 0 (sentinel); source ids are
        // positive when meaningful, so 0 reads back as null.
        Variable<int>(existing.sourceId ?? 0),
      ],
      updates: {_db.journalImportConflicts},
    );
    final conflict =
        await (_db.select(_db.journalImportConflicts)..where(
              (row) =>
                  row.originId.equals(originId) &
                  row.seq.equals(incoming.seq) &
                  row.candidateHash.equals(candidateHash),
            ))
            .getSingle();
    return conflict.id;
  }

  @override
  Future<List<JournalImportConflict>> unresolvedImportConflicts() async {
    await initialize();
    final rows = await _db
        .customSelect(
          'SELECT c.*, o.origin_key, o.is_local '
          'FROM journal_import_conflicts c '
          'JOIN journal_origins o ON o.id = c.origin_id '
          'WHERE c.resolved_at IS NULL ORDER BY c.created_at, c.id',
        )
        .get();
    final conflicts = <JournalImportConflict>[];
    for (final row in rows) {
      final originKey = row.read<bool>('is_local')
          ? _localOriginKey
          : row.read<String?>('origin_key');
      if (originKey == null) {
        throw StateError('An import conflict has no journal origin key.');
      }
      final existing = await _existingFromConflictRow(row, originKey);
      conflicts.add(
        JournalImportConflict(
          id: row.read<int>('id'),
          existing: existing,
          incoming: JournalEntry(
            id: row.read<int>('candidate_source_id'),
            originKey: originKey,
            seq: existing.seq,
            sourceId: row.read<int>('candidate_source_id'),
            time: row.read<int>('candidate_time'),
            flags: row.read<int>('candidate_flags'),
            type: row.read<int>('candidate_type'),
            body: row.read<String>('candidate_body'),
          ),
          createdAt: row.read<int>('created_at'),
          resolution: row.read<String?>('resolution'),
        ),
      );
    }
    return conflicts;
  }

  Future<JournalEntry> _existingFromConflictRow(
    QueryRow row,
    String originKey,
  ) async {
    final body = row.readNullable<String>('existing_body');
    if (body != null) {
      final existingSourceId = row.readNullable<int>('existing_source_id');
      return JournalEntry(
        id: row.read<int>('existing_journal_id'),
        originKey: originKey,
        seq: row.read<int>('seq'),
        sourceId: (existingSourceId == null || existingSourceId == 0)
            ? null
            : existingSourceId,
        time: row.readNullable<int>('existing_time') ?? 0,
        flags: row.readNullable<int>('existing_flags') ?? 0,
        type: row.readNullable<int>('existing_type') ?? 0,
        body: body,
      );
    }
    // Fallback for conflicts created before v7: read the journal row.
    final journalId = row.read<int>('existing_journal_id');
    try {
      return await _entryById(journalId);
    } catch (_) {
      // The journal row is gone; synthesize a placeholder from what is left.
      return JournalEntry(
        id: journalId,
        originKey: originKey,
        seq: row.read<int>('seq'),
        sourceId: null,
        time: 0,
        flags: 0,
        type: 0,
        body: '{}',
      );
    }
  }

  @override
  Future<void> resolveImportConflict(
    int id,
    String resolution, {
    String? mergedBody,
    String? resolvedBy,
  }) async {
    const resolutions = {'keep_existing', 'choose_new', 'merge', 'dead_letter'};
    if (!resolutions.contains(resolution)) {
      throw ArgumentError.value(resolution, 'resolution');
    }
    await initialize();
    await _db.transaction(() async {
      final conflict = (await unresolvedImportConflicts()).where(
        (item) => item.id == id,
      );
      if (conflict.isEmpty) {
        throw StateError('The import conflict is missing or already resolved.');
      }
      final item = conflict.single;
      final String? chosenBody;
      final int chosenType;
      final int chosenTime;
      final int chosenFlags;
      final int? chosenSourceId;
      if (resolution == 'choose_new') {
        chosenBody = item.incoming.body;
        chosenType = item.incoming.type;
        chosenTime = item.incoming.time;
        chosenFlags = item.incoming.flags;
        chosenSourceId = item.incoming.sourceId;
      } else if (resolution == 'merge') {
        final body = mergedBody;
        if (body == null) {
          throw ArgumentError('A merged body is required for this resolution.');
        }
        final decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic>) {
          throw const FormatException('Merged journal body must be an object.');
        }
        chosenBody = body;
        chosenType = item.existing.type;
        chosenTime = item.incoming.time;
        chosenFlags = item.incoming.flags;
        chosenSourceId = item.incoming.sourceId;
      } else {
        chosenBody = item.existing.body;
        chosenType = item.existing.type;
        chosenTime = item.existing.time;
        chosenFlags = item.existing.flags;
        chosenSourceId = item.existing.sourceId;
      }
      final bodyMap = <String, dynamic>{
        'action': 'resolve_import_conflict',
        'resolution': resolution,
        'origin_key': item.existing.originKey,
        'seq': item.existing.seq,
        if (resolution != 'dead_letter') ...{
          'source_id': chosenSourceId,
          'time': chosenTime,
          'flags': chosenFlags,
          'type': chosenType,
          'body': chosenBody,
        },
        if (resolvedBy != null) 'resolved_by': resolvedBy,
      };
      // Resolution records are marked correction so the UI can show them.
      await insert(
        type: JournalType.importResolution,
        body: jsonEncode(bodyMap),
        flags: JournalFlag.correction,
      );
      final int affected;
      if (resolution == 'dead_letter') {
        affected = await _db.customUpdate(
          'UPDATE journal_import_conflicts SET resolution = ?, '
          'resolved_at = NULL '
          'WHERE id = ? AND resolved_at IS NULL',
          variables: [Variable<String>(resolution), Variable<int>(id)],
          updates: {_db.journalImportConflicts},
        );
      } else {
        final resolvedAt = DateTime.now().millisecondsSinceEpoch;
        affected = await _db.customUpdate(
          'UPDATE journal_import_conflicts SET resolution = ?, '
          'resolved_at = ? '
          'WHERE id = ? AND resolved_at IS NULL',
          variables: [
            Variable<String>(resolution),
            Variable<int>(resolvedAt),
            Variable<int>(id),
          ],
          updates: {_db.journalImportConflicts},
        );
      }
      if (affected != 1) {
        throw StateError('The import conflict is missing or already resolved.');
      }
    });
  }

  Future<void> _advanceOriginCounter(int originId, int seq) async {
    final origin = await (_db.select(
      _db.journalOrigins,
    )..where((row) => row.id.equals(originId))).getSingle();
    if (origin.isLocal && origin.nextSeq <= seq) {
      if (seq >= _maxSequence) {
        throw StateError('The local journal sequence is exhausted.');
      }
      await (_db.update(_db.journalOrigins)
            ..where((row) => row.id.equals(originId)))
          .write(JournalOriginsCompanion(nextSeq: Value(seq + 1)));
    }
  }

  Future<JournalEntry> _entryById(int id) async {
    final result = await (_db.select(
      _db.journal,
    )..where((entry) => entry.id.equals(id))).getSingle();
    final origins = await (_db.select(
      _db.journalOrigins,
    )..where((origin) => origin.id.equals(result.originId))).getSingle();
    final key = origins.isLocal ? _localOriginKey : origins.originKey;
    if (key == null) throw StateError('A journal origin has no external key.');
    return JournalEntry(
      id: result.id,
      originKey: key,
      seq: result.seq,
      sourceId: result.sourceId,
      time: result.time,
      flags: result.flags,
      type: result.type,
      body: result.body,
    );
  }

  @override
  Future<Map<String, Map<int, int>>> sourceIdMappings() async {
    await initialize();
    final rows = await _db
        .customSelect(
          'SELECT j.id, j.source_id, o.origin_key, o.is_local '
          'FROM journal j JOIN journal_origins o ON o.id = j.origin_id '
          'WHERE j.source_id IS NOT NULL',
        )
        .get();
    final mappings = <String, Map<int, int>>{};
    for (final row in rows) {
      final key = row.read<bool>('is_local')
          ? _localOriginKey
          : row.read<String?>('origin_key');
      if (key == null) throw StateError('A source ID has no journal origin.');
      mappings
          .putIfAbsent(key, () => {})
          .putIfAbsent(row.read<int>('source_id'), () => row.read<int>('id'));
    }
    return mappings;
  }

  @override
  Future<Map<String, Map<String, String>>> mediaPathMappings() async {
    await initialize();
    final rows = await _db
        .customSelect(
          'SELECT m.source_path, m.local_path, o.origin_key, o.is_local '
          'FROM journal_media_mappings m '
          'JOIN journal_origins o ON o.id = m.origin_id',
        )
        .get();
    final mappings = <String, Map<String, String>>{};
    for (final row in rows) {
      final key = row.read<bool>('is_local')
          ? _localOriginKey
          : row.read<String?>('origin_key');
      if (key == null) throw StateError('A media mapping has no origin key.');
      mappings.putIfAbsent(key, () => {})[row.read<String>('source_path')] = row
          .read<String>('local_path');
    }
    return mappings;
  }

  @override
  Future<void> saveMediaPathMapping({
    required String originKey,
    required String sourcePath,
    required String localPath,
  }) async {
    await initialize();
    final originId = await _originIdFor(originKey);
    await _db
        .into(_db.journalMediaMappings)
        .insertOnConflictUpdate(
          JournalMediaMappingsCompanion.insert(
            originId: originId,
            sourcePath: sourcePath,
            localPath: localPath,
          ),
        );
  }

  @override
  Future<void> deleteMediaPathMapping({
    required String originKey,
    required String sourcePath,
  }) async {
    await initialize();
    // Deleting must not create an origin row, so resolve it without
    // _originIdFor's insert-on-miss behavior.
    final originId = originKey == _localOriginKey
        ? _localOriginId
        : await (_db.select(_db.journalOrigins)
                ..where((origin) => origin.originKey.equals(originKey)))
              .getSingleOrNull()
              .then((origin) => origin?.id);
    if (originId == null) return;
    await (_db.delete(_db.journalMediaMappings)..where(
          (row) =>
              row.originId.equals(originId) & row.sourcePath.equals(sourcePath),
        ))
        .go();
  }

  @override
  Future<void> recordDiagnostic({
    required JournalEntry entry,
    required String projection,
    required JournalDiagnosticKind kind,
    required String stage,
    required String error,
    String? action,
  }) async {
    await initialize();
    final originId = entry.originKey == _localOriginKey
        ? _localOriginId
        : await (_db.select(_db.journalOrigins)
                ..where((origin) => origin.originKey.equals(entry.originKey)))
              .getSingleOrNull()
              .then((origin) => origin?.id);
    if (originId == null) {
      throw StateError(
        'The diagnostic journal entry has no registered origin.',
      );
    }
    final message = error;
    final persistedMessage = message.length <= 2048
        ? message
        : message.substring(0, 2048);
    final failedAt = DateTime.now().millisecondsSinceEpoch;
    await _db.customInsert(
      'INSERT INTO journal_dead_letters '
      '(origin_id, seq, source_journal_id, projection, kind, action, '
      'stage, error, failed_at, attempts) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1) '
      'ON CONFLICT(origin_id, seq, projection) DO UPDATE SET '
      'source_journal_id = excluded.source_journal_id, '
      'kind = excluded.kind, action = excluded.action, '
      'stage = excluded.stage, '
      'error = excluded.error, failed_at = excluded.failed_at, '
      'attempts = journal_dead_letters.attempts + 1',
      variables: [
        Variable<int>(originId),
        Variable<int>(entry.seq),
        Variable<int>(entry.id),
        Variable<String>(projection),
        Variable<String>(kind.name),
        // Null action (disputable records have none) is stored as an
        // empty string; the read side treats an empty action as absent.
        Variable<String>(action ?? ''),
        Variable<String>(stage),
        Variable<String>(persistedMessage),
        Variable<int>(failedAt),
      ],
      updates: {_db.journalDeadLetters},
    );
  }

  @override
  Future<List<JournalDiagnostic>> listDiagnostics() async {
    await initialize();
    final rows = await _db
        .customSelect(
          'SELECT d.id, d.source_journal_id, d.origin_id, d.seq, d.projection, '
          'd.kind, d.action, d.stage, d.error, d.failed_at, d.attempts, '
          'o.origin_key, o.is_local, '
          'COALESCE(j.type, 0) AS source_type, '
          "COALESCE(j.body, '{}') AS source_body, "
          'COALESCE(j.flags, 0) AS source_flags '
          'FROM journal_dead_letters d '
          'JOIN journal_origins o ON o.id = d.origin_id '
          'LEFT JOIN journal j ON j.id = d.source_journal_id '
          'ORDER BY d.source_journal_id, d.id',
        )
        .get();
    return rows.map((row) {
      final isLocal = row.read<bool>('is_local');
      final originKey = isLocal
          ? _localOriginKey
          : row.read<String?>('origin_key');
      if (originKey == null) {
        throw StateError('A diagnostic has no origin key.');
      }
      final seq = row.read<int>('seq');
      final kindName = row.read<String>('kind');
      final kind = kindName == 'noop'
          ? JournalDiagnosticKind.noop
          : JournalDiagnosticKind.disputable;
      return JournalDiagnostic(
        id: row.read<int>('id'),
        sourceJournalId: row.read<int>('source_journal_id'),
        sourceKey: '$originKey.${seq.toString().padLeft(20, '0')}',
        projection: row.read<String>('projection'),
        kind: kind,
        stage: row.read<String>('stage'),
        error: row.read<String>('error'),
        failedAt: row.read<int>('failed_at'),
        attempts: row.read<int>('attempts'),
        type: row.read<int>('source_type'),
        body: row.read<String>('source_body'),
        action: row.readNullable<String>('action') ?? '',
        flags: row.read<int>('source_flags'),
      );
    }).toList();
  }

  @override
  Future<void> markDisputable(int journalId) async {
    await initialize();
    await _db.customUpdate(
      'UPDATE journal SET flags = flags | ?1 '
      'WHERE id = ?2 AND (flags & ?1) = 0',
      variables: [
        const Variable<int>(JournalFlag.disputable),
        Variable<int>(journalId),
      ],
      updates: {_db.journal},
    );
  }

  @override
  Stream<int> watchLastEntryId() {
    final lastId = _db.journal.id.max();
    return (_db.selectOnly(_db.journal)..addColumns([lastId]))
        .watchSingle()
        .map((row) => row.read(lastId) ?? 0)
        .distinct();
  }

  @override
  Future<List<JournalEntry>> entriesAfter(int fromId, {int? type}) async {
    await initialize();
    final condition = type == null
        ? _db.journal.id.isBiggerThanValue(fromId)
        : _db.journal.id.isBiggerThanValue(fromId) &
              _db.journal.type.equals(type);
    final query = _db.select(_db.journal).join([
      innerJoin(
        _db.journalOrigins,
        _db.journalOrigins.id.equalsExp(_db.journal.originId),
      ),
    ])..where(condition);
    query.orderBy([OrderingTerm.asc(_db.journal.id)]);
    final rows = await query.get();
    return rows.map(_toEntry).toList();
  }

  @override
  Future<List<JournalEntry>> all() async {
    await initialize();
    final rows = await (_db.select(_db.journal).join([
      innerJoin(
        _db.journalOrigins,
        _db.journalOrigins.id.equalsExp(_db.journal.originId),
      ),
    ])..orderBy([OrderingTerm.asc(_db.journal.id)])).get();
    return rows.map(_toEntry).toList();
  }

  @override
  Future<JournalEntry?> localEntryAtOffset(int offset) async {
    await initialize();
    final query = _db.select(_db.journal).join([
      innerJoin(
        _db.journalOrigins,
        _db.journalOrigins.id.equalsExp(_db.journal.originId),
      ),
    ])
      ..where(
        _db.journal.sourceId.isNull() &
            _db.journalOrigins.isLocal.equals(true),
      )
      ..orderBy([OrderingTerm.asc(_db.journal.id)])
      ..limit(1, offset: offset);
    final rows = await query.get();
    return rows.isEmpty ? null : _toEntry(rows.first);
  }

  JournalEntry _toEntry(TypedResult row) {
    final entry = row.readTable(_db.journal);
    final origin = row.readTable(_db.journalOrigins);
    final originKey = origin.isLocal ? _localOriginKey : origin.originKey;
    if (originKey == null) {
      throw StateError('A journal origin is missing its external key.');
    }
    return JournalEntry(
      id: entry.id,
      originKey: originKey,
      seq: entry.seq,
      sourceId: entry.sourceId,
      time: entry.time,
      flags: entry.flags,
      type: entry.type,
      body: entry.body,
    );
  }

  @override
  Future<void> clearEntries() async {
    // Nothing blocks: disputed rows, noop records, and unresolved import
    // conflicts do not guard journal rows. Conflicts are self-sufficient
    // (they carry the existing body inline) and survive the wipe.
    await _db.delete(_db.journal).go();
  }

  @override
  Future<void> clearAll() async {
    await initialize();
    await _db.transaction(() async {
      await _db.delete(_db.journal).go();
      await _db.delete(_db.journalDeadLetters).go();
      await _db.delete(_db.journalImportConflicts).go();
    });
  }

  @override
  Future<int> deleteAnchored() {
    return _db.customUpdate(
      'DELETE FROM journal WHERE (flags & ?1) != 0',
      variables: [const Variable<int>(JournalFlag.anchored)],
      updates: {_db.journal},
    );
  }

  @override
  Future<int> countAnchored() async {
    final count = _db.journal.id.count();
    final query = _db.selectOnly(_db.journal)
      ..addColumns([count])
      ..where(
        _db.journal.flags
            .bitwiseAnd(const Constant(JournalFlag.anchored))
            .equals(JournalFlag.anchored),
      );
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  @override
  Future<void> markAnchored(int id) async {
    await _db.customUpdate(
      'UPDATE journal SET flags = flags | ?1 WHERE id = ?2 AND (flags & ?1) = 0',
      variables: [const Variable<int>(JournalFlag.anchored), Variable<int>(id)],
      updates: {_db.journal},
    );
  }

  @override
  Future<int> countEntries() async {
    final count = _db.journal.id.count();
    final query = _db.selectOnly(_db.journal)..addColumns([count]);
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  @override
  Future<int> lastEntryId() async {
    final rows =
        await (_db.select(_db.journal)
              ..orderBy([(table) => OrderingTerm.desc(table.id)])
              ..limit(1))
            .get();
    return rows.isEmpty ? 0 : rows.first.id;
  }

  @override
  Future<void> reclaimSpace() async {
    await _db.customSelect('PRAGMA wal_checkpoint(TRUNCATE)').get();
    await _db.customStatement('VACUUM');
    await _db.customStatement('PRAGMA optimize');
  }
}
