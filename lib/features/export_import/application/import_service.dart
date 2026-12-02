// Coordinates manifest parsing, field remapping, media extraction, and import.

import 'dart:convert';
import 'dart:developer' as developer;

import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/export_import/application/import_archive_reader.dart';
import 'package:polyrutina/features/export_import/application/import_media_repository.dart';
import 'package:polyrutina/features/routines/application/routine_access.dart';
import 'package:polyrutina/features/traces/application/trace_access.dart';
import 'package:polyrutina/features/traces/domain/trace.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/domain/import_manifest.dart';
import 'package:polyrutina/features/fields/domain/field_node.dart';
import 'package:polyrutina/shared/application/format.dart';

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
  }) async {
    var total = const ImportResult();
    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      onProgress?.call(i / paths.length);
      try {
        total = total.merge(await _importZip(app, path));
      } catch (error, stackTrace) {
        developer.log(
          'Archive import skipped for $path',
          name: 'export_import',
          error: error,
          stackTrace: stackTrace,
        );
        total = total.merge(const ImportResult(skipped: 1));
      }
    }
    if (paths.isNotEmpty) onProgress?.call(1.0);
    return total;
  }

  Future<ImportResult> _importZip(ExportContext app, String path) async {
    final archive = await _archiveReader.read(path);
    final journalRowsBefore = await app.journal.lastEntryId();

    ImportArchiveEntry? dataFile;
    for (final entry in archive) {
      if (entry.name == 'data.json') {
        dataFile = entry;
        break;
      }
    }
    if (dataFile == null) {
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
    if (list.isEmpty && months.isEmpty) {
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
    // routines we are about to import.
    final needed = <String>{};
    for (final r in toImport) {
      for (final t in r.traces) {
        for (final f in t.files) {
          if (f.kind == MediaKind.geo) continue;
          if (f.name.isNotEmpty) needed.add(f.name);
        }
      }
    }

    final written = <String>[];
    final extracted = <String, String>{};
    var mediaBytes = 0;
    try {
      for (final file in archive) {
        if (!file.isFile) continue;
        if (!file.name.startsWith('media/')) continue;
        final rel = file.name.substring('media/'.length);
        final baseName = p.basename(rel);
        if (!needed.contains(baseName)) continue;

        final idx = app.settings.nextMediaIndex();
        final ext = p.extension(baseName);
        final safe = safeFileName(
          'media_${idx}_${app.settings.deviceId}_${app.settings.firstRunUnixSec}$ext',
        );
        final savedPath = await _mediaRepository.save(safe, file.content);
        written.add(savedPath);
        extracted[baseName] = savedPath;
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
      return ImportResult(skipped: skipped + 1);
    }

    // Phase 3: apply in one transaction; attempt to remove extracted media
    // if applying the journal changes fails.
    var imported = 0;
    var importedFields = 0;
    try {
      await app.journal.transaction(() async {
        final fieldIdMap = <int, int>{};

        // 3a. Restore field tree topology, if present.
        if (fieldList != null && toImport.isNotEmpty) {
          final fields = fieldList;
          int? defaultRootOldId;
          for (final f in fields) {
            if (f is! Map || f['is_root'] != true) continue;
            final oldId = (f['id'] as num?)?.toInt();
            if (oldId == null) continue;
            if (f['default_root'] == true) {
              defaultRootOldId = oldId;
              break;
            }
            defaultRootOldId ??= oldId;
          }

          for (final f in fields) {
            if (f is! Map) continue;
            final oldId = (f['id'] as num?)?.toInt();
            if (oldId == null) continue;
            if (oldId == defaultRootOldId && app.fieldLayer.rootId != null) {
              fieldIdMap[oldId] = app.fieldLayer.rootId!;
              continue;
            }
            final name = f['name'] as String? ?? '';
            final isRoot = f['is_root'] as bool? ?? false;

            FieldNode? existing;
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
                type: JournalType.fieldNode,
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
                  type: JournalType.fieldNode,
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

        // 3b. Apply series months.
        // The unified shift lives under field 0; the bort series too.
        // collapsed under 0 here — the last entry for a (year, month)
        // wins, which mirrors the single-state semantics of the
        // unified shift. A non-zero field id from the archive is
        // ignored for shift and bort kinds alike.
        for (final m in months) {
          final isUnified = m.kind == 'shift' || m.kind == 'bort';
          final targetFieldId = isUnified ? 0 : m.fieldId;
          app.settings.applySeriesMonth(
            m.kind,
            targetFieldId,
            m.year,
            m.month,
            m.days,
          );
        }

        // 3c. Apply routines, binding them to the new field IDs.
        for (final parsed in toImport) {
          await _applyParsed(app, parsed, extracted, fieldIdMap);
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

  Future<void> _rollback(List<String> written) async {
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
  }
}

Future<void> _applyParsed(
  ExportContext app,
  ParsedRoutine p,
  Map<String, String> extracted,
  Map<int, int> fieldIdMap,
) async {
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
  );
  if (p.name.isNotEmpty) {
    await routineLayer.renameRoutine(journal, r.id, p.name);
  }
  if (p.flags != 0) {
    await routineLayer.setFlags(journal, r.id, p.flags);
  }

  for (final b in p.blocks) {
    if (b.accumulator > 0) {
      await routineLayer.setBlockTime(
        journal,
        r.id,
        b.kind,
        b.accumulator,
        timeEdited: b.timeEdited,
      );
    }
  }

  // Schedule first, then notice: setNotice refuses to act when
  // there is no date, and the import must not depend on ordering
  // tricks in the layer.
  if (p.scheduledAt != null) {
    await routineLayer.setSchedule(journal, r.id, p.scheduledAt);
  }
  if (p.noticeSet) {
    await routineLayer.setNotice(journal, r.id, p.noticeBeforeSec);
  }
  if (p.completed) {
    await routineLayer.setCompleted(journal, r.id, true);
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
        );
        final full = <TraceItem>[];
        for (var i = 0; i < items.length; i++) {
          final done = i < t.items.length ? t.items[i].done : false;
          full.add(TraceItem(text: items[i], done: done));
        }
        if (full.any((e) => e.done)) {
          await traceLayer.updateItems(journal, id, full);
        }
      }
    } else if (t.text.isNotEmpty) {
      await traceLayer.createText(
        journal,
        slot: t.slot,
        text: t.text,
        parents: [r.id],
      );
    }

    for (final f in t.files) {
      String path = '';
      if (f.kind == MediaKind.geo) {
        // Geo: no file, only coordinates.
      } else {
        path = extracted[f.name] ?? '';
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
      );
    }
  }

  final live = routineLayer.findRoutine(r.id);
  if (live != null) {
    if (p.lastPulseAt != null) live.lastPulseAt = p.lastPulseAt;
    if (p.completedAt != null) live.completedAt = p.completedAt;
    await routineLayer.writeSnapshot(journal, live);
  }
}
