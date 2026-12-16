// test/features/export_import/application/journal_compactor_test.dart
// Integration tests for JournalCompactor.compact with real layers over
// an in-memory SQLite database. Compaction rebuilds the journal from
// projections: routine snapshots, field topology (in two passes so
// parent ordering does not matter), trace content and links, and all
// series months. Verifies routine names and block accumulators survive,
// field parents survive, trace text and file references survive, series
// months survive, the sequence counter does not reuse values, and the
// pass refuses while an unresolved non-disputable failure or an
// unresolved import conflict exists.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/installation_identity_store.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/journal_compactor.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/fields/data/json_field_repository.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/routines/data/json_routine_repository.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/traces/data/json_trace_repository.dart';

class _StubPathProvider extends PathProviderPlatform {
  _StubPathProvider(this.root);
  final String root;
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

class _StubIdentity implements InstallationIdentityStore {
  const _StubIdentity(this.key);
  final String key;
  @override
  Future<String> getOrCreateOriginKey() async => key;
  @override
  Future<String> replaceOriginKey() async => key;
}

const _key = '11111111-1111-1111-1111-111111111111';

/// Full layer setup over an in-memory database; mirrors the production
/// wiring order (journal, then operational, then trace, field, routine).
class _Fixture {
  final AppDb db;
  final JournalLayer journal;
  final RoutineLayer routineLayer;
  final FieldLayer fieldLayer;
  final TraceLayer traceLayer;
  final OperationalLayer operationalLayer;
  _Fixture._({
    required this.db,
    required this.journal,
    required this.routineLayer,
    required this.fieldLayer,
    required this.traceLayer,
    required this.operationalLayer,
  });
}

Future<_Fixture> _boot(Directory root) async {
  PathProviderPlatform.instance = _StubPathProvider(root.path);
  final db = AppDb.forTesting(NativeDatabase.memory());
  final journal = JournalLayer(
    DriftJournalRepository(db, identityStore: const _StubIdentity(_key)),
  );
  await journal.init();

  final operational = OperationalLayer();
  try {
    await operational
        .init(Brightness.light)
        .timeout(const Duration(seconds: 5));
  } catch (_) {}

  final trace = TraceLayer(JsonTraceRepository());
  final field = FieldLayer(JsonFieldRepository());
  final routine = RoutineLayer(
    repository: JsonRoutineRepository(),
    fieldContext: () =>
        (activeFieldId: field.activeFieldId, rootId: field.rootId),
    copyTraces: (journal, sourceId, targetId, slots) => trace.copyForParent(
      journal,
      sourceId: sourceId,
      targetId: targetId,
      slots: slots,
    ),
  );
  await trace.init(journal);
  await field.init(journal);
  await routine.init(journal);
  operational.attachJournal(journal);
  return _Fixture._(
    db: db,
    journal: journal,
    routineLayer: routine,
    fieldLayer: field,
    traceLayer: trace,
    operationalLayer: operational,
  );
}

Future<void> _shutdown(_Fixture f) async {
  try {
    f.operationalLayer.dispose();
    f.routineLayer.dispose();
    f.fieldLayer.dispose();
    f.traceLayer.dispose();
    f.journal.dispose();
  } finally {
    await f.db.close();
  }
}

Future<CompactResult> _compact(_Fixture f) => JournalCompactor.compact(
  journal: f.journal,
  routineLayer: f.routineLayer,
  traceLayer: f.traceLayer,
  fieldLayer: f.fieldLayer,
  bort: f.operationalLayer,
);

void main() {
  late Directory tempRoot;
  late _Fixture f;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('nl_compact_');
    f = await _boot(tempRoot);
  });

  tearDown(() async {
    await _shutdown(f);
    try {
      await tempRoot.delete(recursive: true);
    } catch (_) {}
  });

  group('empty journal', () {
    test('compacting an empty journal reports 0 before and 0 after', () async {
      final result = await _compact(f);
      expect(result.entriesBefore, 0);
      expect(result.entriesAfter, 0);
      expect(result.unchanged, isTrue);
    });
  });

  group('routine preservation', () {
    test('a routine name and block accumulators survive compaction', () async {
      final root = await f.fieldLayer.createRootIfNeeded(f.journal);
      final r = await f.routineLayer.createRoutine(
        f.journal,
        fieldParents: [root.id],
      );
      await f.routineLayer.renameRoutine(f.journal, r.id, 'Инспекция');
      await f.routineLayer.setBlockTime(
        f.journal,
        r.id,
        RoutineBlock.work,
        3600,
        timeEdited: true,
      );

      await _compact(f);

      final after = f.routineLayer.findRoutine(r.id);
      expect(after, isNotNull);
      expect(after!.name, 'Инспекция');
      expect(after.blockOf(RoutineBlock.work)!.accumulatorSeconds, 3600);
      expect(after.blockOf(RoutineBlock.work)!.timeEdited, isTrue);
    });

    test('multiple routines survive by name', () async {
      final root = await f.fieldLayer.createRootIfNeeded(f.journal);
      final names = ['Патруль', 'Проверка', 'Отчёт'];
      for (final n in names) {
        final r = await f.routineLayer.createRoutine(
          f.journal,
          fieldParents: [root.id],
        );
        await f.routineLayer.renameRoutine(f.journal, r.id, n);
      }
      await _compact(f);
      final liveNames = f.routineLayer.routines.map((r) => r.name).toSet();
      expect(liveNames, containsAll(names));
    });
  });

  group('field preservation', () {
    test('parent links are rebuilt in a second pass', () async {
      final root = await f.fieldLayer.createRootIfNeeded(f.journal);
      final child = await f.fieldLayer.createNode(
        f.journal,
        name: 'Сумрак',
        parentId: root.id,
      );
      final grand = await f.fieldLayer.createNode(
        f.journal,
        name: 'Портал',
        parentId: child.id,
      );

      await _compact(f);

      final nodes = f.fieldLayer.nodes;
      expect(nodes.containsKey(child.id), isTrue);
      expect(nodes.containsKey(grand.id), isTrue);
      expect(nodes[grand.id]!.parents, contains(child.id));
      expect(nodes[child.id]!.children, contains(grand.id));
      expect(nodes[child.id]!.parents, contains(root.id));
    });
  });

  group('trace preservation', () {
    test('a text trace survives with its text and parent', () async {
      final root = await f.fieldLayer.createRootIfNeeded(f.journal);
      final r = await f.routineLayer.createRoutine(
        f.journal,
        fieldParents: [root.id],
      );
      await f.routineLayer.renameRoutine(f.journal, r.id, 'Патруль');
      final traceId = await f.traceLayer.createText(
        f.journal,
        slot: 'work',
        text: 'Наблюдение',
        parents: [r.id],
      );

      await _compact(f);

      final t = f.traceLayer.find(traceId);
      expect(t, isNotNull);
      expect(t!.text, 'Наблюдение');
      expect(t.parents, contains(r.id));
    });

    test('a checklist survives with its items and done marks', () async {
      final root = await f.fieldLayer.createRootIfNeeded(f.journal);
      final r = await f.routineLayer.createRoutine(
        f.journal,
        fieldParents: [root.id],
      );
      final traceId = await f.traceLayer.createChecklist(
        f.journal,
        slot: 'work',
        items: const ['первый', 'второй', 'третий'],
        parents: [r.id],
      );
      final live = f.traceLayer.find(traceId)!;
      final items = List<TraceItem>.from(live.items);
      items[0].done = true;
      items[1].done = true;
      await f.traceLayer.updateItems(f.journal, traceId, items);

      await _compact(f);

      final after = f.traceLayer.find(traceId);
      expect(after, isNotNull);
      expect(after!.items, hasLength(3));
      expect(after.items[0].text, 'первый');
      expect(after.items[0].done, isTrue);
      expect(after.items[2].done, isFalse);
    });

    test('trace count is preserved for a single routine', () async {
      final root = await f.fieldLayer.createRootIfNeeded(f.journal);
      final r = await f.routineLayer.createRoutine(
        f.journal,
        fieldParents: [root.id],
      );
      await f.traceLayer.createText(
        f.journal,
        slot: 'work',
        text: 'A',
        parents: [r.id],
      );
      await f.traceLayer.createText(
        f.journal,
        slot: 'note',
        text: 'B',
        parents: [r.id],
      );

      await _compact(f);

      final attached = f.traceLayer.attachedTo(r.id);
      expect(attached, hasLength(2));
    });
  });

  group('series preservation', () {
    test('a shift month survives with its days', () async {
      f.operationalLayer.applySeriesMonth('shift', 0, 2025, 3, {
        1: 3600,
        2: 7200,
        3: 1800,
      });

      await _compact(f);

      final month = f.operationalLayer.shiftHistory.daysFor(0, 2025, 3);
      expect(month[1], 3600);
      expect(month[2], 7200);
      expect(month[3], 1800);
    });

    test('an empty series produces no series rows', () async {
      await _compact(f);
      final entries = await f.journal.all();
      final seriesRows = entries
          .where((e) => e.type == JournalType.actor)
          .toList();
      expect(seriesRows, isEmpty);
    });
  });

  group('sequence continuity', () {
    test(
      'new inserts after compaction get strictly higher seq values',
      () async {
        final root = await f.fieldLayer.createRootIfNeeded(f.journal);
        await f.routineLayer.createRoutine(f.journal, fieldParents: [root.id]);
        final before = await f.journal.all();
        final maxBefore = before
            .map((e) => e.seq)
            .reduce((a, b) => a > b ? a : b);

        await _compact(f);

        // A new entry after compaction must carry a seq strictly above
        // any pre-compact value; the allocator never reuses.
        final newId = await f.journal.log(
          type: JournalType.routine,
          body: '{"action":"rename","routine":0,"name":"x"}',
        );
        final all = await f.journal.all();
        final newEntry = all.firstWhere((e) => e.id == newId);
        expect(newEntry.seq, greaterThan(maxBefore));
      },
    );
  });

  group('refusal gates', () {
    test('refuses with an unresolved non-disputable failure', () async {
      final root = await f.fieldLayer.createRootIfNeeded(f.journal);
      await f.routineLayer.createRoutine(f.journal, fieldParents: [root.id]);
      // Inject a routine entry that the layer cannot apply, producing a
      // non-disputable dead letter.
      await f.journal.log(
        type: JournalType.routine,
        body: '{"action":"__inject__"}',
      );
      expect(() => _compact(f), throwsA(isA<StateError>()));
    });

    test('refuses with an unresolved import conflict', () async {
      await f.journal.log(type: JournalType.routine, body: '{"x":1}');
      final existing = (await f.journal.all()).single;
      // Same origin_key + seq but a different body → conflict.
      // copyWith preserves identity and replaces only the body, so the
      // import sees the same identity with divergent content.
      await f.journal.importEntry(existing.copyWith(body: '{"x":2}'));
      expect(() => _compact(f), throwsA(isA<StateError>()));
    });
  });
}
