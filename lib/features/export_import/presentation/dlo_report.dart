// Собирает архив DLO и отдаёт его через системный лист «поделиться».

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/features/export_import/application/dlo_archive.dart';

Future<String> buildDloCopy(JournalLayer journal) async {
  final failures = journal.projectionFailures;
  final conflicts = await journal.repository.unresolvedImportConflicts();
  final payload = DloArchive.encode(failures: failures, conflicts: conflicts);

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
