import 'package:flutter_test/flutter_test.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/features/export_import/application/journal_archive_format.dart';

void main() {
  test('round-trips an immutable event envelope and media references', () {
    const entry = JournalEntry(
      id: 8,
      sourceId: 5,
      originKey: 'origin-a',
      seq: 3,
      time: 123,
      flags: 4,
      type: 1,
      body: '{"action":"rename"}',
    );
    const media = JournalArchiveMedia(
      originKey: 'origin-a',
      sourcePath: 'C:/media/a.jpg',
      archivePath: 'media/abc.jpg',
    );

    final decoded = JournalArchiveFormat.decode(
      manifestText: JournalArchiveFormat.encodeManifest(),
      eventsText: JournalArchiveFormat.encodeEvents([entry]),
      mediaIndexText: JournalArchiveFormat.encodeMediaIndex([media]),
    );

    final restored = decoded.entries.single;
    expect(restored.id, entry.id);
    expect(restored.sourceId, entry.sourceId);
    expect(restored.key, entry.key);
    expect(restored.body, entry.body);
    expect(decoded.media.single.sourcePath, media.sourcePath);
    expect(decoded.media.single.archivePath, media.archivePath);
  });

  test('rejects duplicate event identities and unsupported formats', () {
    const entry = JournalEntry(
      id: 1,
      originKey: 'origin-a',
      seq: 1,
      time: 1,
      flags: 0,
      type: 1,
      body: '{}',
    );
    final events = JournalArchiveFormat.encodeEvents([entry, entry]);
    expect(
      () => JournalArchiveFormat.decode(
        manifestText: JournalArchiveFormat.encodeManifest(),
        eventsText: events,
        mediaIndexText: JournalArchiveFormat.encodeMediaIndex(const []),
      ),
      throwsFormatException,
    );
    expect(
      () => JournalArchiveFormat.decode(
        manifestText: '{"format":"other","version":1}',
        eventsText: '',
        mediaIndexText: '{"version":1,"files":[]}',
      ),
      throwsFormatException,
    );
  });
}
