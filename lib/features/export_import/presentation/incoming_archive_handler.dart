// Handles incoming archive intents at the app root, independently of Rubka UI.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:polyrutina/core/application/providers.dart';
import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/export_import/application/export_context.dart';
import 'package:polyrutina/features/export_import/application/import_service.dart';
import 'package:polyrutina/features/export_import/application/providers.dart';
import 'package:polyrutina/shared/application/app_actions.dart';
import 'package:polyrutina/shared/presentation/widgets/confirm_dialog.dart';
import 'package:polyrutina/shared/presentation/widgets/notice_dialog.dart';
import 'package:polyrutina/shared/presentation/widgets/progress_dialog.dart';

class IncomingArchiveHandler extends ConsumerStatefulWidget {
  const IncomingArchiveHandler({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<IncomingArchiveHandler> createState() =>
      _IncomingArchiveHandlerState();
}

class _IncomingArchiveHandlerState
    extends ConsumerState<IncomingArchiveHandler> {
  final List<String> _queue = [];
  final Set<String> _receivedPaths = {};
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _consumeIncomingArchivePaths();
    });
  }

  void _consumeIncomingArchivePaths() {
    final provider = ref.read(incomingArchivePathsProvider.notifier);
    final paths = List<String>.of(provider.state);
    if (paths.isEmpty) return;
    provider.state = const [];
    _queue.addAll(paths.where(_receivedPaths.add));
    _processQueue();
  }

  Future<void> _processQueue() async {
    if (_processing) return;
    _processing = true;
    try {
      while (_queue.isNotEmpty && mounted) {
        final path = _queue.removeAt(0);
        final i18n = ref.read(i18nProvider)!;
        try {
          final file = File(path);
          if (!await file.exists()) {
            if (mounted) {
              await showNotice(context, title: i18n.t('import.empty'));
            }
            continue;
          }
          if (!mounted) break;
          final accepted = await showConfirm(
            context,
            title: i18n.t('bort.import'),
            confirmLabel: i18n.t('bort.import'),
            cancelLabel: i18n.t('common.cancel'),
          );
          if (accepted && mounted) {
            await runArchiveImport(context, ref, [path]);
          }
        } on Exception catch (error, stackTrace) {
          debugPrint('Incoming archive import failed: $error\n$stackTrace');
          if (mounted) {
            await showNotice(context, title: '$error');
          }
        } finally {
          final file = File(path);
          if (await file.exists()) {
            try {
              await file.delete();
            } on FileSystemException catch (error) {
              if (mounted) {
                await showNotice(context, title: error.message);
              }
            }
          }
        }
      }
    } finally {
      _processing = false;
      if (_queue.isNotEmpty && mounted) {
        _processQueue();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<List<String>>(incomingArchivePathsProvider, (previous, next) {
      if (next.isNotEmpty) _consumeIncomingArchivePaths();
    });
    return widget.child;
  }
}

Future<void> runArchiveImport(
  BuildContext context,
  WidgetRef ref,
  List<String> paths, {
  Future<void> Function()? onImported,
}) async {
  final i18n = ref.read(i18nProvider)!;
  final actions = appActionsOf(context);
  final token = ProgressToken();
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    builder: (_) => ProgressDialog(token: token, title: i18n.t('bort.import')),
  );

  late final ImportResult result;
  try {
    result = await ref
        .read(archiveImportServiceProvider)
        .importArchives(
          app: ref.read(exportContextProvider),
          paths: paths,
          onProgress: token.report,
          onIndeterminate: token.setIndeterminate,
        );
    if (context.mounted) {
      await actions.afterJournalReset();
      await actions.refresh();
      // Signal the data panel to refresh even when it is not mounted.
      bumpDataRefresh(ref);
      await onImported?.call();
    }
  } catch (error, stackTrace) {
    debugPrint('Archive import failed: $error\n$stackTrace');
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    bumpDataRefresh(ref);
    await showNotice(context, title: '$error');
    return;
  }

  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop();

  if (result.routines == 0 &&
      result.media == 0 &&
      result.journalRows == 0 &&
      result.conflicts == 0 &&
      result.errors.isEmpty) {
    final title = i18n.t('import.empty');
    final subtitle = result.skipped > 0
        ? '${i18n.t('import.skipped_prefix')} ${result.skipped}'
        : null;
    await showNotice(context, title: title, subtitle: subtitle);
    return;
  }

  // Statistics grouped into sections (empty sections are omitted):
  // routines, fields, traces, media, journal, skipped, errors.
  String line(String prefix, int n) => '  ${i18n.t(prefix)} $n';
  final sections = <List<String>>[];

  final routines = <String>[
    if (result.routines > 0 || result.fields > 0) ...[
      if (result.routines > 0) line('import.routines_prefix', result.routines),
      if (result.fields > 0) line('import.fields_prefix', result.fields),
    ],
  ];
  if (routines.isNotEmpty) sections.add(routines);

  final traces = <String>[
    if (result.textTraces > 0) line('import.text_prefix', result.textTraces),
    if (result.checklistTraces > 0)
      line('import.checklist_prefix', result.checklistTraces),
  ];
  if (traces.isNotEmpty) sections.add(traces);

  final media = <String>[
    if (result.photoTraces > 0) line('import.photo_prefix', result.photoTraces),
    if (result.audioTraces > 0) line('import.audio_prefix', result.audioTraces),
    if (result.videoTraces > 0) line('import.video_prefix', result.videoTraces),
    if (result.fileTraces > 0) line('import.file_prefix', result.fileTraces),
    if (result.geoTraces > 0) line('import.geo_prefix', result.geoTraces),
    if (result.media > 0) line('import.media_prefix', result.media),
  ];
  if (media.isNotEmpty) sections.add(media);

  final journal = <String>[
    if (result.journalRows > 0) line('import.rows_prefix', result.journalRows),
    if (result.conflicts > 0)
      line('import.conflicts_prefix', result.conflicts),
  ];
  if (journal.isNotEmpty) sections.add(journal);

  final skipped = <String>[
    if (result.skipped > 0) line('import.skipped_prefix', result.skipped),
  ];
  if (skipped.isNotEmpty) sections.add(skipped);

  final errors = <String>[
    for (final error in result.errors) '  ${i18n.t('import.error_prefix')} $error',
  ];
  if (errors.isNotEmpty) sections.add(errors);

  final lines = <String>[
    for (var i = 0; i < sections.length; i++) ...[
      if (i > 0) '',
      ...sections[i],
    ],
  ];
  await showNotice(
    context,
    title: i18n.t('bort.import'),
    subtitle: lines.join('\n'),
  );
}
