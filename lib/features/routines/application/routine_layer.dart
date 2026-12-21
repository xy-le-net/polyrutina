// Projects journal events and exposes routine operations through RoutineAccess.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/core/domain/journal_entry.dart';
import 'package:polyrutina/features/routines/application/routine_access.dart';
import 'package:polyrutina/features/routines/application/routine_dependencies.dart';
import 'package:polyrutina/features/routines/application/routine_repository.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';

/// Refreshes or cancels a routine's tick/overdue notification.
abstract class OverdueScheduler {
  void refresh(Routine routine);
  void cancel(int routineId);
}

/// Maintains routine state by replaying journal events over a local snapshot.
class RoutineLayer extends ChangeNotifier implements RoutineAccess {
  RoutineLayer({
    required RoutineRepository repository,
    required RoutineFieldContextReader fieldContext,
    required RoutineTraceCopier copyTraces,
  }) : _repository = repository,
       _fieldContext = fieldContext,
       _copyTraces = copyTraces;

  final RoutineRepository _repository;
  final RoutineFieldContextReader _fieldContext;
  final RoutineTraceCopier _copyTraces;

  // Full list, including tombstones (routines with `deleted == true`).
  // Callers that show live work must skip them; RoutinesTab does so by
  // bucket, and the card refuses to open a tombstone unless the user
  // turned the deleted filter on.
  @override
  List<Routine> routines = [];

  @override
  int? currentRoutineId;
  @override
  String? lastActiveBlockKind;

  OverdueScheduler? _scheduler;

  set scheduler(OverdueScheduler? s) => _scheduler = s;

  final Map<String, int> _sourceKeyIndex = {};
  final Map<int, Set<int>> _nodeRoutinesIndex = {};
  final Map<int, Routine> _routineIndex = {};
  final Set<int> _runningRoutineIds = {};

  Timer? _saveTimer;
  int _lastJournalId = 0;
  JournalLayer? _journal;

  List<Routine> get routinesNewestFirst {
    final copy = List<Routine>.from(routines);
    copy.sort((a, b) => b.id.compareTo(a.id));
    return copy;
  }

  @override
  bool get anyRunning => _runningRoutineIds.isNotEmpty;

  bool get anyOverdue {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    for (final r in routines) {
      if (r.isOverdueAt(now)) return true;
    }
    return false;
  }

  ({List<Routine> active, List<Routine> done}) get groupedByTicker {
    final active = <Routine>[];
    final done = <Routine>[];
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    for (final r in routines) {
      // Tombstones are not "active work" and not "done work": they
      // only appear through the deleted filter in the routine list.
      if (r.deleted) continue;
      if (r.completed) {
        done.add(r);
      } else {
        active.add(r);
      }
    }

    int sortPulse(Routine r) => r.lastPulseAt ?? r.lastActionAt;

    active.sort((a, b) {
      final aOd = a.isOverdueAt(now);
      final bOd = b.isOverdueAt(now);
      if (aOd && !bOd) return -1;
      if (!aOd && bOd) return 1;
      final aRun = a.runningBlock != null;
      final bRun = b.runningBlock != null;
      if (aRun && !bRun) return -1;
      if (!aRun && bRun) return 1;
      if (aRun && bRun) {
        final at = a.runningBlock?.startedAt ?? 0;
        final bt = b.runningBlock?.startedAt ?? 0;
        return bt.compareTo(at);
      }
      return sortPulse(b).compareTo(sortPulse(a));
    });
    done.sort((a, b) => sortPulse(b).compareTo(sortPulse(a)));
    return (active: active, done: done);
  }

  Future<void> init(JournalLayer journal) async {
    _journal = journal;
    final cache = await _repository.load();
    _lastJournalId = cache.needsJournalReplay ? 0 : cache.lastJournalId;
    routines = cache.routines.toList();
    lastActiveBlockKind = cache.lastActiveBlockKind;
    for (final routine in routines) {
      if (routine.runningBlock != null) {
        currentRoutineId = routine.id;
        break;
      }
    }
    _rebuildIndices();

    journal.register(
      name: 'routine',
      types: [JournalType.routine],
      apply: _applyEntry,
      reset: _resetMemory,
      initialLastId: _lastJournalId,
      onProgress: (id) {
        _lastJournalId = id;
        _scheduleSave();
      },
    );

    if (cache.needsJournalReplay) {
      journal.clearMark('routine');
      await journal.pump();
    }

    notifyListeners();
  }

  void _refreshSchedule(Routine r) {
    try {
      _scheduler?.refresh(r);
    } catch (e, st) {
      debugPrint('Failed to refresh notification for routine ${r.id}: $e\n$st');
    }
  }

  void _cancelSchedule(int routineId) {
    try {
      _scheduler?.cancel(routineId);
    } catch (e, st) {
      debugPrint(
        'Failed to cancel notification for routine $routineId: $e\n$st',
      );
    }
  }

  void _rebuildIndices() {
    _sourceKeyIndex.clear();
    _nodeRoutinesIndex.clear();
    _routineIndex.clear();
    _runningRoutineIds.clear();

    for (final r in routines) {
      _routineIndex[r.id] = r;
      if (r.sourceKey.isNotEmpty) {
        _sourceKeyIndex[r.sourceKey] = r.id;
      }
      for (final nodeId in r.fieldParents) {
        _nodeRoutinesIndex.putIfAbsent(nodeId, () => {}).add(r.id);
      }
      if (r.runningBlock != null) {
        _runningRoutineIds.add(r.id);
      }
    }
  }

  void _indexAdd(Routine r) {
    _routineIndex[r.id] = r;
    if (r.sourceKey.isNotEmpty) {
      _sourceKeyIndex[r.sourceKey] = r.id;
    }
    for (final nodeId in r.fieldParents) {
      _nodeRoutinesIndex.putIfAbsent(nodeId, () => {}).add(r.id);
    }
    if (r.runningBlock != null) {
      _runningRoutineIds.add(r.id);
    }
  }

  void _indexRemove(Routine r) {
    _routineIndex.remove(r.id);
    if (r.sourceKey.isNotEmpty && _sourceKeyIndex[r.sourceKey] == r.id) {
      _sourceKeyIndex.remove(r.sourceKey);
    }
    for (final nodeId in r.fieldParents) {
      final set = _nodeRoutinesIndex[nodeId];
      if (set != null) {
        set.remove(r.id);
        if (set.isEmpty) _nodeRoutinesIndex.remove(nodeId);
      }
    }
    _runningRoutineIds.remove(r.id);
  }

  void migrateFieldParents() {
    final rootId = _fieldContext().rootId;
    if (rootId == null) return;
    var changed = false;
    for (final r in routines) {
      // Tombstones are inert; there is no point attaching them to a
      // field for display, and no point in journal entries about it.
      if (r.deleted) continue;
      if (r.fieldParents.isEmpty) {
        r.fieldParents = [rootId];
        changed = true;
      }
    }
    if (changed) {
      _rebuildIndices();
      _scheduleSave();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 200), _saveToFile);
  }

  Future<void> _saveToFile() async {
    await _repository.save(
      routines: routines.toList(),
      lastActiveBlockKind: lastActiveBlockKind,
      lastJournalId: _lastJournalId,
    );
  }

  Future<void> saveNow() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _saveToFile();
  }

  void _applyEntry(JournalEntry e) {
    final data = jsonDecode(e.body) as Map<String, dynamic>;
    final action = data['action'] as String?;
    switch (action) {
      case 'reset':
        routines = [];
        currentRoutineId = null;
        lastActiveBlockKind = null;
        _sourceKeyIndex.clear();
        _nodeRoutinesIndex.clear();
        _routineIndex.clear();
        _runningRoutineIds.clear();
        break;
      case 'snapshot':
        final raw = data['routine'];
        if (raw is! Map<String, dynamic>) {
          throw const FormatException('Routine snapshot is not an object.');
        }
        final r = Routine.fromJson(raw);
        final idx = routines.indexWhere((x) => x.id == r.id);
        if (idx >= 0) {
          final old = routines[idx];
          _indexRemove(old);
          routines[idx] = r;
          _indexAdd(r);
        } else {
          routines.add(r);
          _indexAdd(r);
        }
        break;
      case 'create':
        final bodyId = (data['routine'] as num?)?.toInt();
        final id = bodyId ?? e.id;
        final sourceKey = data['source_key'] as String? ?? '';
        final createdAt = (data['created_at'] as num?)?.toInt();
        final fieldParents =
            (data['field_parents'] as List?)
                ?.map((x) => (x as num).toInt())
                .toList() ??
            [];
        if (findRoutine(id) == null) {
          final r = Routine.create(
            id,
            at: e.time,
            sourceKey: sourceKey,
            createdAt: createdAt,
            fieldParents: fieldParents,
          );
          routines.add(r);
          _indexAdd(r);
        }
        break;
      case 'rename':
        final id = (data['routine'] as num).toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted) {
          r.name = data['name'] as String? ?? '';
        }
        break;
      case 'delete':
        // A delete event is a tombstone: the routine stays in the
        // list, hidden by default, so it can be inspected and restored
        // later. Running blocks are paused, the schedule is cancelled.
        final id = (data['routine'] as num).toInt();
        final at = (data['at'] as num?)?.toInt() ?? e.time;
        final r = findRoutine(id);
        if (r != null) {
          r.pauseRunningBlocksAt(at);
          r.deleted = true;
          _runningRoutineIds.remove(id);
          if (currentRoutineId == id) currentRoutineId = null;
          _cancelSchedule(id);
        }
        break;
      case 'restore':
        final id = (data['routine'] as num).toInt();
        final r = findRoutine(id);
        if (r != null) r.deleted = false;
        break;
      case 'flags':
        final id = (data['routine'] as num).toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted) {
          r.flags = (data['value'] as num?)?.toInt() ?? r.flags;
        }
        break;
      case 'complete':
        final id = (data['routine'] as num).toInt();
        final v = data['value'] as bool? ?? true;
        // Historical completion time when supplied in the body; wall clock
        // otherwise. Replay harnesses pass 'at' so completedAt lands where
        // the plan intended, not at the moment of the harness run.
        final at = (data['at'] as num?)?.toInt() ?? e.time;
        final r = findRoutine(id);
        if (r != null && !r.deleted) {
          if (v) {
            r.completeAt(at);
          } else {
            r.reopenAt();
            // Reopen: the last answered tick is set from the journal time
            // on the tick grid, so the routine does not immediately look
            // overdue for a tick that passed while it was completed.
            final tick = r.lastTickAt(at);
            if (tick != null) r.lastAnsweredTick = tick;
          }
          if (v) _runningRoutineIds.remove(id);
        }
        break;
      case 'set_schedule':
        final id = (data['routine'] as num).toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted) {
          final at = (data['at'] as num?)?.toInt();
          r.scheduledAt = at;
          if (at == null) {
            // Clearing the date drops the answer state; the repeat period
            // (and its end date) is kept.
            r.lastAnsweredTick = null;
            r.snoozeUntil = null;
          } else if (at < e.time) {
            // Scheduling in the past answers the last tick at the journal
            // time, so the routine does not start overdue.
            final tick = r.lastTickAt(e.time);
            if (tick != null) r.lastAnsweredTick = tick;
          }
        }
        break;
      case 'set_repeat':
        final id = (data['routine'] as num).toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted) {
          r.repeatPeriodSec = (data['seconds'] as num?)?.toInt() ?? 0;
          r.repeatUntil = (data['until'] as num?)?.toInt();
          final sched = r.scheduledAt;
          if (sched != null &&
              sched < e.time &&
              r.repeatPeriodSec > 0) {
            final tick = r.lastTickAt(e.time);
            if (tick != null) r.lastAnsweredTick = tick;
          }
        }
        break;
      case 'clear_repeat':
        final id = (data['routine'] as num).toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted) {
          r.repeatPeriodSec = 0;
        }
        break;
      case 'answer_tick':
        final id = (data['routine'] as num).toInt();
        final tick = (data['tick'] as num?)?.toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted && tick != null) {
          if (r.lastAnsweredTick == null || tick > r.lastAnsweredTick!) {
            r.lastAnsweredTick = tick;
          }
          r.snoozeUntil = null;
        }
        break;
      case 'snooze_tick':
        final id = (data['routine'] as num).toInt();
        final secs = (data['seconds'] as num?)?.toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted && secs != null && secs > 0) {
          r.snoozeUntil = e.time + secs;
        }
        break;
      case 'attach_field':
        final id = (data['routine'] as num).toInt();
        final nodeId = (data['node'] as num).toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted && !r.fieldParents.contains(nodeId)) {
          r.fieldParents.add(nodeId);
          _nodeRoutinesIndex.putIfAbsent(nodeId, () => {}).add(id);
        }
        break;
      case 'detach_field':
        final id = (data['routine'] as num).toInt();
        final nodeId = (data['node'] as num).toInt();
        final r = findRoutine(id);
        if (r != null && !r.deleted) {
          r.fieldParents.remove(nodeId);
          final set = _nodeRoutinesIndex[nodeId];
          if (set != null) {
            set.remove(id);
            if (set.isEmpty) _nodeRoutinesIndex.remove(nodeId);
          }
        }
        break;
      case 'start_block':
        final id = (data['routine'] as num).toInt();
        final kind = data['block'] as String?;
        final at = (data['at'] as num?)?.toInt() ?? e.time;
        final r = findRoutine(id);
        if (r != null && kind != null) {
          if (r.startBlockAt(kind, at)) {
            currentRoutineId = id;
            lastActiveBlockKind = kind;
            _runningRoutineIds.add(id);
          }
        }
        break;
      case 'pause_block':
        final id = (data['routine'] as num).toInt();
        final kind = data['block'] as String?;
        final at = (data['at'] as num?)?.toInt() ?? e.time;
        final r = findRoutine(id);
        if (r != null && kind != null) {
          if (r.pauseBlockAt(kind, at) && r.runningBlock == null) {
            _runningRoutineIds.remove(id);
            if (currentRoutineId == id) currentRoutineId = null;
          }
        }
        break;
      case 'set_block_time':
        final id = (data['routine'] as num).toInt();
        final kind = data['block'] as String?;
        final secs = (data['seconds'] as num?)?.toInt();
        final at = (data['at'] as num?)?.toInt() ?? e.time;
        final timeEdited = data['time_edited'] as bool?;
        final r = findRoutine(id);
        if (r != null && !r.deleted && kind != null && secs != null) {
          final block = r.blockOf(kind);
          if (block != null) {
            block.setEditedTime(secs, at: at);
            if (timeEdited != null) block.timeEdited = timeEdited;
          }
        }
        break;
      default:
        // Unknown routine actions are recorded as a noop diagnostic and
        // skipped, matching the unified lenient policy of all projections.
        // A damaged body still throws; the pump marks the row disputable.
        // The retired set_notice/clear_notice events land here too.
        _journal?.reportNoop(e, 'routine', action ?? '');
        return;
    }
  }

  void _resetMemory() {
    routines = [];
    currentRoutineId = null;
    lastActiveBlockKind = null;
    _sourceKeyIndex.clear();
    _nodeRoutinesIndex.clear();
    _routineIndex.clear();
    _runningRoutineIds.clear();
    notifyListeners();
  }

  @override
  Future<Routine?> duplicateRoutine(
    JournalLayer journal,
    int sourceId, {
    String copyPrefix = '+',
    int? createdAt,
    int? at,
  }) async {
    final src = findRoutine(sourceId);
    if (src == null) return null;

    int? newId;
    await journal.transaction(() async {
      final r = await createRoutine(
        journal,
        fieldParents: src.fieldParents,
        at: at,
      );
      newId = r.id;

      // The optional createdAt overrides the wall-clock timestamp. Replay
      // harnesses pass their own cursor here; production callers omit it
      // and get now(), which is the moment the copy was actually made.
      // A duplicate does not copy the schedule, the repeat period, or
      // the answer state: it is a fresh routine with the source's flags
      // and field links only.
      final created =
          createdAt ?? at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final snapshot = Routine(
        id: r.id,
        name: "$copyPrefix '${src.name}'",
        createdAt: created,
        blocks: RoutineBlock.kinds.map((k) => RoutineBlock(kind: k)).toList(),
        flags: src.flags,
        fieldParents: src.fieldParents,
      );

      await journal.log(
        type: JournalType.routine,
        body: jsonEncode({'action': 'snapshot', 'routine': snapshot.toJson()}),
        time: at,
      );

      await _copyTraces(journal, src.id, r.id, const [
        'note',
        ...RoutineBlock.kinds,
      ]);
    });

    if (newId == null) return null;
    final result = findRoutine(newId!);
    if (result != null) _refreshSchedule(result);
    return result;
  }

  @override
  Future<Routine> createRoutine(
    JournalLayer journal, {
    String sourceKey = '',
    int? createdAt,
    List<int>? fieldParents,
    int? at,
  }) async {
    List<int> parentList = fieldParents ?? [];
    if (parentList.isEmpty) {
      final fieldContext = _fieldContext();
      final active = fieldContext.activeFieldId;
      final root = fieldContext.rootId;
      final target = active ?? root;
      if (target != null) parentList = [target];
    }

    // The journal row receives `at` when supplied, so a historical cursor
    // survives; `createdAt` still lands in the body as the semantic mark.
    final journalAt = at ?? createdAt;
    final bodyMap = <String, dynamic>{
      'action': 'create',
      'field_parents': parentList,
    };
    if (sourceKey.isNotEmpty) bodyMap['source_key'] = sourceKey;
    if (createdAt != null) bodyMap['created_at'] = createdAt;
    final id = await journal.log(
      type: JournalType.routine,
      body: jsonEncode(bodyMap),
      time: journalAt,
    );
    if (findRoutine(id) == null) {
      // Inside a transaction the pump has not run yet; mirror what the
      // projection would have built, using the same journal time.
      final r = Routine.create(
        id,
        at: journalAt,
        sourceKey: sourceKey,
        createdAt: createdAt,
        fieldParents: parentList,
      );
      routines.add(r);
      _indexAdd(r);
    }
    _scheduleSave();
    notifyListeners();
    return findRoutine(id)!;
  }

  @override
  Future<void> writeSnapshot(JournalLayer journal, Routine r, {int? at}) async {
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({'action': 'snapshot', 'routine': r.toJson()}),
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> renameRoutine(
    JournalLayer journal,
    int id,
    String name, {
    int? at,
  }) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    r.name = name;
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"rename","routine":$id,"name":${jsonEncode(name)}}',
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> deleteRoutine(JournalLayer journal, int id, {int? at}) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

    // Pause running blocks first, so the journal records their final
    // accumulated time, then mark the tombstone. The in-memory state is
    // updated before the pump runs, so subsequent reads see a consistent
    // routine: no timers, deleted flag on.
    final paused = r.pauseRunningBlocksAt(timestamp);
    await journal.transaction(() async {
      for (final kind in paused) {
        await journal.log(
          type: JournalType.routine,
          body:
              '{"action":"pause_block","routine":$id,'
              '"block":"$kind","at":$timestamp}',
          time: at,
        );
      }
      r.markDeleted(timestamp);
      await journal.log(
        type: JournalType.routine,
        body: '{"action":"delete","routine":$id,"at":$timestamp}',
        time: at,
      );
    });

    if (currentRoutineId == id) currentRoutineId = null;
    _runningRoutineIds.remove(id);
    _cancelSchedule(id);
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> restoreRoutine(JournalLayer journal, int id, {int? at}) async {
    final r = findRoutine(id);
    if (r == null || !r.deleted) return;
    r.restore();
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"restore","routine":$id}',
      time: at,
    );
    // The routine may still have a scheduled date; reconcile the tick
    // notification.
    if (r.scheduledAt != null) _refreshSchedule(r);
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> setFlags(
    JournalLayer journal,
    int id,
    int flags, {
    int? at,
  }) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    r.flags = flags;
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"flags","routine":$id,"value":$flags}',
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> setSchedule(
    JournalLayer journal,
    int id,
    int? at, {
    int? journalAt,
  }) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    if (r.scheduledAt == at) {
      _refreshSchedule(r);
      return;
    }
    final timestamp =
        journalAt ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await journal.transaction(() async {
      r.scheduledAt = at;
      if (at == null) {
        // Clearing the date drops the answer state; the repeat period
        // (and its end date) is kept.
        r.lastAnsweredTick = null;
        r.snoozeUntil = null;
      } else if (at < timestamp) {
        // Scheduling in the past answers the last tick at the journal
        // time, so the routine does not start overdue.
        final tick = r.lastTickAt(timestamp);
        if (tick != null) r.lastAnsweredTick = tick;
      }
      await journal.log(
        type: JournalType.routine,
        body: '{"action":"set_schedule","routine":$id,"at":${at ?? 'null'}}',
        time: journalAt,
      );
    });
    _refreshSchedule(r);
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> setRepeat(
    JournalLayer journal,
    int id,
    int seconds, {
    int? until,
    int? at,
  }) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    if (seconds <= 0) {
      await clearRepeat(journal, id, at: at);
      return;
    }
    if (r.repeatPeriodSec == seconds &&
        r.repeatUntil == until &&
        r.scheduledAt != null) {
      _refreshSchedule(r);
      return;
    }
    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    r.repeatPeriodSec = seconds;
    r.repeatUntil = until;
    final sched = r.scheduledAt;
    if (sched != null && sched < timestamp) {
      // Setting a period on a past schedule answers the last tick at
      // the journal time, so the routine does not start overdue.
      final tick = r.lastTickAt(timestamp);
      if (tick != null) r.lastAnsweredTick = tick;
    }
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'set_repeat',
        'routine': id,
        'seconds': seconds,
        'until': until,
      }),
      time: at,
    );
    _refreshSchedule(r);
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> clearRepeat(JournalLayer journal, int id, {int? at}) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    if (r.repeatPeriodSec == 0) return;
    r.repeatPeriodSec = 0;
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"clear_repeat","routine":$id}',
      time: at,
    );
    _refreshSchedule(r);
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> answerTick(JournalLayer journal, int id, {int? at}) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final tick = r.lastTickAt(timestamp);
    if (tick == null) return;
    if (r.lastAnsweredTick != null && r.lastAnsweredTick! >= tick) {
      _refreshSchedule(r);
      return;
    }
    r.lastAnsweredTick = tick;
    r.snoozeUntil = null;
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'answer_tick',
        'routine': id,
        'tick': tick,
      }),
      time: at,
    );
    _refreshSchedule(r);
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> snoozeTick(
    JournalLayer journal,
    int id,
    int seconds, {
    int? at,
  }) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    if (seconds <= 0) return;
    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    r.snoozeUntil = timestamp + seconds;
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'snooze_tick',
        'routine': id,
        'seconds': seconds,
      }),
      time: at,
    );
    _refreshSchedule(r);
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> attachToField(
    JournalLayer journal,
    int routineId,
    int nodeId, {
    int? at,
  }) async {
    final r = findRoutine(routineId);
    if (r == null || r.deleted) return;
    if (r.fieldParents.contains(nodeId)) return;
    r.fieldParents.add(nodeId);
    _nodeRoutinesIndex.putIfAbsent(nodeId, () => {}).add(routineId);
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"attach_field","routine":$routineId,"node":$nodeId}',
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> detachFromField(
    JournalLayer journal,
    int routineId,
    int nodeId, {
    int? at,
  }) async {
    final r = findRoutine(routineId);
    if (r == null || r.deleted) return;
    if (!r.fieldParents.contains(nodeId)) return;
    r.fieldParents.remove(nodeId);
    final set = _nodeRoutinesIndex[nodeId];
    if (set != null) {
      set.remove(routineId);
      if (set.isEmpty) _nodeRoutinesIndex.remove(nodeId);
    }
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"detach_field","routine":$routineId,"node":$nodeId}',
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> setCompleted(
    JournalLayer journal,
    int id,
    bool value, {
    int? at,
  }) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    if (r.completed == value) return;

    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

    if (value) {
      await journal.transaction(() async {
        final pausedBlocks = r.pauseRunningBlocksAt(timestamp);
        for (final kind in pausedBlocks) {
          await journal.log(
            type: JournalType.routine,
            body:
                '{"action":"pause_block","routine":$id,'
                '"block":"$kind","at":$timestamp}',
            time: at,
          );
        }
        if (currentRoutineId == id) currentRoutineId = null;
        _runningRoutineIds.remove(id);
        r.completeAt(timestamp);
        await journal.log(
          type: JournalType.routine,
          body:
              '{"action":"complete","routine":$id,"value":true,'
              '"at":$timestamp}',
          time: at,
        );
      });
    } else {
      r.reopenAt();
      // Reopen: answer the last tick at the journal time on the tick
      // grid, so the routine does not immediately look overdue.
      final tick = r.lastTickAt(timestamp);
      if (tick != null) r.lastAnsweredTick = tick;
      await journal.log(
        type: JournalType.routine,
        body: '{"action":"complete","routine":$id,"value":false}',
        time: at,
      );
    }
    _refreshSchedule(r);
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> setBlockTime(
    JournalLayer journal,
    int routineId,
    String kind,
    int seconds, {
    bool? timeEdited,
    int? at,
  }) async {
    final r = findRoutine(routineId);
    if (r == null || r.deleted) return;
    final b = r.blockOf(kind);
    if (b == null) return;
    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    b.setEditedTime(seconds, at: timestamp);
    if (timeEdited != null) b.timeEdited = timeEdited;
    final body = <String, Object>{
      'action': 'set_block_time',
      'routine': routineId,
      'block': kind,
      'seconds': seconds,
      'at': timestamp,
      if (timeEdited != null) 'time_edited': timeEdited,
    };
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode(body),
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> toggleBlock(
    JournalLayer journal,
    int routineId,
    String kind, {
    bool mutex = true,
    bool mutexSlots = true,
    int? at,
  }) async {
    final r = findRoutine(routineId);
    if (r == null || r.deleted) return;
    final b = r.blockOf(kind);
    if (b == null) return;
    if (b.isRunning) {
      await pauseBlock(journal, routineId, kind, at: at);
    } else {
      await startBlock(
        journal,
        routineId,
        kind,
        mutex: mutex,
        mutexSlots: mutexSlots,
        at: at,
      );
    }
  }

  Future<void> startBlock(
    JournalLayer journal,
    int routineId,
    String kind, {
    bool mutex = true,
    bool mutexSlots = true,
    int? at,
  }) async {
    final r = findRoutine(routineId);
    if (r == null || r.deleted) return;
    final target = r.blockOf(kind);
    if (target == null || target.isRunning) return;

    await journal.transaction(() async {
      final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

      if (mutex) {
        final runningIds = List<int>.from(_runningRoutineIds);
        for (final rId in runningIds) {
          final other = findRoutine(rId);
          if (other == null) continue;
          for (final b in other.blocks) {
            if (b.isRunning) {
              other.pauseBlockAt(b.kind, timestamp);
              await journal.log(
                type: JournalType.routine,
                body:
                    '{"action":"pause_block","routine":${other.id},'
                    '"block":"${b.kind}","at":$timestamp}',
                time: at,
              );
            }
          }
          _runningRoutineIds.remove(rId);
        }
      } else if (mutexSlots) {
        for (final b in r.blocks) {
          if (b.kind != kind && b.isRunning) {
            r.pauseBlockAt(b.kind, timestamp);
            await journal.log(
              type: JournalType.routine,
              body:
                  '{"action":"pause_block","routine":$routineId,'
                  '"block":"${b.kind}","at":$timestamp}',
              time: at,
            );
          }
        }
        if (r.runningBlock == null) {
          _runningRoutineIds.remove(routineId);
        }
      }

      if (r.startBlockAt(kind, timestamp)) {
        await journal.log(
          type: JournalType.routine,
          body:
              '{"action":"start_block","routine":$routineId,'
              '"block":"$kind","at":$timestamp}',
          time: at,
        );
      }
      currentRoutineId = routineId;
      lastActiveBlockKind = kind;
      _runningRoutineIds.add(routineId);
    });
    _scheduleSave();
    notifyListeners();
  }

  @override
  Future<void> pauseBlock(
    JournalLayer journal,
    int routineId,
    String kind, {
    int? at,
  }) async {
    final r = findRoutine(routineId);
    if (r == null) return;
    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final b = r.blockOf(kind);
    if (b == null || !b.isRunning) return;
    r.pauseBlockAt(kind, timestamp);
    if (r.runningBlock == null) {
      _runningRoutineIds.remove(routineId);
      if (currentRoutineId == routineId) currentRoutineId = null;
    }
    await journal.log(
      type: JournalType.routine,
      body:
          '{"action":"pause_block","routine":$routineId,'
          '"block":"$kind","at":$timestamp}',
      time: at,
    );
    _scheduleSave();
    notifyListeners();
  }

  @override
  Routine? findRoutine(int id) {
    final indexed = _routineIndex[id];
    if (indexed != null) return indexed;
    for (final r in routines) {
      if (r.id == id) {
        _routineIndex[id] = r;
        return r;
      }
    }
    return null;
  }

  @override
  Routine? findRoutineBySourceKey(String key) {
    if (key.isEmpty) return null;
    final id = _sourceKeyIndex[key];
    return id != null ? findRoutine(id) : null;
  }

  List<Routine> routinesForNode(int nodeId) {
    final ids = _nodeRoutinesIndex[nodeId];
    if (ids == null || ids.isEmpty) return [];

    final out = [
      for (final id in ids)
        if (_routineIndex[id] case final routine?) routine,
    ];
    out.sort((a, b) => a.id.compareTo(b.id));
    return out;
  }

  Future<void> resetAll() async {
    routines = [];
    currentRoutineId = null;
    lastActiveBlockKind = null;
    _sourceKeyIndex.clear();
    _nodeRoutinesIndex.clear();
    _routineIndex.clear();
    _runningRoutineIds.clear();
    await _saveToFile();
    notifyListeners();
  }
}