// tools/nightscribe/nightscribe_plan.dart
// Executor: drives one full generation against the live application
// layers. Every tunable parameter is read from NightscribeConfig.
//
// The target counts are ceilings, not attractors: the action table
// gates creation actions on the caps (see nightscribe_actions.dart)
// and the plan double-checks the caps for queued and auto-created
// entities, so the counts stay at or below the targets.
//
// The picker adds a ±20 % random variation to the action weights so the
// run is not perfectly deterministic.
//
// Bort (the "active time" series) accumulates short bursts around user
// actions — a few taps — instead of the whole step; the shift series
// still accumulates the step only during the shift phase.
//
// Fields are the roots: the plan seeds one root and two branches, then
// creates more roots (up to targetFields) and branches under them (up
// to targetBranches). Reachability is from any root. Orphans produced
// by detaching a single-parent node are allowed and permanent.
//
// Repeat series: setRepeat sets the period (and optionally the end
// date), clearRepeat zeroes it; answerTick acknowledges the last tick,
// snoozeTick re-schedules the reminder for the same unanswered tick.
//
// The schedule horizon moves with the cursor: `windowStart = at`,
// `windowEnd = at + k*kDays days`.
//
// Sticky incompletes: a small share of newly seen routines (default
// 3%) is flagged once and never completed.
//
// Compaction callbacks receive the historical cursor time (at), so the
// dead-letter injection and the compactor's snapshot timestamps are
// deterministic.
//
// Injections are inline and of two kinds: an unknown action (noop,
// reported by the projection) or a damaged body (pump marks the row
// disputable).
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

/// One deferred follow-up action.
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

  /// External compaction callback, receives the historical cursor time
  /// so that the dead-letter injection and the compactor's snapshot
  /// timestamps are deterministic.
  final Future<void> Function(int at)? onCompaction;

  final bool verbose;
  final bool injectionsEnabled;

  final Random _injectionRng;
  final NightscribeActionTable _table;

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
  final Set<int> _stickyRoutineIds = {};
  int _currentAt = 0;

  // BFS-reachable field node ids; refreshed in _syncFields once per step.
  Set<int> _reachableCache = const {};

  int _lastDayStart = 0;
  int _shiftSecondsOnDay = 0;
  int _bortSecondsOnDay = 0;

  int _routinesCreatedInDay = 0;
  int _routinesTargetToday = 0;

  int _totalShiftEnds = 0;
  int _shiftEndsPerLog = 1;
  int _shiftEndsSeen = 0;

  int _stepCounter = 0;
  final List<_PendingAction> _pending = [];
  final List<int> _pendingChecklistTicks = [];

  final List<double> _milestones = [];
  int _nextMilestone = 0;

  double get _stickyIncompleteShare => config.stickyIncompleteShare;

  static int _dayStartOf(int unixSec) {
    final dt = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
    return DateTime(dt.year, dt.month, dt.day).millisecondsSinceEpoch ~/ 1000;
  }

  /// Picks today's routine count from the decreasing distribution
  /// (1..7, shares · k); falls back to 1 when shares are all zero.
  int _pickRoutinesTargetForDay() {
    final shares = <double>[
      config.routineShare1,
      config.routineShare2,
      config.routineShare3,
      config.routineShare4,
      config.routineShare5,
      config.routineShare6,
      config.routineShare7,
    ];
    var total = 0.0;
    for (final s in shares) {
      total += s;
    }
    if (total <= 0) return 1;
    var r = rng.nextDouble() * total;
    for (var i = 0; i < shares.length; i++) {
      r -= shares[i];
      if (r <= 0) return (i + 1) * config.k;
    }
    return 7 * config.k;
  }

  /// Active-time burst: a short stretch of taps after an action. Bort is
  /// the time spent actively using the app, so each action contributes a
  /// few seconds rather than the whole cursor step.
  void _noteBortBurst() {
    _bortSecondsOnDay += 3 + rng.nextInt(10);
  }

  Future<void> run() async {
    await mediaDir.create(recursive: true);

    final baseTime =
        config.baseTime ?? NightscribeCursor.deterministicBaseTime();
    final startTime = baseTime - config.timeSpanDays * 86400;

    // Seed one root and two branches; the plan grows further roots and
    // branches on its own (within the caps).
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

    final n = config.effectiveCompactions;
    _milestones.clear();
    for (var i = 1; i <= n; i++) {
      _milestones.add(i / (n + 1));
    }
    _nextMilestone = 0;

    if (verbose) {
      stderr.writeln(
        'nightscribe: plan base=$baseTime, span=${config.timeSpanDays}d, '
        'shift ends=$_totalShiftEnds, log every $_shiftEndsPerLog, '
        'compactions=$n (milestones=$_milestones)',
      );
    }

    final wallStart = DateTime.now();

    while (true) {
      final moment = cursor.next();
      if (moment == null) break;
      _currentAt = moment.at;
      _stepCounter++;

      await _applyPendingChecklistTicks(moment.at);

      // Shift time accumulates only during the shift phase; bort is no
      // longer a full step — it accumulates short bursts per action.
      final step = moment.at - moment.prevAt;
      if (moment.phase == 'shift') _shiftSecondsOnDay += step;
      final currentDayStart = _dayStartOf(moment.at);
      if (currentDayStart > _lastDayStart) {
        _flushDay();
        _lastDayStart = currentDayStart;
        // Routine goal for this day from the decreasing distribution
        // (1..7, share · k), reset the day counter.
        _routinesCreatedInDay = 0;
        _routinesTargetToday = _pickRoutinesTargetForDay();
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

      if (kind != null && succeeded) {
        _creditThread(kind);
        _noteBortBurst();
      }
      if (state.portalOpen) state.portalAgeSteps++;

      layers.operationalLayer.pulseBort();

      final progress = (moment.at - startTime) / totalSpan;
      while (_nextMilestone < _milestones.length &&
          progress >= _milestones[_nextMilestone]) {
        await onCompaction?.call(moment.at);
        await _afterCompaction();
        _nextMilestone++;
      }

      onProgress?.call(progress);
    }

    if (config.effectiveCompactions > 0) {
      await onCompaction?.call(_currentAt);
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
        if (state.routines.length >= state.targetRoutines) return;
        if (_routinesCreatedInDay >= _routinesTargetToday) return;
        _routinesCreatedInDay++;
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
      _noteBortBurst();
      final pt = state.traces[traceId];
      if (pt != null && pt.openItems > 0) pt.openItems--;
    }
  }

  void _flushDay() {
    if (_shiftSecondsOnDay <= 0 && _bortSecondsOnDay <= 0) return;
    final dt = DateTime.fromMillisecondsSinceEpoch(_lastDayStart * 1000);
    final atFlush = _lastDayStart + 86400;
    if (_shiftSecondsOnDay > 0) {
      // Shift may span midnight; the modulo keeps the day value under a
      // full day and the jitter softens the boundary.
      final released = _shiftSecondsOnDay % 86400 + rng.nextInt(61) - 30;
      layers.operationalLayer.applySeriesMonth('shift', 0, dt.year, dt.month, {
        dt.day: min(86400, released > 0 ? released : 0),
      }, at: atFlush);
    }
    if (_bortSecondsOnDay > 0) {
      // Bort is a sum of short active bursts; no modulo is needed (the
      // value is far below a full day).
      layers.operationalLayer.applySeriesMonth('bort', 0, dt.year, dt.month, {
        dt.day: min(86400, _bortSecondsOnDay),
      }, at: atFlush);
    }
    _shiftSecondsOnDay = 0;
    _bortSecondsOnDay = 0;
  }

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
      'roots=${state.roots}/${state.targetFields} '
      'branches=${state.branches}/${state.targetBranches} '
      'depth=${state.targetDepth} '
      'routines total=${state.routines.length}/${state.targetRoutines} '
      'open=${state.openCount} '
      'done=${state.completedCount} '
      'sched=${state.scheduledCount} '
      'repeat=${state.repeatCount} '
      'overdue=${state.overdueCount} '
      'sticky=${_stickyRoutineIds.length} '
      'run=${state.runningCount} '
      'threads=${state.threads.length}/${state.targetThreads} '
      'others=${state.others.length}/${state.targetOthers} '
      'traces=${state.totalTraces}/${state.targetTraces} '
      'media ph=${state.mediaPhotos}/${state.targetPhoto} '
      'au=${state.mediaAudios}/${state.targetAudio} '
      'vi=${state.mediaVideos}/${state.targetVideo} '
      'ge=${state.mediaGeos}/${state.targetGeo} '
      'fi=${state.mediaFiles}/${state.targetFile} '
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
    final weights = <double>[];
    for (final p in pool) {
      // ±20 % random variation keeps the run from being perfectly
      // determined while preserving the base ratios.
      final w = p.weight * (0.8 + rng.nextDouble() * 0.4);
      weights.add(w);
      total += w;
    }
    if (total <= 0) return null;
    var target = rng.nextDouble() * total;
    for (var i = 0; i < pool.length; i++) {
      target -= weights[i];
      if (target <= 0) return pool[i].kind;
    }
    return pool.last.kind;
  }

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
      case ActionKind.setRepeat:
        await _setRepeat(at);
      case ActionKind.clearRepeat:
        await _clearRepeat(at);
      case ActionKind.answerTick:
        await _answerTick(at);
      case ActionKind.snoozeTick:
        await _snoozeTick(at);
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

  // ---- Structural helpers ----

  /// True when [candidate] is [node] or an ancestor of [node] (walks
  /// parents up). Used only for cycle protection in _attachNode.
  bool _isReachable(int node, int candidate) {
    if (node == candidate) return true;
    final seen = <int>{};
    final stack = <int>[node];
    while (stack.isNotEmpty) {
      final cur = stack.removeLast();
      if (cur == candidate) return true;
      if (!seen.add(cur)) continue;
      final n = layers.fieldLayer.nodes[cur];
      if (n == null) continue;
      stack.addAll(n.parents);
    }
    return false;
  }

  /// Depth of [id] to the nearest root; -1 when unreachable.
  int _nodeDepth(int id) {
    final seen = <int>{};
    var depth = 0;
    var cur = id;
    while (true) {
      if (!seen.add(cur)) return -1;
      final n = layers.fieldLayer.nodes[cur];
      if (n == null) return -1;
      if (n.isRoot) return depth;
      if (n.parents.isEmpty) return -1;
      cur = n.parents.first;
      depth++;
      if (depth > 100) return -1;
    }
  }

  List<Field> _reachableNodeList() => [
    for (final id in _reachableCache)
      if (layers.fieldLayer.nodes[id] case final n?) n,
  ];

  List<int>? _routineFieldParents() {
    final reachable = _reachableNodeList();
    if (reachable.isEmpty) return null;
    if (rng.nextDouble() < config.routineRootShare) {
      final roots = reachable.where((n) => n.isRoot).toList();
      if (roots.isNotEmpty) {
        return [roots[rng.nextInt(roots.length)].id];
      }
    }
    final chosen = reachable[rng.nextInt(reachable.length)];
    return [chosen.id];
  }

  Future<void> _createFieldNode(int at) async {
    // Roots are the fields: create a new root while the root count is
    // below target; otherwise add a branch under a reachable node below
    // the target depth.
    if (state.roots < state.targetFields) {
      // Roots are named in list order; once the vocabulary is exhausted
      // the name gets a numeric suffix so different roots never share a
      // name (the importer dedupes by (isRoot, name)).
      const rootNames = NightscribeVocab.fieldRoots;
      final idx = state.roots;
      final base = rootNames[idx % rootNames.length];
      final name = idx < rootNames.length
          ? base
          : '$base ${idx ~/ rootNames.length + 1}';
      await layers.fieldLayer.createField(layers.journal, name, at: at);
      return;
    }
    if (state.branches >= state.targetBranches) return;
    final reachable = _reachableNodeList();
    if (reachable.isEmpty) return;
    final belowDepth = reachable
        .where((n) => _nodeDepth(n.id) < state.targetDepth)
        .toList();
    final pool = belowDepth.isNotEmpty ? belowDepth : reachable;
    final withChildren = pool.where((n) => n.children.isNotEmpty).toList();
    final int parentId;
    if (withChildren.isNotEmpty && rng.nextDouble() < 0.6) {
      parentId = withChildren[rng.nextInt(withChildren.length)].id;
    } else {
      parentId = pool[rng.nextInt(pool.length)].id;
    }
    final name = NightscribeVocab.pickName(rng, NightscribeVocab.fieldBranches);
    await layers.fieldLayer.createNode(
      layers.journal,
      name: name,
      parentId: parentId,
      at: at,
    );
  }

  Future<void> _renameFieldNode(int at) async {
    final reachable = _reachableNodeList();
    if (reachable.isEmpty) return;
    final node = reachable[rng.nextInt(reachable.length)];
    final name = NightscribeVocab.pickName(rng, NightscribeVocab.fieldBranches);
    await layers.fieldLayer.renameNode(layers.journal, node.id, name, at: at);
  }

  Future<void> _attachNode(int at) async {
    final reachable = _reachableNodeList();
    final children = reachable.where((n) => !n.isRoot).toList();
    if (children.length < 2 || reachable.length < 2) return;
    final child = children[rng.nextInt(children.length)];
    final parent = reachable[rng.nextInt(reachable.length)];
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
    // Orphans are allowed: detaching a single-parent node leaves it
    // unreachable; it then lives as an orphan and is not counted.
    final reachable = _reachableNodeList();
    final candidates = reachable.where((n) => n.parents.isNotEmpty).toList();
    if (candidates.isEmpty) return;
    final child = candidates[rng.nextInt(candidates.length)];
    final parentId = child.parents[rng.nextInt(child.parents.length)];
    await layers.fieldLayer.detachNode(
      layers.journal,
      child.id,
      parentId,
      at: at,
    );
  }

  Future<void> _deleteNode(int at) async {
    final reachable = _reachableNodeList();
    final nodes = reachable
        .where((n) => !n.isRoot && n.children.isEmpty)
        .toList();
    if (nodes.isEmpty) return;
    final node = nodes[rng.nextInt(nodes.length)];
    await layers.fieldLayer.deleteNode(layers.journal, node.id, at: at);
  }

  // ---- Routine ----

  Future<void> _createRoutine(int at) async {
    if (state.routines.length >= state.targetRoutines) return;
    if (_routinesCreatedInDay >= _routinesTargetToday) return;
    _routinesCreatedInDay++;
    final r = await layers.routineLayer.createRoutine(
      layers.journal,
      fieldParents: _routineFieldParents(),
      at: at,
    );
    _routineLastTouch[r.id] = at;
    _maybeMarkSticky(r.id);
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
    _stickyRoutineIds.remove(pr.id);
  }

  Future<void> _duplicateRoutine(int at) async {
    if (state.routines.length >= state.targetRoutines) return;
    if (_routinesCreatedInDay >= _routinesTargetToday) return;
    _routinesCreatedInDay++;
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
    final candidates = state.routines.values
        .where((r) => !r.completed && !_stickyRoutineIds.contains(r.id))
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

  // ---- Schedule, repeat, ticks, and flags ----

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
    final windowStart = at + 1;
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

  Future<void> _setRepeat(int at) async {
    final candidates = state.routines.values
        .where((r) => r.hasScheduled && !r.completed)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    const periods = <int>[
      3600,
      6 * 3600,
      12 * 3600,
      86400,
      3 * 86400,
      7 * 86400,
    ];
    final seconds = periods[rng.nextInt(periods.length)];
    int? until;
    if (rng.nextBool()) {
      final remaining = config.timeSpanDays * 86400;
      until = at + seconds + rng.nextInt(max(1, remaining));
    }
    await layers.routineLayer.setRepeat(
      layers.journal,
      pr.id,
      seconds,
      until: until,
      at: at,
    );
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _clearRepeat(int at) async {
    final candidates = state.routines.values.where((r) => r.hasRepeat).toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.clearRepeat(layers.journal, pr.id, at: at);
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _answerTick(int at) async {
    final candidates = state.routines.values
        .where((r) => r.overdue && !r.completed)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.answerTick(layers.journal, pr.id, at: at);
    _routineLastTouch[pr.id] = at;
  }

  Future<void> _snoozeTick(int at) async {
    final candidates = state.routines.values
        .where((r) => r.overdue && !r.completed)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    const snoozes = <int>[900, 1800, 3600];
    final seconds = snoozes[rng.nextInt(snoozes.length)];
    await layers.routineLayer.snoozeTick(
      layers.journal,
      pr.id,
      seconds,
      at: at,
    );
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

  /// Number of checklists a routine gets: linear probability between
  /// checklistsPerRoutineMin..Max (the expected value is the average of
  /// the two; the draw is uniform in the range, rounded).
  int _checklistCountForRoutine() {
    final lo = config.checklistsPerRoutineMin;
    final hi = config.checklistsPerRoutineMax;
    if (hi <= lo) return lo.round();
    final v = lo + rng.nextDouble() * (hi - lo);
    return v.round().clamp(0, 1 << 20);
  }

  /// Builds one checklist item list: count 1..12, text picked from the
  /// vocabulary, done share 70..100 %.
  List<TraceItem> _buildChecklistItems(
    int routineId, {
    required bool markDone,
  }) {
    final archetype = _activeArchetypeFor(routineId);
    final lo = config.checklistItemsMin;
    final hi = config.checklistItemsMax;
    final n = hi <= lo ? lo : lo + rng.nextInt(hi - lo + 1);
    final pickedShare =
        config.checklistItemsPickedMinShare +
        rng.nextDouble() * (1.0 - config.checklistItemsPickedMinShare);
    final out = <TraceItem>[];
    for (var i = 0; i < n; i++) {
      final set = archetype == null
          ? NightscribeVocab.pickChecklistItems(rng)
          : NightscribeVocab.pickChecklistItemsForArchetype(rng, archetype);
      final text = set[rng.nextInt(set.length)];
      final done = markDone && rng.nextDouble() < pickedShare;
      out.add(TraceItem(text: text, done: done));
    }
    return out;
  }

  Future<void> _createChecklist(int at) async {
    final pr = _advanceRoutine();
    if (pr == null) return;
    final count = _checklistCountForRoutine();
    for (var c = 0; c < count; c++) {
      final items = _buildChecklistItems(pr.id, markDone: false);
      final traceId = await layers.traceLayer.createChecklist(
        layers.journal,
        slot: RoutineBlock.work,
        items: items.map((e) => e.text).toList(),
        parents: [pr.id],
        at: at,
      );
      _recordChecklist(pr.id, traceId, RoutineBlock.work, items.length);
    }
  }

  Future<void> _addChecklistItem(int at) async {
    final checklists = state.traces.values
        .where((t) => t.kind == TraceKind.checklist)
        .toList();
    if (checklists.isEmpty) return;
    final pt = checklists[rng.nextInt(checklists.length)];
    final live = layers.traceLayer.find(pt.id);
    if (live == null) return;
    final archetype = pt.routineId != 0
        ? _activeArchetypeFor(pt.routineId)
        : null;
    final items = List<TraceItem>.from(live.items);
    final lo = config.checklistItemsMin;
    final hi = config.checklistItemsMax;
    final count = hi <= lo ? lo : lo + rng.nextInt(hi - lo + 1);
    for (var i = 0; i < count; i++) {
      final set = archetype == null
          ? NightscribeVocab.pickChecklistItems(rng)
          : NightscribeVocab.pickChecklistItemsForArchetype(rng, archetype);
      final text = set[rng.nextInt(set.length)];
      items.add(TraceItem(text: text, done: false));
    }
    await layers.traceLayer.updateItems(layers.journal, pt.id, items, at: at);
    pt.openItems += count;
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
    if (state.mediaGeos < state.targetGeo) {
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
    }
    if (state.mediaAudios < state.targetAudio) {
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
    }
    facts['portals']!.add('портал ${place.name}');
    state.totalPortals++;
  }

  Future<void> _respondToCall(int at) async {
    if (!state.callActive) return;
    state.callActive = false;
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
    if (state.routines.length < state.targetRoutines) {
      _pending.add(
        _PendingAction(
          dueStep: _stepCounter + 1,
          kind: '_q_createRoutine',
          params: {'name': 'Выезд по вызову', 'thenStartPrep': true},
          creditKind: ActionKind.createRoutine,
        ),
      );
    }
  }

  void _spawnOther() {
    if (state.others.length >= state.targetOthers) return;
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
      if (state.routines.length >= state.targetRoutines) return;
      if (_routinesCreatedInDay >= _routinesTargetToday) return;
      _routinesCreatedInDay++;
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
      _maybeMarkSticky(r.id);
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

  // ---- Sticky incompletes ----

  void _maybeMarkSticky(int routineId) {
    if (rng.nextDouble() < _stickyIncompleteShare) {
      _stickyRoutineIds.add(routineId);
    }
  }

  // ---- Sync ----

  void _syncRoutines() {
    final now = _currentAt;
    // One pass over the trace layer gives both the per-routine "has
    // traces" set and the total trace count (used by the cap gate).
    final withTraces = <int>{};
    var totalTraces = 0;
    for (final t in layers.traceLayer.traces.values) {
      if (t.deleted) continue;
      totalTraces++;
      withTraces.addAll(t.parents);
    }
    state.totalTraces = totalTraces;
    for (final r in layers.routineLayer.routines) {
      PlanRoutine? pr = state.routines[r.id];
      if (pr == null) {
        pr = PlanRoutine(id: r.id, name: r.name);
        state.routines[r.id] = pr;
        _routineLastTouch[r.id] = now;
        _maybeMarkSticky(r.id);
      }
      pr.name = r.name;
      pr.running = r.runningBlock != null;
      pr.lastBlockKind = r.lastBlockKind ?? '';
      pr.hasScheduled = r.scheduledAt != null;
      pr.scheduledAt = r.scheduledAt;
      pr.hasRepeat = r.repeatPeriodSec > 0;
      pr.overdue = r.isOverdueAt(now);
      pr.completed = r.completed;
      pr.flags = r.flags;
      pr.hasTraces = withTraces.contains(r.id);
      if (r.scheduledAt != null) {
        _routineScheduledAt[r.id] = r.scheduledAt!;
      } else {
        _routineScheduledAt.remove(r.id);
      }
    }
    final liveIds = layers.routineLayer.routines.map((r) => r.id).toSet();
    state.routines.removeWhere((id, pr) => !liveIds.contains(id));
    state.threads.removeWhere((t) => !liveIds.contains(t.routineId));
    _stickyRoutineIds.removeWhere((id) => !liveIds.contains(id));
    _syncFields();
  }

  /// Resynchronises field counters and the reachability cache from the
  /// live layer via a BFS from every root (downward along `children`).
  void _syncFields() {
    final queue = <int>[];
    for (final n in layers.fieldLayer.nodes.values) {
      if (n.isRoot) queue.add(n.id);
    }
    if (queue.isEmpty) {
      state.roots = 0;
      state.branches = layers.fieldLayer.nodes.length;
      _reachableCache = const {};
      return;
    }
    final reachable = <int>{};
    while (queue.isNotEmpty) {
      final id = queue.removeLast();
      if (!reachable.add(id)) continue;
      final node = layers.fieldLayer.nodes[id];
      if (node == null) continue;
      for (final childId in node.children) {
        if (!reachable.contains(childId)) queue.add(childId);
      }
    }
    var roots = 0;
    var branches = 0;
    for (final id in reachable) {
      final n = layers.fieldLayer.nodes[id];
      if (n == null) continue;
      if (n.isRoot) {
        roots++;
      } else {
        branches++;
      }
    }
    state.roots = roots;
    state.branches = branches;
    _reachableCache = reachable;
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
