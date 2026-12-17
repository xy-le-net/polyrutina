// Imports conflict resolution dialog; actions ordered by hand.

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/localization/i18n.dart';
import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/widgets/action_row.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';

class ImportConflictChoice {
  const ImportConflictChoice(this.resolution);

  final String resolution;
}

class ImportConflictDialog extends StatelessWidget {
  const ImportConflictDialog({
    required this.conflict,
    required this.i18n,
    super.key,
  });

  final JournalImportConflict conflict;
  final I18n i18n;

  String _pretty(String body) {
    try {
      final decoded = jsonDecode(body);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      return body;
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = BortMetrics.of(context, compact: true);
    final style = TextStyle(
      fontFamily: 'monospace',
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurface,
    );

    // Resolver action: pops with the matching choice.
    LinkText resolver(String label, String resolution) => LinkText(
      text: label,
      fontSize: metrics.actionFontSize,
      padding: metrics.actionPadding,
      onTap: () => Navigator.of(context).pop(ImportConflictChoice(resolution)),
    );

    // Cancel pops with no choice; the dialog is dismissed unresolved.
    final cancel = LinkText(
      text: i18n.t('common.cancel'),
      fontSize: metrics.actionFontSize,
      padding: metrics.actionPadding,
      onTap: () => Navigator.of(context).pop(),
    );

    return AlertDialog(
      title: Text(i18n.t('import.conflict')),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${i18n.t('import.conflict.key')}: ${conflict.incoming.key}',
              ),
              const SizedBox(height: 8),
              Text(i18n.t('import.conflict.existing')),
              SelectableText(_pretty(conflict.existing.body), style: style),
              const SizedBox(height: 8),
              Text(i18n.t('import.conflict.incoming')),
              SelectableText(_pretty(conflict.incoming.body), style: style),
            ],
          ),
        ),
      ),
      actions: [
        ActionRow(
          dangerous: true,
          near: resolver(
            i18n.t('import.conflict.keep_existing'),
            'keep_existing',
          ),
          middle: [
            resolver(i18n.t('import.conflict.choose_new'), 'choose_new'),
            resolver(i18n.t('import.conflict.merge'), 'merge'),
            cancel,
          ],
          far: resolver(i18n.t('import.conflict.dead_letter'), 'dead_letter'),
        ),
      ],
    );
  }
}
