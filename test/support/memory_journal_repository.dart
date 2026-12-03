import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';

class MemoryJournalRepository implements JournalRepository {
  static const _originKey = '00000000-0000-4000-8000-000000000001';

  final List<JournalEntry> _entries = [];
  final Map<String, JournalProjectionFailure> _failures = {};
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
  }) async {
    final id = _entries.isEmpty ? 1 : _entries.last.id + 1;
    final seq = _nextSeq++;
    _entries.add(
      JournalEntry(
        id: id,
        originKey: _originKey,
        seq: seq,
        time: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        flags: flags,
        type: type,
        body: body,
      ),
    );
    return id;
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
    _entries.clear();
  }

  @override
  Future<void> clearAll() async {
    _entries.clear();
    _failures.clear();
  }

  @override
  Future<int> deleteSynced() async {
    final before = _entries.length;
    _entries.removeWhere((entry) => (entry.flags & JournalFlag.synced) != 0);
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
