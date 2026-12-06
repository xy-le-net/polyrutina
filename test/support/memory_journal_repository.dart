import 'dart:convert';

import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';

class MemoryJournalRepository implements JournalRepository {
  static const _originKey = '00000000-0000-4000-8000-000000000001';

  final List<JournalEntry> _entries = [];
  final Map<String, JournalProjectionFailure> _failures = {};
  final List<JournalImportConflict> _importConflicts = [];
  final Map<String, Map<String, String>> _mediaPaths = {};
  int _nextSeq = 1;

  @override
  Future<void> initialize() async {}

  @override
  Future<T> transaction<T>(Future<T> Function() action) => action();

  @override
  Future<int> insert({
    required int type,
    required String body,
    int flags = 0,
    int? time,
  }) async {
    final id = _entries.isEmpty ? 1 : _entries.last.id + 1;
    final seq = _nextSeq++;
    _entries.add(
      JournalEntry(
        id: id,
        originKey: _originKey,
        seq: seq,
        time: time ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
        flags: flags,
        type: type,
        body: body,
      ),
    );
    return id;
  }

  @override
  Future<JournalImportResult> insertImported(JournalEntry entry) async {
    final duplicate = _entries.where((existing) => existing.key == entry.key);
    if (duplicate.isNotEmpty) {
      final existing = duplicate.single;
      final same =
          existing.type == entry.type &&
          existing.time == entry.time &&
          existing.flags == entry.flags &&
          existing.body == entry.body;
      if (!same) {
        final conflict = JournalImportConflict(
          id: _importConflicts.length + 1,
          existing: existing,
          incoming: entry,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          resolution: null,
        );
        _importConflicts.add(conflict);
        return JournalImportResult(
          status: JournalImportStatus.conflict,
          existing: existing,
          incoming: entry,
          conflictId: conflict.id,
        );
      }
      return JournalImportResult(
        status: JournalImportStatus.duplicate,
        existing: existing,
        incoming: entry,
      );
    }

    final sourceId = entry.sourceId;
    if (sourceId == null || sourceId <= 0 || entry.seq <= 0) {
      throw ArgumentError('An imported journal entry has an invalid identity.');
    }
    final localId = _entries.isEmpty ? 1 : _entries.last.id + 1;
    final inserted = JournalEntry(
      id: localId,
      originKey: entry.originKey,
      seq: entry.seq,
      sourceId: sourceId,
      time: entry.time,
      flags: entry.flags,
      type: entry.type,
      body: entry.body,
    );
    _entries.add(inserted);
    if (entry.originKey == _originKey && _nextSeq <= entry.seq) {
      _nextSeq = entry.seq + 1;
    }
    return JournalImportResult(
      status: JournalImportStatus.inserted,
      existing: null,
      incoming: inserted,
    );
  }

  @override
  Future<Map<String, Map<int, int>>> sourceIdMappings() async {
    final mappings = <String, Map<int, int>>{};
    for (final entry in _entries) {
      final sourceId = entry.sourceId;
      if (sourceId != null) {
        mappings.putIfAbsent(entry.originKey, () => {})[sourceId] = entry.id;
      }
    }
    return mappings;
  }

  @override
  Future<Map<String, Map<String, String>>> mediaPathMappings() async => {
    for (final entry in _mediaPaths.entries)
      entry.key: Map<String, String>.of(entry.value),
  };

  @override
  Future<void> saveMediaPathMapping({
    required String originKey,
    required String sourcePath,
    required String localPath,
  }) async {
    _mediaPaths.putIfAbsent(originKey, () => {})[sourcePath] = localPath;
  }

  @override
  Future<List<JournalImportConflict>> unresolvedImportConflicts() async =>
      _importConflicts
          .where(
            (conflict) =>
                conflict.resolution == null ||
                conflict.resolution == 'dead_letter',
          )
          .toList();

  @override
  Future<void> resolveImportConflict(
    int id,
    String resolution, {
    String? mergedBody,
  }) async {
    final index = _importConflicts.indexWhere((conflict) => conflict.id == id);
    if (index < 0) throw StateError('The import conflict does not exist.');
    final conflict = _importConflicts[index];
    final chosen = resolution == 'choose_new'
        ? conflict.incoming
        : conflict.existing;
    final body = resolution == 'merge' ? mergedBody : chosen.body;
    if (resolution == 'merge' && body == null) {
      throw ArgumentError('A merged body is required for this resolution.');
    }
    final resolutionBody = <String, Object?>{
      'action': 'resolve_import_conflict',
      'resolution': resolution,
      'origin_key': conflict.existing.originKey,
      'seq': conflict.existing.seq,
      if (resolution != 'dead_letter') ...{
        'source_id': chosen.sourceId,
        'time': chosen.time,
        'flags': chosen.flags,
        'type': chosen.type,
        'body': body,
      },
    };
    final eventId = _entries.isEmpty ? 1 : _entries.last.id + 1;
    _entries.add(
      JournalEntry(
        id: eventId,
        originKey: _originKey,
        seq: _nextSeq++,
        time: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        flags: 0,
        type: JournalType.importResolution,
        body: jsonEncode(resolutionBody),
      ),
    );
    _importConflicts[index] = JournalImportConflict(
      id: conflict.id,
      existing: conflict.existing,
      incoming: conflict.incoming,
      createdAt: conflict.createdAt,
      resolution: resolution,
    );
  }

  @override
  Future<void> recordProjectionFailure({
    required JournalEntry entry,
    required String projection,
    required Object error,
  }) async {
    _failures[projection] = JournalProjectionFailure(
      sourceJournalId: entry.id,
      sourceKey: entry.key,
      projection: projection,
      stage: 'apply',
      error: '$error',
      failedAt: DateTime.now().millisecondsSinceEpoch,
      attempts: 1,
    );
  }

  @override
  Future<List<JournalProjectionFailure>> unresolvedProjectionFailures() async =>
      _failures.values.toList();

  @override
  Future<void> markProjectionHealthy(String projection) async {
    _failures.remove(projection);
  }

  @override
  Stream<int> watchLastEntryId() =>
      Stream.value(_entries.isEmpty ? 0 : _entries.last.id);

  @override
  Future<List<JournalEntry>> entriesAfter(int fromId, {int? type}) async =>
      _entries
          .where(
            (entry) =>
                entry.id > fromId && (type == null || entry.type == type),
          )
          .toList();

  @override
  Future<List<JournalEntry>> all() async => List.of(_entries);

  @override
  Future<void> clearEntries() async {
    if (_importConflicts.isNotEmpty) {
      throw StateError('Cannot compact while import conflicts are retained.');
    }
    _entries.clear();
  }

  @override
  Future<void> clearAll() async {
    _entries.clear();
    _failures.clear();
    _importConflicts.clear();
  }

  @override
  Future<int> deleteSynced() async {
    final before = _entries.length;
    _entries.removeWhere(
      (entry) =>
          (entry.flags & JournalFlag.synced) != 0 &&
          !_importConflicts.any((conflict) => conflict.existing.id == entry.id),
    );
    return before - _entries.length;
  }

  @override
  Future<int> countSynced() async =>
      _entries.where((entry) => (entry.flags & JournalFlag.synced) != 0).length;

  @override
  Future<void> markSynced(int id) async {
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index < 0) return;
    final entry = _entries[index];
    _entries[index] = JournalEntry(
      id: entry.id,
      originKey: entry.originKey,
      seq: entry.seq,
      sourceId: entry.sourceId,
      time: entry.time,
      flags: entry.flags | JournalFlag.synced,
      type: entry.type,
      body: entry.body,
    );
  }

  @override
  Future<int> countEntries() async => _entries.length;

  @override
  Future<int> lastEntryId() async => _entries.isEmpty ? 0 : _entries.last.id;

  @override
  Future<void> reclaimSpace() async {}
}
