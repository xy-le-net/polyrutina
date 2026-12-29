// Rubka data UI: invokes archive, compaction, storage, and media services.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/features/traces/application/providers.dart';
import 'package:polyrutina/features/fields/application/providers.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/shared/application/app_actions.dart';
import 'package:polyrutina/features/routines/application/providers.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/shared/application/downloads.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/widgets/action_row.dart';
import 'package:polyrutina/shared/presentation/widgets/dialog_frame.dart';
import 'package:polyrutina/shared/application/format.dart';
import 'package:polyrutina/shared/presentation/help_label.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';
import 'package:polyrutina/shared/presentation/widgets/notice_dialog.dart';
import 'package:polyrutina/shared/presentation/widgets/progress_dialog.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/app_layout.dart';
import 'package:polyrutina/features/traces/presentation/screens/media_viewer.dart';
import 'package:polyrutina/features/export_import/application/journal_compactor.dart';
import 'package:polyrutina/features/export_import/presentation/dlo_report.dart'
    show buildDloCopy;
import 'package:polyrutina/features/export_import/presentation/import_conflict_dialog.dart'
    show ImportConflictChoice, ImportConflictDialog;
import 'package:polyrutina/features/export_import/presentation/incoming_archive_handler.dart';
import 'package:polyrutina/features/export_import/presentation/report.dart';
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';

class RubkaData extends ConsumerStatefulWidget {
  const RubkaData({super.key});

  @override
  ConsumerState<RubkaData> createState() => _RubkaDataState();
}

class _RubkaDataState extends ConsumerState<RubkaData> {
  int _journalBytes = 0;
  int _mediaBytes = 0;
  int _exportsBytes = 0;
  int _importConflictCount = 0;
  bool _sizeLoaded = false;
  bool _compacting = false;

  // Journal layer subscription: diagnostics counts refresh on notify.
  Object? _journalListen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final journal = ref.read(journalLayerProvider);
    if (!identical(_journalListen, journal)) {
      if (_journalListen is ChangeNotifier) {
        (_journalListen as ChangeNotifier).removeListener(_onJournalChanged);
      }
      _journalListen = journal;
      journal.addListener(_onJournalChanged);
    }
    if (!_sizeLoaded) _refreshSize();
  }

  @override
  void dispose() {
    if (_journalListen is ChangeNotifier) {
      (_journalListen as ChangeNotifier).removeListener(_onJournalChanged);
    }
    super.dispose();
  }

  void _onJournalChanged() {
    if (mounted) setState(() {});
  }

  String _fmtSize(int bytes, Translate t) {
    if (bytes <= 0) return '0 ${t('size.b')}';
    if (bytes < 1024) return '$bytes ${t('size.b')}';
    final kb = bytes / 1024;
    if (kb < 1024) {
      final v = kb.round();
      return '${v < 1 ? 1 : v} ${t('size.kb')}';
    }
    final mb = kb / 1024;
    if (mb < 1024) {
      final v = mb.round();
      return '${v < 1 ? 1 : v} ${t('size.mb')}';
    }
    final gb = mb / 1024;
    final v = gb.round();
    return '${v < 1 ? 1 : v} ${t('size.gb')}';
  }

  // Save the raw SQLite file to Downloads, so the user can inspect or
  // hand it off. This is the file the journal lives in, not a snapshot.
  Future<void> _openJournalFile() async {
    final i18n = ref.read(i18nProvider)!;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'polyrutina.sqlite'));
      if (!await file.exists()) {
        if (!mounted) return;
        await showNotice(context, title: i18n.t('media.save_failed'));
        return;
      }
      final saved = await saveFileToDownloads(file);
      if (mounted) {
        await showNotice(
          context,
          title: i18n.t('media.saved'),
          subtitle: saved.name,
        );
      }
    } catch (error) {
      if (mounted) {
        await showNotice(
          context,
          title: i18n.t('media.save_failed'),
          subtitle: '$error',
        );
      }
    }
  }

  Future<void> _showMediaList() async {
    final i18n = ref.read(i18nProvider)!;
    final bort = ref.read(operationalLayerProvider);
    final rightHanded = bort.rightHanded;
    final scale = bort.scale;
    final traces = ref.read(traceLayerProvider).traces.values.toList();
    final routines = ref.read(routineLayerProvider);
    final entries = <_MediaListEntry>[];
    final seenPaths = <String>{};
    try {
      for (final trace in traces) {
        if (trace.deleted) continue;
        Routine? routine;
        for (final parentId in trace.parents) {
          routine = routines.findRoutine(parentId);
          if (routine != null) break;
        }
        final owner = routine == null
            ? i18n.t('media.orphan')
            : routine.name.isEmpty
            ? i18n.t('routine.no_name')
            : routine.name;
        for (var index = 0; index < trace.files.length; index++) {
          final file = trace.files[index];
          if (file.path.isEmpty || !seenPaths.add(file.path)) continue;
          final diskFile = File(file.path);
          final modified = await diskFile.exists()
              ? await diskFile.lastModified()
              : null;
          final modifiedAt = modified == null
              ? null
              : modified.millisecondsSinceEpoch ~/ 1000;
          entries.add(
            _MediaListEntry(
              trace: trace,
              file: file,
              fileIndex: index,
              owner: owner,
              ownerId: routine?.id,
              isOrphan: routine == null,
              date:
                  routine?.scheduledAt ??
                  routine?.completedAt ??
                  routine?.createdAt ??
                  modifiedAt ??
                  trace.id,
            ),
          );
        }
      }
    } on FileSystemException catch (error) {
      if (mounted) await showNotice(context, title: error.message);
      return;
    }
    entries.sort((a, b) {
      final dateCompare = b.date.compareTo(a.date);
      if (dateCompare != 0) return dateCompare;
      final traceCompare = b.trace.id.compareTo(a.trace.id);
      if (traceCompare != 0) return traceCompare;
      return a.fileIndex.compareTo(b.fileIndex);
    });
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) {
        final metrics = BortMetrics.of(ctx, compact: true);
        final margin =
            metrics.textSize(BortTextRole.base) *
            appAverageBaseCharacterWidth *
            2;
        return DialogFrame(
          onDismiss: () => Navigator.of(ctx).pop(),
          margin: margin,
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.96,
          maxWidth: MediaQuery.sizeOf(ctx).width - margin * 2,
          fillWidth: true,
          scrollable: false,
          child: Column(
            mainAxisSize: MainAxisSize.max,
            children: [
              DialogTitle(text: i18n.t('bort.media')),
              SizedBox(height: metrics.unit(0.4)),
              FixedListViewport(
                child: entries.isEmpty
                    ? Center(
                        child: Text(
                          i18n.t('media.none'),
                          style: TextStyle(
                            color: metrics.bort.mid,
                            fontSize: metrics.smallFontSize,
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final gap = metrics.unit(0.2);
                          // Three columns at scale 1.2, two at 2.0, four
                          // at 0.8: columns follow the scale, and the
                          // cell width divides the dialog width.
                          final columns = (3.6 / scale).round().clamp(1, 4);
                          final rows = <Widget>[];
                          final pending = <_MediaListEntry>[];
                          DateTime? currentDay;

                          Widget cell(_MediaListEntry entry, DateTime date) {
                            final mediaIcon = switch (entry.file.kind) {
                              MediaKind.audio => Icons.mic_none,
                              MediaKind.video => Icons.videocam_outlined,
                              MediaKind.geo => Icons.place_outlined,
                              _ => Icons.attach_file,
                            };
                            final preview =
                                entry.file.kind == MediaKind.photo &&
                                    entry.file.path.isNotEmpty
                                ? Image.file(
                                    File(entry.file.path),
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) => Icon(
                                          Icons.broken_image_outlined,
                                          color: metrics.bort.fg,
                                          size: metrics.numberFontSize,
                                        ),
                                  )
                                : Container(
                                    color: metrics.bort.bg,
                                    child: Center(
                                      child: Icon(
                                        mediaIcon,
                                        color: metrics.bort.fg,
                                        size: metrics.numberFontSize,
                                      ),
                                    ),
                                  );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () async {
                                    await Navigator.of(ctx).push<void>(
                                      MaterialPageRoute(
                                        builder: (_) => MediaViewer(
                                          traceId: entry.trace.id,
                                          objectId: entry.ownerId ?? 0,
                                          slot: entry.trace.slot,
                                          files: entry.trace.files,
                                          startIndex: entry.fileIndex,
                                          blockTitle: entry.trace.slot,
                                          routineTitle: entry.isOrphan
                                              ? i18n.t('media.orphan')
                                              : entry.owner,
                                          singleFile: true,
                                          parentRoutineId: entry.ownerId,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: metrics.bort.mid,
                                        width: metrics.stroke,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        metrics.radius * 0.5,
                                      ),
                                    ),
                                    padding: EdgeInsets.all(gap * 0.5),
                                    child: AspectRatio(
                                      aspectRatio: 1,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          metrics.radius * 0.35,
                                        ),
                                        child: preview,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: gap * 0.25),
                                Text(
                                  entry.owner,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: metrics.bort.fg,
                                    fontSize: metrics.smallFontSize,
                                  ),
                                ),
                                Text(
                                  '${entry.trace.slot} '
                                  '${_formatMediaTime(date)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: metrics.bort.mid,
                                    fontSize: metrics.smallFontSize,
                                  ),
                                ),
                              ],
                            );
                          }

                          void flush() {
                            if (pending.isEmpty) return;
                            final cells = <Widget>[];
                            for (var i = 0; i < columns; i++) {
                              if (i > 0) cells.add(SizedBox(width: gap));
                              if (i < pending.length) {
                                final entry = pending[i];
                                cells.add(
                                  Expanded(
                                    child: cell(
                                      entry,
                                      DateTime.fromMillisecondsSinceEpoch(
                                        entry.date * 1000,
                                      ),
                                    ),
                                  ),
                                );
                              } else {
                                cells.add(
                                  const Expanded(child: SizedBox.shrink()),
                                );
                              }
                            }
                            rows.add(
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: gap * 0.35,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: cells,
                                ),
                              ),
                            );
                            pending.clear();
                          }

                          for (final entry in entries) {
                            final date = DateTime.fromMillisecondsSinceEpoch(
                              entry.date * 1000,
                            );
                            final day = DateTime(
                              date.year,
                              date.month,
                              date.day,
                            );
                            if (currentDay == null ||
                                currentDay.year != day.year ||
                                currentDay.month != day.month ||
                                currentDay.day != day.day) {
                              flush();
                              currentDay = day;
                              rows.add(
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: metrics.unit(0.2),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Container(
                                          height: metrics.stroke,
                                          color: metrics.bort.mid,
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: gap,
                                        ),
                                        child: Text(
                                          _formatMediaDate(day, i18n.t),
                                          style: TextStyle(
                                            color: metrics.bort.fgsignal,
                                            fontSize: metrics.smallFontSize,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Container(
                                          height: metrics.stroke,
                                          color: metrics.bort.mid,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }
                            pending.add(entry);
                            if (pending.length == columns) flush();
                          }
                          flush();
                          return ListView(children: rows);
                        },
                      ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(vertical: metrics.unit(0.2)),
                child: Align(
                  // Near the thumb: right edge for the right hand,
                  // left edge for the left hand.
                  alignment: rightHanded
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: LinkText(
                    text: i18n.t('common.ok'),
                    fontSize: metrics.actionFontSize,
                    padding: metrics.actionPadding,
                    onTap: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatMediaDate(DateTime date, Translate t) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${t(weekdayKey(date.weekday))} ${two(date.day)}.${two(date.month)}.${date.year}';
  }

  String _formatMediaTime(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.hour)}:${two(date.minute)}';
  }

  Future<void> _refreshSize() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      var j = 0;
      for (final name in const [
        'polyrutina.sqlite',
        'polyrutina.sqlite-wal',
        'polyrutina.sqlite-shm',
        'journal_layer.json',
        'operational_layer.json',
        'routine_layer.json',
        'trace_layer.json',
        'field_layer.json',
        'install.json',
      ]) {
        final f = File(p.join(dir.path, name));
        if (await f.exists()) {
          j += await f.length();
        }
      }
      var m = 0;
      final mediaDir = Directory(p.join(dir.path, 'media'));
      if (await mediaDir.exists()) {
        await for (final e in mediaDir.list(recursive: true)) {
          if (e is File) m += await e.length();
        }
      }
      var x = 0;
      final exportsDir = Directory(p.join(dir.path, 'exports'));
      if (await exportsDir.exists()) {
        await for (final e in exportsDir.list(recursive: true)) {
          if (e is File) x += await e.length();
        }
      }
      final conflicts = await ref
          .read(journalLayerProvider)
          .repository
          .unresolvedImportConflicts();
      if (!mounted) return;
      setState(() {
        _journalBytes = j;
        _mediaBytes = m;
        _exportsBytes = x;
        _importConflictCount = conflicts.length;
        _sizeLoaded = true;
      });
    } catch (_) {}
  }

  Future<void> _reload() async {
    final bort = ref.read(operationalLayerProvider);
    final journal = ref.read(journalLayerProvider);
    final i18n = ref.read(i18nProvider)!;
    final reloadI18n = appActionsOf(context).reloadI18n;
    final lastId = await journal.lastEntryId();
    if (lastId <= bort.lastRereadId) {
      if (mounted) {
        await showNotice(context, title: i18n.t('bort.no_new'));
      }
      return;
    }
    await journal.reread();
    bort.setLastRereadId(lastId);
    await reloadI18n();
    bumpDataRefresh(ref);
    await _refreshSize();
    if (mounted) setState(() {});
  }

  Future<void> _deleteAll() async {
    final bort = ref.read(operationalLayerProvider);
    final journal = ref.read(journalLayerProvider);
    final afterJournalReset = appActionsOf(context).afterJournalReset;
    final i18n = ref.read(i18nProvider)!;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!mounted) return;
    final token = ProgressToken()..setIndeterminate(true);
    final nav = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      builder: (_) =>
          ProgressDialog(token: token, title: i18n.t('bort.delete')),
    );
    Object? error;
    try {
      await journal.clearAll();
      bort.setLastRereadId(await journal.lastEntryId());
      await afterJournalReset();
      await _refreshSize();
    } catch (e) {
      error = e;
    } finally {
      if (mounted) {
        if (nav.canPop()) nav.pop();
        setState(() {});
      }
    }
    if (error != null && mounted) {
      await showNotice(context, title: '${i18n.t('bort.delete')}: $error');
    }
  }

  Future<void> _compress() async {
    if (_compacting) return;
    final i18n = ref.read(i18nProvider)!;
    final journal = ref.read(journalLayerProvider);
    final routines = ref.read(routineLayerProvider);
    final traces = ref.read(traceLayerProvider);
    final fields = ref.read(fieldLayerProvider);
    final bort = ref.read(operationalLayerProvider);
    FocusManager.instance.primaryFocus?.unfocus();
    final token = ProgressToken();
    setState(() => _compacting = true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      builder: (_) =>
          ProgressDialog(token: token, title: i18n.t('bort.compress')),
    );
    CompactResult? result;
    Object? error;
    try {
      result = await JournalCompactor.compact(
        journal: journal,
        routineLayer: routines,
        traceLayer: traces,
        fieldLayer: fields,
        bort: bort,
        onProgress: (v) {
          if (!token.cancelled) token.report(v);
        },
      );
    } catch (e) {
      error = e;
    }
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      setState(() => _compacting = false);
    }
    await _refreshSize();
    if (!mounted) return;
    setState(() {});
    if (error != null) {
      await showNotice(context, title: '${i18n.t('bort.compress')}: $error');
      return;
    }
    if (result == null) return;
    if (result.unchanged) {
      await showNotice(context, title: i18n.t('compact.optimal'));
    } else {
      await showNotice(
        context,
        title: '${i18n.t('compact.done_prefix')} ${result.entriesDropped}',
        subtitle:
            '${i18n.t('compact.freed_prefix')} ${_fmtSize(result.bytesFreed, i18n.t)}',
      );
    }
  }

  Future<void> _export() async {
    final i18n = ref.read(i18nProvider)!;
    FocusManager.instance.primaryFocus?.unfocus();
    await ReportBuilder.build(
      ref.read(exportContextProvider),
      i18n,
      uiContext: context,
    );
    await _refreshSize();
    if (mounted) setState(() {});
  }

  Future<void> _exportCopy() async {
    final i18n = ref.read(i18nProvider)!;
    try {
      await ReportBuilder.buildFullCopy(
        ref.read(exportContextProvider),
        i18n,
        uiContext: context,
      );
    } catch (error) {
      if (mounted) await showNotice(context, title: '$error');
    }
    await _refreshSize();
    if (mounted) setState(() {});
  }

  Future<void> _exportDlo() async {
    final journal = ref.read(journalLayerProvider);
    try {
      await buildDloCopy(journal);
    } catch (error) {
      if (mounted) await showNotice(context, title: '$error');
    }
    await _refreshSize();
    if (mounted) setState(() {});
  }

  Future<void> _showDiagnostics({required JournalDiagnosticKind kind}) async {
    final i18n = ref.read(i18nProvider)!;
    final bort = ref.read(operationalLayerProvider);
    final journal = ref.read(journalLayerProvider);
    final all = journal.diagnostics.where((d) => d.kind == kind).toList();
    if (all.isEmpty) {
      await showNotice(context, title: i18n.t('import.empty'));
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          kind == JournalDiagnosticKind.noop
              ? i18n.t('bort.dlo.noop')
              : i18n.t('bort.dlo.damaged'),
        ),
        actionsAlignment: bort.rightHanded
            ? MainAxisAlignment.start
            : MainAxisAlignment.end,
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final d in all) ...[
                  Text(
                    d.projection +
                        (d.kind == JournalDiagnosticKind.noop &&
                                d.action.isNotEmpty
                            ? ' · ${d.action}'
                            : '') +
                        ((d.flags & 0x80) != 0 ? ' · ✎' : ''),
                  ),
                  SelectableText(d.sourceKey),
                  Text(d.error),
                  const Divider(),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(i18n.t('common.ok')),
          ),
        ],
      ),
    );
  }

  Future<void> _reviewImportConflicts() async {
    final i18n = ref.read(i18nProvider)!;
    final journal = ref.read(journalLayerProvider);
    final bort = ref.read(operationalLayerProvider);
    while (mounted) {
      final conflicts = await journal.repository.unresolvedImportConflicts();
      if (!mounted) return;
      if (conflicts.isEmpty) {
        await showNotice(context, title: i18n.t('import.empty'));
        break;
      }
      final conflict = conflicts.first;
      final choice = await showDialog<ImportConflictChoice>(
        context: context,
        builder: (dialogContext) =>
            ImportConflictDialog(conflict: conflict, i18n: i18n),
      );
      if (choice == null || !mounted) break;
      String? mergedBody;
      if (choice.resolution == 'merge') {
        mergedBody = await _mergeConflictFields(conflict, i18n);
        if (mergedBody == null) continue;
        if (!mounted) return;
      }
      try {
        await journal.resolveImportConflict(
          conflict.id,
          choice.resolution,
          mergedBody: mergedBody,
          resolvedBy: bort.deviceId,
        );
      } catch (error) {
        if (mounted) await showNotice(context, title: '$error');
        break;
      }
      if (choice.resolution == 'dead_letter') {
        if (mounted) {
          await showNotice(
            context,
            title: '${i18n.t('bort.dlo')}: ${conflict.existing.key}',
          );
        }
        break;
      }
    }
    await _refreshSize();
    if (mounted) setState(() {});
  }

  Future<String?> _mergeConflictFields(
    JournalImportConflict conflict,
    I18n i18n,
  ) async {
    final oldValue = jsonDecode(conflict.existing.body);
    final newValue = jsonDecode(conflict.incoming.body);
    if (oldValue is! Map<String, dynamic> ||
        newValue is! Map<String, dynamic>) {
      if (mounted) {
        await showNotice(context, title: i18n.t('import.merge_unavailable'));
      }
      return null;
    }
    final keys = {...oldValue.keys, ...newValue.keys}.toList()..sort();
    final choices = <String, bool>{};
    if (!mounted) return null;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final metrics = BortMetrics.of(context, compact: true);
          return AlertDialog(
            title: Text(i18n.t('import.merge')),
            content: SizedBox(
              width: 640,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final key in keys)
                      Row(
                        children: [
                          Expanded(flex: 2, child: Text(key)),
                          DropdownButton<bool>(
                            value: choices[key] ?? false,
                            items: [
                              DropdownMenuItem(
                                value: false,
                                child: Text(i18n.t('import.actual')),
                              ),
                              DropdownMenuItem(
                                value: true,
                                child: Text(i18n.t('import.candidate')),
                              ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setDialogState(() => choices[key] = value);
                            },
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              jsonEncode(
                                choices[key] == true
                                    ? newValue[key]
                                    : oldValue[key],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              ActionRow(
                near: LinkText(
                  text: i18n.t('import.merge'),
                  fontSize: metrics.actionFontSize,
                  padding: metrics.actionPadding,
                  onTap: () {
                    final merged = <String, dynamic>{};
                    for (final key in keys) {
                      final useNew = choices[key] ?? false;
                      if (useNew && newValue.containsKey(key)) {
                        merged[key] = newValue[key];
                      } else if (oldValue.containsKey(key)) {
                        merged[key] = oldValue[key];
                      }
                    }
                    Navigator.of(dialogContext).pop(jsonEncode(merged));
                  },
                ),
                far: LinkText(
                  text: i18n.t('common.cancel'),
                  fontSize: metrics.actionFontSize,
                  padding: metrics.actionPadding,
                  onTap: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _clearExports() async {
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final dir = await getApplicationDocumentsDirectory();
      final exportsDir = Directory(p.join(dir.path, 'exports'));
      if (await exportsDir.exists()) {
        await for (final e in exportsDir.list()) {
          if (e is File) await e.delete();
        }
      }
    } catch (_) {}
    await _refreshSize();
    if (mounted) setState(() {});
  }

  Future<void> _import() async {
    final i18n = ref.read(i18nProvider)!;
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
      allowMultiple: true,
    );
    if (!mounted) return;
    if (picked == null || picked.files.isEmpty) {
      await showNotice(context, title: i18n.t('import.cancelled'));
      return;
    }
    final paths = picked.files
        .map((file) => file.path)
        .whereType<String>()
        .toList();
    if (paths.isEmpty) {
      await showNotice(context, title: i18n.t('import.empty'));
      return;
    }
    await _runImport(paths);
  }

  Future<void> _runImport(List<String> paths) async {
    // The data refresh counter is bumped by runArchiveImport itself, so
    // build's ref.listen drives the sizes and conflict count.
    await runArchiveImport(context, ref, paths);
  }

  Future<void> _resetCache() async {
    final bort = ref.read(operationalLayerProvider);
    final journal = ref.read(journalLayerProvider);
    final afterJournalReset = appActionsOf(context).afterJournalReset;
    final i18n = ref.read(i18nProvider)!;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    final token = ProgressToken();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      builder: (_) => ProgressDialog(token: token, title: i18n.t('bort.reset')),
    );
    var succeeded = false;
    try {
      token.report(0.05);
      await bort.resetCache();
      token.report(0.30);
      await journal.reread();
      token.report(0.55);
      bort.setLastRereadId(await journal.lastEntryId());
      await afterJournalReset();
      token.report(0.80);
      await _refreshSize();
      token.report(1.0);
      succeeded = true;
    } catch (e, st) {
      debugPrint('reset failed: $e\n$st');
    } finally {
      if (mounted) {
        if (nav.canPop()) nav.pop();
        setState(() {});
      }
    }
    if (mounted) {
      await showNotice(
        context,
        title: succeeded
            ? i18n.t('bort.reset_done')
            : i18n.t('bort.reset_failed'),
      );
    }
  }

  Future<void> _shakeOrphans() async {
    final i18n = ref.read(i18nProvider)!;
    final traceLayer = ref.read(traceLayerProvider);
    final routineLayer = ref.read(routineLayerProvider);
    final fieldLayer = ref.read(fieldLayerProvider);
    final dir = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(dir.path, 'media'));
    if (!await mediaDir.exists()) {
      if (mounted) {
        await showNotice(context, title: i18n.t('bort.shake_none'));
      }
      return;
    }
    final used = traceLayer.attachedMediaNames(
      parentIds: routineLayer.routines.map((r) => r.id).toSet(),
      fieldIds: fieldLayer.nodes.keys.toSet(),
    );
    final files = <File>[];
    final directories = <Directory>[];
    try {
      await for (final entity in mediaDir.list(recursive: true)) {
        if (entity is File) files.add(entity);
        if (entity is Directory) directories.add(entity);
      }
    } catch (error, stackTrace) {
      debugPrint('media cleanup scan failed: $error\n$stackTrace');
      if (mounted) {
        await showNotice(
          context,
          title: i18n.t('bort.shake_failed'),
          subtitle: '$error',
        );
      }
      return;
    }
    var removed = 0;
    var freed = 0;
    var failed = 0;
    for (final file in files) {
      if (used.contains(p.basename(file.path))) continue;
      try {
        freed += await file.length();
        await file.delete();
        removed++;
      } catch (error, stackTrace) {
        failed++;
        debugPrint(
          'media cleanup failed for ${file.path}: $error\n$stackTrace',
        );
      }
    }
    directories.sort((a, b) => b.path.length.compareTo(a.path.length));
    for (final directory in directories) {
      try {
        if (await directory.list().isEmpty) await directory.delete();
      } catch (error, stackTrace) {
        failed++;
        debugPrint(
          'media directory cleanup failed for ${directory.path}: '
          '$error\n$stackTrace',
        );
      }
    }
    await _refreshSize();
    if (!mounted) return;
    setState(() {});
    if (removed == 0 && failed == 0) {
      await showNotice(context, title: i18n.t('bort.shake_none'));
    } else {
      await showNotice(
        context,
        title: removed > 0
            ? '${i18n.t('bort.shake_done_prefix')} $removed'
            : i18n.t('bort.shake_failed'),
        subtitle: [
          if (removed > 0)
            '${i18n.t('bort.shake_freed_prefix')} ${_fmtSize(freed, i18n.t)}',
          if (failed > 0) '${i18n.t('bort.shake_failed')}: $failed',
        ].join(' · '),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(operationalLayerProvider);
    ref.watch(i18nProvider);
    // Root-level archive imports bump the counter; refresh sizes and
    // conflict counts in response, even when this panel is off-screen.
    ref.listen<int>(dataRefreshTickProvider, (_, __) => _refreshSize());
    final bort = ref.read(operationalLayerProvider);
    final journal = ref.read(journalLayerProvider);
    final disputableCount = journal.disputableCount;
    final noopCount = journal.noopCount;
    final i18n = ref.read(i18nProvider)!;
    final fg = bort.fg;
    final mid = bort.mid;
    final bg = bort.bg;
    final fgsignal = bort.fgsignal;
    final side = PultScope.of(context).smallSide;
    final strokeW = side * bort.kStroke;
    final metrics = BortMetrics.of(context, compact: true);

    Widget divider() => Padding(
      padding: EdgeInsets.symmetric(vertical: side * 0.3),
      child: Container(height: strokeW, color: mid),
    );

    // Journal row: size in brackets next to the label, as a LinkText
    // that saves the raw SQLite file to Downloads. The reload pult
    // sits in the controls; delete and compress are its long-press
    // sub-pults.
    final journalRow = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            HelpLabel(
              helpKey: 'bort.journal',
              text: i18n.t('bort.journal'),
              style: TextStyle(color: fg),
              textAlign: TextAlign.end,
            ),
            Text(
              ' (',
              style: TextStyle(color: fgsignal, fontFamily: 'monospace'),
            ),
            LinkText(
              text: _fmtSize(_journalBytes, i18n.t),
              fontSize: metrics.numberFontSize,
              fontFamily: 'monospace',
              onTap: _openJournalFile,
            ),
            Text(
              ')',
              style: TextStyle(color: fgsignal, fontFamily: 'monospace'),
            ),
          ],
        ),
        controls: Pult(
          spec: PultSpec(
            id: 'reload',
            icon: Icons.refresh,
            confirm: true,
            onTap: _reload,
            longSubs: () => [
              PultSpec(
                id: 'delete',
                icon: Icons.delete_outline,
                label: i18n.t('bort.delete'),
                confirm: true,
                confirmTitle: i18n.t('bort.delete_all_confirm'),
                confirmLabel: i18n.t('bort.delete'),
                onTap: _deleteAll,
              ),
              PultSpec(
                id: 'compress',
                icon: Icons.compress,
                label: i18n.t('bort.compress'),
                confirm: true,
                confirmTitle: i18n.t('bort.compress'),
                confirmLabel: i18n.t('common.ok'),
                onTap: _compacting ? null : _compress,
              ),
            ],
          ),
          fg: fg,
          bg: bg,
          signal: fgsignal,
          overrideSize: side,
        ),
      ),
    );

    // Media row mirrors the journal row: size in brackets next to the
    // label, with the orphan-cleanup pult in the controls.
    final mediaRow = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            HelpLabel(
              helpKey: 'bort.media',
              text: i18n.t('bort.media'),
              style: TextStyle(color: fg),
              textAlign: TextAlign.end,
            ),
            Text(
              ' (',
              style: TextStyle(color: fgsignal, fontFamily: 'monospace'),
            ),
            LinkText(
              text: _fmtSize(_mediaBytes, i18n.t),
              fontSize: metrics.numberFontSize,
              fontFamily: 'monospace',
              onTap: _showMediaList,
            ),
            Text(
              ')',
              style: TextStyle(color: fgsignal, fontFamily: 'monospace'),
            ),
          ],
        ),
        controls: Pult(
          spec: PultSpec(
            id: 'shake',
            icon: Icons.cleaning_services,
            confirm: true,
            onTap: _shakeOrphans,
          ),
          fg: fg,
          bg: bg,
          signal: fgsignal,
          overrideSize: side,
        ),
      ),
    );

    // Diagnostic row: the DLO pult opens a sub-pult with four entries:
    // projection failures (disputable), unknown actions (noop), import
    // conflicts, and the DLO export. Each entry carries its count in
    // brackets when non-zero; entries with zero count are muted (mid
    // colour, disabled) and do not respond.
    final hasDiagnostics =
        disputableCount > 0 || _importConflictCount > 0 || noopCount > 0;
    final dloRow = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: HelpLabel(
          helpKey: 'bort.dlo',
          text: i18n.t('bort.dlo'),
          style: TextStyle(color: hasDiagnostics ? fgsignal : fg),
          textAlign: TextAlign.end,
        ),
        controls: Pult(
          spec: PultSpec(
            id: 'journal-dlo',
            icon: Icons.bug_report_outlined,
            subsBuilder: () => [
              PultSpec(
                id: 'dlo-projection',
                icon: Icons.broken_image,
                label:
                    '${i18n.t('bort.dlo.damaged')}'
                    '${disputableCount > 0 ? ' ($disputableCount)' : ''}',
                disabled: disputableCount == 0,
                onTap: disputableCount == 0
                    ? null
                    : () => _showDiagnostics(
                        kind: JournalDiagnosticKind.disputable,
                      ),
              ),
              PultSpec(
                id: 'dlo-noop',
                icon: Icons.insert_drive_file_outlined,
                label:
                    '${i18n.t('bort.dlo.noop')}'
                    '${noopCount > 0 ? ' ($noopCount)' : ''}',
                disabled: noopCount == 0,
                onTap: noopCount == 0
                    ? null
                    : () => _showDiagnostics(kind: JournalDiagnosticKind.noop),
              ),
              PultSpec(
                id: 'dlo-conflicts',
                icon: Icons.call_split,
                label:
                    '${i18n.t('import.conflicts_prefix')}'
                    ' $_importConflictCount',
                disabled: _importConflictCount == 0,
                onTap: _importConflictCount == 0
                    ? null
                    : _reviewImportConflicts,
              ),
              PultSpec(
                id: 'dlo-export',
                icon: Icons.upload,
                label: i18n.t('bort.dlo.export'),
                onTap: _exportDlo,
              ),
            ],
          ),
          fg: hasDiagnostics ? fgsignal : fg,
          bg: bg,
          signal: fgsignal,
          overrideSize: side,
        ),
      ),
    );

    final group1 = <Widget>[
      journalRow,
      mediaRow,
      dloRow,
      divider(),
      _pultRow(
        helpKey: 'bort.export',
        label: '${i18n.t('bort.export')} (${_fmtSize(_exportsBytes, i18n.t)})',
        fg: fg,
        pult: Pult(
          spec: PultSpec(
            id: 'export',
            icon: Icons.upload,
            subsBuilder: () => [
              PultSpec(
                id: 'export-state',
                icon: Icons.filter_alt_outlined,
                label: i18n.t('export.state'),
                onTap: _export,
              ),
              PultSpec(
                id: 'export-copy',
                icon: Icons.archive_outlined,
                label: i18n.t('export.copy'),
                onTap: _exportCopy,
              ),
            ],
            longSubs: () => [
              PultSpec(
                id: 'clear_exports',
                icon: Icons.delete_sweep,
                label: i18n.t('bort.exports_clear'),
                confirm: true,
                confirmTitle: i18n.t('bort.exports_clear_confirm'),
                confirmLabel: i18n.t('bort.delete'),
                onTap: _clearExports,
              ),
            ],
          ),
          fg: fg,
          bg: bg,
          signal: fgsignal,
          overrideSize: side,
        ),
      ),
      _pultRow(
        helpKey: 'bort.import',
        label: i18n.t('bort.import'),
        fg: fg,
        pult: Pult(
          spec: PultSpec(id: 'import', icon: Icons.download, onTap: _import),
          fg: fg,
          bg: bg,
          signal: fgsignal,
          overrideSize: side,
        ),
      ),
    ];

    final group2 = <Widget>[
      _pultRow(
        helpKey: 'bort.reset',
        label: i18n.t('bort.reset'),
        fg: fg,
        pult: Pult(
          spec: PultSpec(
            id: 'reset',
            icon: Icons.restart_alt,
            confirm: true,
            confirmTitle: i18n.t('bort.reset_confirm'),
            confirmLabel: i18n.t('bort.reset'),
            onTap: _resetCache,
          ),
          fg: fg,
          bg: bg,
          signal: fgsignal,
          overrideSize: side,
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [...group1, divider(), ...group2],
    );
  }

  Widget _pultRow({
    required String helpKey,
    required String label,
    required Widget pult,
    required Color fg,
  }) {
    final bort = ref.read(operationalLayerProvider);
    final side = PultScope.of(context).smallSide;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: RubkaColumns(
        side: side,
        rightHanded: bort.rightHanded,
        content: HelpLabel(
          helpKey: helpKey,
          text: label,
          style: TextStyle(color: fg),
          textAlign: TextAlign.end,
        ),
        controls: pult,
      ),
    );
  }
}

class _MediaListEntry {
  final Trace trace;
  final TraceFile file;
  final int fileIndex;
  final String owner;
  final int? ownerId;
  final bool isOrphan;
  final int date;

  const _MediaListEntry({
    required this.trace,
    required this.file,
    required this.fileIndex,
    required this.owner,
    required this.ownerId,
    required this.isOrphan,
    required this.date,
  });
}
