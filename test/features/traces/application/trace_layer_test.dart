import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/traces/application/trace_repository.dart';
import '../../../support/memory_journal_repository.dart';

void main() {
  test('replays trace entries when the cache is missing', () async {
    final journalRepository = MemoryJournalRepository();
    await journalRepository.insert(
      type: JournalType.trace,
      body: jsonEncode({
        'kind': TraceKind.text,
        'slot': 'note',
        'text': 'Restored',
        'parents': [42],
      }),
    );
    final journal = JournalLayer(journalRepository);
    final layer = TraceLayer(_MissingTraceRepository());
    addTearDown(journal.dispose);
    addTearDown(layer.dispose);

    await layer.init(journal);

    expect(layer.traces.values.single.text, 'Restored');
    expect(layer.traces.values.single.parents, [42]);
  });

  test(
    'ignores a correction for a missing target and continues replay',
    () async {
      final journalRepository = MemoryJournalRepository();
      await journalRepository.insert(
        type: JournalType.trace,
        flags: JournalFlag.correction,
        body: jsonEncode({
          'target': 999,
          'kind': TraceKind.text,
          'text': 'Orphan correction',
        }),
      );
      await journalRepository.insert(
        type: JournalType.trace,
        body: jsonEncode({
          'kind': TraceKind.text,
          'slot': 'note',
          'text': 'Valid entry',
        }),
      );
      final journal = JournalLayer(journalRepository);
      final layer = TraceLayer(_MissingTraceRepository());
      addTearDown(journal.dispose);
      addTearDown(layer.dispose);

      await layer.init(journal);

      expect(layer.traces.values.single.text, 'Valid entry');
    },
  );

  test(
    'attaching media creates text trace and preserves the attached file',
    () async {
      final journalRepository = MemoryJournalRepository();
      final journal = JournalLayer(journalRepository);
      final layer = TraceLayer(_MissingTraceRepository());
      addTearDown(journal.dispose);
      addTearDown(layer.dispose);

      await layer.init(journal);
      await layer.attachFile(
        journal,
        objectId: 42,
        slot: 'prep',
        file: TraceFile(
          kind: MediaKind.photo,
          path: '/media/photo.jpg',
          name: 'photo.jpg',
        ),
      );

      final trace = layer.findFirstByKindSlot(42, TraceKind.text, 'prep');
      expect(trace, isNotNull);
      expect(trace!.files.single.kind, MediaKind.photo);
      expect(trace.files.single.path, '/media/photo.jpg');
    },
  );

  test(
    'removing the final media deletes an empty text trace but keeps its note',
    () async {
      final journal = JournalLayer(MemoryJournalRepository());
      final layer = TraceLayer(_MissingTraceRepository());
      addTearDown(journal.dispose);
      addTearDown(layer.dispose);

      await layer.init(journal);
      var notifications = 0;
      layer.addListener(() => notifications++);
      await layer.attachFile(
        journal,
        objectId: 42,
        slot: 'prep',
        file: TraceFile(
          kind: MediaKind.photo,
          path: '/media/photo.jpg',
          name: 'photo.jpg',
        ),
      );
      final emptyTrace = layer.findFirstByKindSlot(42, TraceKind.text, 'prep')!;
      final beforeRemoval = notifications;

      await layer.removeFile(journal, emptyTrace.id, 0);

      expect(emptyTrace.deleted, isTrue);
      expect(layer.attachedTo(42), isEmpty);
      expect(notifications, greaterThan(beforeRemoval));

      final noteId = await layer.createText(
        journal,
        slot: 'prep',
        text: 'Keep this note',
        parents: [42],
      );
      await layer.attachFile(
        journal,
        objectId: 42,
        slot: 'prep',
        file: TraceFile(
          kind: MediaKind.photo,
          path: '/media/another.jpg',
          name: 'another.jpg',
        ),
      );
      await layer.removeFile(journal, noteId, 0);

      expect(layer.find(noteId)!.deleted, isFalse);
      expect(layer.find(noteId)!.text, 'Keep this note');
      expect(layer.find(noteId)!.files, isEmpty);
    },
  );

  test('copies routine traces and links non-editable traces', () async {
    final journal = JournalLayer(MemoryJournalRepository());
    final layer = TraceLayer(_MissingTraceRepository());
    addTearDown(journal.dispose);
    addTearDown(layer.dispose);

    await layer.init(journal);
    const sourceId = 42;
    const targetId = 43;
    final noteId = await layer.createText(
      journal,
      slot: 'note',
      text: 'Source note',
      parents: [sourceId],
    );
    await layer.attachFile(
      journal,
      objectId: sourceId,
      slot: 'note',
      file: TraceFile(
        kind: MediaKind.photo,
        path: '/media/photo.jpg',
        name: 'photo.jpg',
      ),
    );
    final checklistId = await layer.createChecklist(
      journal,
      slot: 'note',
      items: ['First', 'Second'],
      parents: [sourceId],
    );
    await layer.updateItems(journal, checklistId, [
      TraceItem(text: 'First', done: true),
      TraceItem(text: 'Second'),
    ]);
    final linkedId = await journal.log(
      type: JournalType.trace,
      body: jsonEncode({
        'kind': 'immutable',
        'slot': 'prep',
        'parents': [sourceId],
      }),
    );
    await journal.pump();

    await layer.copyForParent(
      journal,
      sourceId: sourceId,
      targetId: targetId,
      slots: const ['note', 'prep'],
    );

    final copiedNote = layer.findFirstByKindSlot(
      targetId,
      TraceKind.text,
      'note',
    )!;
    final copiedChecklist = layer.findFirstByKindSlot(
      targetId,
      TraceKind.checklist,
      'note',
    )!;
    expect(copiedNote.id, isNot(noteId));
    expect(copiedNote.text, 'Source note');
    expect(copiedNote.files.single.path, '/media/photo.jpg');
    expect(copiedChecklist.id, isNot(checklistId));
    expect(copiedChecklist.items.map((item) => item.text), ['First', 'Second']);
    expect(copiedChecklist.items.every((item) => !item.done), isTrue);
    expect(layer.find(linkedId)!.parents, [sourceId, targetId]);
  });

  test('attachedToField index follows field-link updates', () async {
    final journal = JournalLayer(MemoryJournalRepository());
    final layer = TraceLayer(_MissingTraceRepository());
    addTearDown(journal.dispose);
    addTearDown(layer.dispose);

    await layer.init(journal);
    final traceId = await layer.createText(
      journal,
      fieldParents: [7],
      text: 'Field note',
    );
    expect(layer.attachedToField(7).map((trace) => trace.id), [traceId]);
    expect(layer.traceCountForField(7), 1);

    await layer.detachFromField(journal, traceId, 7);
    expect(layer.attachedToField(7), isEmpty);

    await layer.attachToField(journal, traceId, 9);
    expect(layer.attachedToField(9).map((trace) => trace.id), [traceId]);
  });
}

class _MissingTraceRepository implements TraceRepository {
  @override
  Future<TraceCache> load() async =>
      const TraceCache.empty(needsJournalReplay: true);

  @override
  Future<void> save({
    required List<Trace> traces,
    required int lastJournalId,
  }) async {}
}
