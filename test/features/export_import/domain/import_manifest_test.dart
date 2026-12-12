// test/features/export_import/domain/import_manifest_test.dart
// Unit tests for ImportManifest: routine parsing (schema gate, source
// id requirement, notice pair with the current and legacy fields, blocks,
// field parents, traces with items and files) and series parsing (well-
// formed months, empty months, malformed days). The parser is lenient on
// unknown fields and skips malformed blocks/items; these tests pin the
// acceptance surface so future schema changes are visible.
//
// Every empty list literal inside a Map<String, dynamic> value is typed
// explicitly (<Object?>[]) so strict-inference does not need to infer
// a type from a dynamic context.

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/features/export_import/domain/import_manifest.dart';

void main() {
  group('ImportManifest.parseRoutine', () {
    Map<String, dynamic> baseRoutine({
      Object? schema = 1,
      Object? sourceRoutineId = 34,
      String? sourceDevice = 'device',
      int? sourceFirstRun = 12,
      String? name = 'Inspect pump',
      List<Object?>? fieldParents,
      List<Object?>? blocks,
      List<Object?>? traces,
      Object? noticeBeforeSec,
      Object? noticeSet,
      Object? plannedSeconds,
    }) {
      final m = <String, dynamic>{
        'schema': schema,
        'source_device': sourceDevice ?? 'device',
        'source_first_run': sourceFirstRun ?? 12,
        'source_routine_id': sourceRoutineId,
        'name': name ?? 'Inspect pump',
        'flags': 3,
        'completed': true,
        'created_at': 100,
        'last_action_at': 200,
        'last_pulse_at': 150,
        'completed_at': 300,
        'scheduled_at': 400,
        'field_parents': fieldParents ?? <Object?>[5],
        'blocks': blocks ?? <Object?>[],
        'traces': traces ?? <Object?>[],
      };
      if (noticeBeforeSec != null) m['notice_before_sec'] = noticeBeforeSec;
      if (noticeSet != null) m['notice_set'] = noticeSet;
      if (plannedSeconds != null) m['planned_seconds'] = plannedSeconds;
      return m;
    }

    test('accepts a minimal valid routine and copies every field', () {
      final parsed = ImportManifest.parseRoutine(baseRoutine());
      expect(parsed, isNotNull);
      final p = parsed!;
      expect(p.sourceDevice, 'device');
      expect(p.sourceFirstRun, 12);
      expect(p.sourceRoutineId, 34);
      expect(p.name, 'Inspect pump');
      expect(p.flags, 3);
      expect(p.completed, isTrue);
      expect(p.createdAt, 100);
      expect(p.lastActionAt, 200);
      expect(p.lastPulseAt, 150);
      expect(p.completedAt, 300);
      expect(p.scheduledAt, 400);
      expect(p.fieldParents, [5]);
      expect(p.key, 'device/12/34');
    });

    test('rejects a missing schema', () {
      expect(ImportManifest.parseRoutine(baseRoutine(schema: null)), isNull);
    });

    test('rejects a schema newer than the current version', () {
      expect(
        ImportManifest.parseRoutine(
          baseRoutine(schema: ImportManifest.schemaVersion + 1),
        ),
        isNull,
      );
    });

    test('rejects a missing source_routine_id', () {
      expect(
        ImportManifest.parseRoutine(baseRoutine(sourceRoutineId: null)),
        isNull,
      );
    });

    test('uses notice_before_sec and notice_set when present', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(noticeBeforeSec: 600, noticeSet: true),
      )!;
      expect(p.noticeBeforeSec, 600);
      expect(p.noticeSet, isTrue);
    });

    test('accepts a zero notice with notice_set true', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(noticeBeforeSec: 0, noticeSet: true),
      )!;
      expect(p.noticeBeforeSec, 0);
      expect(p.noticeSet, isTrue);
    });

    test('accepts a zero notice with notice_set false', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(noticeBeforeSec: 0, noticeSet: false),
      )!;
      expect(p.noticeBeforeSec, 0);
      expect(p.noticeSet, isFalse);
    });

    test('falls back to planned_seconds when notice fields are absent', () {
      final p = ImportManifest.parseRoutine(baseRoutine(plannedSeconds: 900))!;
      expect(p.noticeBeforeSec, 900);
      expect(p.noticeSet, isTrue);
    });

    test('planned_seconds = 0 yields noticeSet false', () {
      final p = ImportManifest.parseRoutine(baseRoutine(plannedSeconds: 0))!;
      expect(p.noticeBeforeSec, 0);
      expect(p.noticeSet, isFalse);
    });

    test('parses blocks and their flags', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(
          blocks: <Object?>[
            <String, Object?>{
              'kind': 'prep',
              'accumulator': 60,
              'time_edited': false,
            },
            <String, Object?>{
              'kind': 'work',
              'accumulator': 120,
              'time_edited': true,
            },
          ],
        ),
      )!;
      expect(p.blocks, hasLength(2));
      expect(p.blocks[0].kind, 'prep');
      expect(p.blocks[0].accumulator, 60);
      expect(p.blocks[0].timeEdited, isFalse);
      expect(p.blocks[1].kind, 'work');
      expect(p.blocks[1].accumulator, 120);
      expect(p.blocks[1].timeEdited, isTrue);
    });

    test('skips malformed block entries', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(
          blocks: <Object?>[
            42,
            <String, Object?>{'kind': 'work', 'accumulator': 30},
            'garbage',
          ],
        ),
      )!;
      // Non-map entries are skipped; the map entry survives.
      expect(p.blocks, hasLength(1));
      expect(p.blocks.single.kind, 'work');
    });

    test('parses a text trace with no items and no files', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(
          traces: <Object?>[
            <String, Object?>{
              'slot': 'work',
              'kind': 'text',
              'text': 'note',
              'items': <Object?>[],
              'files': <Object?>[],
            },
          ],
        ),
      )!;
      expect(p.traces, hasLength(1));
      final t = p.traces.single;
      expect(t.slot, 'work');
      expect(t.kind, 'text');
      expect(t.text, 'note');
      expect(t.items, isEmpty);
      expect(t.files, isEmpty);
    });

    test('parses a checklist trace with items', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(
          traces: <Object?>[
            <String, Object?>{
              'slot': 'prep',
              'kind': 'checklist',
              'items': <Object?>[
                <String, Object?>{'text': 'first', 'done': true},
                <String, Object?>{'text': 'second', 'done': false},
              ],
            },
          ],
        ),
      )!;
      final t = p.traces.single;
      expect(t.kind, 'checklist');
      expect(t.items, hasLength(2));
      expect(t.items[0].text, 'first');
      expect(t.items[0].done, isTrue);
      expect(t.items[1].text, 'second');
      expect(t.items[1].done, isFalse);
    });

    test('parses a media file entry including geo coordinates', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(
          traces: <Object?>[
            <String, Object?>{
              'slot': 'work',
              'kind': 'text',
              'text': '',
              'items': <Object?>[],
              'files': <Object?>[
                <String, Object?>{
                  'kind': 'geo',
                  'name': 'place',
                  'lat': 55.75,
                  'lon': 37.62,
                  'acc': 5.5,
                },
              ],
            },
          ],
        ),
      )!;
      final file = p.traces.single.files.single;
      expect(file.kind, 'geo');
      expect(file.name, 'place');
      expect(file.lat, 55.75);
      expect(file.lon, 37.62);
      expect(file.acc, 5.5);
    });

    test('files without coordinates still parse (lat/lon/acc null)', () {
      final p = ImportManifest.parseRoutine(
        baseRoutine(
          traces: <Object?>[
            <String, Object?>{
              'slot': 'work',
              'kind': 'text',
              'text': '',
              'items': <Object?>[],
              'files': <Object?>[
                <String, Object?>{'kind': 'photo', 'name': 'pic.jpg'},
              ],
            },
          ],
        ),
      )!;
      final file = p.traces.single.files.single;
      expect(file.kind, 'photo');
      expect(file.name, 'pic.jpg');
      expect(file.lat, isNull);
      expect(file.lon, isNull);
      expect(file.acc, isNull);
    });
  });

  group('ImportManifest.parseSeries', () {
    test('parses one month with non-empty days', () {
      final months = ImportManifest.parseSeries(<String, Object?>{
        'series': <String, Object?>{
          'shift': <Object?>[
            <String, Object?>{
              'field_id': 0,
              'year': 2025,
              'month': 3,
              'days': <String, Object?>{'1': 3600, '2': 7200},
            },
          ],
        },
      });
      expect(months, hasLength(1));
      final m = months.single;
      expect(m.kind, 'shift');
      expect(m.fieldId, 0);
      expect(m.year, 2025);
      expect(m.month, 3);
      expect(m.days, {1: 3600, 2: 7200});
    });

    test('drops months whose days are all zero', () {
      final months = ImportManifest.parseSeries(<String, Object?>{
        'series': <String, Object?>{
          'bort': <Object?>[
            <String, Object?>{
              'field_id': 0,
              'year': 2025,
              'month': 4,
              'days': <String, Object?>{'1': 0, '2': 0},
            },
          ],
        },
      });
      expect(months, isEmpty);
    });

    test('drops months with missing year, month, or days', () {
      final months = ImportManifest.parseSeries(<String, Object?>{
        'series': <String, Object?>{
          'shift': <Object?>[
            // Missing year.
            <String, Object?>{
              'field_id': 0,
              'month': 4,
              'days': <String, Object?>{'1': 60},
            },
            // Missing month.
            <String, Object?>{
              'field_id': 0,
              'year': 2025,
              'days': <String, Object?>{'1': 60},
            },
            // Missing days.
            <String, Object?>{'field_id': 0, 'year': 2025, 'month': 4},
          ],
        },
      });
      expect(months, isEmpty);
    });

    test('ignores an absent or non-map series key', () {
      expect(ImportManifest.parseSeries(<String, Object?>{}), isEmpty);
      expect(
        ImportManifest.parseSeries(<String, Object?>{'series': 'not a map'}),
        isEmpty,
      );
    });

    test('parses multiple kinds and months side by side', () {
      final months = ImportManifest.parseSeries(<String, Object?>{
        'series': <String, Object?>{
          'shift': <Object?>[
            <String, Object?>{
              'field_id': 0,
              'year': 2025,
              'month': 1,
              'days': <String, Object?>{'1': 10},
            },
          ],
          'bort': <Object?>[
            <String, Object?>{
              'field_id': 0,
              'year': 2025,
              'month': 2,
              'days': <String, Object?>{'3': 20},
            },
          ],
        },
      });
      expect(months, hasLength(2));
      expect(months.map((m) => m.kind).toSet(), {'shift', 'bort'});
    });
  });
}
