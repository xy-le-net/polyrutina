// tools/nightscribe/nightscribe_plan.dart
// Executor: drives one full generation against the live application
// layers. Every action calls the matching application-layer mutator with
// the cursor's historical timestamp and updates NightscribePlanState so
// the action table's adaptive multipliers stay accurate.
//
// The executor takes concrete layer types because some operations —
// startBlock, createNode — are not on the ports.
//
// The plan syncs routine state from the live layer each step, so a
// routine created or deleted by an earlier action is immediately visible
// to the next action's predicate. Threads advance when an action whose
// kind matches the thread's next beat is executed.
//
// Routine selection is probabilistic. Each routine gets a proximity
// score from its last touch (past) and scheduled time (future); the
// five nearest past and five nearest future routines carry decaying
// weight, and future carries a 0.3 multiplier.
//
// Completion is soft on scheduled work. A routine scheduled within the
// next five days is almost never completed; a routine scheduled
// further out is 10x protected; unscheduled routines complete at the
// full rate. Only unscheduled routines are completed at the full rate,
// so the population of scheduled routines is preserved against
// completion. Scheduling weight is raised in the action table so the
// population of scheduled routines grows.
//
// Scheduling targets the future only. The due date is drawn uniformly
// from [baseTime + 6d, baseTime + k*30d], so every schedule sits
// strictly after the horizon's end. The former window started at
// `at + 1d` and clamped at `baseTime`, which meant roughly half of all
// schedules piled onto `baseTime` — i.e. "now" at end of run.
//
// Shift and bort series are accumulated by the plan itself. The
// wall-clock `OperationalLayer.tickBort()` path barely advances during
// a fast historical run, so the plan tracks per-day totals and calls
// `applySeriesMonth` on each midnight crossing; without this both
// `shift_history.json` and `bort_history.json` stayed as `{}`.
//
// Injections are inline: the cycle rolls a small probability each step
// and, when it fires, writes a disputable row through injectOneFailure
// (or an import conflict through injectOneConflict).
//
// Status is emitted on ten distributed shift-end moments, in three
// sections: [timeline], [actions], [state].
//
// Shift phase transitions come from the cursor (phaseStarted/phaseEnded)
// and are applied directly, bypassing the action table.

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
import 'package:polyrutina/features/settings/domain/field_shift_state.dart';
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
    this.verbose = false,
  }) : _injectionRng = Random(
         config.seed ^ 0x5DEECE66D, // distinct stream, still deterministic
       );

  final NightscribeLayers layers;
  final NightscribeConfig config;
  final NightscribePlanState state;
  final Random rng;

  /// Separate RNG for injection rolls, so that enabling injections does
  /// not perturb the plan's own trajectory. Both are seeded from
  /// config.seed, but drawn independently.
  final Random _injectionRng;
  final Directory mediaDir;

  final void Function(double)? onProgress;
  final void Function(String kind, int at)? onStep;
  final bool verbose;
  final bool injectionsEnabled;

  final NightscribeActionTable _table = NightscribeActionTable.standard();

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
  int injectedDeadLetters = 0;
  int injectedConflicts = 0;

  // ---- Internal tracking ----

  int _mediaCounter = 0;
  final Map<int, int> _routineLastTouch = {};
  final Map<int, int> _routineScheduledAt = {};
  int _currentAt = 0;

  /// Horizon end in unix seconds, set once at run start. Used to clamp
  /// schedule due dates so they never point past the horizon.
  int _baseTime = 0;

  /// Historical day tracking. The wall-clock `tickBort` path never
  /// advances during a fast historical run, so the plan accumulates
  /// per-day totals itself and flushes them to the series via
  /// `applySeriesMonth` on each midnight crossing.
  int _lastDayStart = 0;
  int _shiftSecondsOnDay = 0;
  int _bortSecondsOnDay = 0;

  // Status cadence, computed once at run start.
  int _totalShiftEnds = 0;
  int _shiftEndsPerLog = 1;
  int _shiftEndsSeen = 0;

  double get _failureProbability => 0.003;
  double get _conflictProbability => 0.0008;

  /// Midnight (unix seconds) of the day containing [unixSec].
  static int _dayStartOf(int unixSec) {
    final dt = DateTime.fromMillisecondsSinceEpoch(unixSec * 1000);
    return DateTime(dt.year, dt.month, dt.day).millisecondsSinceEpoch ~/ 1000;
  }

  Future<void> run() async {
    await mediaDir.create(recursive: true);

    final root = await layers.fieldLayer.createRootIfNeeded(
      layers.journal,
      name: NightscribeVocab.fieldRoots.first,
    );
    state.fields = 1;
    state.branches = 0;

    final first = await layers.routineLayer.createRoutine(
      layers.journal,
      fieldParents: [root.id],
    );
    await layers.routineLayer.renameRoutine(
      layers.journal,
      first.id,
      NightscribeVocab.routineNames.first,
    );
    _syncRoutines();

    final baseTime =
        config.baseTime ?? NightscribeCursor.deterministicBaseTime();
    _baseTime = baseTime;
    final cursor = NightscribeCursor.forHorizon(
      baseTime: baseTime,
      k: config.k,
      seed: config.seed,
    );
    final startTime = baseTime - config.k * 30 * 86400;
    final totalSpan = baseTime - startTime;
    _lastDayStart = _dayStartOf(startTime);

    _totalShiftEnds =
        (totalSpan /
                (NightscribeCursor.shiftLengthSec +
                    NightscribeCursor.offLengthSec))
            .floor();
    _shiftEndsPerLog = max(1, _totalShiftEnds ~/ 10);

    if (verbose) {
      stderr.writeln(
        'nightscribe: plan base=$baseTime, shift ends=$_totalShiftEnds, '
        'log every $_shiftEndsPerLog',
      );
    }

    final wallStart = DateTime.now();

    while (true) {
      final moment = cursor.next();
      if (moment == null) break;
      _currentAt = moment.at;

      // Accumulate the step into the current historical day; flush any
      // days that closed. The step runs entirely in `moment.phase`
      // (shift or off) because the cursor cuts at phase boundaries.
      final step = moment.at - moment.prevAt;
      _bortSecondsOnDay += step;
      if (moment.phase == 'shift') _shiftSecondsOnDay += step;
      final currentDayStart = _dayStartOf(moment.at);
      if (currentDayStart > _lastDayStart) {
        await _flushDay();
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
          rng.nextDouble() < 0.02) {
        await _tryCreateThread(moment.at);
        _syncRoutines();
      }

      if (injectionsEnabled) {
        // Injection rolls use their own RNG so that enabling injections
        // does not perturb the plan's trajectory; without this, dirty
        // diverges from clean/raw and can end with, say, no field nodes
        // at all.
        if (_injectionRng.nextDouble() < _failureProbability) {
          await _inlineFailure(moment.at);
        } else if (_injectionRng.nextDouble() < _conflictProbability) {
          await _inlineConflict(moment.at);
        }
      }

      final kind = _pick(moment.hourMultiplierValue);
      if (kind == null) {
        if (state.portalOpen) state.portalAgeSteps++;
        layers.operationalLayer.pulseBort();
        continue;
      }

      onStep?.call(kind, moment.at);
      try {
        await _execute(kind, moment.at);
        actionsExecuted++;
      } catch (error, stackTrace) {
        if (verbose) {
          stderr.writeln(
            'nightscribe: action "$kind" at ${moment.at} failed: $error',
          );
          stderr.writeln(stackTrace);
        }
      }

      _creditThread(kind);
      if (state.portalOpen) state.portalAgeSteps++;

      layers.operationalLayer.pulseBort();

      final elapsed = moment.at - startTime;
      onProgress?.call(elapsed / totalSpan);
    }

    // Flush the last partial day and persist every series to disk
    // before the caller proceeds to compaction and export. Without the
    // explicit save the pending per-series timers would be cancelled
    // during dispose, and bort_history.json / shift_history.json would
    // stay as `{}`.
    await _flushDay();
    for (final s in layers.operationalLayer.series.values) {
      try {
        await s.saveNow();
      } catch (_) {}
    }
    onProgress?.call(1.0);
  }

  /// Persists the counters of `_lastDayStart` into the shift and bort
  /// series and journals the month entry, then resets them.
  Future<void> _flushDay() async {
    if (_shiftSecondsOnDay <= 0 && _bortSecondsOnDay <= 0) return;
    final dt = DateTime.fromMillisecondsSinceEpoch(_lastDayStart * 1000);
    final atFlush = _lastDayStart + 86400;
    if (_shiftSecondsOnDay > 0) {
      layers.operationalLayer.applySeriesMonth('shift', 0, dt.year, dt.month, {
        dt.day: min(86400, _shiftSecondsOnDay),
      }, at: atFlush);
    }
    if (_bortSecondsOnDay > 0) {
      layers.operationalLayer.applySeriesMonth('bort', 0, dt.year, dt.month, {
        dt.day: min(86400, _bortSecondsOnDay),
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
      if (failure.kind == 'trace' || failure.kind == 'template') {
        await recordDeadLetter(layers, failure, 'nightscribe-${failure.kind}');
        injectedDeadLetters++;
      }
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
      'fail=$blocksFailed',
    );
    stderr.writeln(
      'nightscribe [state] rows=$rows '
      'fields=${state.fields}/${state.targetFields} '
      'branches=${state.branches}/${state.targetBranches} '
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
      'facts p=${facts['portals']!.length} '
      'l=${facts['licenses']!.length} '
      'a=${facts['apprehensions']!.length} '
      'totals p=${state.totalPortals} '
      'l=${state.totalLicenses} '
      'a=${state.totalApprehensions} '
      'inject fail=$injectedFailures '
      'conflict=$injectedConflicts '
      'dead=$injectedDeadLetters',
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
        await _flagRoutine(JournalFlag.complexOp, at);
      case ActionKind.flagBusted:
        await _flagRoutine(JournalFlag.busted, at);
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
      case ActionKind.flagPortalBusted:
        await _flagRoutine(JournalFlag.busted, at);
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
    final past = pastCandidates.take(5).map((r) => r.id).toSet();
    final future = futureCandidates.take(5).map((r) => r.id).toSet();

    const tau = 86400.0;
    final weights = <int, double>{};
    for (final r in pool) {
      var prox = 0.0;
      final last = _routineLastTouch[r.id];
      if (last != null && past.contains(r.id)) {
        prox += exp(-(_currentAt - last) / tau);
      }
      final sched = _routineScheduledAt[r.id];
      if (sched != null && future.contains(r.id)) {
        prox += 0.3 * exp(-(sched - _currentAt) / tau);
      }
      weights[r.id] = advancing ? 0.1 + prox : 0.5 + (1.0 - prox) * 0.5;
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

  Future<void> _createFieldNode(int at) async {
    final rootId = layers.fieldLayer.rootId;
    if (rootId == null) return;
    final name = NightscribeVocab.pickName(rng, NightscribeVocab.fieldBranches);
    // Pick a parent that builds depth. With only the root present, root
    // is the natural choice; once a few nodes exist, prefer one that
    // already has children (60%), otherwise any node. This makes the
    // field graph a real tree rather than a flat fan under root, and
    // gives `attachNode` a foundation to build multi-parent edges on.
    final allNodes = layers.fieldLayer.nodes.values.toList();
    int parentId = rootId;
    if (allNodes.length > 1) {
      final withChildren = allNodes
          .where((n) => n.children.isNotEmpty)
          .toList();
      if (withChildren.isNotEmpty && rng.nextDouble() < 0.6) {
        parentId = withChildren[rng.nextInt(withChildren.length)].id;
      } else {
        parentId = allNodes[rng.nextInt(allNodes.length)].id;
      }
    }
    await layers.fieldLayer.createNode(
      layers.journal,
      name: name,
      parentId: parentId,
      at: at,
    );
    state.fields++;
    state.branches++;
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
    final nodes = layers.fieldLayer.nodes.values
        .where((n) => n.id != rootId)
        .toList();
    if (nodes.length < 2) return;
    final child = nodes[rng.nextInt(nodes.length)];
    final parent = nodes[rng.nextInt(nodes.length)];
    if (child.id == parent.id) return;
    await layers.fieldLayer.attachNode(
      layers.journal,
      child.id,
      parent.id,
      at: at,
    );
    state.branches++;
  }

  Future<void> _detachNode(int at) async {
    final nodes = layers.fieldLayer.nodes.values
        .where((n) => n.parents.isNotEmpty)
        .toList();
    if (nodes.isEmpty) return;
    final child = nodes[rng.nextInt(nodes.length)];
    final parentId = child.parents[rng.nextInt(child.parents.length)];
    await layers.fieldLayer.detachNode(
      layers.journal,
      child.id,
      parentId,
      at: at,
    );
    if (state.branches > 0) state.branches--;
  }

  Future<void> _deleteNode(int at) async {
    final nodes = layers.fieldLayer.nodes.values
        .where((n) => !n.isRoot && n.children.isEmpty)
        .toList();
    if (nodes.isEmpty) return;
    final node = nodes[rng.nextInt(nodes.length)];
    await layers.fieldLayer.deleteNode(layers.journal, node.id, at: at);
    if (state.fields > 0) state.fields--;
  }

  // ---- Routine ----

  Future<void> _createRoutine(int at) async {
    final rootId = layers.fieldLayer.rootId;
    final r = await layers.routineLayer.createRoutine(
      layers.journal,
      fieldParents: rootId == null ? null : [rootId],
      at: at,
    );
    final name = NightscribeVocab.pickName(rng, NightscribeVocab.routineNames);
    await layers.routineLayer.renameRoutine(layers.journal, r.id, name, at: at);
    _routineLastTouch[r.id] = at;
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
    final source = state.routines.values.where((r) => r.completed).toList();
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
        .where((r) => !r.completed)
        .toList();
    if (candidates.isEmpty) return;

    // Completion is soft on scheduled work. A routine scheduled within
    // the next five days is almost never completed; a routine scheduled
    // further out is 10x protected; unscheduled routines complete at
    // the full rate; overdue-scheduled routines complete at 30%, so a
    // passed deadline lingers visibly instead of being swept away at
    // the unscheduled rate. This keeps the population of scheduled
    // routines present across the now-to-horizon window.
    const fiveDays = 5 * 86400;
    final weights = <PlanRoutine, double>{};
    for (final r in candidates) {
      final sched = r.scheduledAt;
      if (sched == null) {
        weights[r] = 1.0;
      } else if (sched < at) {
        weights[r] = 0.3;
      } else if (sched <= at + fiveDays) {
        weights[r] = 0.01;
      } else {
        weights[r] = 0.1;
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
    // Target the future only: draw uniformly from [baseTime + 6d,
    // baseTime + k*30d], so every schedule sits strictly after the
    // horizon's end. The earlier window started at `at + 1d` and
    // clamped at `baseTime`, so roughly half of all schedules piled
    // onto `baseTime` — i.e. "now" at end of run.
    final horizonSec = config.k * 30 * 86400;
    final windowStart = _baseTime + 6 * 86400;
    final windowEnd = _baseTime + horizonSec;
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
    await layers.routineLayer.setNotice(layers.journal, pr.id, 1800, at: at);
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
    final seconds = (5 + rng.nextInt(55)) * 60;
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
      length: rng.nextDouble() < 0.3 ? NoteLength.long : NoteLength.medium,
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
    final pr = _advanceRoutine();
    if (pr == null) return;
    final archetype = _activeArchetypeFor(pr.id);
    final items = archetype == null
        ? NightscribeVocab.pickChecklistItems(rng)
        : NightscribeVocab.pickChecklistItemsForArchetype(rng, archetype);
    final traceId = await layers.traceLayer.createChecklist(
      layers.journal,
      slot: RoutineBlock.work,
      items: items,
      parents: [pr.id],
      at: at,
    );
    _recordChecklist(pr.id, traceId, RoutineBlock.work, items.length);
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
      }
    }
    final r = await layers.routineLayer.createRoutine(
      layers.journal,
      fieldParents: layers.fieldLayer.rootId == null
          ? null
          : [layers.fieldLayer.rootId!],
      at: at,
    );
    await layers.routineLayer.renameRoutine(
      layers.journal,
      r.id,
      'Выезд по вызову',
      at: at,
    );
    _routineLastTouch[r.id] = at;
    blocksAttempted++;
    try {
      await layers.routineLayer.startBlock(
        layers.journal,
        r.id,
        RoutineBlock.prep,
        mutex: true,
        mutexSlots: true,
        at: at,
      );
      blocksSucceeded++;
    } catch (error) {
      blocksFailed++;
      if (verbose) {
        stderr.writeln('nightscribe: respondToCall at $at failed: $error');
      }
    }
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
    await layers.routineLayer.setFlags(
      layers.journal,
      pr.id,
      pr.flags | JournalFlag.busted,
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
      final rootId = layers.fieldLayer.rootId;
      final name = NightscribeVocab.pickRoutineName(
        rng,
        archetype: thread.archetype,
      );
      final r = await layers.routineLayer.createRoutine(
        layers.journal,
        fieldParents: rootId == null ? null : [rootId],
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
    var candidate = DateTime(dt.year, dt.month, dt.day, 22);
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
    await layers.journal.log(
      type: JournalType.actor,
      body: jsonEncode({'action': 'shift_start', 'field_id': 0}),
      time: at,
    );
    final s = layers.operationalLayer.shifts.putIfAbsent(
      0,
      FieldShiftState.new,
    );
    s.onShift = true;
    s.shiftStartedAt = at;
    s.shiftEdited = false;
  }

  Future<void> _stopShift(int at) async {
    final s = layers.operationalLayer.shifts[0];
    if (s != null &&
        s.onShift &&
        s.shiftStartedAt != null &&
        at > s.shiftStartedAt!) {
      s.totalShiftSeconds += at - s.shiftStartedAt!;
    }
    if (s != null) {
      s.onShift = false;
      s.shiftStartedAt = null;
    }
    await layers.journal.log(
      type: JournalType.actor,
      body: jsonEncode({'action': 'shift_stop', 'field_id': 0}),
      time: at,
    );
  }
}
