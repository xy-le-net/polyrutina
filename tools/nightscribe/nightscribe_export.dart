// Writes the state ZIP and the journal-copy ZIP directly through the
// application-layer encoders (ReportJson, JournalArchiveFormat), with no
// UI-layer involvement. Journal copy goes through
// JournalArchiveFormat.encodeManifest / encodeEvents / encodeMediaIndex
// and reads back through decode, matching what ArchiveImportService
// expects. Media files referenced by traces are collected once each and
// added under the content-addressed archive paths `media/<sha256>.<ext>`.
// Missing files on disk are logged and skipped; a broken reference is a
// test surface, not an export failure.
//
// Both exporters return the number of files actually added to their
// archive, so the report carries real counts rather than a directory
// scan that could not see inside the ZIP.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';
import 'package:polyrutina/features/export_import/application/report_json.dart';

import 'nightscribe_plan.dart' show NightscribeLayers;

/// Paths and counts produced by one export pass. Null when a given
/// artifact was not requested.
class NightscribeExportReport {
  final String? stateZipPath;
  final String? journalCopyPath;
  final int stateRoutines;
  final int stateFields;

  /// Files actually added to the state ZIP under media/.
  final int stateMedia;

  /// Entries recovered by reading the journal-copy ZIP back.
  final int journalEntries;

  /// Files actually added to the journal-copy ZIP under media/.
  final int journalMedia;

  /// Entries in the journal-copy media index: distinct source paths,
  /// which may share one content-addressed archive file.
  final int mediaIndex;

  const NightscribeExportReport({
    this.stateZipPath,
    this.journalCopyPath,
    this.stateRoutines = 0,
    this.stateFields = 0,
    this.stateMedia = 0,
    this.journalEntries = 0,
    this.journalMedia = 0,
    this.mediaIndex = 0,
  });

  @override
  String toString() =>
      'export(stateZip: $stateZipPath [$stateRoutines routines, '
      '$stateFields fields, $stateMedia media], '
      'journalCopy: $journalCopyPath [$journalEntries entries, '
      '$journalMedia media files, $mediaIndex media index])';
}

/// One media file queued for inclusion in a ZIP.
class _MediaFile {
  final String archivePath;
  final String sourcePath;
  const _MediaFile({required this.archivePath, required this.sourcePath});
}

/// Writes a state ZIP to [outDir]/[name] through ReportJson. Returns the
/// ZIP path and the number of media files actually added. The ZIP
/// contains data.json with schema, fields, series, and routines, plus
/// content-addressed media files under `media/<sha256>.<ext>`, matching
/// what ArchiveImportService reads in its `_importZip` branch.
Future<({String path, int media})> exportStateZip({
  required NightscribeLayers layers,
  required Directory outDir,
  required String name,
}) async {
  final app = ExportContext(
    journal: layers.journal,
    fieldLayer: layers.fieldLayer,
    routineLayer: layers.routineLayer,
    settings: layers.operationalLayer,
    traceLayer: layers.traceLayer,
  );

  // Collect media referenced by any non-deleted trace attached to a
  // routine. The archive path is derived from the content hash, so
  // identical bytes share one file and no name suffixing is needed.
  final media = <_MediaFile>[];
  final mediaNamesByPath = <String, String>{};
  final archivePaths = <String>{};
  final routineIds = layers.routineLayer.routines.map((r) => r.id).toSet();
  for (final t in layers.traceLayer.traces.values) {
    if (t.deleted) continue;
    if (!t.parents.any(routineIds.contains)) continue;
    for (final f in t.files) {
      if (f.path.isEmpty) continue;
      final file = File(f.path);
      if (!await file.exists()) {
        stderr.writeln('nightscribe: missing media ${f.path}, skipping');
        continue;
      }
      final sourceName = f.name.isEmpty ? p.basename(f.path) : f.name;
      final archivePath = await archivePathFor(file, sourceName);
      mediaNamesByPath[f.path] = archivePath;
      if (!archivePaths.add(archivePath)) continue;
      media.add(_MediaFile(archivePath: archivePath, sourcePath: file.path));
    }
  }

  final json = <String, dynamic>{
    'schema': ReportJson.schemaVersion,
    'fields': ReportJson.buildFields(app),
    'series': ReportJson.buildSeries(app),
    'routines': [
      for (final r in layers.routineLayer.routines)
        ReportJson.buildRoutine(app, r, mediaNamesByPath: mediaNamesByPath),
    ],
  };

  await outDir.create(recursive: true);
  final zipPath = p.join(outDir.path, name);
  final encoder = ZipFileEncoder();
  encoder.create(zipPath);
  final tmpDir = Directory(
    '${outDir.path}/tmp_state_${DateTime.now().microsecondsSinceEpoch}',
  );
  await tmpDir.create();
  try {
    final dataFile = File(p.join(tmpDir.path, 'data.json'));
    await dataFile.writeAsString(jsonEncode(json));
    encoder.addFile(dataFile, 'data.json');
    for (final m in media) {
      encoder.addFile(File(m.sourcePath), m.archivePath);
    }
  } finally {
    encoder.close();
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
  }
  return (path: zipPath, media: media.length);
}

/// Writes a journal-copy ZIP to [outDir]/[name] through
/// JournalArchiveFormat. Returns the ZIP path and the number of media
/// files actually added. The ZIP contains the manifest, NDJSON events,
/// media index, and media files under the content-addressed archive paths
/// declared in the index.
Future<({String path, int media})> exportJournalCopy({
  required NightscribeLayers layers,
  required Directory outDir,
  required String name,
}) async {
  final entries = await layers.journal.repository.all();

  // Media referenced by trace entries; keyed by origin_key + source path
  // so the same file across two entries is added once. The archive path
  // is content-addressed, so identical bytes from different source paths
  // share one archive file.
  final mediaBySource = <String, JournalArchiveMedia>{};
  final mediaFilesByPath = <String, _MediaFile>{};
  for (final entry in entries) {
    if (entry.type != 0) continue; // trace only
    Object? decoded;
    try {
      decoded = jsonDecode(entry.body);
    } on FormatException {
      continue;
    }
    if (decoded is! Map<String, dynamic>) continue;
    final files = decoded['files'];
    if (files is! List) continue;
    for (final value in files) {
      if (value is! Map<String, dynamic>) continue;
      final sourcePath = value['path'];
      if (sourcePath is! String || sourcePath.isEmpty) continue;
      final key = '${entry.originKey}\n$sourcePath';
      if (mediaBySource.containsKey(key)) continue;
      final file = File(sourcePath);
      if (!await file.exists()) {
        stderr.writeln('nightscribe: missing media $sourcePath, skipping');
        continue;
      }
      final archivePath = await archivePathFor(file, sourcePath);
      mediaBySource[key] = JournalArchiveMedia(
        originKey: entry.originKey,
        sourcePath: sourcePath,
        archivePath: archivePath,
      );
      mediaFilesByPath.putIfAbsent(
        archivePath,
        () => _MediaFile(archivePath: archivePath, sourcePath: sourcePath),
      );
    }
  }

  await outDir.create(recursive: true);
  final zipPath = p.join(outDir.path, name);
  final encoder = ZipFileEncoder();
  encoder.create(zipPath);
  final tmpDir = Directory(
    '${outDir.path}/tmp_copy_${DateTime.now().microsecondsSinceEpoch}',
  );
  await tmpDir.create();
  try {
    final manifestFile = File(p.join(tmpDir.path, 'journal-copy.json'));
    await manifestFile.writeAsString(JournalArchiveFormat.encodeManifest());
    encoder.addFile(manifestFile, JournalArchiveFormat.manifestName);

    final eventsFile = File(p.join(tmpDir.path, 'journal.ndjson'));
    await eventsFile.writeAsString(JournalArchiveFormat.encodeEvents(entries));
    encoder.addFile(eventsFile, JournalArchiveFormat.eventsName);

    final mediaIndexFile = File(p.join(tmpDir.path, 'media-index.json'));
    await mediaIndexFile.writeAsString(
      JournalArchiveFormat.encodeMediaIndex(mediaBySource.values),
    );
    encoder.addFile(mediaIndexFile, JournalArchiveFormat.mediaIndexName);

    for (final m in mediaFilesByPath.values) {
      encoder.addFile(File(m.sourcePath), m.archivePath);
    }
  } finally {
    encoder.close();
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
  }
  return (path: zipPath, media: mediaFilesByPath.length);
}

/// Reads a journal-copy ZIP back through JournalArchiveFormat.decode.
/// Returns null when the file is missing; throws on a malformed archive.
/// Used by the smoker's roundtrip check.
Future<({int entries, int media})?> readJournalCopy(String zipPath) async {
  final file = File(zipPath);
  if (!await file.exists()) return null;
  final input = InputFileStream(zipPath);
  try {
    final archive = ZipDecoder().decodeBuffer(input);
    String? manifestText;
    String? eventsText;
    String? mediaIndexText;
    for (final e in archive.files) {
      if (!e.isFile) continue;
      if (e.name == JournalArchiveFormat.manifestName) {
        manifestText = utf8.decode(e.content as List<int>);
      } else if (e.name == JournalArchiveFormat.eventsName) {
        eventsText = utf8.decode(e.content as List<int>);
      } else if (e.name == JournalArchiveFormat.mediaIndexName) {
        mediaIndexText = utf8.decode(e.content as List<int>);
      }
    }
    if (manifestText == null || eventsText == null || mediaIndexText == null) {
      throw const FormatException('Journal copy is missing required files.');
    }
    final data = JournalArchiveFormat.decode(
      manifestText: manifestText,
      eventsText: eventsText,
      mediaIndexText: mediaIndexText,
    );
    return (entries: data.entries.length, media: data.media.length);
  } finally {
    await input.close();
  }
}

/// Convenience: writes both artifacts and returns a combined report. The
/// caller supplies distinct names so passes do not overwrite each other.
/// Media counts are taken from the lists actually added to each archive,
/// not from a directory scan.
Future<NightscribeExportReport> exportBoth({
  required NightscribeLayers layers,
  required Directory outDir,
  required String stateName,
  required String copyName,
}) async {
  final stateResult = await exportStateZip(
    layers: layers,
    outDir: outDir,
    name: stateName,
  );
  final copyResult = await exportJournalCopy(
    layers: layers,
    outDir: outDir,
    name: copyName,
  );
  final copyStats = await readJournalCopy(copyResult.path);

  return NightscribeExportReport(
    stateZipPath: stateResult.path,
    journalCopyPath: copyResult.path,
    stateRoutines: layers.routineLayer.routines.length,
    stateFields: layers.fieldLayer.nodes.length,
    stateMedia: stateResult.media,
    journalEntries: copyStats?.entries ?? 0,
    journalMedia: copyResult.media,
    mediaIndex: copyStats?.media ?? 0,
  );
}