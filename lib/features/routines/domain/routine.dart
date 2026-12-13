// Routine/timer models used by RoutineLayer and routine presentation widgets.

class RoutineBlock {
  // Preparation phase.
  static const String prep = 'prep';
  // Transit phase.
  static const String transit = 'transit';
  // Work phase.
  static const String work = 'work';
  // Idle phase.
  static const String idle = 'idle';
  // Closeout phase.
  static const String closeout = 'closeout';

  static const List<String> kinds = [prep, transit, work, idle, closeout];

  final String kind;
  int accumulatorSeconds;
  int? startedAt;
  bool timeEdited;

  RoutineBlock({
    required this.kind,
    this.accumulatorSeconds = 0,
    this.startedAt,
    this.timeEdited = false,
  });

  bool get isRunning => startedAt != null;

  int secondsNowAt(int now) {
    if (startedAt == null) return accumulatorSeconds;
    final elapsed = now > startedAt! ? now - startedAt! : 0;
    return accumulatorSeconds + elapsed;
  }

  int get secondsNow =>
      secondsNowAt(DateTime.now().millisecondsSinceEpoch ~/ 1000);

  void start({int? at}) {
    if (startedAt != null) return;
    startedAt = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    timeEdited = false;
  }

  void pause({int? at}) {
    if (startedAt == null) return;
    final t = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    accumulatorSeconds += t > startedAt! ? t - startedAt! : 0;
    startedAt = null;
  }

  // Manual time edit. Zero — erasure, the mark is cleared.
  void setEditedTime(int seconds, {int? at}) {
    final wasRunning = isRunning;
    accumulatorSeconds = seconds < 0 ? 0 : seconds;
    if (wasRunning) {
      startedAt = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
      timeEdited = false;
    } else {
      startedAt = null;
      timeEdited = seconds > 0;
    }
  }

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'accumulator': accumulatorSeconds,
    'started_at': startedAt,
    'time_edited': timeEdited,
  };

  factory RoutineBlock.fromJson(Map<String, dynamic> j) {
    final kind = j['kind'];
    if (kind is! String || kind.isEmpty) {
      throw const FormatException('routine block: missing kind');
    }
    return RoutineBlock(
      kind: kind,
      accumulatorSeconds: (j['accumulator'] as num?)?.toInt() ?? 0,
      startedAt: (j['started_at'] as num?)?.toInt(),
      timeEdited: j['time_edited'] as bool? ?? false,
    );
  }
}

// One collapsed log record: a start with an optional close. A null
// end means the block was still running when the record was last
// written. The record lives in the routine body and is preserved by
// compaction together with the routine snapshot; it is not derived
// from journal events on read.
class RoutineLogEntry {
  final String kind;
  final int start;
  int? end;

  RoutineLogEntry({required this.kind, required this.start, this.end});

  bool get open => end == null;

  int? durationAt(int? now) {
    final e = end;
    if (e == null) return null;
    final d = e - start;
    return d > 0 ? d : 0;
  }

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'start': start,
    if (end != null) 'end': end,
  };

  factory RoutineLogEntry.fromJson(Map<String, dynamic> j) {
    final kind = j['kind'];
    final start = (j['start'] as num?)?.toInt();
    if (kind is! String || kind.isEmpty || start == null) {
      throw const FormatException('routine log entry: missing kind or start');
    }
    return RoutineLogEntry(
      kind: kind,
      start: start,
      end: (j['end'] as num?)?.toInt(),
    );
  }
}

class Routine {
  final int id;
  String name;
  final int createdAt;
  final List<RoutineBlock> blocks;

  int? lastPulseAt;
  int? completedAt;
  int? scheduledAt;

  // Notice interval, in seconds before the due date. Zero is a
  // legitimate value; noticeSet, not the number, carries the fact
  // that a notice was assigned.
  int noticeBeforeSec;
  bool noticeSet;

  int flags;
  bool completed;

  // Tombstone marker. A deleted routine stays in the journal and in
  // the snapshot, but is hidden from the ordinary lists and is not
  // exported. Restoring clears the marker; the journal keeps the
  // history of both the delete and the restore.
  bool deleted;

  // Collapsed start/stop log for every slot. Updated in place by the
  // same mutations that move the timers; compaction preserves it
  // together with the routine snapshot.
  final List<RoutineLogEntry> log;

  String sourceKey;
  List<int> fieldParents;
  String? lastBlockKind;

  Routine({
    required this.id,
    this.name = '',
    required this.createdAt,
    required this.blocks,
    this.lastPulseAt,
    this.completedAt,
    this.scheduledAt,
    this.noticeBeforeSec = 0,
    this.noticeSet = false,
    this.flags = 0,
    this.completed = false,
    this.deleted = false,
    List<RoutineLogEntry>? log,
    this.sourceKey = '',
    List<int>? fieldParents,
    this.lastBlockKind,
  }) : log = log ?? [],
       fieldParents = fieldParents ?? [];

  int get lastActionAt {
    final lastPulse = lastPulseAt;
    return lastPulse != null && lastPulse > createdAt ? lastPulse : createdAt;
  }

  factory Routine.create(
    int id, {
    int? at,
    String sourceKey = '',
    int? createdAt,
    List<int>? fieldParents,
  }) {
    final t = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return Routine(
      id: id,
      name: '',
      createdAt: createdAt ?? t,
      blocks: RoutineBlock.kinds.map((k) => RoutineBlock(kind: k)).toList(),
      sourceKey: sourceKey,
      fieldParents: fieldParents,
    );
  }

  int get totalSeconds {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return blocks.fold(0, (s, b) => s + b.secondsNowAt(now));
  }

  RoutineBlock? blockOf(String kind) {
    for (final b in blocks) {
      if (b.kind == kind) return b;
    }
    return null;
  }

  RoutineBlock? get runningBlock {
    for (final b in blocks) {
      if (b.isRunning) return b;
    }
    return null;
  }

  bool get hasTicker =>
      !deleted &&
      (lastPulseAt != null ||
          blocks.any(
            (block) =>
                block.isRunning ||
                (block.accumulatorSeconds > 0 && !block.timeEdited),
          ));

  // Log maintenance: append a start entry, close the latest open entry
  // of the same kind (if any) with `at`. Both replay and live changes
  // go through these two, so the log follows the timers faithfully.
  void _logStart(String kind, int at) {
    log.add(RoutineLogEntry(kind: kind, start: at));
  }

  void _logClose(String kind, int at) {
    for (var i = log.length - 1; i >= 0; i--) {
      final e = log[i];
      if (e.kind != kind) continue;
      if (!e.open) continue;
      e.end = at;
      return;
    }
  }

  bool startBlockAt(String kind, int at) {
    if (deleted) return false;
    final block = blockOf(kind);
    if (block == null || block.isRunning) return false;
    block.start(at: at);
    lastPulseAt = at;
    lastBlockKind = kind;
    completed = false;
    completedAt = null;
    _logStart(kind, at);
    return true;
  }

  bool pauseBlockAt(String kind, int at) {
    final block = blockOf(kind);
    if (block == null || !block.isRunning) return false;
    block.pause(at: at);
    lastPulseAt = at;
    _logClose(kind, at);
    return true;
  }

  List<String> pauseRunningBlocksAt(int at) {
    final paused = <String>[];
    for (final block in blocks) {
      if (pauseBlockAt(block.kind, at)) paused.add(block.kind);
    }
    return paused;
  }

  List<String> completeAt(int at) {
    final paused = pauseRunningBlocksAt(at);
    completed = true;
    completedAt = at;
    return paused;
  }

  void reopenAt() {
    completed = false;
    completedAt = null;
  }

  // Mark the routine as a tombstone. Running blocks are paused so a
  // deleted routine does not keep a timer alive; the caller writes the
  // matching journal entry.
  void markDeleted(int at) {
    if (deleted) return;
    pauseRunningBlocksAt(at);
    deleted = true;
    lastPulseAt = at;
  }

  // Clear the tombstone and let the routine appear in the lists again.
  void restore() {
    deleted = false;
  }

  // A routine is overdue when its scheduled time has passed and it is
  // neither complete nor deleted. Reminder settings do not affect this
  // status.
  bool isOverdueAt(int now) {
    if (deleted || completed) return false;
    final due = scheduledAt;
    if (due == null || due <= 0) return false;
    return due < now;
  }

  bool get isOverdue =>
      isOverdueAt(DateTime.now().millisecondsSinceEpoch ~/ 1000);

  // The reminder fires at the due moment, or earlier by the configured lead.
  int? noticeMoment() {
    if (deleted) return null;
    final due = scheduledAt;
    if (due == null || due <= 0) return null;
    if (noticeSet) return due - noticeBeforeSec;
    return due;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'created_at': createdAt,
    'last_action_at': lastActionAt,
    'last_pulse_at': lastPulseAt,
    'completed_at': completedAt,
    'scheduled_at': scheduledAt,
    'notice_before_sec': noticeBeforeSec,
    'notice_set': noticeSet,
    'flags': flags,
    'completed': completed,
    'deleted': deleted,
    'source_key': sourceKey,
    'field_parents': fieldParents,
    'last_block_kind': lastBlockKind,
    'blocks': blocks.map((b) => b.toJson()).toList(),
    'log': log.map((e) => e.toJson()).toList(),
  };

  // Lenient parsing: a damaged record must not take down the whole
  // cache. Only `id` and `created_at` are mandatory.
  factory Routine.fromJson(Map<String, dynamic> j) {
    final id = (j['id'] as num?)?.toInt();
    final createdAt = (j['created_at'] as num?)?.toInt();
    if (id == null || createdAt == null) {
      throw const FormatException('routine: missing id or created_at');
    }
    final blocks = <RoutineBlock>[];
    final rawBlocks = j['blocks'];
    if (rawBlocks is List) {
      for (final b in rawBlocks) {
        if (b is! Map) continue;
        try {
          blocks.add(RoutineBlock.fromJson(Map<String, dynamic>.from(b)));
        } catch (_) {
          // Skip a single malformed block; keep the rest.
        }
      }
    }
    final existingKinds = blocks.map((b) => b.kind).toSet();
    for (final kind in RoutineBlock.kinds) {
      if (!existingKinds.contains(kind)) {
        blocks.add(RoutineBlock(kind: kind));
      }
    }

    final log = <RoutineLogEntry>[];
    final rawLog = j['log'];
    if (rawLog is List) {
      for (final e in rawLog) {
        if (e is! Map) continue;
        try {
          log.add(RoutineLogEntry.fromJson(Map<String, dynamic>.from(e)));
        } catch (_) {
          // Skip a single malformed entry; keep the rest.
        }
      }
    }

    final rawNotice =
        (j['notice_before_sec'] as num?)?.toInt() ??
        (j['planned_seconds'] as num?)?.toInt() ??
        0;
    final hasNewNoticeFlag = j.containsKey('notice_set');
    final bool noticeSet;
    if (hasNewNoticeFlag) {
      noticeSet = j['notice_set'] as bool? ?? false;
    } else {
      // A non-zero interval indicates that a notice was assigned.
      noticeSet = rawNotice > 0;
    }

    return Routine(
      id: id,
      name: j['name'] as String? ?? '',
      createdAt: createdAt,
      lastPulseAt: (j['last_pulse_at'] as num?)?.toInt(),
      completedAt: (j['completed_at'] as num?)?.toInt(),
      scheduledAt: (j['scheduled_at'] as num?)?.toInt(),
      noticeBeforeSec: rawNotice,
      noticeSet: noticeSet,
      flags: (j['flags'] as num?)?.toInt() ?? 0,
      completed: j['completed'] as bool? ?? false,
      // Older snapshots have no tombstone flag; absence means alive.
      deleted: j['deleted'] as bool? ?? false,
      log: log,
      sourceKey: j['source_key'] as String? ?? '',
      fieldParents:
          (j['field_parents'] as List?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          [],
      lastBlockKind: j['last_block_kind'] as String?,
      blocks: blocks,
    );
  }
}
