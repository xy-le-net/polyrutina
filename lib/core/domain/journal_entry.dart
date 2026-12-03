// Journal row and portable identity model exchanged by storage and projections.

class JournalEntry {
  final int id;
  final String originKey;
  final int seq;
  final int? sourceId;
  final int time;
  final int flags;
  final int type;
  final String body;

  const JournalEntry({
    required this.id,
    required this.originKey,
    required this.seq,
    this.sourceId,
    required this.time,
    required this.flags,
    required this.type,
    required this.body,
  });

  String get key => '$originKey.${seq.toString().padLeft(20, '0')}';

  JournalEntry copyWith({String? body}) => JournalEntry(
    id: id,
    originKey: originKey,
    seq: seq,
    sourceId: sourceId,
    time: time,
    flags: flags,
    type: type,
    body: body ?? this.body,
  );
}
