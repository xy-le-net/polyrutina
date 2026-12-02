import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_types.dart';

void main() {
  test(
    'does not project journal entries rolled back by a transaction',
    () async {
      final db = AppDb.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final journal = JournalLayer(DriftJournalRepository(db));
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
}
