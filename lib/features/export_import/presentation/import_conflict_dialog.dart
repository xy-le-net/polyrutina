// Диалог выбора разрешения конфликта импорта.

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/localization/i18n.dart';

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
    final style = TextStyle(
      fontFamily: 'monospace',
      fontSize: 12,
      color: Theme.of(context).colorScheme.onSurface,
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
        TextButton(
          onPressed: () => Navigator.of(
            context,
          ).pop(const ImportConflictChoice('keep_existing')),
          child: Text(i18n.t('import.conflict.keep_existing')),
        ),
        TextButton(
          onPressed: () => Navigator.of(
            context,
          ).pop(const ImportConflictChoice('choose_new')),
          child: Text(i18n.t('import.conflict.choose_new')),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(const ImportConflictChoice('merge')),
          child: Text(i18n.t('import.conflict.merge')),
        ),
        TextButton(
          onPressed: () => Navigator.of(
            context,
          ).pop(const ImportConflictChoice('dead_letter')),
          child: Text(i18n.t('import.conflict.dead_letter')),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(i18n.t('common.cancel')),
        ),
      ],
    );
  }
}
