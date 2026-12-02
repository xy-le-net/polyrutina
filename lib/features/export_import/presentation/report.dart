// Builds and shares archives using ExportContext and ReportJson.

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/shared/presentation/widgets/progress_dialog.dart';
import 'package:polyrutina/features/export_import/application/report_json.dart';

Future<void> _buildArchiveIsolate(Map<String, dynamic> args) async {
  final zipPath = args['zipPath'] as String;
  final reportText = args['report'] as String;
  final jsonText = args['json'] as String;
  final mediaList = (args['media'] as List).cast<Map<String, String>>();

  final encoder = ZipFileEncoder();
  encoder.create(zipPath);

  final tmpDir = Directory(
    '${Directory(zipPath).parent.path}/tmp_zip_${DateTime.now().microsecondsSinceEpoch}',
  );
  await tmpDir.create();

  try {
    final reportFile = File('${tmpDir.path}/report.txt');
    await reportFile.writeAsString(reportText);
    encoder.addFile(reportFile, 'report.txt');

    final jsonFile = File('${tmpDir.path}/data.json');
    await jsonFile.writeAsString(jsonText);
    encoder.addFile(jsonFile, 'data.json');

    for (final m in mediaList) {
      final f = File(m['path']!);
      if (await f.exists()) {
        encoder.addFile(f, 'media/${m['name']}');
      }
    }
  } finally {
    encoder.close();
    try {
      await tmpDir.delete(recursive: true);
    } catch (_) {}
  }
}

/// Builds and shares full-project or single-routine export archives.
class ReportBuilder {
  static String _stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year.toString().padLeft(4, '0')}_'
        '${two(n.month)}_${two(n.day)}';
  }

  static String _truncateLabel(String s) {
    final safe = safeFileNameOr(s);
    if (safe.length > 50) return safe.substring(0, 50);
    return safe;
  }

  static Future<String?> build(
    ExportContext app,
    I18n i18n, {
    BuildContext? uiContext,
  }) async {
    final routines = <Routine>[];
    for (final r in app.routineLayer.routines) {
      routines.add(r);
    }
    if (routines.isEmpty) return null;
    return _buildAndShare(
      app,
      i18n,
      routines,
      objectKey: 'all',
      label: 'all',
      uiContext: uiContext,
    );
  }

  static Future<String?> buildSingle(
    ExportContext app,
    I18n i18n,
    int routineId, {
    BuildContext? uiContext,
  }) async {
    final r = app.routineLayer.findRoutine(routineId);
    if (r == null) return null;
    return _buildAndShare(
      app,
      i18n,
      [r],
      objectKey: 'routine_$routineId',
      label: _truncateLabel(r.name),
      uiContext: uiContext,
    );
  }

  static Future<String?> buildSelected(
    ExportContext app,
    I18n i18n,
    List<int> ids, {
    BuildContext? uiContext,
  }) async {
    final routines = <Routine>[];
    for (final id in ids) {
      final r = app.routineLayer.findRoutine(id);
      if (r != null) routines.add(r);
    }
    if (routines.isEmpty) return null;
    return _buildAndShare(
      app,
      i18n,
      routines,
      objectKey: 'selected',
      label: 'selected',
      uiContext: uiContext,
    );
  }

  static Future<String?> _buildAndShare(
    ExportContext app,
    I18n i18n,
    List<Routine> routines, {
    required String objectKey,
    required String label,
    BuildContext? uiContext,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();

    routines.sort((a, b) {
      if (a.completed != b.completed) {
        return a.completed ? 1 : -1;
      }
      return b.lastActionAt.compareTo(a.lastActionAt);
    });

    final token = ProgressToken();
    if (uiContext != null && uiContext.mounted) {
      showDialog<void>(
        context: uiContext,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        builder: (_) =>
            ProgressDialog(token: token, title: i18n.t('export.prep')),
      );
    }
    void report(double v) => token.report(v);

    report(0.02);
    final buf = StringBuffer();
    bool first = true;
    for (final r in routines) {
      if (!first) {
        buf.writeln();
        buf.writeln('─' * 40);
        buf.writeln();
      }
      first = false;
      _writeRoutine(buf, app, i18n, r);
    }
    if (token.cancelled) return null;

    report(0.05);
    final mediaFiles = <({String name, File file})>[];
    final seenNames = <String>{};
    final seenPaths = <String>{};
    final routineIds = routines.map((r) => r.id).toSet();
    for (final t in app.traceLayer.traces.values) {
      if (t.deleted) continue;
      if (!t.parents.any(routineIds.contains)) continue;
      for (final f in t.files) {
        if (f.path.isEmpty || !seenPaths.add(f.path)) continue;
        final file = File(f.path);
        if (!await file.exists()) continue;
        var name = f.name.isEmpty ? p.basename(f.path) : f.name;
        if (seenNames.contains(name)) {
          var i = 1;
          final base = p.basenameWithoutExtension(name);
          final ext = p.extension(name);
          while (seenNames.contains('${base}_$i$ext')) {
            i++;
          }
          name = '${base}_$i$ext';
        }
        seenNames.add(name);
        mediaFiles.add((name: name, file: file));
      }
    }
    if (token.cancelled) return null;

    final mediaList = <Map<String, String>>[];
    final mediaNamesByPath = <String, String>{};
    for (final m in mediaFiles) {
      mediaList.add({'name': m.name, 'path': m.file.path});
      mediaNamesByPath[m.file.path] = m.name;
    }

    final jsonObj = <String, dynamic>{
      'schema': ReportJson.schemaVersion,
      'fields': ReportJson.buildFields(app),
      'series': ReportJson.buildSeries(app),
      'routines': [
        for (final r in routines)
          ReportJson.buildRoutine(app, r, mediaNamesByPath: mediaNamesByPath),
      ],
    };

    report(0.2);
    final dir = await getApplicationDocumentsDirectory();
    final exportsDir = Directory(p.join(dir.path, 'exports'));
    if (!await exportsDir.exists()) await exportsDir.create(recursive: true);

    final idx = app.settings.nextExportIndex(objectKey);
    final stamp = _stamp();

    final name =
        'polyrutina_${label}_${stamp}_${idx}_${app.settings.deviceId}_${app.settings.firstRunUnixSec}.zip';
    final zipFile = File(p.join(exportsDir.path, name));

    try {
      await Isolate.run(
        () => _buildArchiveIsolate({
          'zipPath': zipFile.path,
          'report': buf.toString(),
          'json': jsonEncode(jsonObj),
          'media': mediaList,
        }),
      );
    } catch (_) {
      if (uiContext != null && uiContext.mounted) {
        Navigator.of(uiContext).pop();
      }
      return null;
    }

    report(0.85);
    final lastId = await app.journal.lastEntryId();
    app.settings.setLastExportId(lastId);

    report(1.0);
    if (uiContext != null && uiContext.mounted) {
      Navigator.of(uiContext).pop();
    }

    if (token.cancelled) return null;

    try {
      await Share.shareXFiles([
        XFile(zipFile.path, mimeType: 'application/zip'),
      ], subject: name);
    } catch (_) {}

    return zipFile.path;
  }

  static void _writeRoutine(
    StringBuffer buf,
    ExportContext app,
    I18n i18n,
    Routine r,
  ) {
    final mark = r.completed ? '✓' : '○';
    final name = r.name.isEmpty ? i18n.t('routine.no_name') : r.name;
    final stateText = r.completed
        ? i18n.t('report.completed')
        : i18n.t('report.in_progress');

    buf.writeln('$mark $name');
    buf.writeln('   ($stateText)');
    buf.writeln(
      '   ${i18n.t('routine.block.note')}: ${fmtDateFull(r.createdAt, i18n.t)}',
    );

    // Schedule first; notice printed only when a date exists — the
    // same invariant the card enforces.
    if (r.scheduledAt != null) {
      buf.writeln(
        '   ${i18n.t('routine.planned_title')}: '
        '${fmtDateFull(r.scheduledAt!, i18n.t)}',
      );
      if (r.noticeSet) {
        buf.writeln(
          '   ${i18n.t('routine.notice_title')}: '
          '${fmtNoticeTime(r.noticeBeforeSec)}',
        );
      }
    }
    buf.writeln();

    final slots = ['note', ...RoutineBlock.kinds];

    for (final kind in slots) {
      final b = r.blockOf(kind);
      final sec = b?.accumulatorSeconds ?? 0;
      final title = i18n.t('routine.block.$kind');

      final traces =
          app.traceLayer.traces.values
              .where(
                (t) => !t.deleted && t.parents.contains(r.id) && t.slot == kind,
              )
              .toList()
            ..sort((a, b) => a.id.compareTo(b.id));

      bool hasContent = sec > 0;
      for (final t in traces) {
        if (t.kind == TraceKind.text && t.text.trim().isNotEmpty) {
          hasContent = true;
        }
        if (t.files.isNotEmpty) {
          hasContent = true;
        }
        if (t.kind == TraceKind.checklist &&
            t.items.any((it) => it.text.trim().isNotEmpty)) {
          hasContent = true;
        }
      }

      if (!hasContent && kind != 'note') continue;
      if (!hasContent && kind == 'note' && traces.isEmpty) continue;

      if (sec > 0) {
        buf.writeln('   $title: ${fmtTime(sec, i18n.t)}');
      } else {
        buf.writeln('   $title');
      }

      for (final t in traces) {
        if (t.kind == TraceKind.text && t.text.trim().isNotEmpty) {
          for (final line in t.text.split('\n')) {
            buf.writeln('      $line');
          }
        }
      }

      final allFiles = traces.expand((t) => t.files).toList();
      if (allFiles.isNotEmpty) {
        final counts = <String, int>{};
        for (final f in allFiles) {
          counts[f.kind] = (counts[f.kind] ?? 0) + 1;
        }
        final parts = <String>[];
        const order = [
          MediaKind.audio,
          MediaKind.photo,
          MediaKind.video,
          MediaKind.geo,
          MediaKind.file,
        ];
        for (final k in order) {
          final n = counts[k];
          if (n == null) continue;
          parts.add('$n ${i18n.t('media.$k')}');
        }
        if (parts.isNotEmpty) {
          buf.writeln(
            '      ${i18n.t('media.attached')}: ${parts.join(', ')}.',
          );
        }
      }

      for (final g in allFiles.where((f) => f.kind == MediaKind.geo)) {
        final lat = g.lat?.toStringAsFixed(6) ?? '?';
        final lon = g.lon?.toStringAsFixed(6) ?? '?';
        final acc = g.acc?.toStringAsFixed(1) ?? '?';
        buf.writeln('      $lat, $lon (±$acc ${i18n.t('time.m')})');
      }

      for (final t in traces) {
        if (t.kind == TraceKind.checklist) {
          for (final it in t.items) {
            if (it.text.trim().isEmpty) continue;
            final m = it.done ? '✓' : '○';
            buf.writeln('      $m ${it.text}');
          }
        }
      }

      buf.writeln();
    }
  }
}
