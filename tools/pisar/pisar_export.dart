// tools/pisar/pisar_export.dart
// Exports the generated journal as a journal-copy ZIP and, optionally, a
// state data.json stub. Round-trip verification belongs to pisar_smoker;
// this file only writes artifacts.
//
// The journal-copy contract is defined by JournalArchiveFormat: manifest,
// NDJSON events with position/origin/seq, and a media index mapping each
// (origin_key, source_path) pair to a path inside the ZIP. Media content
// lives as files, never in event bodies, matching the application's own
// export format.
//
// File and directory names (the ZIP itself, the loose parts, the state
// stub, gen-params) come from PisarArtifacts, so a rename touches the
// tuning file rather than this one.

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';

import 'pisar_tuning.dart';

/// Result of an export pass: what was written and where. Null paths mean
/// that the corresponding artifact was skipped, either because it was
/// disabled in the config or because there was nothing to write.
class PisarExportReport {
  const PisarExportReport({
    this.zipPath,
    this.stateStubPath,
    this.eventsPath,
    this.manifestPath,
    this.mediaIndexPath,
    this.mediaCount = 0,
    this.entryCount = 0,
    this.warnings = const [],
  });

  /// Absolute path to the produced ZIP, or null when skipped.
  final String? zipPath;

  /// Absolute path to the state data.json stub, or null when skipped.
  final String? stateStubPath;

  /// Absolute path to the loose journal.ndjson file, if one was written.
  /// The same content lives inside the ZIP; the loose copy makes manual
  /// inspection possible without unzipping.
  final String? eventsPath;

  /// Absolute path to the loose manifest file, if one was written.
  final String? manifestPath;

  /// Absolute path to the loose media index file, if one was written.
  final String? mediaIndexPath;

  /// Number of media entries included in the ZIP.
  final int mediaCount;

  /// Number of journal entries included in the ZIP.
  final int entryCount;

  /// Non-fatal problems detected during export: duplicate positions,
  /// archive-path collisions, missing media files, malformed bodies. Each
  /// warning is a single human-readable line; the smoker treats a
  /// non-empty list as a soft signal, not a failure.
  final List<String> warnings;

  Map<String, Object?> toJson() => {
    'zip_path': zipPath,
    'state_stub_path': stateStubPath,
    'events_path': eventsPath,
    'manifest_path': manifestPath,
    'media_index_path': mediaIndexPath,
    'media_count': mediaCount,
    'entry_count': entryCount,
    'warnings': warnings,
  };
}

/// Writes the journal copy and, when requested, the state data.json stub.
/// The ZIP always contains the manifest, the NDJSON events, the media
/// index, and every media file referenced by a trace. The gen-params.json
/// produced earlier by the pipeline is added as well when present, so
/// the ZIP is self-describing without a sibling file.
///
/// The loose manifest/events/media-index files are written alongside the
/// ZIP for inspection. They carry the same content as the archive, so
/// manual debugging does not require unzipping. The loose copies are
/// deliberately not deleted by a later pass: they are diagnostic and
/// harmless to keep.
Future<PisarExportReport> exportJournalCopy({
  required JournalLayer journal,
  required Directory outDir,
  required Directory exportsDir,
  required bool includeStateZip,
}) async {
  final entries = await journal.all();
  final warnings = <String>[];

  // -- Collect media references. ---------------------------------------
  //
  // Only trace entries carry files. A trace's files list holds paths into
  // the local filesystem; the archive path is built from the entry's seq
  // and the file's basename, so two traces with the same basename but
  // different seqs never collide.
  final mediaFiles = <JournalArchiveMedia>[];
  final positions = <int>{};
  final seenArchivePaths = <String>{};
  // The same physical file can be referenced by more than one trace: a
  // duplicated routine copies its traces verbatim, keeping the source
  // path. The media index keys on (origin_key, source_path), so only the
  // first reference gets an entry; subsequent traces resolve the same
  // path through the media mapping on import.
  final seenSourcePaths = <String>{};

  for (final entry in entries) {
    if (!positions.add(entry.id)) {
      warnings.add('duplicate position ${entry.id} in journal.ndjson');
    }
    if (entry.type != JournalType.trace) continue;
    Object? decoded;
    try {
      decoded = jsonDecode(entry.body);
    } on FormatException {
      // A malformed trace body is an injected failure; the media scan
      // cannot resolve its files, and that is expected. Not a warning.
      continue;
    }
    if (decoded is! Map<String, dynamic>) continue;
    final files = decoded['files'];
    if (files is! List) continue;
    for (final value in files) {
      if (value is! Map<String, dynamic>) continue;
      final path = value['path'];
      if (path is! String || path.isEmpty) continue;
      final sourceKey = '${entry.originKey}\n$path';
      if (!seenSourcePaths.add(sourceKey)) continue;
      final fileName = p.basename(path);
      // Include the origin key in the archive path. Within a single pisar
      // run there is only one origin, but the archive format contract
      // keys media on (origin_key, source_path). Two origins with the
      // same seq and basename would otherwise silently overwrite each
      // other. The 'media/' prefix is part of the archive layout, not a
      // filesystem path, so it stays here rather than moving into
      // PisarArtifacts.
      final archivePath = 'media/${entry.originKey}/${entry.seq}/$fileName';
      if (!seenArchivePaths.add(archivePath)) {
        warnings.add('archive path collision $archivePath');
      }
      mediaFiles.add(
        JournalArchiveMedia(
          originKey: entry.originKey,
          sourcePath: path,
          archivePath: archivePath,
        ),
      );
    }
  }

  // -- Write loose parts. ---------------------------------------------
  final manifest = JournalArchiveFormat.encodeManifest();
  final events = JournalArchiveFormat.encodeEvents(entries);
  final mediaIndex = JournalArchiveFormat.encodeMediaIndex(mediaFiles);

  final manifestPath = p.join(
    exportsDir.path,
    JournalArchiveFormat.manifestName,
  );
  final eventsPath = p.join(exportsDir.path, JournalArchiveFormat.eventsName);
  final mediaIndexPath = p.join(
    exportsDir.path,
    JournalArchiveFormat.mediaIndexName,
  );

  File(manifestPath).writeAsStringSync(manifest);
  File(eventsPath).writeAsStringSync(events);
  Directory(p.dirname(mediaIndexPath)).createSync(recursive: true);
  File(mediaIndexPath).writeAsStringSync(mediaIndex);

  // -- Build the ZIP. --------------------------------------------------
  final archive = Archive();

  // Adds a string as a UTF-8 file inside the archive. The helper keeps
  // the byte-length bookkeeping in one place so callers do not repeat it.
  void addString(String name, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  addString(JournalArchiveFormat.manifestName, manifest);
  addString(JournalArchiveFormat.eventsName, events);
  addString(JournalArchiveFormat.mediaIndexName, mediaIndex);

  // gen-params.json is written earlier by the pipeline; when present it
  // rides along inside the archive so the ZIP is self-describing.
  final genParamsPath = p.join(exportsDir.path, PisarArtifacts.genParamsFile);
  if (File(genParamsPath).existsSync()) {
    addString(
      PisarArtifacts.genParamsFile,
      File(genParamsPath).readAsStringSync(),
    );
  }

  // Media files are copied byte-for-byte. Missing source files are a
  // soft warning: the generator wrote them, so a missing one usually
  // means the fixture directory was pruned between passes.
  for (final m in mediaFiles) {
    final f = File(m.sourcePath);
    if (!f.existsSync()) {
      warnings.add('missing media file ${m.sourcePath}');
      continue;
    }
    final bytes = f.readAsBytesSync();
    archive.addFile(ArchiveFile(m.archivePath, bytes.length, bytes));
  }

  final zipBytes = ZipEncoder().encode(archive);
  if (zipBytes == null) {
    throw StateError('ZipEncoder().encode returned null');
  }
  final zipPath = p.join(exportsDir.path, PisarArtifacts.journalZipFile);
  File(zipPath).writeAsBytesSync(zipBytes);

  // -- State data.json stub. -------------------------------------------
  //
  // The stub is deliberately minimal: pisar is not a live app, and the
  // state ZIP contract requires a data.json even when the app features
  // that would populate it are absent. The stub carries the schema marker
  // and an explicit note so a reader does not mistake it for a full state
  // export. Importing it back is a no-op on the routine/field side, which
  // is what makes it safe to include in fixtures.
  String? stateStubPath;
  if (includeStateZip) {
    final stub = <String, dynamic>{
      'schema': 1,
      'stub': true,
      'note':
          'pisar state stub; full state export requires live feature layers',
      'routines': <dynamic>[],
      'fields': <dynamic>[],
      'series': <String, dynamic>{},
    };
    stateStubPath = p.join(exportsDir.path, PisarArtifacts.stateStubFile);
    File(
      stateStubPath,
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(stub));
  }

  return PisarExportReport(
    zipPath: zipPath,
    stateStubPath: stateStubPath,
    eventsPath: eventsPath,
    manifestPath: manifestPath,
    mediaIndexPath: mediaIndexPath,
    mediaCount: mediaFiles.length,
    entryCount: entries.length,
    warnings: warnings,
  );
}

/// Reads a journal-copy ZIP back into a list of entries, using the same
/// strict decoder the application uses. Returns null when the file is
/// missing; throws when the file is present but malformed, which the
/// smoker treats as a failure rather than a warning. Kept here so the
/// smoker and any future re-import path share one reader.
Future<List<JournalEntry>?> readJournalCopy(String zipPath) async {
  final file = File(zipPath);
  if (!file.existsSync()) return null;
  final archive = ZipDecoder().decodeBytes(file.readAsBytesSync());
  String? manifestText;
  String? eventsText;
  String? mediaIndexText;
  for (final f in archive.files) {
    if (!f.isFile) continue;
    final content = f.content;
    if (content is! List<int>) continue;
    final text = utf8.decode(content);
    switch (f.name) {
      case JournalArchiveFormat.manifestName:
        manifestText = text;
      case JournalArchiveFormat.eventsName:
        eventsText = text;
      case JournalArchiveFormat.mediaIndexName:
        mediaIndexText = text;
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
  return data.entries;
}
