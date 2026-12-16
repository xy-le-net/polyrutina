// test/features/export_import/application/import_zip_test.dart
// Integration tests for ArchiveImportService._importZip, reached
// through the public importArchives entry point with a real state ZIP.
// Covers the empty-archive path, a plain routine, routines with text,
// checklist, and geo/file traces, block accumulators, series months,
// duplicate detection by sourceKey, and malformed data.json.
//
// Each test builds a fresh in-memory layer stack, writes a ZIP into a
// temp directory, and calls importArchives. The ArchiveImportReader is
// the real ZipImportArchiveReader; the media repository is the real
// LocalImportMediaRepository, writing under the stubbed path provider.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:polyrutina/core/data/database.dart';
import 'package:polyrutina/core/data/installation_identity_store.dart';
import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/import_service.dart';
import 'package:polyrutina/features/export_import/data/local_import_media_repository.dart';
import 'package:polyrutina/features/export_import/data/zip_import_archive_reader.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/fields/data/json_field_repository.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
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

  ExportContext get context => ExportContext(
    journal: journal,
    fieldLayer: fieldLayer,
    routineLayer: routineLayer,
    settings: operationalLayer,
    traceLayer: traceLayer,
  );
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
    copyTraces: (j, s, t, slots) =>
        trace.copyForParent(j, sourceId: s, targetId: t, slots: slots),
  );
  await trace.init(journal);
  await field.init(journal);
  await routine.init(journal);
  operational.attachJournal(journal);
  // Seed a root field so field_parents can be remapped when archives do
  // not carry a fields section.
  await field.createRootIfNeeded(journal, name: 'Root');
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

/// Writes a ZIP from a name-to-bytes map. Text entries are UTF-8.
Future<String> _writeZip(
  Directory dir,
  String name,
  Map<String, List<int>> entries,
) async {
  final archive = Archive();
  for (final e in entries.entries) {
    final bytes = e.value;
    archive.addFile(ArchiveFile(e.key, bytes.length, bytes));
  }
  final encoded = ZipEncoder().encode(archive);
  if (encoded == null) {
    throw StateError('ZipEncoder.encode returned null for $name');
  }
  final path = '${dir.path}/$name';
  await File(path).writeAsBytes(encoded, flush: true);
  return path;
}

/// UTF-8 bytes of a JSON-encoded map.
List<int> _json(Map<String, dynamic> m) => utf8.encode(jsonEncode(m));

/// A minimal valid routine manifest.
Map<String, dynamic> _routine({
  int sourceId = 34,
  String name = 'Inspect pump',
  List<int> fieldParents = const [],
  List<Map<String, dynamic>> blocks = const [],
  List<Map<String, dynamic>> traces = const [],
}) => {
  'schema': 1,
  'source_device': 'device',
  'source_first_run': 12,
  'source_routine_id': sourceId,
  'name': name,
  'flags': 0,
  'completed': false,
  'created_at': 1000,
  'last_action_at': 1000,
  'field_parents': fieldParents,
  'blocks': blocks,
  'traces': traces,
};

/// A single-slot trace with the given fields.
Map<String, dynamic> _trace({
  String slot = 'work',
  String kind = 'text',
  String text = '',
  List<Map<String, dynamic>> items = const [],
  List<Map<String, dynamic>> files = const [],
}) => {
  'slot': slot,
  'kind': kind,
  'text': text,
  'items': items,
  'files': files,
};

Future<ImportResult> _runImport(_Fixture f, List<String> paths) =>
    ArchiveImportService(
      archiveReader: ZipImportArchiveReader(),
      mediaRepository: LocalImportMediaRepository(),
    ).importArchives(app: f.context, paths: paths);

void main() {
  late Directory tempRoot;
  late Directory zipDir;
  late _Fixture f;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('nl_import_zip_');
    zipDir = Directory('${tempRoot.path}/zips')..createSync(recursive: true);
    f = await _boot(tempRoot);
  });

  tearDown(() async {
    await _shutdown(f);
    try {
      await tempRoot.delete(recursive: true);
    } catch (_) {}
  });

  test('an archive with no data.json is skipped', () async {
    final path = await _writeZip(zipDir, 'empty.zip', {
      'readme.txt': utf8.encode('hello'),
    });
    final result = await _runImport(f, [path]);
    expect(result.skipped, 1);
    expect(result.routines, 0);
    expect(await f.journal.countEntries(), 0);
  });

  test('a plain routine is imported and visible on the layer', () async {
    final path = await _writeZip(zipDir, 'one.zip', {
      'data.json': _json({
        'schema': 1,
        'routines': [_routine(sourceId: 34, name: 'Inspect pump')],
      }),
    });
    final result = await _runImport(f, [path]);
    expect(result.routines, 1);
    expect(result.errors, isEmpty);
    const key = 'device/12/34';
    final r = f.routineLayer.findRoutineBySourceKey(key);
    expect(r, isNotNull);
    expect(r!.name, 'Inspect pump');
  });

  test('a duplicate sourceKey is skipped on second import', () async {
    final data = {
      'schema': 1,
      'routines': [_routine(sourceId: 34, name: 'Inspect')],
    };
    final path1 = await _writeZip(zipDir, 'first.zip', {
      'data.json': _json(data),
    });
    final path2 = await _writeZip(zipDir, 'second.zip', {
      'data.json': _json(data),
    });
    final r1 = await _runImport(f, [path1]);
    final r2 = await _runImport(f, [path2]);
    expect(r1.routines, 1);
    expect(r2.routines, 0);
    expect(r2.skipped, 1);
    expect(f.routineLayer.routines, hasLength(1));
  });

  test(
    'a routine with block accumulators is imported with those values',
    () async {
      final path = await _writeZip(zipDir, 'blocks.zip', {
        'data.json': _json({
          'schema': 1,
          'routines': [
            _routine(
              sourceId: 40,
              name: 'With blocks',
              blocks: [
                {'kind': 'prep', 'accumulator': 60, 'time_edited': false},
                {'kind': 'work', 'accumulator': 120, 'time_edited': true},
              ],
            ),
          ],
        }),
      });
      await _runImport(f, [path]);
      final r = f.routineLayer.findRoutineBySourceKey('device/12/40');
      expect(r, isNotNull);
      expect(r!.blockOf('prep')!.accumulatorSeconds, 60);
      expect(r.blockOf('work')!.accumulatorSeconds, 120);
      expect(r.blockOf('work')!.timeEdited, isTrue);
    },
  );

  test('a text trace is imported and visible on the trace layer', () async {
    final path = await _writeZip(zipDir, 'text.zip', {
      'data.json': _json({
        'schema': 1,
        'routines': [
          _routine(
            sourceId: 41,
            name: 'With text',
            traces: [_trace(slot: 'work', kind: 'text', text: 'Observed')],
          ),
        ],
      }),
    });
    await _runImport(f, [path]);
    final r = f.routineLayer.findRoutineBySourceKey('device/12/41');
    expect(r, isNotNull);
    final traces = f.traceLayer.attachedTo(r!.id);
    expect(traces, hasLength(1));
    expect(traces.first.text, 'Observed');
    expect(traces.first.slot, 'work');
  });

  test('a checklist trace is imported with its items', () async {
    final path = await _writeZip(zipDir, 'checklist.zip', {
      'data.json': _json({
        'schema': 1,
        'routines': [
          _routine(
            sourceId: 42,
            name: 'With checklist',
            traces: [
              _trace(
                slot: 'prep',
                kind: 'checklist',
                items: [
                  {'text': 'first', 'done': true},
                  {'text': 'second', 'done': false},
                ],
              ),
            ],
          ),
        ],
      }),
    });
    await _runImport(f, [path]);
    final r = f.routineLayer.findRoutineBySourceKey('device/12/42');
    expect(r, isNotNull);
    final traces = f.traceLayer.attachedTo(r!.id);
    expect(traces, hasLength(1));
    expect(traces.first.kind, 'checklist');
    expect(traces.first.items, hasLength(2));
    expect(traces.first.items[0].text, 'first');
    expect(traces.first.items[0].done, isTrue);
    expect(traces.first.items[1].done, isFalse);
  });

  test('a geo trace is imported with its coordinates', () async {
    final path = await _writeZip(zipDir, 'geo.zip', {
      'data.json': _json({
        'schema': 1,
        'routines': [
          _routine(
            sourceId: 43,
            name: 'With geo',
            traces: [
              _trace(
                slot: 'work',
                kind: 'text',
                text: '',
                files: [
                  {
                    'kind': 'geo',
                    'name': '',
                    'lat': 55.75,
                    'lon': 37.62,
                    'acc': 5.5,
                  },
                ],
              ),
            ],
          ),
        ],
      }),
    });
    await _runImport(f, [path]);
    final r = f.routineLayer.findRoutineBySourceKey('device/12/43');
    expect(r, isNotNull);
    final traces = f.traceLayer.attachedTo(r!.id);
    expect(traces, hasLength(1));
    final file = traces.first.files.single;
    expect(file.kind, 'geo');
    expect(file.lat, 55.75);
    expect(file.lon, 37.62);
    expect(file.acc, 5.5);
  });

  test('a media file is extracted under the documents directory', () async {
    // A byte blob that is not required to be a real JPEG; the import
    // service does not validate media content.
    final mediaBytes = utf8.encode('fake-jpeg-bytes');
    final path = await _writeZip(zipDir, 'media.zip', {
      'data.json': _json({
        'schema': 1,
        'routines': [
          _routine(
            sourceId: 44,
            name: 'With photo',
            traces: [
              _trace(
                slot: 'work',
                kind: 'text',
                text: '',
                files: [
                  {'kind': 'photo', 'name': 'pic.jpg'},
                ],
              ),
            ],
          ),
        ],
      }),
      'media/pic.jpg': mediaBytes,
    });
    final result = await _runImport(f, [path]);
    expect(result.media, 1);
    final r = f.routineLayer.findRoutineBySourceKey('device/12/44');
    final traces = f.traceLayer.attachedTo(r!.id);
    final file = traces.first.files.single;
    expect(file.kind, 'photo');
    expect(File(file.path).existsSync(), isTrue);
    expect(File(file.path).readAsBytesSync(), mediaBytes);
  });

  test('series months are applied to the operational layer', () async {
    final path = await _writeZip(zipDir, 'series.zip', {
      'data.json': _json({
        'schema': 1,
        'routines': [_routine(sourceId: 45, name: 'With series')],
        'series': {
          'shift': [
            {
              'field_id': 0,
              'year': 2025,
              'month': 3,
              'days': {'1': 3600, '2': 7200},
            },
          ],
        },
      }),
    });
    await _runImport(f, [path]);
    final month = f.operationalLayer.shiftHistory.daysFor(0, 2025, 3);
    expect(month[1], 3600);
    expect(month[2], 7200);
  });

  test('a malformed data.json is treated as skipped', () async {
    final path = await _writeZip(zipDir, 'broken.zip', {
      'data.json': utf8.encode('not-json'),
    });
    final result = await _runImport(f, [path]);
    expect(result.skipped, 1);
    expect(result.routines, 0);
  });

  test(
    'a routine with an unknown field_parents id falls back to root',
    () async {
      final path = await _writeZip(zipDir, 'orphan.zip', {
        'data.json': _json({
          'schema': 1,
          'routines': [
            _routine(
              sourceId: 46,
              name: 'Orphan',
              fieldParents: [9999], // not in the target database
            ),
          ],
        }),
      });
      await _runImport(f, [path]);
      final r = f.routineLayer.findRoutineBySourceKey('device/12/46');
      expect(r, isNotNull);
      final rootId = f.fieldLayer.rootId;
      expect(r!.fieldParents, contains(rootId));
    },
  );
}
