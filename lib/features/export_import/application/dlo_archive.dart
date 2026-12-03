// Сериализует неразрешённые мёртвые письма и конфликты импорта в один
// переносимый JSON-документ для выгрузки и последующего разбора.

import 'dart:convert';

import 'package:polyrutina/core/data/journal_repository.dart';

class DloArchive {
  const DloArchive._();

  static const int version = 1;

  static String encode({
    required List<JournalProjectionFailure> failures,
    required List<JournalImportConflict> conflicts,
  }) {
    final failuresJson = <Map<String, Object?>>[
      for (final f in failures)
        {
          'source_journal_id': f.sourceJournalId,
          'source_key': f.sourceKey,
          'projection': f.projection,
          'stage': f.stage,
          'error': f.error,
          'failed_at': f.failedAt,
          'attempts': f.attempts,
        },
    ];
    final conflictsJson = <Map<String, Object?>>[
      for (final c in conflicts)
        {
          'id': c.id,
          'existing_key': c.existing.key,
          'existing_source_id': c.existing.sourceId,
          'existing_time': c.existing.time,
          'existing_flags': c.existing.flags,
          'existing_type': c.existing.type,
          'existing_body': c.existing.body,
          'incoming_key': c.incoming.key,
          'incoming_source_id': c.incoming.sourceId,
          'incoming_time': c.incoming.time,
          'incoming_flags': c.incoming.flags,
          'incoming_type': c.incoming.type,
          'incoming_body': c.incoming.body,
          'created_at': c.createdAt,
        },
    ];
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'polyrutina-dlo',
      'version': version,
      'exported_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      'failures': failuresJson,
      'conflicts': conflictsJson,
    });
  }
}
