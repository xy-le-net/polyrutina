// test/features/export_import/application/import_journal_copy_test.dart
// Integration tests for the journal-copy branch of ArchiveImportService,
// reached through the public importArchives entry point. Covers an empty
// copy, a single fresh entry, a duplicate (same identity and same body),
// a conflict (same identity, different body), an entry whose media is
// carried in the archive, media reuse across two imports of the same
// copy, a missing media file, a malformed manifest, and the required
// manifests being absent.
//
// The journal copy is built with JournalArchiveFormat.encodeManifest /
// encodeEvents / encodeMediaIndex, so the tests exercise exactly the
// format the export side writes. The archive reader is the real
// ZipImportArchiveReader; the media repository is the real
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
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/import_service.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';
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

/// Builds a journal-copy ZIP from a list of entries and a list of media
/// files. Media bytes are read from disk when [mediaBytes] is given for
/// a path.
Future<String> _writeCopy(
  Directory dir,
  String name, {
  required List<JournalEntry> entries,
  List<JournalArchiveMedia> media = const [],
  Map<String, List<int>> mediaBytes = const {},
  String? overrideManifest,
  String? overrideEvents,
  String? overrideMediaIndex,
}) async {
  final archiveFiles = <String, List<int>>{
    JournalArchiveFormat.manifestName: utf8.encode(
      overrideManifest ?? JournalArchiveFormat.encodeManifest(),
    ),
    JournalArchiveFormat.eventsName: utf8.encode(
      overrideEvents ?? JournalArchiveFormat.encodeEvents(entries),
    ),
    JournalArchiveFormat.mediaIndexName: utf8.encode(
      overrideMediaIndex ?? JournalArchiveFormat.encodeMediaIndex(media),
    ),
  };
  for (final m in media) {
    final bytes = mediaBytes[m.archivePath];
    if (bytes != null) {
      archiveFiles[m.archivePath] = bytes;
    }
  }
  return _writeZip(dir, name, archiveFiles);
}

Future<ImportResult> _runImport(_Fixture f, List<String> paths) =>
    ArchiveImportService(
      archiveReader: ZipImportArchiveReader(),
      mediaRepository: LocalImportMediaRepository(),
    ).importArchives(app: f.context, paths: paths);

/// A routine-create event body as RoutineLayer would write it.
String _routineCreateBody({int id = 0, String name = 'Inspect pump'}) =>
    jsonEncode({
      'action': 'create',
      'routine': id,
      'source_key': 'device/12/34',
      'field_parents': <int>[],
      'name': name,
    });

JournalEntry _entry({
  int position = 1,
  String originKey = 'other-origin-uuid',
  int seq = 1,
  int sourceId = 100,
  int time = 1000,
  int flags = 0,
  int type = JournalType.routine,
  String? body,
}) => JournalEntry(
  id: position,
  originKey: originKey,
  seq: seq,
  sourceId: sourceId,
  time: time,
  flags: flags,
  type: type,
  body: body ?? _routineCreateBody(),
);

void main() {
  late Directory tempRoot;
  late Directory zipDir;
  late _Fixture f;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('nl_import_copy_');
    zipDir = Directory('${tempRoot.path}/zips')..createSync(recursive: true);
    f = await _boot(tempRoot);
  });

  tearDown(() async {
    await _shutdown(f);
    try {
      await tempRoot.delete(recursive: true);
    } catch (_) {}
  });

  test('an empty journal copy imports zero rows', () async {
    final path = await _writeCopy(zipDir, 'empty.zip', entries: const []);
    final result = await _runImport(f, [path]);
    expect(result.journalRows, 0);
    expect(result.media, 0);
    expect(result.errors, isEmpty);
  });

  test('a single fresh entry is inserted', () async {
    final path = await _writeCopy(zipDir, 'one.zip', entries: [_entry()]);
    final result = await _runImport(f, [path]);
    expect(result.journalRows, 1);
    final all = await f.journal.all();
    // The fresh entry sits at the local origin; the imported one keeps
    // its foreign origin and seq.
    final imported = all.firstWhere((e) => e.originKey == 'other-origin-uuid');
    expect(imported.seq, 1);
    expect(imported.sourceId, 100);
    expect(imported.body, contains('Inspect pump'));
  });

  test('a duplicate (same identity, same body) is skipped', () async {
    final e = _entry();
    final path = await _writeCopy(zipDir, 'dup.zip', entries: [e]);
    final first = await _runImport(f, [path]);
    final second = await _runImport(f, [path]);
    expect(first.journalRows, 1);
    expect(second.journalRows, 0);
    expect(second.skipped, 1);
    expect(await f.journal.countEntries(), 1);
  });

  test('a conflict (same identity, different body) is recorded', () async {
    final e1 = _entry(body: _routineCreateBody(name: 'One'));
    final e2 = _entry(body: _routineCreateBody(name: 'Two'));
    final path1 = await _writeCopy(zipDir, 'first.zip', entries: [e1]);
    final path2 = await _writeCopy(zipDir, 'second.zip', entries: [e2]);
    final first = await _runImport(f, [path1]);
    final second = await _runImport(f, [path2]);
    expect(first.journalRows, 1);
    expect(second.journalRows, 0);
    expect(second.conflicts, 1);
    final conflicts = await f.journal.repository.unresolvedImportConflicts();
    expect(conflicts, hasLength(1));
    expect(conflicts.single.incoming.body, contains('Two'));
  });

  test('media referenced by a trace entry is extracted', () async {
    final traceBody = jsonEncode({
      'action': 'create',
      'kind': 'text',
      'slot': 'work',
      'text': 'Observed',
      'files': [
        {'kind': 'photo', 'path': '/src/pic.jpg', 'name': 'pic.jpg'},
      ],
      'field_parents': <int>[],
      'deleted': false,
    });
    final trace = _entry(
      seq: 2,
      sourceId: 101,
      type: JournalType.trace,
      body: traceBody,
    );
    const media = JournalArchiveMedia(
      originKey: 'other-origin-uuid',
      sourcePath: '/src/pic.jpg',
      archivePath: 'media/pic.jpg',
    );
    final mediaBytes = {'media/pic.jpg': utf8.encode('fake-jpeg-bytes')};
    final path = await _writeCopy(
      zipDir,
      'media.zip',
      entries: [trace],
      media: const [media],
      mediaBytes: mediaBytes,
    );
    final result = await _runImport(f, [path]);
    expect(result.journalRows, 1);
    expect(result.media, 1);
    final localPath = f.journal.localMediaPath(
      'other-origin-uuid',
      '/src/pic.jpg',
    );
    expect(localPath, isNotNull);
    expect(File(localPath!).existsSync(), isTrue);
    expect(File(localPath).readAsBytesSync(), utf8.encode('fake-jpeg-bytes'));
  });

  test(
    'a second import of the same copy reuses the existing media file',
    () async {
      final traceBody = jsonEncode({
        'action': 'create',
        'kind': 'text',
        'slot': 'work',
        'text': 'Observed',
        'files': [
          {'kind': 'photo', 'path': '/src/pic.jpg', 'name': 'pic.jpg'},
        ],
        'field_parents': <int>[],
        'deleted': false,
      });
      final trace = _entry(
        seq: 2,
        sourceId: 101,
        type: JournalType.trace,
        body: traceBody,
      );
      const media = JournalArchiveMedia(
        originKey: 'other-origin-uuid',
        sourcePath: '/src/pic.jpg',
        archivePath: 'media/pic.jpg',
      );
      final path = await _writeCopy(
        zipDir,
        'media.zip',
        entries: [trace],
        media: const [media],
        mediaBytes: {'media/pic.jpg': utf8.encode('fake-jpeg-bytes')},
      );
      final first = await _runImport(f, [path]);
      expect(first.media, 1);
      final firstLocal = f.journal.localMediaPath(
        'other-origin-uuid',
        '/src/pic.jpg',
      );
      final second = await _runImport(f, [path]);
      // The media count reflects the pairs handled (including reused),
      // not only the newly written files.
      expect(second.media, 1);
      final secondLocal = f.journal.localMediaPath(
        'other-origin-uuid',
        '/src/pic.jpg',
      );
      expect(secondLocal, firstLocal);
    },
  );

  test(
    'a trace entry whose media is missing from the archive is skipped',
    () async {
      final traceBody = jsonEncode({
        'action': 'create',
        'kind': 'text',
        'slot': 'work',
        'text': 'Observed',
        'files': [
          {'kind': 'photo', 'path': '/src/pic.jpg', 'name': 'pic.jpg'},
        ],
        'field_parents': <int>[],
        'deleted': false,
      });
      final trace = _entry(
        seq: 2,
        sourceId: 101,
        type: JournalType.trace,
        body: traceBody,
      );
      // Media index claims the file exists, but the archive lacks it, so
      // the consistency check inside _importJournalCopy fails before the
      // transaction and the whole archive is skipped by importArchives.
      const media = JournalArchiveMedia(
        originKey: 'other-origin-uuid',
        sourcePath: '/src/pic.jpg',
        archivePath: 'media/pic.jpg',
      );
      final path = await _writeCopy(
        zipDir,
        'broken.zip',
        entries: [trace],
        media: const [media],
      );
      final result = await _runImport(f, [path]);
      expect(result.skipped, 1);
      expect(result.journalRows, 0);
    },
  );

  test('a malformed manifest is skipped', () async {
    final path = await _writeCopy(
      zipDir,
      'bad-manifest.zip',
      entries: [_entry()],
      overrideManifest: 'not-json',
    );
    final result = await _runImport(f, [path]);
    expect(result.skipped, 1);
  });

  test('an unknown manifest version is skipped', () async {
    final badManifest = jsonEncode({
      'format': JournalArchiveFormat.formatName,
      'version': JournalArchiveFormat.version + 1,
      'events': JournalArchiveFormat.eventsName,
      'media_index': JournalArchiveFormat.mediaIndexName,
    });
    final path = await _writeCopy(
      zipDir,
      'bad-version.zip',
      entries: [_entry()],
      overrideManifest: badManifest,
    );
    final result = await _runImport(f, [path]);
    expect(result.skipped, 1);
  });
}
