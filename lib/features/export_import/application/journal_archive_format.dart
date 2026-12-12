// Defines the versioned full-history ZIP manifest and immutable event records.

import 'dart:convert';

import 'package:polyrutina/core/domain/journal_entry.dart';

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
    'archive_path': archivePath,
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
  static const version = 1;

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
    final archivePaths = <String>{};
    for (final value in mediaIndex['files'] as List) {
      if (value is! Map) {
        throw const FormatException('Journal media index entry is invalid.');
      }
      final row = Map<String, dynamic>.from(value);
      final originKey = row['origin_key'];
      final sourcePath = row['source_path'];
      final archivePath = row['archive_path'];
      if (originKey is! String ||
          originKey.isEmpty ||
          sourcePath is! String ||
          sourcePath.isEmpty ||
          archivePath is! String ||
          !archivePath.startsWith('media/')) {
        throw const FormatException('Journal media mapping is invalid.');
      }
      if (!mediaSources.add('$originKey\n$sourcePath')) {
        throw const FormatException('Duplicate source media path.');
      }
      if (!archivePaths.add(archivePath)) {
        throw const FormatException('Duplicate archive media path.');
      }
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
