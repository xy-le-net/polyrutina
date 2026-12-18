// Сериализует диагностику журнала (disputable-строки, noop-записи и
// конфликты импорта) в один переносимый JSON-документ для выгрузки и
// последующего разбора.
//
// Три секции: disputable (строки журнала с сим флагом), conflicts
// (неразрешённые конфликты импорта, самодостаточные), noop (записи
// неведомых действий; секция присутствует всегда, пустая при
// отсутствии). Документ диагностический и передаточный, а не формат
// синхронизации.

import 'dart:convert';

import 'package:polyrutina/core/data/journal_repository.dart';
import 'package:polyrutina/core/domain/journal_types.dart';

class DloArchive {
  const DloArchive._();

  // Version 2: sections renamed (failures -> disputable), noop added,
  // conflicts carry the existing body inline.
  static const int version = 2;

  static String encode({
    required List<JournalDiagnostic> diagnostics,
    required List<JournalImportConflict> conflicts,
  }) {
    final disputable = <Map<String, Object?>>[];
    final noop = <Map<String, Object?>>[];
    for (final d in diagnostics) {
      final base = <String, Object?>{
        'source_journal_id': d.sourceJournalId,
        'source_key': d.sourceKey,
        'projection': d.projection,
        'stage': d.stage,
        'error': d.error,
        'failed_at': d.failedAt,
        'attempts': d.attempts,
        'correction': (d.flags & JournalFlag.correction) != 0,
      };
      if (d.kind == JournalDiagnosticKind.noop) {
        noop.add({...base, 'action': d.action});
      } else {
        disputable.add(base);
      }
    }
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
          'resolution': c.resolution,
        },
    ];
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'polyrutina-dlo',
      'version': version,
      'exported_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      'disputable': disputable,
      'conflicts': conflictsJson,
      'noop': noop,
    });
  }
}
