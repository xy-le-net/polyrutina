// test/features/export_import/application/dlo_archive_test.dart
// Unit tests for DloArchive.encode: the document carries the format
// name and version, serializes every field of each failure and each
// conflict, includes the event key of both the existing and incoming
// entries, and emits empty arrays when there is nothing to report.
// The disputed flag is deliberately *not* serialized (it is a source
// property, not a diagnostic field of the DLO entry); the tests pin
// this so a future change is visible.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/features/export_import/application/dlo_archive.dart';

/// One failure with a distinctive value in each field.
JournalProjectionFailure _failure({
  int sourceJournalId = 42,
  String sourceKey = 'origin-a.00000000000000000042',
  String projection = 'routine',
  String stage = 'apply',
  String error = 'boom',
  int failedAt = 1700000000,
  int attempts = 1,
  bool disputed = false,
}) => JournalProjectionFailure(
  sourceJournalId: sourceJournalId,
  sourceKey: sourceKey,
  projection: projection,
  stage: stage,
  error: error,
  failedAt: failedAt,
  attempts: attempts,
  disputed: disputed,
);

/// One entry with a distinctive value in each field.
JournalEntry _entry({
  int id = 7,
  String originKey = 'origin-a',
  int seq = 7,
  int? sourceId = 107,
  int time = 1000,
  int flags = 0,
  int type = 1,
  String body = '{"hello":"world"}',
}) => JournalEntry(
  id: id,
  originKey: originKey,
  seq: seq,
  sourceId: sourceId,
  time: time,
  flags: flags,
  type: type,
  body: body,
);

/// One conflict built from two entries.
JournalImportConflict _conflict({
  int id = 1,
  JournalEntry? existing,
  JournalEntry? incoming,
  int createdAt = 1700000000,
}) => JournalImportConflict(
  id: id,
  existing: existing ?? _entry(),
  incoming: incoming ?? _entry(body: '{"hello":"other"}'),
  createdAt: createdAt,
  resolution: null,
);

/// Decodes the encoded DLO document for assertion. Kept private so each
/// test reads on one line.
Map<String, dynamic> _decode(String text) =>
    jsonDecode(text) as Map<String, dynamic>;

void main() {
  group('document envelope', () {
    test('format and version are stable', () {
      final doc = _decode(
        DloArchive.encode(failures: const [], conflicts: const []),
      );
      expect(doc['format'], 'polyrutina-dlo');
      expect(doc['version'], DloArchive.version);
    });

    test('exported_at is a positive integer close to now', () {
      final before = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final doc = _decode(
        DloArchive.encode(failures: const [], conflicts: const []),
      );
      final after = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final exportedAt = doc['exported_at'] as int;
      expect(exportedAt, greaterThanOrEqualTo(before));
      expect(exportedAt, lessThanOrEqualTo(after));
    });

    test('empty lists produce empty arrays, not nulls', () {
      final doc = _decode(
        DloArchive.encode(failures: const [], conflicts: const []),
      );
      expect(doc['failures'], isA<List<dynamic>>());
      expect(doc['failures'], isEmpty);
      expect(doc['conflicts'], isA<List<dynamic>>());
      expect(doc['conflicts'], isEmpty);
    });

    test('the document is pretty-printed with a trailing structure', () {
      // Pretty-printed by JsonEncoder.withIndent('  '): contains newlines
      // and two-space indentation. This pins the human-readable shape.
      final text = DloArchive.encode(failures: const [], conflicts: const []);
      expect(text, contains('\n'));
      expect(text, contains('  '));
    });
  });

  group('failures', () {
    test('one failure copies every serialized field', () {
      final doc = _decode(
        DloArchive.encode(
          failures: [
            _failure(
              sourceJournalId: 42,
              sourceKey: 'origin-a.00000000000000000042',
              projection: 'routine',
              stage: 'apply',
              error: 'boom',
              failedAt: 1700000000,
              attempts: 3,
            ),
          ],
          conflicts: const [],
        ),
      );
      final failures = doc['failures'] as List<dynamic>;
      expect(failures, hasLength(1));
      final f = failures.single as Map<String, dynamic>;
      expect(f['source_journal_id'], 42);
      expect(f['source_key'], 'origin-a.00000000000000000042');
      expect(f['projection'], 'routine');
      expect(f['stage'], 'apply');
      expect(f['error'], 'boom');
      expect(f['failed_at'], 1700000000);
      expect(f['attempts'], 3);
    });

    test('the disputed flag is deliberately not serialized', () {
      // The DLO document is a diagnostic hand-off, not a classification
      // record; the source flag lives on the journal row. The encoder
      // therefore does not include 'disputed'.
      final doc = _decode(
        DloArchive.encode(
          failures: [_failure(disputed: true)],
          conflicts: const [],
        ),
      );
      final f =
          (doc['failures'] as List<dynamic>).single as Map<String, dynamic>;
      expect(f.containsKey('disputed'), isFalse);
    });

    test('several failures keep their order', () {
      final doc = _decode(
        DloArchive.encode(
          failures: [
            _failure(sourceJournalId: 10, projection: 'routine'),
            _failure(sourceJournalId: 20, projection: 'trace'),
            _failure(sourceJournalId: 30, projection: 'field'),
          ],
          conflicts: const [],
        ),
      );
      final failures = doc['failures'] as List<dynamic>;
      expect(failures, hasLength(3));
      final projections = failures
          .map((f) => (f as Map<String, dynamic>)['projection'])
          .toList();
      expect(projections, ['routine', 'trace', 'field']);
    });
  });

  group('conflicts', () {
    test('one conflict copies every serialized field from both sides', () {
      final doc = _decode(
        DloArchive.encode(
          failures: const [],
          conflicts: [
            _conflict(
              id: 99,
              existing: _entry(
                id: 7,
                originKey: 'origin-a',
                seq: 7,
                sourceId: 107,
                time: 1000,
                flags: 3,
                type: 1,
                body: '{"hello":"world"}',
              ),
              incoming: _entry(
                id: 7,
                originKey: 'origin-a',
                seq: 7,
                sourceId: 107,
                time: 1001,
                flags: 0,
                type: 1,
                body: '{"hello":"other"}',
              ),
              createdAt: 1700000000,
            ),
          ],
        ),
      );
      final conflicts = doc['conflicts'] as List<dynamic>;
      expect(conflicts, hasLength(1));
      final c = conflicts.single as Map<String, dynamic>;
      expect(c['id'], 99);
      expect(c['existing_key'], 'origin-a.00000000000000000007');
      expect(c['existing_source_id'], 107);
      expect(c['existing_time'], 1000);
      expect(c['existing_flags'], 3);
      expect(c['existing_type'], 1);
      expect(c['existing_body'], '{"hello":"world"}');
      expect(c['incoming_key'], 'origin-a.00000000000000000007');
      expect(c['incoming_source_id'], 107);
      expect(c['incoming_time'], 1001);
      expect(c['incoming_flags'], 0);
      expect(c['incoming_type'], 1);
      expect(c['incoming_body'], '{"hello":"other"}');
      expect(c['created_at'], 1700000000);
    });

    test('the resolution field is not present in the DLO encoding', () {
      // Resolution is a local action state; the DLO reports what was
      // observed, not what was decided.
      final doc = _decode(
        DloArchive.encode(failures: const [], conflicts: [_conflict()]),
      );
      final c =
          (doc['conflicts'] as List<dynamic>).single as Map<String, dynamic>;
      expect(c.containsKey('resolution'), isFalse);
    });

    test('several conflicts keep their order', () {
      final doc = _decode(
        DloArchive.encode(
          failures: const [],
          conflicts: [_conflict(id: 1), _conflict(id: 2), _conflict(id: 3)],
        ),
      );
      final conflicts = doc['conflicts'] as List<dynamic>;
      expect(conflicts, hasLength(3));
      final ids = conflicts
          .map((c) => (c as Map<String, dynamic>)['id'])
          .toList();
      expect(ids, [1, 2, 3]);
    });
  });

  group('mixed payload', () {
    test('failures and conflicts are emitted side by side', () {
      final doc = _decode(
        DloArchive.encode(
          failures: [_failure(projection: 'routine')],
          conflicts: [_conflict()],
        ),
      );
      expect((doc['failures'] as List<dynamic>), hasLength(1));
      expect((doc['conflicts'] as List<dynamic>), hasLength(1));
    });
  });
}
