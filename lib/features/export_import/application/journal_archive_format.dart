// Defines the versioned full-history ZIP manifest and immutable event records,
// plus the shared content-addressed media archive path helpers.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';

/// Archive paths always use forward slashes; this normalizes a path that
/// may carry backslashes (for example, built on Windows).
String normalizeArchiveSlashes(String value) => value.replaceAll('\\', '/');

/// Keeps a short alphanumeric extension with a leading dot; anything else
/// is dropped so the content hash stays the whole file name.
String safeArchiveExtension(String extension) {
  final trimmed = extension.trim();
  if (trimmed.isEmpty) return '';
  final withDot = trimmed.startsWith('.') ? trimmed : '.$trimmed';
  return RegExp(r'^\.[A-Za-z0-9]{1,10}$').hasMatch(withDot) ? withDot : '';
}

/// Archive path for media content: `media/<sha256>.<ext>`, the SHA-256 of
/// the file bytes and a sanitized extension from [sourceName]. Identical
/// content maps to the same archive path.
Future<String> archivePathFor(File file, String sourceName) async {
  final bytes = await file.readAsBytes();
  final digest = sha256.convert(bytes).toString();
  final extension = safeArchiveExtension(_extensionOf(sourceName));
  return 'media/$digest$extension';
}

/// Archive path for media content already in memory.
String archivePathForBytes(List<int> bytes, String sourceName) {
  final digest = sha256.convert(bytes).toString();
  final extension = safeArchiveExtension(_extensionOf(sourceName));
  return 'media/$digest$extension';
}

/// Extension including the leading dot, or an empty string when the name
/// has none. Uses the last dot after the last path separator.
String _extensionOf(String name) {
  final slashed = normalizeArchiveSlashes(name);
  final slash = slashed.lastIndexOf('/');
  final dot = slashed.lastIndexOf('.');
  if (dot <= slash || dot == slashed.length - 1) return '';
  return slashed.substring(dot);
}

class JournalArchiveMedia {
  const JournalArchiveMedia({
    required this.originKey,
    required this.sourcePath,
    required this.archivePath,
  });

  final String originKey;
  final String sourcePath;
  final String archivePath;

  Map<String, Object> toJson() => {
    'origin_key': originKey,
    'source_path': sourcePath,
    // Archive paths always use forward slashes; normalize on the way out
    // so a Windows-built path never lands in the archive as-is.
    'archive_path': normalizeArchiveSlashes(archivePath),
  };
}

class JournalArchiveData {
  const JournalArchiveData({required this.entries, required this.media});

  final List<JournalEntry> entries;
  final List<JournalArchiveMedia> media;
}

class JournalArchiveFormat {
  static const manifestName = 'journal-copy.json';
  static const eventsName = 'journal.ndjson';
  static const mediaIndexName = 'media/index.json';
  static const formatName = 'polyrutina-journal-copy';
  // Version 2: media archive paths are content-addressed
  // (`media/<sha256>.<ext>`); version 1 archives are not read.
  static const version = 2;

  /// Archive media path: `media/` plus a 64-hex content hash plus an
  /// optional short alphanumeric extension. No nested directories.
  static final RegExp _archiveMediaPath = RegExp(
    r'^media/[0-9a-f]{64}(\.[A-Za-z0-9]{1,10})?$',
  );

  static String encodeManifest() => jsonEncode({
    'format': formatName,
    'version': version,
    'events': eventsName,
    'media_index': mediaIndexName,
  });

  static String encodeEvents(Iterable<JournalEntry> entries) => entries
      .map(
        (entry) => jsonEncode({
          'position': entry.id,
          'origin_key': entry.originKey,
          'seq': entry.seq,
          'source_id': entry.sourceId ?? entry.id,
          'time': entry.time,
          'flags': entry.flags,
          'type': entry.type,
          'body': entry.body,
        }),
      )
      .join('\n');

  static String encodeMediaIndex(Iterable<JournalArchiveMedia> media) =>
      jsonEncode({
        'version': version,
        'files': media.map((item) => item.toJson()).toList(),
      });

  static JournalArchiveData decode({
    required String manifestText,
    required String eventsText,
    required String mediaIndexText,
  }) {
    final manifest = _decodeObject(manifestText, 'manifest');
    if (manifest['format'] != formatName || manifest['version'] != version) {
      throw const FormatException('Unsupported journal copy format.');
    }
    if (manifest['events'] != eventsName ||
        manifest['media_index'] != mediaIndexName) {
      throw const FormatException('Journal copy paths are invalid.');
    }

    final entries = <({int position, JournalEntry entry})>[];
    final identities = <String>{};
    final sourceIds = <String>{};
    // Positions must be unique: the archive's local ordering key would
    // otherwise be ambiguous, and a downstream import could not place
    // two rows with the same position deterministically.
    final positions = <int>{};
    for (final line in const LineSplitter().convert(eventsText)) {
      if (line.trim().isEmpty) continue;
      final row = _decodeObject(line, 'journal event');
      final position = _positiveInt(row['position'], 'position');
      if (!positions.add(position)) {
        throw FormatException('Duplicate journal position: $position');
      }
      final originKey = row['origin_key'];
      if (originKey is! String || originKey.isEmpty) {
        throw const FormatException('Journal event origin key is invalid.');
      }
      final seq = _positiveInt(row['seq'], 'seq');
      final sourceId = _positiveInt(row['source_id'], 'source_id');
      final time = _integer(row['time'], 'time');
      final flags = _integer(row['flags'], 'flags');
      final type = _integer(row['type'], 'type');
      final body = row['body'];
      if (body is! String) {
        throw const FormatException('Journal event body must be text.');
      }
      final entry = JournalEntry(
        id: position,
        originKey: originKey,
        seq: seq,
        sourceId: sourceId,
        time: time,
        flags: flags,
        type: type,
        body: body,
      );
      if (!identities.add(entry.key)) {
        throw FormatException('Duplicate journal event identity: ${entry.key}');
      }
      if (!sourceIds.add('$originKey.$sourceId')) {
        throw FormatException(
          'Duplicate source journal ID $sourceId for $originKey.',
        );
      }
      entries.add((position: position, entry: entry));
    }
    entries.sort((a, b) => a.position.compareTo(b.position));

    final mediaIndex = _decodeObject(mediaIndexText, 'media index');
    if (mediaIndex['version'] != version || mediaIndex['files'] is! List) {
      throw const FormatException('Journal media index is invalid.');
    }
    final media = <JournalArchiveMedia>[];
    final mediaSources = <String>{};
    for (final value in mediaIndex['files'] as List) {
      if (value is! Map) {
        throw const FormatException('Journal media index entry is invalid.');
      }
      final row = Map<String, dynamic>.from(value);
      final originKey = row['origin_key'];
      final sourcePath = row['source_path'];
      final rawArchivePath = row['archive_path'];
      if (originKey is! String ||
          originKey.isEmpty ||
          sourcePath is! String ||
          sourcePath.isEmpty ||
          rawArchivePath is! String) {
        throw const FormatException('Journal media mapping is invalid.');
      }
      // Normalize slashes before validating: archives built on Windows
      // may carry backslashes, and the content-addressed pattern is
      // defined with forward slashes.
      final archivePath = normalizeArchiveSlashes(rawArchivePath);
      if (!_archiveMediaPath.hasMatch(archivePath)) {
        throw FormatException(
          'Journal media archive path is not content-addressed: $archivePath',
        );
      }
      if (!mediaSources.add('$originKey\n$sourcePath')) {
        throw const FormatException('Duplicate source media path.');
      }
      // Several source paths may share one archive file: the archive path
      // is content-addressed, so uniqueness applies to the source path,
      // not to the archive path.
      media.add(
        JournalArchiveMedia(
          originKey: originKey,
          sourcePath: sourcePath,
          archivePath: archivePath,
        ),
      );
    }
    return JournalArchiveData(
      entries: entries.map((item) => item.entry).toList(),
      media: media,
    );
  }

  static Map<String, dynamic> _decodeObject(String text, String label) {
    final value = jsonDecode(text);
    if (value is! Map<String, dynamic>) {
      throw FormatException('Journal $label must be a JSON object.');
    }
    return value;
  }

  static int _positiveInt(Object? value, String label) {
    if (value is! int || value <= 0) {
      throw FormatException('Journal $label must be a positive integer.');
    }
    return value;
  }

  static int _integer(Object? value, String label) {
    if (value is! int) {
      throw FormatException('Journal $label must be an integer.');
    }
    return value;
  }
}