// Собирает архив DLO и отдаёт его через системный лист «поделиться».

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/features/export_import/application/dlo_archive.dart';

/// Builds the DLO document (three sections: disputable rows, unresolved
/// import conflicts, noop records), writes it to exports/, and hands it
/// to the system share sheet. Returns the written file's path.
Future<String> buildDloCopy(JournalLayer journal) async {
  final diagnostics = journal.diagnostics;
  final conflicts = await journal.repository.unresolvedImportConflicts();
  final payload = DloArchive.encode(
    diagnostics: diagnostics,
    conflicts: conflicts,
  );

  final dir = await getApplicationDocumentsDirectory();
  final exportsDir = Directory(p.join(dir.path, 'exports'));
  if (!await exportsDir.exists()) {
    await exportsDir.create(recursive: true);
  }
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final file = File(p.join(exportsDir.path, 'polyrutina_dlo_$stamp.json'));
  await file.writeAsString(payload, flush: true);

  await Share.shareXFiles([
    XFile(file.path, mimeType: 'application/json'),
  ], subject: p.basename(file.path));
  return file.path;
}
