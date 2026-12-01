import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/journal_repository.dart';

void main() {
  test('watches the last journal ID and emits appended entries', () async {
    final db = AppDb.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftJournalRepository(db);

    expect(await repository.watchLastEntryId().first, 0);

    final nextId = repository
        .watchLastEntryId()
        .firstWhere((id) => id > 0)
        .timeout(const Duration(seconds: 2));
    final insertedId = await repository.insert(type: 1, body: '{}');

    expect(await nextId, insertedId);
  });
}
