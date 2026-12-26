// Stores extracted files locally under media/<sha256>.<ext>, keyed by the
// content hash so identical media is stored once.

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:polyrutina/features/export_import/application/import_media_repository.dart';

class LocalImportMediaRepository implements ImportMediaRepository {
  @override
  Future<String> save(String extension, List<int> bytes) async {
    final digest = sha256.convert(bytes).toString();
    final safeExtension = _safeExtension(extension);
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(documents.path, 'media'));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final target = File(p.join(directory.path, '$digest$safeExtension'));
    // Identical content is stored once: an existing file with this hash
    // is reused as-is.
    if (await target.exists()) return target.path;
    try {
      await target.writeAsBytes(bytes, flush: true);
      return target.path;
    } catch (_) {
      if (await target.exists()) await target.delete();
      rethrow;
    }
  }

  @override
  Future<void> delete(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  /// Keeps a short alphanumeric extension with a leading dot; anything
  /// else is dropped so the hash stays the only file name part.
  static String _safeExtension(String extension) {
    final trimmed = extension.trim();
    if (trimmed.isEmpty) return '';
    final withDot = trimmed.startsWith('.') ? trimmed : '.$trimmed';
    return RegExp(r'^\.[A-Za-z0-9]{1,10}$').hasMatch(withDot) ? withDot : '';
  }
}