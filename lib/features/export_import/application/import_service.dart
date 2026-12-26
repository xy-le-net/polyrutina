// Coordinates manifest parsing, field remapping, media extraction, and import.

import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/import_archive_reader.dart';
import 'package:polyrutina/features/export_import/application/import_media_repository.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';
import 'package:polyrutina/features/routines/application/routine_access.dart';
import 'package:polyrutina/features/traces/application/trace_access.dart';
import 'package:polyrutina/features/traces/domain/trace.dart';
import 'package:polyrutina/features/routines/domain/routine.dart'
    show RoutineLogEntry;
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/domain/import_manifest.dart';
import 'package:polyrutina/features/fields/domain/field_node.dart';

class ImportResult {
  final int routines;
  final int fields;
  final int media;
  final int textTraces;
  final int checklistTraces;
  final int audioTraces;
  final int photoTraces;
  final int videoTraces;
  final int fileTraces;
  final int geoTraces;
  final int journalRows;
  final int bytes;
  final int skipped;
  final int conflicts;
  final List<String> errors;

  const ImportResult({
    this.routines = 0,
    this.fields = 0,
    this.media = 0,
    this.textTraces = 0,
    this.checklistTraces = 0,
    this.audioTraces = 0,
    this.photoTraces = 0,
    this.videoTraces = 0,
    this.fileTraces = 0,
    this.geoTraces = 0,
    this.journalRows = 0,
    this.bytes = 0,
    this.skipped = 0,
    this.conflicts = 0,
    this.errors = const [],
  });

  ImportResult merge(ImportResult other) => ImportResult(
    routines: routines + other.routines,
    fields: fields + other.fields,
    media: media + other.media,
    textTraces: textTraces + other.textTraces,
    checklistTraces: checklistTraces + other.checklistTraces,
    audioTraces: audioTraces + other.audioTraces,
    photoTraces: photoTraces + other.photoTraces,
    videoTraces: videoTraces + other.videoTraces,
    fileTraces: fileTraces + other.fileTraces,
    geoTraces: geoTraces + other.geoTraces,
    journalRows: journalRows + other.journalRows,
    bytes: bytes + other.bytes,
    skipped: skipped + other.skipped,
    conflicts: conflicts + other.conflicts,
    errors: [...errors, ...other.errors],
  );
}

class ArchiveImportService {
  const ArchiveImportService({
    required ImportArchiveReader archiveReader,
    required ImportMediaRepository mediaRepository,
  }) : _archiveReader = archiveReader,
       _mediaRepository = mediaRepository;

  final ImportArchiveReader _archiveReader;
  final ImportMediaRepository _mediaRepository;

  Future<ImportResult> importArchives({
    required ExportContext app,
    required List<String> paths,
    void Function(double)? onProgress,
    void Function(bool)? onIndeterminate,
  }) async {
    var total = const ImportResult();
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      onProgress?.call(i / paths.length);
      try {
        total = total.merge(
          await _importZip(
            app,
            path,
            onIndeterminate: onIndeterminate,
            onProgress: (local) {
              // Global progress: completed archives + this archive's
              // share (1 / paths.length).
              onProgress?.call((i + local.clamp(0.0, 1.0)) / paths.length);
            },
          ),
        );
      } catch (error, stackTrace) {
        developer.log(
          'Archive import skipped for $path',
          name: 'export_import',
          error: error,
          stackTrace: stackTrace,
        );
        total = total.merge(ImportResult(skipped: 1, errors: ['$error']));
      }
    }
    onIndeterminate?.call(false);
    if (paths.isNotEmpty) onProgress?.call(1.0);
    return total;
  }

  Future<ImportResult> _importZip(
    ExportContext app,
    String path, {
    void Function(bool)? onIndeterminate,
    void Function(double)? onProgress,
  }) async {
    // Reading and decoding an archive has no measurable proportion.
    onIndeterminate?.call(true);
    final archive = await _archiveReader.read(path);
    final fullCopy = _entryByName(archive, JournalArchiveFormat.manifestName);
    if (fullCopy != null) {
      return _importJournalCopy(
        app,
        archive,
        fullCopy,
        onIndeterminate: onIndeterminate,
        onProgress: onProgress,
      );
    }
    final journalRowsBefore = await app.journal.lastEntryId();

    final dataFile = _entryByName(archive, 'data.json');
    if (dataFile == null) {
      onIndeterminate?.call(false);
      return const ImportResult(skipped: 1);
    }

    final dataStr = utf8.decode(dataFile.content);
    final Object? decoded = jsonDecode(dataStr);

    final list = <Map<String, dynamic>>[];
    List<dynamic>? fieldList;
    List<ParsedMonth> months = const [];
    if (decoded is Map) {
      final routines = decoded['routines'];
      if (routines is List) {
        for (final Object? e in routines) {
          if (e is Map) list.add(Map<String, dynamic>.from(e));
        }
      }
      if (decoded['fields'] is List) {
        fieldList = decoded['fields'] as List;
      }
      months = ImportManifest.parseSeries(Map<String, dynamic>.from(decoded));
    }
    // An archive that carries only the field tree (no routines, no
    // series) is not empty: the fields are restored below. Only a truly
    // empty archive (no routines, no series, no fields) is skipped.
    if (list.isEmpty && months.isEmpty && fieldList == null) {
      onIndeterminate?.call(false);
      return const ImportResult(skipped: 1);
    }

    // Phase 1: parse and skip already-present routines.
    final toImport = <ParsedRoutine>[];
    var skipped = 0;
    for (final raw in list) {
      final parsed = ImportManifest.parseRoutine(raw);
      if (parsed == null) continue;
      if (app.routineLayer.findRoutineBySourceKey(parsed.key) != null) {
        skipped++;
        continue;
      }
      toImport.add(parsed);
    }

    // Phase 2: extract media — only the files referenced by the
    // routines we are about to import. Keys are archive-relative media
    // paths, normalized to forward slashes.
    final needed = <String>{};
    for (final r in toImport) {
      for (final t in r.traces) {
        for (final f in t.files) {
          if (f.kind == MediaKind.geo) continue;
          final normalized = _normalizeArchiveMediaPath(f.name);
          if (normalized != null) needed.add(normalized);
        }
      }
    }

    final written = <String>[];
    final extracted = <String, String>{};
    var mediaBytes = 0;
    try {
      for (final file in archive) {
        if (!file.isFile) continue;
        final normalized = _normalizeArchiveMediaPath(file.name);
        if (normalized == null) continue;
        if (!needed.contains(normalized)) continue;

        final extension = p.extension(normalized);
        final savedPath = await _mediaRepository.save(extension, file.content);
        written.add(savedPath);
        extracted[normalized] = savedPath;
        mediaBytes += file.content.length;
      }
    } catch (error, stackTrace) {
      developer.log(
        'Archive media extraction failed',
        name: 'export_import',
        error: error,
        stackTrace: stackTrace,
      );
      await _rollback(written);
      onIndeterminate?.call(false);
      return ImportResult(skipped: skipped + 1);
    }

    // Phase 3: apply in one transaction; attempt to remove extracted media
    // if applying the journal changes fails.
    onIndeterminate?.call(false);
    var imported = 0;
    var importedFields = 0;
    try {
      await app.journal.transaction(() async {
        final fieldIdMap = <int, int>{};

        // 3a. Restore field tree topology, if present. Every field —
        // including roots — is created as a regular field node, the same
        // way a root is created by hand; the app's own root is neither
        // reused nor renamed (multiple roots are normal, and the app root
        // stays the "all fields" placeholder in the UI). The field tree
        // is restored regardless of how many routines are imported (all
        // routines may be skipped as duplicates, yet the fields are new).
        if (fieldList != null) {
          final fields = fieldList;

          for (final f in fields) {
            if (f is! Map) continue;
            final oldId = (f['id'] as num?)?.toInt();
            if (oldId == null) continue;
            final name = f['name'] as String? ?? '';
            final isRoot = f['is_root'] as bool? ?? false;

            Field? existing;
            for (final node in app.fieldLayer.nodes.values) {
              if (node.isRoot == isRoot && node.name == name) {
                existing = node;
                break;
              }
            }
            if (existing != null) {
              fieldIdMap[oldId] = existing.id;
            } else {
              final newId = await app.journal.log(
                type: JournalType.field,
                body: jsonEncode({
                  'action': 'create',
                  'name': name,
                  'is_root': isRoot,
                  'parents': <int>[],
                }),
              );
              fieldIdMap[oldId] = newId;
              importedFields++;
            }
          }

          for (final f in fields) {
            if (f is! Map) continue;
            final oldId = (f['id'] as num?)?.toInt();
            final newId = fieldIdMap[oldId];
            if (oldId == null || newId == null) continue;

            final oldParents =
                (f['parents'] as List?)
                    ?.map((e) => (e as num).toInt())
                    .toList() ??
                [];
            for (final oldParentId in oldParents) {
              final newParentId = fieldIdMap[oldParentId];
              if (newParentId != null) {
                await app.journal.log(
                  type: JournalType.field,
                  body: jsonEncode({
                    'action': 'attach',
                    'id': newId,
                    'parent': newParentId,
                  }),
                );
              }
            }
          }
        }

        // 3b. Apply series months. The journal record is written first
        // inside this transaction; the series is saved after the
        // transaction commits, so a rollback leaves the series untouched.
        for (final m in months) {
          final isUnified = m.kind == 'shift' || m.kind == 'bort';
          final targetFieldId = isUnified ? 0 : m.fieldId;
          await app.settings.applySeriesMonth(
            m.kind,
            targetFieldId,
            m.year,
            m.month,
            m.days,
          );
        }

        // 3c. Apply routines, binding them to the new field IDs.
        // Each routine's own createdAt seeds the journal timestamp, so a
        // historical archive lands with its own history, not wall clock.
        // Progress: report every 5% of the routine rows.
        final totalRoutines = toImport.length;
        final step = (totalRoutines / 20).ceil().clamp(1, totalRoutines);
        for (var i = 0; i < totalRoutines; i++) {
          final parsed = toImport[i];
          final parsedAt = parsed.createdAt > 0 ? parsed.createdAt : null;
          await _applyParsed(app, parsed, extracted, fieldIdMap, at: parsedAt);
          if ((i + 1) % step == 0 || i == totalRoutines - 1) {
            onProgress?.call((i + 1) / totalRoutines);
          }
        }
      });
      imported = toImport.length;
    } catch (error, stackTrace) {
      developer.log(
        'Archive journal import failed',
        name: 'export_import',
        error: error,
        stackTrace: stackTrace,
      );
      await _rollback(written);
      return ImportResult(skipped: skipped + 1);
    }

    var textTraces = 0;
    var checklistTraces = 0;
    var audioTraces = 0;
    var photoTraces = 0;
    var videoTraces = 0;
    var fileTraces = 0;
    var geoTraces = 0;
    for (final routine in toImport) {
      for (final trace in routine.traces) {
        if (trace.kind == TraceKind.checklist) {
          checklistTraces++;
        } else if (trace.text.isNotEmpty) {
          textTraces++;
        }
        for (final file in trace.files) {
          if (file.kind == MediaKind.audio) {
            audioTraces++;
          } else if (file.kind == MediaKind.photo) {
            photoTraces++;
          } else if (file.kind == MediaKind.video) {
            videoTraces++;
          } else if (file.kind == MediaKind.file) {
            fileTraces++;
          } else if (file.kind == MediaKind.geo) {
            geoTraces++;
          }
        }
      }
    }

    final journalRowsAfter = await app.journal.lastEntryId();
    return ImportResult(
      routines: imported,
      fields: importedFields,
      media: extracted.length,
      textTraces: textTraces,
      checklistTraces: checklistTraces,
      audioTraces: audioTraces,
      photoTraces: photoTraces,
      videoTraces: videoTraces,
      fileTraces: fileTraces,
      geoTraces: geoTraces,
      journalRows: journalRowsAfter > journalRowsBefore
          ? journalRowsAfter - journalRowsBefore
          : 0,
      bytes: mediaBytes,
      skipped: skipped,
    );
  }

  Future<ImportResult> _importJournalCopy(
    ExportContext app,
    List<ImportArchiveEntry> archive,
    ImportArchiveEntry manifestFile, {
    void Function(bool)? onIndeterminate,
    void Function(double)? onProgress,
  }) async {
    // Decoding the journal copy and its media index is unmeasurable.
    onIndeterminate?.call(true);
    final eventsFile = _entryByName(archive, JournalArchiveFormat.eventsName);
    final mediaIndexFile = _entryByName(
      archive,
      JournalArchiveFormat.mediaIndexName,
    );
    if (eventsFile == null || mediaIndexFile == null) {
      throw const FormatException('Journal copy is missing required files.');
    }
    final data = JournalArchiveFormat.decode(
      manifestText: utf8.decode(manifestFile.content),
      eventsText: utf8.decode(eventsFile.content),
      mediaIndexText: utf8.decode(mediaIndexFile.content),
    );
    final archiveFiles = <String, ImportArchiveEntry>{};
    for (final entry in archive) {
      if (!entry.isFile) continue;
      // Keys are normalized to forward slashes so an archive written on
      // Windows still matches the media-index paths.
      final normalized = entry.name.replaceAll('\\', '/');
      if (archiveFiles.containsKey(normalized)) {
        throw FormatException('Duplicate archive file: ${entry.name}');
      }
      archiveFiles[normalized] = entry;
    }
    final mediaBySource = <String, JournalArchiveMedia>{
      for (final media in data.media)
        '${media.originKey}\n${media.sourcePath}': media,
    };
    for (final entry in data.entries) {
      if (entry.type != JournalType.trace) continue;
      Object? decoded;
      try {
        decoded = jsonDecode(entry.body);
      } on FormatException {
        continue;
      }
      if (decoded is! Map<String, dynamic> || decoded['files'] is! List) {
        continue;
      }
      for (final value in decoded['files'] as List) {
        if (value is! Map<String, dynamic>) continue;
        final sourcePath = value['path'];
        if (sourcePath is! String || sourcePath.isEmpty) continue;
        if (!mediaBySource.containsKey('${entry.originKey}\n$sourcePath')) {
          throw FormatException(
            'Journal copy does not contain media referenced by ${entry.key}.',
          );
        }
      }
    }

    final existingByKey = {
      for (final entry in await app.journal.repository.all()) entry.key: entry,
    };
    final needsImport = <JournalEntry>[];
    var duplicates = 0;
    var conflicts = 0;
    for (final entry in data.entries) {
      if (!existingByKey.containsKey(entry.key)) {
        needsImport.add(entry);
        continue;
      }
      final result = await app.journal.importEntry(entry);
      if (result.status == JournalImportStatus.conflict) {
        conflicts++;
      } else {
        duplicates++;
      }
    }
    // A conflict means this incoming entry has the same immutable identity
    // (origin_key.seq) but a different body than the existing one. It has
    // already been recorded in journal_import_conflicts for manual
    // resolution. Blocking the entire archive on a single conflict turned
    // import into all-or-nothing; instead, insert the unconflicted entries
    // and let the user resolve conflicts per-entry. See ROADMAP: conflicts
    // are visible in Rubka next to the journal size.

    // Snapshot layer counts before the transaction so the dialog can show
    // real deltas (the journal copy does not carry the state manifest, so
    // counts come from the projection layer before/after).
    final before = _layerCounts(app);

    final written = <String>[];
    final savedMappings = <({String originKey, String sourcePath})>[];
    final localMediaPaths = <String, String>{};
    var mediaBytes = 0;
    try {
      for (final item in data.media) {
        final key = '${item.originKey}\n${item.sourcePath}';
        final existingPath = app.journal.localMediaPath(
          item.originKey,
          item.sourcePath,
        );
        if (existingPath != null && await File(existingPath).exists()) {
          localMediaPaths[key] = existingPath;
          continue;
        }
        final file = archiveFiles[item.archivePath];
        if (file == null) {
          throw FormatException('Journal copy is missing ${item.archivePath}.');
        }
        // The extension comes from the source or archive path; the
        // repository derives the name from the content hash.
        final extension = p.extension(item.sourcePath).isNotEmpty
            ? p.extension(item.sourcePath)
            : p.extension(item.archivePath);
        final savedPath = await _mediaRepository.save(extension, file.content);
        written.add(savedPath);
        localMediaPaths[key] = savedPath;
        mediaBytes += file.content.length;
      }

      // The journal transaction itself has no proportional progress.
      onIndeterminate?.call(false);
      var imported = 0;
      await app.journal.transaction(() async {
        for (final item in data.media) {
          final key = '${item.originKey}\n${item.sourcePath}';
          final localPath = localMediaPaths[key];
          if (localPath == null) {
            throw StateError('Imported media has no local path.');
          }
          await app.journal.saveImportedMediaMapping(
            originKey: item.originKey,
            sourcePath: item.sourcePath,
            localPath: localPath,
          );
          savedMappings.add((
            originKey: item.originKey,
            sourcePath: item.sourcePath,
          ));
        }
        // Progress: report every 5% of the journal rows being inserted.
        final totalRows = needsImport.length;
        final step = (totalRows / 20).ceil().clamp(1, totalRows);
        for (var i = 0; i < totalRows; i++) {
          final entry = needsImport[i];
          final result = await app.journal.importEntry(entry);
          if (result.status == JournalImportStatus.conflict) {
            // A race can only surface here if the same identity was inserted
            // by another writer between the pre-scan and this transaction.
            // Record it as a conflict rather than aborting the whole import.
            conflicts++;
          } else if (result.status == JournalImportStatus.inserted) {
            imported++;
          }
          if ((i + 1) % step == 0 || i == totalRows - 1) {
            onProgress?.call((i + 1) / totalRows);
          }
        }
      });
      final after = _layerCounts(app);
      return ImportResult(
        routines: max(0, after.routines - before.routines),
        fields: max(0, after.fields - before.fields),
        media: localMediaPaths.length,
        textTraces: max(0, after.text - before.text),
        checklistTraces: max(0, after.checklist - before.checklist),
        audioTraces: max(0, after.audio - before.audio),
        photoTraces: max(0, after.photo - before.photo),
        videoTraces: max(0, after.video - before.video),
        fileTraces: max(0, after.file - before.file),
        geoTraces: max(0, after.geo - before.geo),
        journalRows: imported,
        bytes: mediaBytes,
        skipped: duplicates,
        conflicts: conflicts,
      );
    } catch (_) {
      await _rollback(written, journal: app.journal, mappings: savedMappings);
      onIndeterminate?.call(false);
      rethrow;
    }
  }

  ImportArchiveEntry? _entryByName(
    List<ImportArchiveEntry> archive,
    String name,
  ) {
    for (final entry in archive) {
      if (entry.name == name) return entry;
    }
    return null;
  }

  /// Removes saved media files and, when given, the corresponding
  /// journal_media_mappings rows. Mappings saved inside a failed
  /// transaction are already rolled back by Drift; the explicit delete
  /// is defensive and clears anything left by a partial save.
  Future<void> _rollback(
    List<String> written, {
    JournalLayer? journal,
    List<({String originKey, String sourcePath})>? mappings,
  }) async {
    for (final path in written) {
      try {
        await _mediaRepository.delete(path);
      } catch (error, stackTrace) {
        developer.log(
          'Failed to roll back imported media at $path',
          name: 'export_import',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
    if (journal != null && mappings != null) {
      for (final m in mappings) {
        try {
          await journal.deleteImportedMediaMapping(
            originKey: m.originKey,
            sourcePath: m.sourcePath,
          );
        } catch (error, stackTrace) {
          developer.log(
            'Failed to roll back media mapping '
            '${m.originKey}/${m.sourcePath}',
            name: 'export_import',
            error: error,
            stackTrace: stackTrace,
          );
        }
      }
    }
  }
}

/// Normalizes an archive entry name to a media-relative path with forward
/// slashes; returns null for anything that is not a safe media path
/// (outside `media/`, absolute, or containing `.` or `..` segments).
String? _normalizeArchiveMediaPath(String name) {
  final slashed = name.replaceAll('\\', '/');
  if (!slashed.startsWith('media/')) return null;
  final parts = slashed.split('/');
  if (parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
    return null;
  }
  return slashed;
}

Future<void> _applyParsed(
  ExportContext app,
  ParsedRoutine p,
  Map<String, String> extracted,
  Map<int, int> fieldIdMap, {
  int? at,
}) async {
  final RoutineAccess routineLayer = app.routineLayer;
  final TraceAccess traceLayer = app.traceLayer;
  final JournalLayer journal = app.journal;

  final newFieldParents = <int>[];
  for (final oldParentId in p.fieldParents) {
    final newId = fieldIdMap[oldParentId];
    if (newId != null) newFieldParents.add(newId);
  }
  if (newFieldParents.isEmpty) {
    final rootId = app.fieldLayer.rootId;
    if (rootId != null) newFieldParents.add(rootId);
  }

  final r = await routineLayer.createRoutine(
    journal,
    sourceKey: p.key,
    createdAt: p.createdAt > 0 ? p.createdAt : null,
    fieldParents: newFieldParents,
    at: at,
  );
  if (p.name.isNotEmpty) {
    await routineLayer.renameRoutine(journal, r.id, p.name, at: at);
  }
  if (p.flags != 0) {
    await routineLayer.setFlags(journal, r.id, p.flags, at: at);
  }

  for (final b in p.blocks) {
    if (b.accumulator > 0) {
      await routineLayer.setBlockTime(
        journal,
        r.id,
        b.kind,
        b.accumulator,
        timeEdited: b.timeEdited,
        at: at,
      );
    }
  }

  // Schedule first, then repeat: the repeat series is anchored to the
  // first tick (scheduledAt), and setRepeat has no meaning without a
  // scheduled date on the routine.
  if (p.scheduledAt != null) {
    await routineLayer.setSchedule(journal, r.id, p.scheduledAt, journalAt: at);
  }
  if (p.repeatPeriodSec > 0) {
    await routineLayer.setRepeat(
      journal,
      r.id,
      p.repeatPeriodSec,
      until: p.repeatUntil,
      at: at,
    );
  }
  if (p.completed) {
    await routineLayer.setCompleted(journal, r.id, true, at: at);
  }

  for (final t in p.traces) {
    if (t.kind == TraceKind.checklist) {
      final items = t.items
          .where((it) => it.text.trim().isNotEmpty)
          .map((it) => it.text)
          .toList();
      if (items.isNotEmpty) {
        final id = await traceLayer.createChecklist(
          journal,
          slot: t.slot,
          items: items,
          parents: [r.id],
          at: at,
        );
        final full = <TraceItem>[];
        for (var i = 0; i < items.length; i++) {
          final done = i < t.items.length ? t.items[i].done : false;
          full.add(TraceItem(text: items[i], done: done));
        }
        if (full.any((e) => e.done)) {
          await traceLayer.updateItems(journal, id, full, at: at);
        }
      }
    } else if (t.text.isNotEmpty) {
      await traceLayer.createText(
        journal,
        slot: t.slot,
        text: t.text,
        parents: [r.id],
        at: at,
      );
    }

    for (final f in t.files) {
      String path = '';
      if (f.kind == MediaKind.geo) {
        // Geo: no file, only coordinates.
      } else {
        final normalized = _normalizeArchiveMediaPath(f.name);
        path = normalized != null ? (extracted[normalized] ?? '') : '';
        if (path.isEmpty) continue;
      }
      await traceLayer.attachFile(
        journal,
        objectId: r.id,
        slot: t.slot,
        file: TraceFile(
          kind: f.kind,
          path: path,
          name: f.name,
          lat: f.lat,
          lon: f.lon,
          acc: f.acc,
        ),
        at: at,
      );
    }
  }

  final live = routineLayer.findRoutine(r.id);
  if (live != null) {
    if (p.lastPulseAt != null) live.lastPulseAt = p.lastPulseAt;
    if (p.completedAt != null) live.completedAt = p.completedAt;
    // Tick/snooze state travels only in the snapshot: no journal event
    // records a specific tick answer, and snooze is relative; carrying
    // them in the snapshot keeps the import deterministic.
    if (p.lastAnsweredTick != null) live.lastAnsweredTick = p.lastAnsweredTick;
    if (p.snoozeUntil != null) live.snoozeUntil = p.snoozeUntil;
    // Copy the collapsed start/stop log from the manifest into the
    // routine body. Imported log entries are ordinary routine data:
    // they survive compaction and later replay, and they do not add
    // journal rows of their own.
    live.log
      ..clear()
      ..addAll([
        for (final e in p.log)
          RoutineLogEntry(kind: e.kind, start: e.start, end: e.end),
      ]);
    await routineLayer.writeSnapshot(journal, live, at: at);
  }
}

/// Counts non-deleted routines, field nodes, traces by kind, and trace
/// media by kind across the live layers. Used to compute the deltas
/// reported after a journal-copy import (the archive carries no state
/// manifest, so the counts come from the projection before/after).
({
  int routines,
  int fields,
  int text,
  int checklist,
  int audio,
  int photo,
  int video,
  int file,
  int geo,
})
_layerCounts(ExportContext app) {
  var routines = 0;
  for (final r in app.routineLayer.routines) {
    if (!r.deleted) routines++;
  }
  final fields = app.fieldLayer.nodes.length;
  var text = 0;
  var checklist = 0;
  var audio = 0;
  var photo = 0;
  var video = 0;
  var file = 0;
  var geo = 0;
  for (final t in app.traceLayer.traces.values) {
    if (t.deleted) continue;
    if (t.kind == TraceKind.checklist) {
      checklist++;
    } else if (t.text.isNotEmpty) {
      text++;
    }
    for (final f in t.files) {
      switch (f.kind) {
        case MediaKind.audio:
          audio++;
        case MediaKind.photo:
          photo++;
        case MediaKind.video:
          video++;
        case MediaKind.file:
          file++;
        case MediaKind.geo:
          geo++;
      }
    }
  }
  return (
    routines: routines,
    fields: fields,
    text: text,
    checklist: checklist,
    audio: audio,
    photo: photo,
    video: video,
    file: file,
    geo: geo,
  );
}
