// test/features/export_import/application/journal_archive_format_test.dart
// Unit tests for JournalArchiveFormat: manifest encoding, event and
// media-index decoding, and the strict structural checks the decoder
// enforces (bad manifest, bad version, bad paths, duplicate identity,
// duplicate source id, duplicate position, non-string body, malformed
// media index entries). Duplicate position is a recent addition and is
// the focus of its own group.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';

/// Builds one valid entry with the given identity and source id.
JournalEntry _entry({
  required int id,
  required int seq,
  required int sourceId,
  String originKey = 'origin-a',
  String body = '{}',
  int time = 1000,
  int flags = 0,
  int type = 1,
}) => JournalEntry(
  id: id,
  originKey: originKey,
  seq: seq,
  sourceId: sourceId,
  time: time,
  flags: flags,
  type: type,
  body: body,
);

/// Encodes a list of entries and a list of media into the three text
/// payloads the format expects. Callers vary the pieces they want to
/// break; the helpers below always build the rest validly.
({String manifest, String events, String mediaIndex}) _payloads({
  List<JournalEntry> entries = const [],
  List<JournalArchiveMedia> media = const [],
  String? manifestText,
  String? eventsText,
  String? mediaIndexText,
}) {
  return (
    manifest: manifestText ?? JournalArchiveFormat.encodeManifest(),
    events: eventsText ?? JournalArchiveFormat.encodeEvents(entries),
    mediaIndex: mediaIndexText ?? JournalArchiveFormat.encodeMediaIndex(media),
  );
}

/// Decodes the payloads and returns the result; throws on any validation
/// failure.
JournalArchiveData _decode({
  required String manifest,
  required String events,
  required String mediaIndex,
}) => JournalArchiveFormat.decode(
  manifestText: manifest,
  eventsText: events,
  mediaIndexText: mediaIndex,
);

void main() {
  // ------------------------------------------------------------------
  // Encoding
  // ------------------------------------------------------------------
  group('encode', () {
    test('manifest carries format, version, and the fixed paths', () {
      final manifest = jsonDecode(JournalArchiveFormat.encodeManifest());
      expect(manifest, isA<Map<String, dynamic>>());
      final m = manifest as Map<String, dynamic>;
      expect(m['format'], JournalArchiveFormat.formatName);
      expect(m['version'], JournalArchiveFormat.version);
      expect(m['events'], JournalArchiveFormat.eventsName);
      expect(m['media_index'], JournalArchiveFormat.mediaIndexName);
    });

    test('events serialize one JSON object per line', () {
      final text = JournalArchiveFormat.encodeEvents([
        _entry(id: 1, seq: 1, sourceId: 1),
        _entry(id: 2, seq: 2, sourceId: 2),
      ]);
      final lines = text.split('\n');
      expect(lines, hasLength(2));
      for (final line in lines) {
        final decoded = jsonDecode(line);
        expect(decoded, isA<Map<String, dynamic>>());
      }
    });

    test('empty event list encodes to an empty string', () {
      expect(JournalArchiveFormat.encodeEvents(const []), isEmpty);
    });

    test('media index serializes with version and file list', () {
      final text = JournalArchiveFormat.encodeMediaIndex([
        const JournalArchiveMedia(
          originKey: 'origin-a',
          sourcePath: '/tmp/a.jpg',
          archivePath: 'media/a.jpg',
        ),
      ]);
      final decoded = jsonDecode(text) as Map<String, dynamic>;
      expect(decoded['version'], JournalArchiveFormat.version);
      expect(decoded['files'], hasLength(1));
      final file = (decoded['files'] as List).first as Map<String, dynamic>;
      expect(file['origin_key'], 'origin-a');
      expect(file['source_path'], '/tmp/a.jpg');
      expect(file['archive_path'], 'media/a.jpg');
    });
  });

  // ------------------------------------------------------------------
  // Round-trip
  // ------------------------------------------------------------------
  group('round-trip', () {
    test('one entry survives encode and decode unchanged', () {
      final original = _entry(
        id: 7,
        seq: 42,
        sourceId: 7,
        originKey: 'origin-x',
        body: '{"hello":"world"}',
        time: 1700000000,
        flags: 3,
        type: 1,
      );
      final p = _payloads(entries: [original]);
      final decoded = _decode(
        manifest: p.manifest,
        events: p.events,
        mediaIndex: p.mediaIndex,
      );
      expect(decoded.entries, hasLength(1));
      final e = decoded.entries.single;
      expect(e.id, original.id);
      expect(e.originKey, original.originKey);
      expect(e.seq, original.seq);
      expect(e.sourceId, original.sourceId);
      expect(e.time, original.time);
      expect(e.flags, original.flags);
      expect(e.type, original.type);
      expect(e.body, original.body);
    });

    test('entries come back sorted by position, not by input order', () {
      final first = _entry(id: 5, seq: 5, sourceId: 5);
      final second = _entry(id: 1, seq: 1, sourceId: 1);
      final p = _payloads(entries: [first, second]);
      final decoded = _decode(
        manifest: p.manifest,
        events: p.events,
        mediaIndex: p.mediaIndex,
      );
      expect(decoded.entries.map((e) => e.id).toList(), [1, 5]);
    });

    test('media index survives encode and decode unchanged', () {
      const media = JournalArchiveMedia(
        originKey: 'origin-a',
        sourcePath: '/src/pic.jpg',
        archivePath: 'media/hash.jpg',
      );
      final p = _payloads(media: [media]);
      final decoded = _decode(
        manifest: p.manifest,
        events: p.events,
        mediaIndex: p.mediaIndex,
      );
      expect(decoded.media, hasLength(1));
      final m = decoded.media.single;
      expect(m.originKey, media.originKey);
      expect(m.sourcePath, media.sourcePath);
      expect(m.archivePath, media.archivePath);
    });
  });

  // ------------------------------------------------------------------
  // Manifest validation
  // ------------------------------------------------------------------
  group('manifest validation', () {
    test('rejects a non-object manifest', () {
      expect(
        () => _decode(
          manifest: '[]',
          events: '',
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects an unknown format name', () {
      final bad = jsonEncode({
        'format': 'something-else',
        'version': JournalArchiveFormat.version,
        'events': JournalArchiveFormat.eventsName,
        'media_index': JournalArchiveFormat.mediaIndexName,
      });
      expect(
        () => _decode(
          manifest: bad,
          events: '',
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects an unknown version', () {
      final bad = jsonEncode({
        'format': JournalArchiveFormat.formatName,
        'version': JournalArchiveFormat.version + 1,
        'events': JournalArchiveFormat.eventsName,
        'media_index': JournalArchiveFormat.mediaIndexName,
      });
      expect(
        () => _decode(
          manifest: bad,
          events: '',
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects an events path that does not match the contract', () {
      final bad = jsonEncode({
        'format': JournalArchiveFormat.formatName,
        'version': JournalArchiveFormat.version,
        'events': 'wrong.ndjson',
        'media_index': JournalArchiveFormat.mediaIndexName,
      });
      expect(
        () => _decode(
          manifest: bad,
          events: '',
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  // ------------------------------------------------------------------
  // Event validation
  // ------------------------------------------------------------------
  group('event validation', () {
    Map<String, Object?> baseEvent({
      int position = 1,
      String originKey = 'origin-a',
      int seq = 1,
      int sourceId = 1,
      int time = 1000,
      int flags = 0,
      int type = 1,
      Object? body = '{}',
    }) => {
      'position': position,
      'origin_key': originKey,
      'seq': seq,
      'source_id': sourceId,
      'time': time,
      'flags': flags,
      'type': type,
      'body': body,
    };

    String ndjson(List<Map<String, Object?>> rows) =>
        rows.map(jsonEncode).join('\n');

    test('rejects non-positive position', () {
      final events = ndjson([baseEvent(position: 0)]);
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: events,
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects empty origin key', () {
      final events = ndjson([baseEvent(originKey: '')]);
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: events,
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects non-string body', () {
      final events = ndjson([baseEvent(body: 42)]);
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: events,
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects duplicate identity (same origin_key.seq)', () {
      final events = ndjson([
        baseEvent(position: 1, seq: 7, sourceId: 7),
        baseEvent(position: 2, seq: 7, sourceId: 8),
      ]);
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: events,
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects duplicate source id for one origin', () {
      final events = ndjson([
        baseEvent(position: 1, seq: 1, sourceId: 99),
        baseEvent(position: 2, seq: 2, sourceId: 99),
      ]);
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: events,
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects duplicate position', () {
      final events = ndjson([
        baseEvent(position: 5, seq: 1, sourceId: 1),
        baseEvent(position: 5, seq: 2, sourceId: 2),
      ]);
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: events,
          mediaIndex: '{"version":1,"files":[]}',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('ignores blank lines between entries', () {
      final events =
          '\n'
          '${jsonEncode(baseEvent(position: 1, seq: 1, sourceId: 1))}\n'
          '\n';
      final decoded = _decode(
        manifest: JournalArchiveFormat.encodeManifest(),
        events: events,
        mediaIndex: '{"version":1,"files":[]}',
      );
      expect(decoded.entries, hasLength(1));
    });
  });

  // ------------------------------------------------------------------
  // Media index validation
  // ------------------------------------------------------------------
  group('media index validation', () {
    String index(List<Map<String, Object?>> files) =>
        jsonEncode({'version': JournalArchiveFormat.version, 'files': files});

    Map<String, Object?> file({
      String originKey = 'origin-a',
      String sourcePath = '/tmp/a.jpg',
      String archivePath = 'media/a.jpg',
    }) => {
      'origin_key': originKey,
      'source_path': sourcePath,
      'archive_path': archivePath,
    };

    test('rejects wrong version', () {
      final bad = jsonEncode({
        'version': JournalArchiveFormat.version + 1,
        'files': <Object>[],
      });
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: '',
          mediaIndex: bad,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects file entries that are not objects', () {
      final bad = jsonEncode({
        'version': JournalArchiveFormat.version,
        'files': [42],
      });
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: '',
          mediaIndex: bad,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects empty origin key', () {
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: '',
          mediaIndex: index([file(originKey: '')]),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects archive path outside media/', () {
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: '',
          mediaIndex: index([file(archivePath: 'other/a.jpg')]),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects duplicate source media path', () {
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: '',
          mediaIndex: index([
            file(archivePath: 'media/a.jpg'),
            file(archivePath: 'media/a2.jpg'),
          ]),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects duplicate archive path', () {
      expect(
        () => _decode(
          manifest: JournalArchiveFormat.encodeManifest(),
          events: '',
          mediaIndex: index([
            file(sourcePath: '/tmp/a.jpg', archivePath: 'media/same.jpg'),
            file(sourcePath: '/tmp/b.jpg', archivePath: 'media/same.jpg'),
          ]),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
