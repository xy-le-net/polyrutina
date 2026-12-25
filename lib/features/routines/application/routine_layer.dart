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
///
/// Atomicity rule: a mutating operation writes the journal first and only
/// then changes in-memory state. Inside a journal transaction the published
/// state is not touched at all; operations work on a copy-on-write draft
/// (per-routine clones plus running/current bookkeeping). After the
/// transaction commits, the journal pump applies the written entries to the
/// published state and the draft is dropped; on rollback the draft is simply
/// discarded. Listeners are notified only outside transactions.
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

  // Copy-on-write draft active while a journal transaction is open. The
  // published state (routines, indexes, currentRoutineId, _runningRoutineIds)
  // stays untouched; the draft holds cloned routines and running/current
  // bookkeeping. It is committed by dropping it after the pump has applied
  // the committed entries, or discarded on rollback.
  bool _draftActive = false;
  final Map<int, Routine> _draftRoutines = {};
  Set<int>? _draftRunning;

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

  // ---------------------------------------------------------------- draft

  /// Activates the copy-on-write draft for an open journal transaction and
  /// schedules its commit (or rollback) to run when the transaction ends.
  void _ensureDraft(JournalLayer journal) {
    if (_draftActive) return;
    if (!journal.inTransaction) return;
    _draftActive = true;
    _draftRoutines.clear();
    _draftRunning = Set<int>.of(_runningRoutineIds);
    journal.afterTransaction(_commitDraft, onRollback: _dropDraft);
  }

  Future<void> _commitDraft() async {
    _draftActive = false;
    _draftRoutines.clear();
    _draftRunning = null;
    _scheduleSave();
    notifyListeners();
  }

  Future<void> _dropDraft() async {
    _draftActive = false;
    _draftRoutines.clear();
    _draftRunning = null;
    notifyListeners();
  }

  /// Returns the published routine by id, bypassing the draft. Used by
  /// `_applyEntry`, which always applies to published state.
  Routine? _publishedRoutine(int id) {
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

  /// Returns a writable routine: inside a transaction this is the draft
  /// clone (created on first touch from the published routine); outside a
  /// transaction it is the published routine itself.
  Routine? _writable(JournalLayer journal, int id) {
    if (!journal.inTransaction) return _publishedRoutine(id);
    _ensureDraft(journal);
    final draft = _draftRoutines[id];
    if (draft != null) return draft;
    final published = _publishedRoutine(id);
    if (published == null) return null;
    final copy = Routine.fromJson(published.toJson());
    _draftRoutines[id] = copy;
    return copy;
  }

  Set<int> get _runningIds => _draftActive && _draftRunning != null
      ? _draftRunning!
      : _runningRoutineIds;

  void _addRunning(JournalLayer journal, int id) {
    if (journal.inTransaction) {
      _ensureDraft(journal);
      _draftRunning!.add(id);
    } else {
      _runningRoutineIds.add(id);
    }
  }

  void _removeRunning(JournalLayer journal, int id) {
    if (journal.inTransaction) {
      _ensureDraft(journal);
      _draftRunning!.remove(id);
    } else {
      _runningRoutineIds.remove(id);
    }
  }

  // currentRoutineId and lastActiveBlockKind are published by the pump from
  // the journal entries (start_block, pause_block, delete); inside a
  // transaction they are left untouched until commit.

  /// Saves and notifies only outside a transaction; inside, the commit
  /// hook does both after the pump has applied the entries.
  void _afterMutation(JournalLayer journal) {
    if (journal.inTransaction) return;
    _scheduleSave();
    notifyListeners();
  }

  // ------------------------------------------------------------ schedule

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

  /// Refreshes the schedule now outside a transaction, or after commit
  /// inside one (the published routine is not updated until then).
  void _refreshScheduleDeferred(JournalLayer journal, Routine? r) {
    if (r == null) return;
    if (journal.inTransaction) {
      final id = r.id;
      journal.afterTransaction(() async {
        final live = _publishedRoutine(id);
        if (live != null && !live.deleted) _refreshSchedule(live);
      });
    } else {
      _refreshSchedule(r);
    }
  }

  // ------------------------------------------------------------- indexes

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

  // ------------------------------------------------------------ projection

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
        if (_publishedRoutine(id) == null) {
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
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
        if (r != null) r.deleted = false;
        break;
      case 'flags':
        final id = (data['routine'] as num).toInt();
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
        if (r != null && !r.deleted) {
          r.repeatPeriodSec = (data['seconds'] as num?)?.toInt() ?? 0;
          r.repeatUntil = (data['until'] as num?)?.toInt();
          final sched = r.scheduledAt;
          if (sched != null && sched < e.time && r.repeatPeriodSec > 0) {
            final tick = r.lastTickAt(e.time);
            if (tick != null) r.lastAnsweredTick = tick;
          }
        }
        break;
      case 'clear_repeat':
        final id = (data['routine'] as num).toInt();
        final r = _publishedRoutine(id);
        if (r != null && !r.deleted) {
          r.repeatPeriodSec = 0;
        }
        break;
      case 'answer_tick':
        final id = (data['routine'] as num).toInt();
        final tick = (data['tick'] as num?)?.toInt();
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
        if (r != null && !r.deleted && secs != null && secs > 0) {
          r.snoozeUntil = e.time + secs;
        }
        break;
      case 'attach_field':
        final id = (data['routine'] as num).toInt();
        final nodeId = (data['node'] as num).toInt();
        final r = _publishedRoutine(id);
        if (r != null && !r.deleted && !r.fieldParents.contains(nodeId)) {
          r.fieldParents.add(nodeId);
          _nodeRoutinesIndex.putIfAbsent(nodeId, () => {}).add(id);
        }
        break;
      case 'detach_field':
        final id = (data['routine'] as num).toInt();
        final nodeId = (data['node'] as num).toInt();
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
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
        final r = _publishedRoutine(id);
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

  // ----------------------------------------------------------- operations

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
      _ensureDraft(journal);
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
      _draftRoutines[r.id] = snapshot;

      await _copyTraces(journal, src.id, r.id, const [
        'note',
        ...RoutineBlock.kinds,
      ]);
    });

    if (newId == null) return null;
    final result = findRoutine(newId!);
    if (result != null) _refreshScheduleDeferred(journal, result);
    _afterMutation(journal);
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
    _ensureDraft(journal);
    final id = await journal.log(
      type: JournalType.routine,
      body: jsonEncode(bodyMap),
      time: journalAt,
    );
    if (journal.inTransaction) {
      // Inside a transaction the pump has not run yet; the new routine
      // lives in the draft and is published on commit.
      final r = Routine.create(
        id,
        at: journalAt,
        sourceKey: sourceKey,
        createdAt: createdAt,
        fieldParents: parentList,
      );
      _draftRoutines[id] = r;
      return r;
    }
    final r = findRoutine(id);
    if (r == null) {
      throw StateError('Routine $id was not projected after create.');
    }
    _afterMutation(journal);
    return r;
  }

  @override
  Future<void> writeSnapshot(JournalLayer journal, Routine r, {int? at}) async {
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({'action': 'snapshot', 'routine': r.toJson()}),
      time: at,
    );
    _afterMutation(journal);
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
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"rename","routine":$id,"name":${jsonEncode(name)}}',
      time: at,
    );
    final w = _writable(journal, id);
    if (w != null && journal.inTransaction) w.name = name;
    _afterMutation(journal);
  }

  @override
  Future<void> deleteRoutine(JournalLayer journal, int id, {int? at}) async {
    final r0 = findRoutine(id);
    if (r0 == null || r0.deleted) return;
    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await journal.transaction(() async {
      _ensureDraft(journal);
      final r = _writable(journal, id);
      if (r == null || r.deleted) return;
      // Pause running blocks first, so the journal records their final
      // accumulated time, then mark the tombstone.
      final paused = r.pauseRunningBlocksAt(timestamp);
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
      _removeRunning(journal, id);
    });

    _afterMutation(journal);
  }

  @override
  Future<void> restoreRoutine(JournalLayer journal, int id, {int? at}) async {
    final r = findRoutine(id);
    if (r == null || !r.deleted) return;
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"restore","routine":$id}',
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, id);
      if (w != null) w.deleted = false;
    }
    // The routine may still have a scheduled date; reconcile the tick
    // notification after commit (or immediately outside a transaction).
    if (r.scheduledAt != null) _refreshScheduleDeferred(journal, r);
    _afterMutation(journal);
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
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"flags","routine":$id,"value":$flags}',
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, id);
      if (w != null) w.flags = flags;
    }
    _afterMutation(journal);
  }

  @override
  Future<void> setSchedule(
    JournalLayer journal,
    int id,
    int? at, {
    int? journalAt,
  }) async {
    final r0 = findRoutine(id);
    if (r0 == null || r0.deleted) return;
    if (r0.scheduledAt == at) {
      _refreshScheduleDeferred(journal, r0);
      return;
    }
    final timestamp =
        journalAt ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await journal.transaction(() async {
      _ensureDraft(journal);
      final r = _writable(journal, id);
      if (r == null || r.deleted) return;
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
    final live = findRoutine(id);
    _refreshScheduleDeferred(journal, live);
    _afterMutation(journal);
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
      _refreshScheduleDeferred(journal, r);
      return;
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
    if (journal.inTransaction) {
      final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final w = _writable(journal, id);
      if (w != null) {
        w.repeatPeriodSec = seconds;
        w.repeatUntil = until;
        final sched = w.scheduledAt;
        if (sched != null && sched < timestamp) {
          final tick = w.lastTickAt(timestamp);
          if (tick != null) w.lastAnsweredTick = tick;
        }
      }
    }
    _refreshScheduleDeferred(journal, r);
    _afterMutation(journal);
  }

  @override
  Future<void> clearRepeat(JournalLayer journal, int id, {int? at}) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    if (r.repeatPeriodSec == 0) return;
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"clear_repeat","routine":$id}',
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, id);
      if (w != null) w.repeatPeriodSec = 0;
    }
    _refreshScheduleDeferred(journal, r);
    _afterMutation(journal);
  }

  @override
  Future<void> answerTick(JournalLayer journal, int id, {int? at}) async {
    final r = findRoutine(id);
    if (r == null || r.deleted) return;
    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final tick = r.lastTickAt(timestamp);
    if (tick == null) return;
    if (r.lastAnsweredTick != null && r.lastAnsweredTick! >= tick) {
      _refreshScheduleDeferred(journal, r);
      return;
    }
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({'action': 'answer_tick', 'routine': id, 'tick': tick}),
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, id);
      if (w != null) {
        if (w.lastAnsweredTick == null || tick > w.lastAnsweredTick!) {
          w.lastAnsweredTick = tick;
        }
        w.snoozeUntil = null;
      }
    }
    _refreshScheduleDeferred(journal, r);
    _afterMutation(journal);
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
    await journal.log(
      type: JournalType.routine,
      body: jsonEncode({
        'action': 'snooze_tick',
        'routine': id,
        'seconds': seconds,
      }),
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, id);
      if (w != null) w.snoozeUntil = timestamp + seconds;
    }
    _refreshScheduleDeferred(journal, r);
    _afterMutation(journal);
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
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"attach_field","routine":$routineId,"node":$nodeId}',
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, routineId);
      if (w != null && !w.fieldParents.contains(nodeId)) {
        w.fieldParents.add(nodeId);
      }
    }
    _afterMutation(journal);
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
    await journal.log(
      type: JournalType.routine,
      body: '{"action":"detach_field","routine":$routineId,"node":$nodeId}',
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, routineId);
      if (w != null) w.fieldParents.remove(nodeId);
    }
    _afterMutation(journal);
  }

  @override
  Future<void> setCompleted(
    JournalLayer journal,
    int id,
    bool value, {
    int? at,
  }) async {
    final r0 = findRoutine(id);
    if (r0 == null || r0.deleted) return;
    if (r0.completed == value) return;

    final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await journal.transaction(() async {
      _ensureDraft(journal);
      final r = _writable(journal, id);
      if (r == null || r.deleted) return;
      if (value) {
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
        _removeRunning(journal, id);
        r.completeAt(timestamp);
        await journal.log(
          type: JournalType.routine,
          body:
              '{"action":"complete","routine":$id,"value":true,'
              '"at":$timestamp}',
          time: at,
        );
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
    });
    final live = findRoutine(id);
    _refreshScheduleDeferred(journal, live);
    _afterMutation(journal);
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
    if (journal.inTransaction) {
      final w = _writable(journal, routineId);
      final wb = w?.blockOf(kind);
      if (wb != null) {
        wb.setEditedTime(seconds, at: timestamp);
        if (timeEdited != null) wb.timeEdited = timeEdited;
      }
    }
    _afterMutation(journal);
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
    final r0 = findRoutine(routineId);
    if (r0 == null || r0.deleted) return;
    final target0 = r0.blockOf(kind);
    if (target0 == null || target0.isRunning) return;

    await journal.transaction(() async {
      _ensureDraft(journal);
      final r = _writable(journal, routineId);
      if (r == null || r.deleted) return;
      final timestamp = at ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

      if (mutex) {
        final runningIds = List<int>.from(_runningIds);
        for (final rId in runningIds) {
          final other = _writable(journal, rId);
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
          _removeRunning(journal, rId);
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
          _removeRunning(journal, routineId);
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
      _addRunning(journal, routineId);
    });
    _afterMutation(journal);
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
    await journal.log(
      type: JournalType.routine,
      body:
          '{"action":"pause_block","routine":$routineId,'
          '"block":"$kind","at":$timestamp}',
      time: at,
    );
    if (journal.inTransaction) {
      final w = _writable(journal, routineId);
      if (w != null) {
        w.pauseBlockAt(kind, timestamp);
        if (w.runningBlock == null) {
          _removeRunning(journal, routineId);
        }
      }
    }
    _afterMutation(journal);
  }

  @override
  Routine? findRoutine(int id) {
    final draft = _draftRoutines[id];
    if (draft != null) return draft;
    return _publishedRoutine(id);
  }

  @override
  Routine? findRoutineBySourceKey(String key) {
    if (key.isEmpty) return null;
    final id = _sourceKeyIndex[key];
    return id != null ? _publishedRoutine(id) : null;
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
