// tools/nightscribe/nightscribe_plan.dart
// Executor: drives one full generation against the live application
// layers. Every tunable parameter — picker, completion, scheduling,
// notices, night calls, text-trace lengths, injection probabilities,
// checklist group/next-step behaviour, target depth, effective
// compaction count — is read from NightscribeConfig; the action table
// is built once from the same config.
//
// One plan action per step: the plan's own actions either come from the
// residual queue (see _PendingAction) or from the weighted picker, never
// both. Infrastructure events — shift transitions, day flush, inline
// injections, pending checklist ticks — are considered out-of-account
// and may share a step with the action. Service operations such as
// duplicateRoutine write several journal rows in a single step by
// design.
//
// Decomposed actions: createRoutine only creates (empty name); a rename
// is queued with 95% probability at delay 1. respondToCall pauses any
// running block (one row) and queues create + rename + startBlock-prep
// on subsequent steps. scheduleNightCall only sets the schedule; the
// notice is left to the regular setNotice action.
//
// Residual queue: items carry an absolute due-step. At the top of each
// iteration the queue is sorted by due-step; if the first item is due,
// it is executed instead of the table pick. This unifies the deferred
// follow-ups of several actions (rename after create, startBlock after
// call-response create, notice after schedule…).
//
// Shift and bort series are accumulated by the plan itself and flushed
// per day via applySeriesMonth.
//
// Compactions: effectiveCompactions = compactions * k. Milestones fire
// at i/(N+1) for i=1..N during the run, plus one at the end. After each
// compaction _afterCompaction clears trace-keyed state and re-syncs
// routines/fields.
//
// Injections are inline and of two kinds: an unknown action (noop,
// reported by the projection) or a damaged body (pump marks the row
// disputable). No explicit dead letter is recorded by the plan; the
// journal layer handles both.
//
// Status is emitted on ten distributed shift-end moments, in three
// sections: [timeline], [actions], [state].

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';

import 'nightscribe_actions.dart';
import 'nightscribe_config.dart';
import 'nightscribe_cursor.dart';
import 'nightscribe_injections.dart';
import 'nightscribe_vocab.dart';

/// Bag of concrete layers the plan drives.
class NightscribeLayers {
  final JournalLayer journal;
  final RoutineLayer routineLayer;
  final FieldLayer fieldLayer;
  final TraceLayer traceLayer;
  final OperationalLayer operationalLayer;

  const NightscribeLayers({
    required this.journal,
    required this.routineLayer,
    required this.fieldLayer,
    required this.traceLayer,
    required this.operationalLayer,
  });
}

/// One deferred follow-up action. `kind` is an internal identifier
/// (prefixed `_q_`) that _execQueued dispatches; `params` carries the
/// inputs the handler needs; `creditKind` optionally names an
/// ActionKind for thread credit.
class _PendingAction {
  final int dueStep;
  final String kind;
  final Map<String, dynamic> params;
  final String? creditKind;

  _PendingAction({
    required this.dueStep,
    required this.kind,
    required this.params,
    this.creditKind,
  });
}

/// One full generation against a set of live layers.
class NightscribePlan {
  NightscribePlan({
    required this.layers,
    required this.config,
    required this.state,
    required this.rng,
    required this.mediaDir,
    required this.injectionsEnabled,
    this.onProgress,
    this.onStep,
    this.onCompaction,
    this.verbose = false,
  }) : _injectionRng = Random(config.seed ^ 0x5DEECE66D),
       _table = NightscribeActionTable.standard(config);

  final NightscribeLayers layers;
  final NightscribeConfig config;
  final NightscribePlanState state;
  final Random rng;
  final Directory mediaDir;

  final void Function(double)? onProgress;
  final void Function(String kind, int at)? onStep;

  /// External compaction callback; the plan calls it at each milestone
  /// and once at the end, then runs `_afterCompaction`.
  final Future<void> Function()? onCompaction;

  final bool verbose;
  final bool injectionsEnabled;

  /// Separate RNG for injection rolls, so that enabling injections does
  /// not perturb the plan's own trajectory.
  final Random _injectionRng;

  final NightscribeActionTable _table;

  /// Public facts accumulated for the closeout report.
  final Map<String, List<String>> facts = {
    'portals': [],
    'licenses': [],
    'apprehensions': [],
  };

  // ---- Counters reported by the pass ----

  int actionsExecuted = 0;
  int unknownActions = 0;
  int blocksAttempted = 0;
  int blocksSucceeded = 0;
  int blocksFailed = 0;
  int injectedFailures = 0;
  int injectedConflicts = 0;

  // ---- Internal tracking ----

  int _mediaCounter = 0;
  final Map<int, int> _routineLastTouch = {};
  final Map<int, int> _routineScheduledAt = {};
  int _currentAt = 0;
  int _baseTime = 0;

  int _lastDayStart = 0;
  int _shiftSecondsOnDay = 0;
  int _bortSecondsOnDay = 0;

  int _totalShiftEnds = 0;
  int _shiftEndsPerLog = 1;
  int _shiftEndsSeen = 0;

  /// Monotonic step counter used to schedule dueSteps.
  int _stepCounter = 0;

  /// Residual action queue; drained one item per step when due.
  final List<_PendingAction> _pending = [];

  /// Checklist trace ids due to be ticked on the next step. Populated by
  /// _addChecklistItem with probability checklistNextStepProbability.
  final List<int> _pendingChecklistTicks = [];

  /// Compaction milestone progress fractions (see run()).
  final List<double> _milestones = [];
  int _nextMilestone = 0;

  /// Midnight (unix seconds) of the day containing [unixSec].
  static int _dayStartOf(int unixSec) {
    final dt = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
    return DateTime(dt.year, dt.month, dt.day).millisecondsSinceEpoch ~/ 1000;
  }

  Future<void> run() async {
    await mediaDir.create(recursive: true);

    // Resolve the horizon first so the seed entries also carry its
    // historical timestamp, not wall clock.
    final baseTime =
        config.baseTime ?? NightscribeCursor.deterministicBaseTime();
    _baseTime = baseTime;
    final startTime = baseTime - config.k * 30 * 86400;

    // Seed three fields: the root plus two child branches.
    final root = await layers.fieldLayer.createRootIfNeeded(
      layers.journal,
      name: NightscribeVocab.fieldRoots.first,
      at: startTime,
    );
    for (var i = 0; i < 2; i++) {
      await layers.fieldLayer.createNode(
        layers.journal,
        name: NightscribeVocab.pickName(rng, NightscribeVocab.fieldBranches),
        parentId: root.id,
        at: startTime,
      );
    }
    state.fields = 3;
    state.branches = 2;

    final first = await layers.routineLayer.createRoutine(
      layers.journal,
      fieldParents: [root.id],
      at: startTime,
    );
    await layers.routineLayer.renameRoutine(
      layers.journal,
      first.id,
      NightscribeVocab.routineNames.first,
      at: startTime,
    );
    _syncRoutines();

    final cursor = NightscribeCursor.forHorizon(
      config: config,
      baseTime: baseTime,
    );
    final totalSpan = baseTime - startTime;
    _lastDayStart = _dayStartOf(startTime);

    _totalShiftEnds =
        (totalSpan / (config.shiftLengthSec + config.offLengthSec)).floor();
    _shiftEndsPerLog = max(1, _totalShiftEnds ~/ 10);

    // Compaction milestones at i/(N+1) for i=1..N.
    final n = config.effectiveCompactions;
    _milestones.clear();
    for (var i = 1; i <= n; i++) {
      _milestones.add(i / (n + 1));
    }
    _nextMilestone = 0;

    if (verbose) {
      stderr.writeln(
        'nightscribe: plan base=$baseTime, shift ends=$_totalShiftEnds, '
        'log every $_shiftEndsPerLog, compactions=$n (milestones=$_milestones)',
      );
    }

    final wallStart = DateTime.now();

    while (true) {
      final moment = cursor.next();
      if (moment == null) break;
      _currentAt = moment.at;
      _stepCounter++;

      // Pending checklist ticks from the previous step land first.
      await _applyPendingChecklistTicks(moment.at);

      // Accumulate the step into the current historical day.
      final step = moment.at - moment.prevAt;
      _bortSecondsOnDay += step;
      if (moment.phase == 'shift') _shiftSecondsOnDay += step;
      final currentDayStart = _dayStartOf(moment.at);
      if (currentDayStart > _lastDayStart) {
        _flushDay();
        _lastDayStart = currentDayStart;
      }

      if (moment.phaseStarted) {
        await _startShift(moment.at);
        state.shiftPhase = 'shift';
      } else if (moment.phaseEnded) {
        await _stopShift(moment.at);
        state.shiftPhase = 'off';
        _shiftEndsSeen++;
        if (_shiftEndsSeen % _shiftEndsPerLog == 0) {
          await _logStatus(moment.at, wallStart, totalSpan, startTime);
        }
      }

      _syncRoutines();
      _syncThreads();

      if (state.threads.length < state.targetThreads &&
          rng.nextDouble() < config.threadCreationProbability) {
        await _tryCreateThread(moment.at);
        _syncRoutines();
      }

      if (injectionsEnabled) {
        if (_injectionRng.nextDouble() < config.failureProbability) {
          await _inlineFailure(moment.at);
        } else if (_injectionRng.nextDouble() < config.conflictProbability) {
          await _inlineConflict(moment.at);
        }
      }

      // Pick a step's action: queue first, table second.
      _pending.sort((a, b) => a.dueStep.compareTo(b.dueStep));
      _PendingAction? queued;
      if (_pending.isNotEmpty && _pending.first.dueStep <= _stepCounter) {
        queued = _pending.removeAt(0);
      }

      String? kind;
      var succeeded = false;
      if (queued != null) {
        kind = queued.creditKind ?? queued.kind;
        onStep?.call(queued.kind, moment.at);
        try {
          await _execQueued(queued, moment.at);
          actionsExecuted++;
          succeeded = true;
        } catch (error, stackTrace) {
          if (verbose) {
            stderr.writeln(
              'nightscribe: queued "${queued.kind}" at ${moment.at} failed: $error',
            );
            stderr.writeln(stackTrace);
          }
        }
      } else {
        kind = _pick(moment.hourMultiplierValue);
        if (kind != null) {
          onStep?.call(kind, moment.at);
          try {
            await _execute(kind, moment.at);
            actionsExecuted++;
            succeeded = true;
          } catch (error, stackTrace) {
            if (verbose) {
              stderr.writeln(
                'nightscribe: action "$kind" at ${moment.at} failed: $error',
              );
              stderr.writeln(stackTrace);
            }
          }
        }
      }

      // Thread credit only on success: a failed action must not advance
      // the thread's next beat.
      if (kind != null && succeeded) _creditThread(kind);
      if (state.portalOpen) state.portalAgeSteps++;

      layers.operationalLayer.pulseBort();

      // Progress and compaction milestones.
      final progress = (moment.at - startTime) / totalSpan;
      while (_nextMilestone < _milestones.length &&
          progress >= _milestones[_nextMilestone]) {
        await onCompaction?.call();
        await _afterCompaction();
        _nextMilestone++;
      }

      onProgress?.call(progress);
    }

    // Final compaction at the end.
    if (config.effectiveCompactions > 0) {
      await onCompaction?.call();
      await _afterCompaction();
    }

    _flushDay();
    for (final s in layers.operationalLayer.series.values) {
      try {
        await s.saveNow();
      } catch (_) {}
    }
    onProgress?.call(1.0);
  }

  /// Clears trace-keyed state after a compaction: trace ids change, so
  /// pending ticks would reference stale ids and `state.traces` would be
  /// out of date. Routine ids survive (snapshots carry them), so
  /// `_routineLastTouch`/`_routineScheduledAt`/`_pending` stay valid.
  Future<void> _afterCompaction() async {
    _pendingChecklistTicks.clear();
    _rebuildTraceState();
    _syncRoutines();
  }

  void _rebuildTraceState() {
    state.traces.clear();
    for (final t in layers.traceLayer.traces.values) {
      if (t.deleted) continue;
      if (t.kind != TraceKind.checklist) continue;
      final open = t.items.where((e) => !e.done).length;
      state.traces[t.id] = PlanTrace(
        id: t.id,
        routineId: t.parents.isNotEmpty ? t.parents.first : 0,
        kind: t.kind,
        slot: t.slot,
        openItems: open,
      );
    }
  }

  // ---- Queued action dispatch ----

  Future<void> _execQueued(_PendingAction a, int at) async {
    switch (a.kind) {
      case '_q_renameRoutine':
        final id = a.params['routineId'] as int;
        final name = a.params['name'] as String;
        final r = layers.routineLayer.findRoutine(id);
        if (r == null) return;
        await layers.routineLayer.renameRoutine(
          layers.journal,
          id,
          name,
          at: at,
        );
        _routineLastTouch[id] = at;
        return;
      case '_q_createRoutine':
        final name = a.params['name'] as String? ?? '';
        final thenStartPrep = a.params['thenStartPrep'] as bool? ?? false;
        final r = await layers.routineLayer.createRoutine(
          layers.journal,
          fieldParents: _routineFieldParents(),
          at: at,
        );
        _routineLastTouch[r.id] = at;
        if (name.isNotEmpty && rng.nextDouble() < 0.95) {
          _pending.add(
            _PendingAction(
              dueStep: _stepCounter + 1,
              kind: '_q_renameRoutine',
              params: {'routineId': r.id, 'name': name},
              creditKind: ActionKind.renameRoutine,
            ),
          );
        }
        if (thenStartPrep) {
          _pending.add(
            _PendingAction(
              dueStep: _stepCounter + 2,
              kind: '_q_startBlockPrep',
              params: {'routineId': r.id},
              creditKind: ActionKind.startBlock,
            ),
          );
        }
        return;
      case '_q_startBlockPrep':
        final id = a.params['routineId'] as int;
        final r = layers.routineLayer.findRoutine(id);
        if (r == null) return;
        blocksAttempted++;
        try {
          await layers.routineLayer.startBlock(
            layers.journal,
            id,
            RoutineBlock.prep,
            mutex: true,
            mutexSlots: true,
            at: at,
          );
          blocksSucceeded++;
        } catch (error) {
          blocksFailed++;
          if (verbose) {
            stderr.writeln(
              'nightscribe: _q_startBlockPrep at $at failed: $error',
            );
          }
        }
        _routineLastTouch[id] = at;
        return;
      default:
        unknownActions++;
        if (verbose) {
          stderr.writeln('nightscribe: unknown queued kind "${a.kind}"');
        }
    }
  }

  /// Ticks one random open item on every queued checklist. Called at
  /// the top of every cursor step; the queue is drained unconditionally
  /// so a step never carries a tick into a second consecutive step.
  Future<void> _applyPendingChecklistTicks(int at) async {
    if (_pendingChecklistTicks.isEmpty) return;
    final ids = List<int>.from(_pendingChecklistTicks);
    _pendingChecklistTicks.clear();
    for (final traceId in ids) {
      final live = layers.traceLayer.find(traceId);
      if (live == null) continue;
      final items = List<TraceItem>.from(live.items);
      final openIndices = <int>[
        for (var i = 0; i < items.length; i++)
          if (!items[i].done) i,
      ];
      if (openIndices.isEmpty) continue;
      final pick = openIndices[rng.nextInt(openIndices.length)];
      items[pick].done = true;
      await layers.traceLayer.updateItems(
        layers.journal,
        traceId,
        items,
        at: at,
      );
      final pt = state.traces[traceId];
      if (pt != null && pt.openItems > 0) pt.openItems--;
    }
  }

  /// Accumulates the counters of `_lastDayStart` into the shift and bort
  /// series, then resets them.
  void _flushDay() {
    if (_shiftSecondsOnDay <= 0 && _bortSecondsOnDay <= 0) return;
    final dt = DateTime.fromMillisecondsSinceEpoch(_lastDayStart * 1000);
    final atFlush = _lastDayStart + 86400;
    if (_shiftSecondsOnDay > 0) {
      // Release remainder + jitter ±30s before flushing
      final released = _shiftSecondsOnDay % 86400 + rng.nextInt(61) - 30;
      layers.operationalLayer.applySeriesMonth('shift', 0, dt.year, dt.month, {
        dt.day: min(86400, released > 0 ? released : 0),
      }, at: atFlush);
    }
    if (_bortSecondsOnDay > 0) {
      // Release remainder + jitter ±30s before flushing
      final released = _bortSecondsOnDay % 86400 + rng.nextInt(61) - 30;
      layers.operationalLayer.applySeriesMonth('bort', 0, dt.year, dt.month, {
        dt.day: min(86400, released > 0 ? released : 0),
      }, at: atFlush);
    }
    _shiftSecondsOnDay = 0;
    _bortSecondsOnDay = 0;
  }

  // ---- Inline injections ----

  Future<void> _inlineFailure(int at) async {
    try {
      final failure = await injectOneFailure(layers, _injectionRng, at);
      if (failure == null) return;
      injectedFailures++;
    } catch (error) {
      if (verbose) {
        stderr.writeln('nightscribe: inline failure at $at: $error');
      }
    }
  }

  Future<void> _inlineConflict(int at) async {
    try {
      final conflict = await injectOneConflict(layers, _injectionRng, at);
      if (conflict != null) injectedConflicts++;
    } catch (error) {
      if (verbose) {
        stderr.writeln('nightscribe: inline conflict at $at: $error');
      }
    }
  }

  // ---- Status ----

  Future<void> _logStatus(
    int at,
    DateTime wallStart,
    int totalSpan,
    int startTime,
  ) async {
    final date = DateTime.fromMillisecondsSinceEpoch(at * 1000);
    final wall = DateTime.now().difference(wallStart).inSeconds;
    final pct = ((at - startTime) / totalSpan * 100).toStringAsFixed(0);
    final rows = await _safeCount();

    stderr.writeln(
      'nightscribe [timeline] $pct% hist=$date wall=${wall}s '
      'shifts=$_shiftEndsSeen/$_totalShiftEnds '
      'phase=${state.shiftPhase} '
      'portal=${state.portalOpen ? "open" : "closed"}'
      '(${state.portalAgeSteps})',
    );
    stderr.writeln(
      'nightscribe [actions] executed=$actionsExecuted '
      'unknown=$unknownActions '
      'blocks ok=$blocksSucceeded '
      'attempt=$blocksAttempted '
      'fail=$blocksFailed '
      'pending=${_pending.length}',
    );
    stderr.writeln(
      'nightscribe [state] rows=$rows '
      'fields=${state.fields}/${state.targetFields} '
      'branches=${state.branches}/${state.targetBranches} '
      'depth=${state.targetDepth} '
      'routines total=${state.routines.length} '
      'open=${state.openCount} '
      'done=${state.completedCount} '
      'sched=${state.scheduledCount} '
      'run=${state.runningCount} '
      'threads=${state.threads.length}/${state.targetThreads} '
      'others=${state.others.length}/${state.targetOthers} '
      'media ph=${state.mediaPhotos} au=${state.mediaAudios} '
      'vi=${state.mediaVideos} ge=${state.mediaGeos} '
      'fi=${state.mediaFiles} '
      'openChecklist=${state.openChecklistItems} '
      'facts p=${facts['portals']!.length} '
      'l=${facts['licenses']!.length} '
      'a=${facts['apprehensions']!.length} '
      'totals p=${state.totalPortals} '
      'l=${state.totalLicenses} '
      'a=${state.totalApprehensions} '
      'inject fail=$injectedFailures '
      'conflict=$injectedConflicts',
    );
  }

  Future<int> _safeCount() async {
    try {
      return await layers.journal.countEntries();
    } catch (_) {
      return -1;
    }
  }

  // ---- Picker ----

  String? _pick(double hourMult) {
    final pool = _table
        .applicable(state, hourMult)
        .where(
          (p) =>
              p.kind != ActionKind.startShift && p.kind != ActionKind.stopShift,
        )
        .toList();
    if (pool.isEmpty) return null;
    double total = 0;
    for (final p in pool) {
      total += p.weight;
    }
    if (total <= 0) return null;
    var target = rng.nextDouble() * total;
    for (final p in pool) {
      target -= p.weight;
      if (target <= 0) return p.kind;
    }
    return pool.last.kind;
  }

  // ---- Executor ----

  Future<void> _execute(String kind, int at) async {
    switch (kind) {
      case ActionKind.createFieldNode:
        await _createFieldNode(at);
      case ActionKind.renameFieldNode:
        await _renameFieldNode(at);
      case ActionKind.attachNode:
        await _attachNode(at);
      case ActionKind.detachNode:
        await _detachNode(at);
      case ActionKind.deleteNode:
        await _deleteNode(at);
      case ActionKind.createRoutine:
        await _createRoutine(at);
      case ActionKind.renameRoutine:
        await _renameRoutine(at);
      case ActionKind.deleteRoutine:
        await _deleteRoutine(at);
      case ActionKind.duplicateRoutine:
        await _duplicateRoutine(at);
      case ActionKind.completeRoutine:
        await _completeRoutine(at);
      case ActionKind.reopenRoutine:
        await _reopenRoutine(at);
      case ActionKind.scheduleRoutine:
        await _scheduleRoutine(at);
      case ActionKind.scheduleNightCall:
        await _scheduleNightCall(at);
      case ActionKind.clearSchedule:
        await _clearSchedule(at);
      case ActionKind.setNotice:
        await _setNotice(at);
      case ActionKind.clearNotice:
        await _clearNotice(at);
      case ActionKind.flagUrgent:
        await _flagRoutine(JournalFlag.urgent, at);
      case ActionKind.flagImportant:
        await _flagRoutine(JournalFlag.important, at);
      case ActionKind.flagEmergency:
        await _flagRoutine(JournalFlag.emergency, at);
      case ActionKind.flagComplex:
        await _flagRoutine(JournalFlag.complex, at);
      case ActionKind.startBlock:
        await _startBlock(at);
      case ActionKind.pauseBlock:
        await _pauseBlock(at);
      case ActionKind.setBlockTime:
        await _setBlockTime(at);
      case ActionKind.toggleBlockMutex:
        await _toggleBlockMutex(at);
      case ActionKind.writeTextTrace:
        await _writeTextTrace(at);
      case ActionKind.createChecklist:
        await _createChecklist(at);
      case ActionKind.addChecklistItem:
        await _addChecklistItem(at);
      case ActionKind.markChecklistItem:
        await _markChecklistItem(at);
      case ActionKind.updateChecklistItems:
        await _updateChecklistItems(at);
      case ActionKind.attachPhoto:
        await _attachMedia(MediaKind.photo, at);
      case ActionKind.attachAudio:
        await _attachMedia(MediaKind.audio, at);
      case ActionKind.attachVideo:
        await _attachMedia(MediaKind.video, at);
      case ActionKind.attachGeo:
        await _attachMedia(MediaKind.geo, at);
      case ActionKind.attachFile:
        await _attachMedia(MediaKind.file, at);
      case ActionKind.removeTrace:
        await _removeTrace(at);
      case ActionKind.verifyLicense:
        await _verifyLicense(at);
      case ActionKind.openPortal:
        await _openPortal(at);
      case ActionKind.closePortal:
        await _closePortal(at);
      case ActionKind.nightCall:
        state.callActive = true;
      case ActionKind.respondToCall:
        await _respondToCall(at);
      case ActionKind.spawnOther:
        _spawnOther();
      case ActionKind.negotiateOther:
        await _negotiateOther(at);
      case ActionKind.apprehendOther:
        await _apprehendOther(at);
      case ActionKind.writeObservation:
        await _writeObservation(at);
      case ActionKind.writeReport:
        await _writeReport(at);
      default:
        unknownActions++;
        if (verbose) {
          stderr.writeln('nightscribe: unknown action kind "$kind"');
        }
    }
  }

  // ---- Probabilistic routine picker ----

  PlanRoutine? _pickRoutineWeighted({
    required List<PlanRoutine> pool,
    required bool advancing,
  }) {
    if (pool.isEmpty) return null;
    if (pool.length == 1) return pool.first;

    final pastCandidates =
        pool
            .where(
              (r) =>
                  _routineLastTouch[r.id] != null &&
                  _routineLastTouch[r.id]! <= _currentAt,
            )
            .toList()
          ..sort(
            (a, b) =>
                _routineLastTouch[b.id]!.compareTo(_routineLastTouch[a.id]!),
          );
    final futureCandidates =
        pool
            .where(
              (r) =>
                  _routineScheduledAt[r.id] != null &&
                  _routineScheduledAt[r.id]! >= _currentAt,
            )
            .toList()
          ..sort(
            (a, b) => _routineScheduledAt[a.id]!.compareTo(
              _routineScheduledAt[b.id]!,
            ),
          );
    final past = pastCandidates
        .take(config.pickerTopK)
        .map((r) => r.id)
        .toSet();
    final future = futureCandidates
        .take(config.pickerTopK)
        .map((r) => r.id)
        .toSet();

    final tau = config.pickerTau;
    final weights = <int, double>{};
    for (final r in pool) {
      var prox = 0.0;
      final last = _routineLastTouch[r.id];
      if (last != null && past.contains(r.id)) {
        prox += exp(-(_currentAt - last) / tau);
      }
      final sched = _routineScheduledAt[r.id];
      if (sched != null && future.contains(r.id)) {
        prox += config.pickerFutureMult * exp(-(sched - _currentAt) / tau);
      }
      weights[r.id] = advancing
          ? config.pickerAdvancingBase + prox
          : config.pickerEditingBase + (1.0 - prox) * config.pickerEditingScale;
    }

    double total = 0;
    for (final w in weights.values) {
      total += w;
    }
    var target = rng.nextDouble() * total;
    for (final r in pool) {
      target -= weights[r.id]!;
      if (target <= 0) return r;
    }
    return pool.last;
  }

  PlanRoutine? _advanceRoutine() {
    final pool = state.routines.values.where((r) => !r.completed).toList();
    final pr = _pickRoutineWeighted(pool: pool, advancing: true);
    if (pr != null) _routineLastTouch[pr.id] = _currentAt;
    return pr;
  }

  PlanRoutine? _editRoutine() {
    final pool = state.routines.values.where((r) => !r.completed).toList();
    final pr = _pickRoutineWeighted(pool: pool, advancing: false);
    if (pr != null) _routineLastTouch[pr.id] = _currentAt;
    return pr;
  }

  // ---- Structural ----

  /// True when [id] is connected to [rootId] through parent links.
  bool _isReachable(int id, int rootId) {
    if (id == rootId) return true;
    final seen = <int>{};
    final stack = <int>[id];
    while (stack.isNotEmpty) {
      final cur = stack.removeLast();
      if (cur == rootId) return true;
      if (!seen.add(cur)) continue;
      final node = layers.fieldLayer.nodes[cur];
      if (node == null) continue;
      stack.addAll(node.parents);
    }
    return false;
  }

  /// Depth of [id] relative to [rootId]; -1 when unreachable.
  int _nodeDepth(int id, int rootId) {
    if (id == rootId) return 0;
    final seen = <int>{};
    var depth = 0;
    var cur = id;
    while (true) {
      if (!seen.add(cur)) return -1;
      if (cur == rootId) return depth;
      final node = layers.fieldLayer.nodes[cur];
      if (node == null || node.parents.isEmpty) return -1;
      cur = node.parents.first;
      depth++;
      if (depth > 100) return -1;
    }
  }

  /// Chooses the field-parent list for a newly created routine. A
  /// routineRootShare fraction is forced to the root; the rest is drawn
  /// uniformly from the reachable nodes.
  List<int>? _routineFieldParents() {
    final rootId = layers.fieldLayer.rootId;
    if (rootId == null) return null;
    if (rng.nextDouble() < config.routineRootShare) return [rootId];
    final reachableNodes = layers.fieldLayer.nodes.values
        .where((n) => _isReachable(n.id, rootId))
        .toList();
    if (reachableNodes.isEmpty) return [rootId];
    final chosen = reachableNodes[rng.nextInt(reachableNodes.length)];
    return [chosen.id];
  }

  Future<void> _createFieldNode(int at) async {
    final rootId = layers.fieldLayer.rootId;
    if (rootId == null) return;
    final name = NightscribeVocab.pickName(rng, NightscribeVocab.fieldBranches);

    final reachableNodes = layers.fieldLayer.nodes.values
        .where((n) => _isReachable(n.id, rootId))
        .toList();
    int parentId = rootId;
    if (reachableNodes.length > 1) {
      // Prefer nodes below targetDepth, so the tree grows in depth; among
      // those prefer ones that already have children (60%).
      final belowDepth = reachableNodes
          .where((n) => _nodeDepth(n.id, rootId) < state.targetDepth)
          .toList();
      final pool = belowDepth.isNotEmpty ? belowDepth : reachableNodes;
      final withChildren = pool.where((n) => n.children.isNotEmpty).toList();
      if (withChildren.isNotEmpty && rng.nextDouble() < 0.6) {
        parentId = withChildren[rng.nextInt(withChildren.length)].id;
      } else {
        parentId = pool[rng.nextInt(pool.length)].id;
      }
    }

    await layers.fieldLayer.createNode(
      layers.journal,
      name: name,
      parentId: parentId,
      at: at,
    );
  }

  Future<void> _renameFieldNode(int at) async {
    if (layers.fieldLayer.nodes.isEmpty) return;
    final nodes = layers.fieldLayer.nodes.values.toList();
    final node = nodes[rng.nextInt(nodes.length)];
    final name = NightscribeVocab.pickName(rng, NightscribeVocab.fieldBranches);
    await layers.fieldLayer.renameNode(layers.journal, node.id, name, at: at);
  }

  Future<void> _attachNode(int at) async {
    final rootId = layers.fieldLayer.rootId;
    if (rootId == null) return;
    final nodes = layers.fieldLayer.nodes.values
        .where((n) => n.id != rootId && _isReachable(n.id, rootId))
        .toList();
    if (nodes.length < 2) return;
    final child = nodes[rng.nextInt(nodes.length)];
    final parent = nodes[rng.nextInt(nodes.length)];
    if (child.id == parent.id) return;
    if (_isReachable(parent.id, child.id)) return;
    await layers.fieldLayer.attachNode(
      layers.journal,
      child.id,
      parent.id,
      at: at,
    );
  }

  Future<void> _detachNode(int at) async {
    final rootId = layers.fieldLayer.rootId;
    if (rootId == null) return;
    if (state.branches <= state.targetBranches) return;
    final nodes = layers.fieldLayer.nodes.values
        .where((n) => n.parents.isNotEmpty && _isReachable(n.id, rootId))
        .toList();
    if (nodes.isEmpty) return;
    final child = nodes[rng.nextInt(nodes.length)];
    if (child.parents.length < 2) return;
    final parentId = child.parents[rng.nextInt(child.parents.length)];
    await layers.fieldLayer.detachNode(
      layers.journal,
      child.id,
      parentId,
      at: at,
    );
  }

  Future<void> _deleteNode(int at) async {
    final rootId = layers.fieldLayer.rootId;
    if (rootId == null) return;
    final nodes = layers.fieldLayer.nodes.values
        .where(
          (n) => !n.isRoot && n.children.isEmpty && _isReachable(n.id, rootId),
        )
        .toList();
    if (nodes.isEmpty) return;
    final node = nodes[rng.nextInt(nodes.length)];
    await layers.fieldLayer.deleteNode(layers.journal, node.id, at: at);
  }

  // ---- Routine ----

  Future<void> _createRoutine(int at) async {
    // One entry: create with empty name; rename is queued (95%) at delay 1.
    final r = await layers.routineLayer.createRoutine(
      layers.journal,
      fieldParents: _routineFieldParents(),
      at: at,
    );
    _routineLastTouch[r.id] = at;
    if (rng.nextDouble() < 0.95) {
      final name = NightscribeVocab.pickName(
        rng,
        NightscribeVocab.routineNames,
      );
      _pending.add(
        _PendingAction(
          dueStep: _stepCounter + 1,
          kind: '_q_renameRoutine',
          params: {'routineId': r.id, 'name': name},
          creditKind: ActionKind.renameRoutine,
        ),
      );
    }
  }

  Future<void> _renameRoutine(int at) async {
    final pr = _editRoutine();
    if (pr == null) return;
    final name = NightscribeVocab.pickName(rng, NightscribeVocab.routineNames);
    await layers.routineLayer.renameRoutine(
      layers.journal,
      pr.id,
      name,
      at: at,
    );
  }

  Future<void> _deleteRoutine(int at) async {
    final pr = _editRoutine();
    if (pr == null) return;
    await layers.routineLayer.deleteRoutine(layers.journal, pr.id, at: at);
    state.routines.remove(pr.id);
    _routineLastTouch.remove(pr.id);
    _routineScheduledAt.remove(pr.id);
  }

  Future<void> _duplicateRoutine(int at) async {
    // Service operation: writes create + snapshot + trace copies within
    // this single step. Explicitly allowed by the "service operations
    // may group" rule.
    final source = state.routines.values.toList();
    if (source.isEmpty) return;
    final pr = source[rng.nextInt(source.length)];
    await layers.routineLayer.duplicateRoutine(
      layers.journal,
      pr.id,
      copyPrefix: '+',
      createdAt: at,
      at: at,
    );
  }

  Future<void> _completeRoutine(int at) async {
    // Candidates: unscheduled and overdue routines (all weights from
    // config). Future-scheduled routines are included at a small weight
    // (completionNearScheduled / completionFarScheduled, 0.05 each).
    final candidates = state.routines.values
        .where((r) => !r.completed)
        .toList();
    if (candidates.isEmpty) return;

    final nearSec = config.completionNearSec;
    final weights = <PlanRoutine, double>{};
    for (final r in candidates) {
      final sched = r.scheduledAt;
      if (sched == null) {
        weights[r] = config.completionUnscheduled;
      } else if (sched <= at) {
        weights[r] = config.completionOverdue;
      } else if (sched <= at + nearSec) {
        weights[r] = config.completionNearScheduled;
      } else {
        weights[r] = config.completionFarScheduled;
      }
    }
    final totalW = weights.values.fold(0.0, (a, b) => a + b);
    if (totalW <= 0) return;
    var target = rng.nextDouble() * totalW;
    PlanRoutine? chosen;
    for (final r in candidates) {
      target -= weights[r]!;
      if (target <= 0) {
        chosen = r;
        break;
      }
    }
    chosen ??= candidates.last;
    await layers.routineLayer.setCompleted(
      layers.journal,
      chosen.id,
      true,
      at: at,
    );
    _routineLastTouch[chosen.id] = at;
  }

  Future<void> _reopenRoutine(int at) async {
    final candidates = state.routines.values.where((r) => r.completed).toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.setCompleted(
      layers.journal,
      pr.id,
      false,
      at: at,
    );
    _routineLastTouch[pr.id] = at;
  }

  // ---- Schedule and flags ----

  Future<void> _scheduleRoutine(int at) async {
    final unscheduled = state.routines.values
        .where((r) => !r.hasScheduled && !r.completed)
        .toList();
    final pool = unscheduled.isNotEmpty
        ? unscheduled
        : state.routines.values.where((r) => !r.completed).toList();
    if (pool.isEmpty) return;
    final pr = _pickRoutineWeighted(pool: pool, advancing: false);
    if (pr == null) return;
    final horizonSec = config.scheduleWindowDepthDays * 86400;
    final windowStart = _baseTime + config.scheduleSkipSec;
    final windowEnd = windowStart + horizonSec;
    if (windowStart >= windowEnd) return;
    final span = windowEnd - windowStart;
    final due = windowStart + (rng.nextDouble() * span).floor();
    if (due <= at) return;
    await layers.routineLayer.setSchedule(
      layers.journal,
      pr.id,
      due,
      journalAt: at,
    );
    _routineScheduledAt[pr.id] = due;
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _scheduleNightCall(int at) async {
    final patrul = state.routines.values
        .where((r) => r.name == 'Патруль')
        .toList();
    final pr = patrul.isNotEmpty
        ? patrul.first
        : _pickRoutineWeighted(
            pool: state.routines.values.where((r) => !r.completed).toList(),
            advancing: false,
          );
    if (pr == null) return;
    final due = _nextNightMoment(at);
    await layers.routineLayer.setSchedule(
      layers.journal,
      pr.id,
      due,
      journalAt: at,
    );
    // Notice is not set here — the regular setNotice action handles it
    // later when it picks the now-scheduled routine.
    _routineScheduledAt[pr.id] = due;
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _clearSchedule(int at) async {
    final candidates = state.routines.values
        .where((r) => r.hasScheduled)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.setSchedule(
      layers.journal,
      pr.id,
      null,
      journalAt: at,
    );
    _routineScheduledAt.remove(pr.id);
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _setNotice(int at) async {
    final candidates = state.routines.values
        .where((r) => r.hasScheduled && !r.hasNotice)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    final span = config.noticeMaxMinutes - config.noticeMinMinutes;
    final minutes =
        config.noticeMinMinutes + (span <= 0 ? 0 : rng.nextInt(span + 1));
    final seconds = minutes * 60;
    await layers.routineLayer.setNotice(layers.journal, pr.id, seconds, at: at);
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _clearNotice(int at) async {
    final candidates = state.routines.values.where((r) => r.hasNotice).toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.clearNotice(layers.journal, pr.id, at: at);
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _flagRoutine(int flag, int at) async {
    final candidates = state.routines.values
        .where((r) => (r.flags & flag) == 0)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.setFlags(
      layers.journal,
      pr.id,
      pr.flags | flag,
      at: at,
    );
    _routineLastTouch[pr.id] = at;
  }

  // ---- Timer ----

  Future<void> _startBlock(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    final next = _nextBlockKind(pr.lastBlockKind);
    blocksAttempted++;
    try {
      await layers.routineLayer.startBlock(
        layers.journal,
        pr.id,
        next,
        mutex: true,
        mutexSlots: true,
        at: at,
      );
      blocksSucceeded++;
    } catch (error) {
      blocksFailed++;
      if (verbose) {
        stderr.writeln('nightscribe: startBlock at $at failed: $error');
      }
    }
  }

  Future<void> _pauseBlock(int at) async {
    final running = state.routines.values.where((r) => r.running).toList();
    if (running.isEmpty) return;
    final pr = running[rng.nextInt(running.length)];
    final r = layers.routineLayer.findRoutine(pr.id);
    final block = r?.runningBlock;
    if (block == null) return;
    await layers.routineLayer.pauseBlock(
      layers.journal,
      pr.id,
      block.kind,
      at: at,
    );
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _setBlockTime(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    final seconds = 30 + rng.nextInt(3600);
    final kind = pr.lastBlockKind.isEmpty
        ? RoutineBlock.prep
        : pr.lastBlockKind;
    await layers.routineLayer.setBlockTime(
      layers.journal,
      pr.id,
      kind,
      seconds,
      at: at,
    );
  }

  Future<void> _toggleBlockMutex(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    blocksAttempted++;
    try {
      await layers.routineLayer.startBlock(
        layers.journal,
        pr.id,
        RoutineBlock.work,
        mutex: true,
        mutexSlots: true,
        at: at,
      );
      blocksSucceeded++;
    } catch (error) {
      blocksFailed++;
      if (verbose) {
        stderr.writeln('nightscribe: toggleBlockMutex at $at failed: $error');
      }
    }
  }

  // ---- Traces ----

  Future<void> _writeTextTrace(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    final slot = pr.running
        ? (pr.lastBlockKind.isEmpty ? RoutineBlock.work : pr.lastBlockKind)
        : RoutineBlock.work;
    final text = NightscribeVocab.pickText(
      rng,
      slot,
      length: rng.nextDouble() < config.textTraceLongShare
          ? NoteLength.long
          : NoteLength.medium,
    );
    await layers.traceLayer.createText(
      layers.journal,
      slot: slot,
      text: text,
      parents: [pr.id],
      at: at,
    );
  }

  Future<void> _createChecklist(int at) async {
    // Seeds 1–3 items (group roll). The next-step tick is not queued
    // here — only _addChecklistItem queues it, per the checklist policy.
    final pr = _advanceRoutine();
    if (pr == null) return;
    final archetype = _activeArchetypeFor(pr.id);
    final count = rng.nextDouble() < config.checklistGroupProbability
        ? 2 + rng.nextInt(2)
        : 1;
    final items = <String>[];
    for (var i = 0; i < count; i++) {
      final set = archetype == null
          ? NightscribeVocab.pickChecklistItems(rng)
          : NightscribeVocab.pickChecklistItemsForArchetype(rng, archetype);
      items.add(set[rng.nextInt(set.length)]);
    }
    final traceId = await layers.traceLayer.createChecklist(
      layers.journal,
      slot: RoutineBlock.work,
      items: items,
      parents: [pr.id],
      at: at,
    );
    _recordChecklist(pr.id, traceId, RoutineBlock.work, items.length);
  }

  Future<void> _addChecklistItem(int at) async {
    final checklists = state.traces.values
        .where((t) => t.kind == TraceKind.checklist)
        .toList();
    if (checklists.isEmpty) return;
    final pt = checklists[rng.nextInt(checklists.length)];
    final live = layers.traceLayer.find(pt.id);
    if (live == null) return;
    final count = rng.nextDouble() < config.checklistGroupProbability
        ? 2 + rng.nextInt(2)
        : 1;
    final archetype = pt.routineId != 0
        ? _activeArchetypeFor(pt.routineId)
        : null;
    final items = List<TraceItem>.from(live.items);
    for (var i = 0; i < count; i++) {
      final set = archetype == null
          ? NightscribeVocab.pickChecklistItems(rng)
          : NightscribeVocab.pickChecklistItemsForArchetype(rng, archetype);
      final text = set[rng.nextInt(set.length)];
      items.add(TraceItem(text: text, done: false));
    }
    await layers.traceLayer.updateItems(layers.journal, pt.id, items, at: at);
    pt.openItems += count;
    // The "next-step tick" applies to add, with checklistNextStepProbability.
    if (rng.nextDouble() < config.checklistNextStepProbability) {
      _pendingChecklistTicks.add(pt.id);
    }
    if (_routineLastTouch.containsKey(pt.routineId)) {
      _routineLastTouch[pt.routineId] = at;
    }
  }

  Future<void> _markChecklistItem(int at) async {
    final candidates = state.traces.values
        .where((t) => t.openItems > 0)
        .toList();
    if (candidates.isEmpty) return;
    final pt = candidates[rng.nextInt(candidates.length)];
    final live = layers.traceLayer.find(pt.id);
    if (live == null) return;
    final items = List<TraceItem>.from(live.items);
    final count = rng.nextDouble() < config.checklistGroupProbability
        ? 2 + rng.nextInt(2)
        : 1;
    var closeCount = min(count, pt.openItems);
    for (var i = 0; i < items.length && closeCount > 0; i++) {
      if (!items[i].done) {
        items[i].done = true;
        pt.openItems--;
        closeCount--;
      }
    }
    await layers.traceLayer.updateItems(layers.journal, pt.id, items, at: at);
    if (_routineLastTouch.containsKey(pt.routineId)) {
      _routineLastTouch[pt.routineId] = at;
    }
  }

  Future<void> _updateChecklistItems(int at) async {
    // Rare batch fallback; still closes up to 2 items at once.
    final candidates = state.traces.values
        .where((t) => t.openItems > 0)
        .toList();
    if (candidates.isEmpty) return;
    final pt = candidates[rng.nextInt(candidates.length)];
    final live = layers.traceLayer.find(pt.id);
    if (live == null) return;
    final items = List<TraceItem>.from(live.items);
    var closeCount = min(2, pt.openItems);
    for (var i = 0; i < items.length && closeCount > 0; i++) {
      if (!items[i].done) {
        items[i].done = true;
        pt.openItems--;
        closeCount--;
      }
    }
    await layers.traceLayer.updateItems(layers.journal, pt.id, items, at: at);
    if (_routineLastTouch.containsKey(pt.routineId)) {
      _routineLastTouch[pt.routineId] = at;
    }
  }

  Future<void> _attachMedia(String kind, int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    final slot = pr.running
        ? (pr.lastBlockKind.isEmpty ? RoutineBlock.work : pr.lastBlockKind)
        : RoutineBlock.work;
    final path = kind == MediaKind.geo ? '' : await _writeMedia(kind);
    final place = NightscribeVocab.pickPlace(rng);
    await layers.traceLayer.attachFile(
      layers.journal,
      objectId: pr.id,
      slot: slot,
      file: TraceFile(
        kind: kind,
        path: path,
        name: path.isEmpty ? '' : p.basename(path),
        lat: kind == MediaKind.geo ? place.lat : null,
        lon: kind == MediaKind.geo ? place.lon : null,
        acc: kind == MediaKind.geo ? 12.0 : null,
      ),
      at: at,
    );
    switch (kind) {
      case MediaKind.photo:
        state.mediaPhotos++;
      case MediaKind.audio:
        state.mediaAudios++;
      case MediaKind.video:
        state.mediaVideos++;
      case MediaKind.geo:
        state.mediaGeos++;
      case MediaKind.file:
        state.mediaFiles++;
    }
  }

  Future<void> _removeTrace(int at) async {
    final candidates = layers.traceLayer.traces.values
        .where((t) => !t.deleted && t.kind == TraceKind.text && t.files.isEmpty)
        .toList();
    if (candidates.isEmpty) return;
    final t = candidates[rng.nextInt(candidates.length)];
    try {
      await layers.traceLayer.remove(layers.journal, t.id, at: at);
    } catch (error) {
      if (verbose) {
        stderr.writeln('nightscribe: removeTrace at $at failed: $error');
      }
      return;
    }
    state.traces.remove(t.id);
  }

  // ---- Plot ----

  Future<void> _verifyLicense(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    final items = List<String>.from(
      NightscribeVocab.checklistItems['license']!,
    );
    final traceId = await layers.traceLayer.createChecklist(
      layers.journal,
      slot: RoutineBlock.work,
      items: items,
      parents: [pr.id],
      at: at,
    );
    _recordChecklist(pr.id, traceId, RoutineBlock.work, items.length);
    facts['licenses']!.add(
      'лицензия ${NightscribeVocab.pickOtherName(rng, "undetermined")}',
    );
    state.totalLicenses++;
  }

  Future<void> _openPortal(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    state.portalOpen = true;
    state.portalAgeSteps = 0;
    final place = NightscribeVocab.pickPlace(rng);
    await layers.traceLayer.createText(
      layers.journal,
      slot: RoutineBlock.work,
      text:
          'Открыт портал: ${place.name}, координаты '
          '${place.lat.toStringAsFixed(4)}, ${place.lon.toStringAsFixed(4)}',
      parents: [pr.id],
      at: at,
    );
  }

  Future<void> _closePortal(int at) async {
    if (!state.portalOpen) return;
    state.portalOpen = false;
    state.portalAgeSteps = 0;
    final pr = _advanceRoutine();
    if (pr == null) return;
    final place = NightscribeVocab.pickPlace(rng);
    await layers.traceLayer.attachFile(
      layers.journal,
      objectId: pr.id,
      slot: RoutineBlock.work,
      file: TraceFile(
        kind: MediaKind.geo,
        path: '',
        name: '',
        lat: place.lat,
        lon: place.lon,
        acc: 10.0,
      ),
      at: at,
    );
    state.mediaGeos++;
    final audioPath = await _writeMedia(MediaKind.audio);
    await layers.traceLayer.attachFile(
      layers.journal,
      objectId: pr.id,
      slot: RoutineBlock.work,
      file: TraceFile(
        kind: MediaKind.audio,
        path: audioPath,
        name: p.basename(audioPath),
      ),
      at: at,
    );
    state.mediaAudios++;
    facts['portals']!.add('портал ${place.name}');
    state.totalPortals++;
  }

  Future<void> _respondToCall(int at) async {
    if (!state.callActive) return;
    state.callActive = false;
    // Pause one running block (one journal row); the rest of the call
    // response is queued: create 'Выезд по вызову' → rename (95%) →
    // startBlock prep.
    for (final r in layers.routineLayer.routines) {
      final block = r.runningBlock;
      if (block != null) {
        await layers.routineLayer.pauseBlock(
          layers.journal,
          r.id,
          block.kind,
          at: at,
        );
        _routineLastTouch[r.id] = at;
        break;
      }
    }
    _pending.add(
      _PendingAction(
        dueStep: _stepCounter + 1,
        kind: '_q_createRoutine',
        params: {'name': 'Выезд по вызову', 'thenStartPrep': true},
        creditKind: ActionKind.createRoutine,
      ),
    );
  }

  void _spawnOther() {
    final kind = NightscribeVocab
        .otherKinds[rng.nextInt(NightscribeVocab.otherKinds.length)];
    final name = NightscribeVocab.pickOtherName(rng, kind);
    state.others.add((kind: kind, name: name));
  }

  Future<void> _negotiateOther(int at) async {
    if (state.others.isEmpty) return;
    final other = state.others.first;
    final pr = _advanceRoutine();
    if (pr == null) return;
    await layers.traceLayer.createText(
      layers.journal,
      slot: RoutineBlock.work,
      text:
          'Переговоры с Иным ${other.name} (${other.kind}): '
          'согласие получено, нарушений не выявлено',
      parents: [pr.id],
      at: at,
    );
  }

  Future<void> _apprehendOther(int at) async {
    if (state.others.isEmpty) return;
    final other = state.others.removeAt(0);
    final pr = _advanceRoutine();
    if (pr == null) return;
    await layers.traceLayer.createText(
      layers.journal,
      slot: RoutineBlock.work,
      text: 'Задержан Иной ${other.name} (${other.kind}), доставлен в отдел',
      parents: [pr.id],
      at: at,
    );
    facts['apprehensions']!.add('${other.kind} ${other.name}');
    state.totalApprehensions++;
  }

  Future<void> _writeObservation(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    final slot = pr.lastBlockKind.isEmpty
        ? RoutineBlock.work
        : pr.lastBlockKind;
    final text = NightscribeVocab.pickText(rng, slot, length: NoteLength.short);
    await layers.traceLayer.createText(
      layers.journal,
      slot: slot,
      text: text,
      parents: [pr.id],
      at: at,
    );
  }

  Future<void> _writeReport(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    final portals = facts['portals']!.join(', ');
    final licenses = facts['licenses']!.join(', ');
    final apps = facts['apprehensions']!.join(', ');
    final parts = <String>[];
    if (portals.isNotEmpty) parts.add('закрыто: $portals');
    if (licenses.isNotEmpty) parts.add('проверено: $licenses');
    if (apps.isNotEmpty) parts.add('задержано: $apps');
    final summary = parts.isEmpty ? 'Замечаний нет.' : '${parts.join('; ')}.';
    await layers.traceLayer.createText(
      layers.journal,
      slot: RoutineBlock.closeout,
      text: 'Отчёт: $summary',
      parents: [pr.id],
      at: at,
    );
    facts['portals']!.clear();
    facts['licenses']!.clear();
    facts['apprehensions']!.clear();
  }

  // ---- Threads ----

  ThreadArchetype? _activeArchetypeFor(int routineId) {
    for (final t in state.threads) {
      if (t.routineId == routineId && !t.done) return t.thread.archetype;
    }
    return null;
  }

  Future<void> _tryCreateThread(int at) async {
    final thread = NightscribeVocab.pickThread(rng);
    for (final existing in state.threads) {
      if (existing.thread.name == thread.name) return;
    }

    PlanRoutine? target;
    for (final r in state.routines.values) {
      if (r.name == thread.routineName && !r.completed) {
        target = r;
        break;
      }
    }
    if (target == null) {
      final pool = NightscribeVocab.routineNamesByArchetype[thread.archetype]!;
      for (final r in state.routines.values) {
        if (!r.completed && pool.contains(r.name)) {
          target = r;
          break;
        }
      }
    }
    if (target == null) {
      final name = NightscribeVocab.pickRoutineName(
        rng,
        archetype: thread.archetype,
      );
      final r = await layers.routineLayer.createRoutine(
        layers.journal,
        fieldParents: _routineFieldParents(),
        at: at,
      );
      await layers.routineLayer.renameRoutine(
        layers.journal,
        r.id,
        name,
        at: at,
      );
      target = PlanRoutine(id: r.id, name: name);
      state.routines[r.id] = target;
      _routineLastTouch[r.id] = at;
    }

    if (rng.nextDouble() < 0.1 && target.name != thread.routineName) {
      await layers.routineLayer.renameRoutine(
        layers.journal,
        target.id,
        thread.routineName,
        at: at,
      );
      target.name = thread.routineName;
    }

    if (thread.otherKind != 'undetermined' &&
        state.others.length < state.targetOthers) {
      final otherName = NightscribeVocab.pickOtherName(rng, thread.otherKind);
      state.others.add((kind: thread.otherKind, name: otherName));
    }
    state.threads.add(
      PlanThread(
        thread: thread,
        routineId: target.id,
        otherKind: thread.otherKind,
        otherName: state.others.isEmpty ? '' : state.others.last.name,
      ),
    );
  }

  void _creditThread(String kind) {
    for (final t in state.threads) {
      if (t.nextBeatKind == kind) {
        t.nextBeat++;
        return;
      }
    }
    state.threads.removeWhere((t) => t.done);
  }

  // ---- Sync ----

  void _syncRoutines() {
    final now = _currentAt;
    for (final r in layers.routineLayer.routines) {
      PlanRoutine? pr = state.routines[r.id];
      if (pr == null) {
        pr = PlanRoutine(id: r.id, name: r.name);
        state.routines[r.id] = pr;
        _routineLastTouch[r.id] = now;
      }
      pr.name = r.name;
      pr.running = r.runningBlock != null;
      pr.lastBlockKind = r.lastBlockKind ?? '';
      pr.hasScheduled = r.scheduledAt != null;
      pr.scheduledAt = r.scheduledAt;
      pr.hasNotice = r.noticeSet;
      pr.completed = r.completed;
      pr.flags = r.flags;
      pr.hasTraces = layers.traceLayer.traces.values.any(
        (t) => !t.deleted && t.parents.contains(r.id),
      );
      if (r.scheduledAt != null) {
        _routineScheduledAt[r.id] = r.scheduledAt!;
      } else {
        _routineScheduledAt.remove(r.id);
      }
    }
    final liveIds = layers.routineLayer.routines.map((r) => r.id).toSet();
    state.routines.removeWhere((id, pr) => !liveIds.contains(id));
    state.threads.removeWhere((t) => !liveIds.contains(t.routineId));
    _syncFields();
  }

  /// Resynchronises field counters from the live layer, counting only
  /// nodes reachable from the root. Orphans produced by a detach are
  /// ignored.
  void _syncFields() {
    final rootId = layers.fieldLayer.rootId;
    if (rootId == null) {
      state.fields = layers.fieldLayer.nodes.length;
      state.branches = 0;
      return;
    }
    var reachable = 0;
    var edges = 0;
    for (final n in layers.fieldLayer.nodes.values) {
      if (!_isReachable(n.id, rootId)) continue;
      reachable++;
      for (final p in n.parents) {
        if (_isReachable(p, rootId)) edges++;
      }
    }
    state.fields = reachable;
    state.branches = edges;
  }

  void _syncThreads() {
    state.threads.removeWhere((t) => t.done);
  }

  // ---- Helpers ----

  void _recordChecklist(
    int routineId,
    int traceId,
    String slot,
    int openItems,
  ) {
    // No next-step tick here — that belongs to _addChecklistItem only.
    state.traces[traceId] = PlanTrace(
      id: traceId,
      routineId: routineId,
      kind: TraceKind.checklist,
      slot: slot,
      openItems: openItems,
    );
  }

  String _nextBlockKind(String last) {
    const order = [
      RoutineBlock.prep,
      RoutineBlock.transit,
      RoutineBlock.work,
      RoutineBlock.closeout,
      RoutineBlock.idle,
    ];
    final i = order.indexOf(last);
    return i < 0 ? RoutineBlock.prep : order[(i + 1) % order.length];
  }

  int _nextNightMoment(int at) {
    final dt = DateTime.fromMillisecondsSinceEpoch(at * 1000);
    var candidate = DateTime(dt.year, dt.month, dt.day, config.nightCallHour);
    if (candidate.millisecondsSinceEpoch ~/ 1000 <= at) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate.millisecondsSinceEpoch ~/ 1000;
  }

  Future<String> _writeMedia(String kind) async {
    final ext = switch (kind) {
      MediaKind.photo => 'jpg',
      MediaKind.audio => 'wav',
      MediaKind.video => 'mp4',
      _ => 'bin',
    };
    final bytes = switch (kind) {
      MediaKind.photo => NightscribeVocab.minimalJpeg(),
      MediaKind.audio => NightscribeVocab.minimalWav(),
      MediaKind.video => NightscribeVocab.minimalMp4(),
      _ => Uint8List.fromList(utf8.encode('nightscribe placeholder')),
    };
    _mediaCounter++;
    final name = 'media_${_mediaCounter}_$kind.$ext';
    final file = File(p.join(mediaDir.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> _startShift(int at) async {
    layers.operationalLayer.startShift(0, at: at);
  }

  Future<void> _stopShift(int at) async {
    layers.operationalLayer.stopShift(0, at: at);
  }
}
