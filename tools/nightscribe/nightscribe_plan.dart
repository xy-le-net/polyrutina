// tools/nightscribe/nightscribe_plan.dart
// Executor: drives one full generation against the live application
// layers. Every action calls the matching application-layer mutator
// with the cursor's historical timestamp and updates NightscribePlanState
// so the action table's adaptive multipliers stay accurate.
//
// The executor takes concrete layer types (JournalLayer, RoutineLayer,
// FieldLayer, TraceLayer, OperationalLayer) because some operations —
// startBlock, createNode — are not on the ports (RoutineAccess etc.).
//
// The plan syncs routine state from the live layer each step, so a
// routine created or deleted by an earlier action is immediately visible
// to the next action's predicate. Threads advance when an action whose
// kind matches the thread's next beat is executed.
//
// Shift phase transitions come from the cursor (phaseStarted/phaseEnded)
// and are applied directly, bypassing the action table; the table's
// startShift/stopShift rows are filtered out by the picker for this
// reason.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

import 'package:polyrutina/core/data/journal_layer.dart';
import 'package:polyrutina/core/domain/journal_types.dart';
import 'package:polyrutina/features/fields/application/field_layer.dart';
import 'package:polyrutina/features/routines/application/routine_layer.dart';
import 'package:polyrutina/features/routines/domain/routine.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/domain/field_shift_state.dart';
import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/features/traces/domain/trace.dart';

import 'nightscribe_actions.dart';
import 'nightscribe_config.dart';
import 'nightscribe_cursor.dart';
import 'nightscribe_state.dart';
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
    this.onProgress,
    this.onStep,
  });

  final NightscribeLayers layers;
  final NightscribeConfig config;
  final NightscribePlanState state;
  final Random rng;
  final Directory mediaDir;

  /// Progress callback: 0.0 to 1.0.
  final void Function(double)? onProgress;

  /// Per-step callback, called with the action kind and the timestamp.
  final void Function(String kind, int at)? onStep;

  final NightscribeActionTable _table = NightscribeActionTable.standard();

  /// Facts accumulated for the closeout report.
  final Map<String, List<String>> _facts = {
    'portals': [],
    'licenses': [],
    'apprehensions': [],
  };

  int _mediaCounter = 0;

  Future<void> run() async {
    await mediaDir.create(recursive: true);

    // Bootstrap: one root field, one routine in it, one shift already open.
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

    final baseTime = NightscribeCursor.deterministicBaseTime();
    final cursor = NightscribeCursor.forHorizon(
      baseTime: baseTime,
      k: config.k,
      seed: config.seed,
    );
    final startTime = baseTime - config.k * 30 * 86400;
    final totalSpan = baseTime - startTime;

    while (true) {
      final moment = cursor.next();
      if (moment == null) break;

      // Shift phase transitions come from the cursor, not the table.
      if (moment.phaseStarted) {
        await _startShift(moment.at);
        state.shiftPhase = 'shift';
      } else if (moment.phaseEnded) {
        await _stopShift(moment.at);
        state.shiftPhase = 'off';
      }

      // Sync from live layer before picking.
      _syncRoutines();
      _syncThreads();

      // Occasionally try to spawn a new plot thread.
      if (state.threads.length < state.targetThreads &&
          rng.nextDouble() < 0.02) {
        await _tryCreateThread(moment.at);
        _syncRoutines();
      }

      // Pick an action proportional to weight, skipping start/stopShift.
      final kind = _pick(moment.hourMultiplierValue);
      if (kind == null) {
        // No applicable action; advance the portal clock and continue.
        if (state.portalOpen) state.portalAgeSteps++;
        layers.operationalLayer.pulseBort();
        continue;
      }

      onStep?.call(kind, moment.at);
      try {
        await _execute(kind, moment.at);
      } catch (error, stackTrace) {
        // Log but do not abort the run: a single failed action is a
        // test surface, not a plan failure.
        stderr.writeln(
          'nightscribe: action "$kind" at ${moment.at} failed: $error',
        );
        stderr.writeln(stackTrace);
      }

      // Credit threads and advance the portal clock.
      _creditThread(kind);
      if (state.portalOpen) state.portalAgeSteps++;

      layers.operationalLayer.pulseBort();

      final elapsed = moment.at - startTime;
      onProgress?.call(elapsed / totalSpan);
    }
    onProgress?.call(1.0);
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
        await _flagRoutine(JournalFlag.complexOp, at);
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
    }
  }

  // ---- Structural ----

  Future<void> _createFieldNode(int at) async {
    final rootId = layers.fieldLayer.rootId;
    if (rootId == null) return;
    final name = NightscribeVocab.pickName(rng, NightscribeVocab.fieldBranches);
    await layers.fieldLayer.createNode(
      layers.journal,
      name: name,
      parentId: rootId,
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
  }

  Future<void> _renameRoutine(int at) async {
    final pr = _currentRoutine();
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
    final pr = _currentRoutine();
    if (pr == null) return;
    await layers.routineLayer.deleteRoutine(layers.journal, pr.id, at: at);
    state.routines.removeWhere((x) => x.id == pr.id);
  }

  Future<void> _duplicateRoutine(int at) async {
    final source = _state.routines.where((r) => r.completed).toList();
    if (source.isEmpty) return;
    final pr = source[rng.nextInt(source.length)];
    await layers.routineLayer.duplicateRoutine(
      layers.journal,
      pr.id,
      copyPrefix: 'копия',
      createdAt: at,
      at: at,
    );
  }

  Future<void> _completeRoutine(int at) async {
    final candidates = _state.routines.where((r) => !r.completed).toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.setCompleted(layers.journal, pr.id, true, at: at);
  }

  Future<void> _reopenRoutine(int at) async {
    final candidates = _state.routines.where((r) => r.completed).toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.setCompleted(
      layers.journal,
      pr.id,
      false,
      at: at,
    );
  }

  // ---- Schedule and flags ----

  Future<void> _scheduleRoutine(int at) async {
    final pr = _currentRoutine();
    if (pr == null) return;
    final due = at + 86400 + rng.nextInt(config.schedulingDepthSec);
    await layers.routineLayer.setSchedule(
      layers.journal,
      pr.id,
      due,
      journalAt: at,
    );
  }

  Future<void> _scheduleNightCall(int at) async {
    final pr = _state.routines
        .where((r) => r.name == 'Патруль')
        .cast<PlanRoutine?>()
        .firstWhere((r) => true, orElse: () => _currentRoutine());
    if (pr == null) return;
    final due = _nextNightMoment(at);
    await layers.routineLayer.setSchedule(
      layers.journal,
      pr.id,
      due,
      journalAt: at,
    );
    await layers.routineLayer.setNotice(layers.journal, pr.id, 1800, at: at);
  }

  Future<void> _clearSchedule(int at) async {
    final candidates = _state.routines.where((r) => r.hasScheduled).toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.setSchedule(
      layers.journal,
      pr.id,
      null,
      journalAt: at,
    );
  }

  Future<void> _setNotice(int at) async {
    final candidates = _state.routines
        .where((r) => r.hasScheduled && !r.hasNotice)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    final seconds = (5 + rng.nextInt(55)) * 60;
    await layers.routineLayer.setNotice(layers.journal, pr.id, seconds, at: at);
  }

  Future<void> _clearNotice(int at) async {
    final candidates = _state.routines.where((r) => r.hasNotice).toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    await layers.routineLayer.clearNotice(layers.journal, pr.id, at: at);
  }

  Future<void> _flagRoutine(int flag, int at) async {
    final candidates = _state.routines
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
  }

  // ---- Timer ----

  Future<void> _startBlock(int at) async {
    final candidates = _state.routines
        .where((r) => !r.running && !r.completed)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    final next = _nextBlockKind(pr.lastBlockKind);
    try {
      await layers.routineLayer.startBlock(
        layers.journal,
        pr.id,
        next,
        mutex: true,
        mutexSlots: true,
        at: at,
      );
    } catch (_) {}
  }

  Future<void> _pauseBlock(int at) async {
    final running = _state.routines.where((r) => r.running).toList();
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
  }

  Future<void> _setBlockTime(int at) async {
    final pr = _currentRoutine();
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
    final candidates = _state.routines
        .where((r) => !r.running && !r.completed)
        .toList();
    if (candidates.isEmpty) return;
    final pr = candidates[rng.nextInt(candidates.length)];
    try {
      await layers.routineLayer.startBlock(
        layers.journal,
        pr.id,
        RoutineBlock.work,
        mutex: true,
        mutexSlots: true,
        at: at,
      );
    } catch (_) {}
  }

  // ---- Traces ----

  Future<void> _writeTextTrace(int at) async {
    final pr = _currentRoutine();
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
    _recordTrace(pr.id, TraceKind.text, slot, 0);
  }

  Future<void> _createChecklist(int at) async {
    final pr = _currentRoutine();
    if (pr == null) return;
    final items = NightscribeVocab.pickChecklistItems(rng);
    await layers.traceLayer.createChecklist(
      layers.journal,
      slot: RoutineBlock.work,
      items: items,
      parents: [pr.id],
      at: at,
    );
    _recordTrace(pr.id, TraceKind.checklist, RoutineBlock.work, items.length);
  }

  Future<void> _updateChecklistItems(int at) async {
    final candidates = state.traces.values
        .where((t) => t.openItems > 0)
        .toList();
    if (candidates.isEmpty) return;
    final pt = candidates[rng.nextInt(candidates.length)];
    final live = layers.traceLayer.find(pt.id);
    if (live == null) return;
    final items = live.items.map((e) => e).toList();
    final closeCount = min(2, pt.openItems);
    for (var i = 0; i < items.length && closeCount > 0; i++) {
      if (!items[i].done) {
        items[i].done = true;
        pt.openItems--;
      }
    }
    await layers.traceLayer.updateItems(layers.journal, pt.id, items, at: at);
  }

  Future<void> _attachMedia(String kind, int at) async {
    final pr = _currentRoutine();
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
        name: p.basename(path),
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
    final candidates = state.traces.values
        .where((t) => t.openItems == 0)
        .toList();
    if (candidates.isEmpty) return;
    final pt = candidates[rng.nextInt(candidates.length)];
    try {
      await layers.traceLayer.remove(layers.journal, pt.id, at: at);
    } catch (_) {
      return;
    }
    state.traces.remove(pt.id);
  }

  // ---- Plot ----

  Future<void> _verifyLicense(int at) async {
    final pr = _currentRoutine();
    if (pr == null) return;
    final items = List<String>.from(
      NightscribeVocab.checklistItems['license']!,
    );
    await layers.traceLayer.createChecklist(
      layers.journal,
      slot: RoutineBlock.work,
      items: items,
      parents: [pr.id],
      at: at,
    );
    _recordTrace(pr.id, TraceKind.checklist, RoutineBlock.work, items.length);
    _facts['licenses']!.add(
      'лицензия ${NightscribeVocab.pickOtherName(rng, "undetermined")}',
    );
  }

  Future<void> _openPortal(int at) async {
    final pr = _currentRoutine();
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
    _recordTrace(pr.id, TraceKind.text, RoutineBlock.work, 0);
  }

  Future<void> _closePortal(int at) async {
    if (!state.portalOpen) return;
    state.portalOpen = false;
    state.portalAgeSteps = 0;
    final pr = _currentRoutine();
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
    _facts['portals']!.add('портал ${place.name}');
  }

  Future<void> _respondToCall(int at) async {
    state.callActive = false;
    // Pause any running block first, per the mutex-by-executor decision.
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
    try {
      await layers.routineLayer.startBlock(
        layers.journal,
        r.id,
        RoutineBlock.prep,
        mutex: true,
        mutexSlots: true,
        at: at,
      );
    } catch (_) {}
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
    final pr = _currentRoutine();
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
    _recordTrace(pr.id, TraceKind.text, RoutineBlock.work, 0);
  }

  Future<void> _apprehendOther(int at) async {
    if (state.others.isEmpty) return;
    final other = state.others.removeAt(0);
    final pr = _currentRoutine();
    if (pr == null) return;
    await layers.traceLayer.createText(
      layers.journal,
      slot: RoutineBlock.work,
      text: 'Задержан Иной ${other.name} (${other.kind}), доставлен в отдел',
      parents: [pr.id],
      at: at,
    );
    _recordTrace(pr.id, TraceKind.text, RoutineBlock.work, 0);
    await layers.routineLayer.setFlags(
      layers.journal,
      pr.id,
      pr.flags | JournalFlag.busted,
      at: at,
    );
    _facts['apprehensions']!.add('${other.kind} ${other.name}');
  }

  Future<void> _writeObservation(int at) async {
    final pr = _currentRoutine();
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
    _recordTrace(pr.id, TraceKind.text, slot, 0);
  }

  Future<void> _writeReport(int at) async {
    final pr = _currentRoutine();
    if (pr == null) return;
    final portals = _facts['portals']!.join(', ');
    final licenses = _facts['licenses']!.join(', ');
    final apps = _facts['apprehensions']!.join(', ');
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
    _recordTrace(pr.id, TraceKind.text, RoutineBlock.closeout, 0);
    _facts['portals']!.clear();
    _facts['licenses']!.clear();
    _facts['apprehensions']!.clear();
  }

  // ---- Threads ----

  Future<void> _tryCreateThread(int at) async {
    final thread = NightscribeVocab.pickThread(rng);
    for (final existing in state.threads) {
      if (existing.thread.name == thread.name) return;
    }
    // Find or create the routine named after the thread's preferred routine.
    PlanRoutine? target;
    for (final r in state.routines) {
      if (r.name == thread.routineName) {
        target = r;
        break;
      }
    }
    if (target == null) return;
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
    for (final r in layers.routineLayer.routines) {
      PlanRoutine? pr;
      for (final x in state.routines) {
        if (x.id == r.id) {
          pr = x;
          break;
        }
      }
      if (pr == null) {
        pr = PlanRoutine(id: r.id, name: r.name);
        state.routines.add(pr);
      }
      pr.name = r.name;
      pr.running = r.runningBlock != null;
      pr.lastBlockKind = r.lastBlockKind ?? '';
      pr.hasScheduled = r.scheduledAt != null;
      pr.hasNotice = r.noticeSet;
      pr.completed = r.completed;
      pr.flags = r.flags;
      pr.hasTraces = layers.traceLayer.traces.values.any(
        (t) => !t.deleted && t.parents.contains(r.id),
      );
    }
    final liveIds = layers.routineLayer.routines.map((r) => r.id).toSet();
    state.routines.removeWhere((pr) => !liveIds.contains(pr.id));
    state.threads.removeWhere((t) => !liveIds.contains(t.routineId));
  }

  void _syncThreads() {
    state.threads.removeWhere((t) => t.done);
  }

  // ---- Helpers ----

  PlanRoutine? _currentRoutine() {
    for (final r in state.routines) {
      if (!r.completed) return r;
    }
    return state.routines.isEmpty ? null : state.routines.first;
  }

  void _recordTrace(int routineId, String kind, String slot, int openItems) {
    final id = layers.traceLayer.traces.keys.isEmpty
        ? DateTime.now().microsecondsSinceEpoch
        : (layers.traceLayer.traces.keys.reduce((a, b) => a > b ? a : b) + 1);
    state.traces[id] = PlanTrace(
      id: id,
      routineId: routineId,
      kind: kind,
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
    final name = 'media_${_mediaCounter}_${kind}.$ext';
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
