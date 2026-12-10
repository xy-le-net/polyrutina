// tools/pisar/pisar_plan.dart
// Executor for pisar: takes a PisarActionKind and drives the matching
// application-layer mutator with a historical timestamp. Updates
// PisarPlanState after each successful action so the action table's
// preconditions remain accurate.
//
// The executor deliberately takes concrete layers rather than the
// consumer-facing access interfaces: some actions (startBlock, createNode,
// createChecklist) live on the implementations, not on FieldAccess /
// RoutineAccess / TraceAccess. Callers assemble the layers from providers.
//
// Every numeric constant that shapes the fixture (archetype thresholds,
// note-length tiers, schedule and notice ranges, geo anchors, series
// arithmetic) comes from PisarTuning, so the balance of the generator is
// edited in one file rather than scattered across method bodies.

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
import 'package:polyrutina/features/traces/application/trace_layer.dart';

import 'pisar_actions.dart';
import 'pisar_config.dart';
import 'pisar_cursor.dart';
import 'pisar_tuning.dart';
import 'pisar_vocab.dart';

/// Drives one full generation against a set of live layers.
///
/// Construction seeds no state; [run] performs the seeding of roots and
/// then walks the cursor to the horizon end. The layers are expected to be
/// initialized (FieldLayer.init, RoutineLayer.init, TraceLayer.init,
/// OperationalLayer.attachJournal) before [run] is called; pisar.dart is
/// responsible for that bootstrapping.
class PisarPlan {
  PisarPlan({
    required this.rng,
    required this.cursor,
    required this.config,
    required this.journal,
    required this.fieldLayer,
    required this.routineLayer,
    required this.traceLayer,
    required this.settings,
    required this.state,
    required this.mediaDir,
  }) : _remainingTraces = Map<String, int>.from(config.tracesByType) {
    // Fill the state's hard caps from the config so the action table
    // stops creating entities once the declared shape is reached.
    state.maxRoutines = config.routines;
    state.maxBranchFields = config.fieldBranches;
    state.maxSeriesMonths = config.seriesMonths;
  }

  final Random rng;
  final PisarCursor cursor;
  final PisarConfig config;
  final JournalLayer journal;
  final FieldLayer fieldLayer;
  final RoutineLayer routineLayer;
  final TraceLayer traceLayer;
  final OperationalLayer settings;
  final PisarPlanState state;
  final Directory mediaDir;

  /// Remaining trace quotas per kind. Decremented on each trace creation;
  /// when all values are zero the picker falls back to text.
  final Map<String, int> _remainingTraces;

  /// Branch type per field node. Set at creation, used to pick a routine's
  /// name from the matching themed list.
  final Map<int, String> _branchTypes = {};

  /// Plot name per routine, assigned at creation with some probability.
  /// When present, slot texts for this routine's traces come from the
  /// plot's beats, so the routine reads as one story.
  final Map<int, String> _routinePlots = {};

  /// Walks the cursor to the horizon end, seeding roots first, pausing
  /// running blocks at every shift ending, and executing one action per
  /// remaining moment. Moments with no applicable action are skipped; the
  /// cursor still advances, so the run never stalls.
  ///
  /// Reports stage statistics every five hundred successful actions and a
  /// summary at the end. Neither floods the log; both let the user see the
  /// actual distribution of action kinds and routine counts, which no
  /// single weight value can convey.
  Future<void> run() async {
    await _seedRoots(cursor.horizonStart);
    cursor.start();
    final target = config.journalEntries;
    var checked = 0;
    var actions = 0;
    var skipped = 0;
    var failures = 0;
    final startedAt = DateTime.now();
    // Per-kind action counts for the stage reports and the final summary.
    final executed = <PisarActionKind, int>{};
    while (true) {
      // Stop once the target row count is reached. Checking the
      // repository every 50 moments rather than on every write avoids
      // hammering SQLite, and the stop is approximate by design: pisar's
      // purpose is size, not exact row count. A target of zero or less
      // disables the check and the run continues to the horizon end.
      if (target > 0 && checked++ % 50 == 0) {
        final rows = await journal.countEntries();
        if (rows >= target) break;
      }
      final m = cursor.next();
      if (m == null) break;
      if (m.shiftEnding) {
        await _pauseAllRunning(m.at);
        continue;
      }
      final kind = PisarActionTable.pick(rng, state);
      if (kind == null) {
        skipped++;
        continue;
      }
      // Density lever: at 1.0 every applicable moment acts; below 1.0 only
      // that fraction do, so the fixture shrinks by roughly 1/p while
      // keeping its shape. Left at 1.0 unless --action-density is passed;
      // the primary thinning lever is userTapSec (cursor step).
      if (config.actionProbabilityPerMoment < 1.0 &&
          rng.nextDouble() >= config.actionProbabilityPerMoment) {
        skipped++;
        continue;
      }
      try {
        await _execute(kind, m.at);
        actions++;
        executed[kind] = (executed[kind] ?? 0) + 1;
      } catch (_) {
        // Record the failure rather than swallowing it silently. The
        // action table keeps the counters visible in golden.json.
        state.actionFailures[kind] = (state.actionFailures[kind] ?? 0) + 1;
        failures++;
      }
      // Stage statistics: every five hundred successful actions; frequent
      // enough to observe the run, rare enough not to flood the log.
      if (config.verbose && actions > 0 && actions % 500 == 0) {
        await _reportProgress(
          actions: actions,
          skipped: skipped,
          failures: failures,
          executed: executed,
          at: m.at,
          startedAt: startedAt,
        );
      }
    }
    if (config.verbose) {
      final rows = await journal.countEntries();
      final elapsed = DateTime.now().difference(startedAt).inSeconds;
      stdout.writeln(
        'pisar: done actions=$actions skipped=$skipped failed=$failures '
        'rows=$rows routines=${state.routines.length} '
        'traces=${state.traces.length} '
        'fields=${state.fieldDepth.length + state.rootFields.length} '
        'branches=${state.branchFieldCount} '
        'leaves=${state.leafFields.length} '
        'elapsed=${elapsed}s',
      );
      // Distribution of actions, most frequent first.
      final mix = executed.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      for (final e in mix) {
        stdout.writeln('pisar:   ${e.key.name.padRight(20)} ${e.value}');
      }
      // Failures per kind, if any.
      if (state.actionFailures.isNotEmpty) {
        final fails = state.actionFailures.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        for (final e in fails) {
          stdout.writeln('pisar:   FAIL ${e.key.name.padRight(15)} ${e.value}');
        }
      }
    }
  }

  // Emits one compact line summarizing what the plan has done so far.
  // Called every five hundred successful actions when verbose; the line
  // fits in one terminal row so a long run stays readable. The mix and
  // failure maps are reduced to their top three entries to keep the line
  // short; the full distribution is printed in the final summary.
  Future<void> _reportProgress({
    required int actions,
    required int skipped,
    required int failures,
    required Map<PisarActionKind, int> executed,
    required int at,
    required DateTime startedAt,
  }) async {
    final rows = await journal.countEntries();
    final when = DateTime.fromMillisecondsSinceEpoch(at * 1000);
    final stamp =
        '${when.year}-${_pad2(when.month)}-${_pad2(when.day)} '
        '${_pad2(when.hour)}:${_pad2(when.minute)}:${_pad2(when.second)}';
    final elapsed = DateTime.now().difference(startedAt).inSeconds;
    final rate = elapsed > 0 ? (actions / elapsed).toStringAsFixed(2) : '—';
    // The three most frequent kinds, to keep the line short.
    final topMix = executed.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final mixStr = topMix.isEmpty
        ? ''
        : ' top={${topMix.take(3).map((e) => '${e.key.name}:${e.value}').join(', ')}}';
    // The three most frequent failures, when there are any.
    final topFailures = state.actionFailures.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final failureStr = topFailures.isEmpty
        ? ''
        : ' fails={${topFailures.take(3).map((e) => '${e.key.name}:${e.value}').join(', ')}}';
    stdout.writeln(
      'pisar: stage t=$stamp actions=$actions skipped=$skipped '
      'failed=$failures rows=$rows routines=${state.routines.length} '
      'traces=${state.traces.length} '
      'fields=${state.fieldDepth.length + state.rootFields.length} '
      'leaves=${state.leafFields.length} '
      'rate=${rate}a/s elapsed=${elapsed}s$mixStr$failureStr',
    );
  }

  static String _pad2(int v) => v < 10 ? '0$v' : '$v';

  // -- Seeding. ----------------------------------------------------------

  /// Seeds the initial root field(s). The first root goes through
  /// createRootIfNeeded so FieldLayer records the default root id; the
  /// rest go through createField, which creates additional roots without
  /// replacing the default.
  Future<void> _seedRoots(int baseTime) async {
    for (var i = 0; i < config.fieldRoots; i++) {
      final name = PisarVocab.roots[i % PisarVocab.roots.length];
      final FieldNode node = (i == 0)
          ? await fieldLayer.createRootIfNeeded(
              journal,
              name: name,
              at: baseTime,
            )
          : await fieldLayer.createField(journal, name, at: baseTime);
      if (!state.fieldDepth.containsKey(node.id)) {
        state.rootFields.add(node.id);
        state.fieldDepth[node.id] = 0;
        state.leafFields.add(node.id);
        _branchTypes[node.id] = 'ruin';
      }
    }
  }

  // -- Action dispatch. --------------------------------------------------

  /// Runs the given action kind at time [at]. Each kind has exactly one
  /// branch; the executor updates [state] only after the layer call has
  /// returned successfully, so a thrown error leaves the plan unchanged
  /// and the cursor simply moves on.
  Future<void> _execute(PisarActionKind kind, int at) async {
    switch (kind) {
      case PisarActionKind.createField:
        return _createField(at);
      case PisarActionKind.renameField:
        return _renameField(at);
      case PisarActionKind.attachField:
        return _attachField(at);
      case PisarActionKind.detachField:
        return _detachField(at);
      case PisarActionKind.deleteField:
        return _deleteField(at);
      case PisarActionKind.createRoutine:
        return _createRoutine(at);
      case PisarActionKind.renameRoutine:
        return _renameRoutine(at);
      case PisarActionKind.duplicateRoutine:
        return _duplicateRoutine(at);
      case PisarActionKind.deleteRoutine:
        return _deleteRoutine(at);
      case PisarActionKind.attachRoutineField:
        return _attachRoutineField(at);
      case PisarActionKind.detachRoutineField:
        return _detachRoutineField(at);
      case PisarActionKind.createTrace:
        return _createTrace(at);
      case PisarActionKind.updateTraceText:
        return _updateTraceText(at);
      case PisarActionKind.updateTraceItems:
        return _updateTraceItems(at);
      case PisarActionKind.deleteTrace:
        return _deleteTrace(at);
      case PisarActionKind.attachTraceField:
        return _attachTraceField(at);
      case PisarActionKind.startBlock:
        return _startBlock(at);
      case PisarActionKind.pauseBlock:
        return _pauseBlock(at);
      case PisarActionKind.completeRoutine:
        return _completeRoutine(at);
      case PisarActionKind.reopenRoutine:
        return _reopenRoutine(at);
      case PisarActionKind.scheduleFuture:
        return _scheduleFuture(at);
      case PisarActionKind.schedulePast:
        return _schedulePast(at);
      case PisarActionKind.setNotice:
        return _setNotice(at);
      case PisarActionKind.clearNotice:
        return _clearNotice(at);
      case PisarActionKind.editBlockTime:
        return _editBlockTime(at);
      case PisarActionKind.editSchedule:
        return _editSchedule(at);
      case PisarActionKind.editNotice:
        return _editNotice(at);
      case PisarActionKind.editText:
        return _editText(at);
      case PisarActionKind.editChecklist:
        return _editChecklist(at);
      case PisarActionKind.applySeriesMonth:
        return _applySeriesMonth(at);
    }
  }

  // -- Field actions. ----------------------------------------------------

  /// Creates one branch under a random leaf, subject to depth cap. Also
  /// increments the branch counter so the action table can stop creating
  /// fields once config.fieldBranches is reached.
  Future<void> _createField(int at) async {
    final parentId = _pickFrom(state.leafFields.toList());
    if (parentId == null) return;
    final parentDepth = state.fieldDepth[parentId] ?? 0;
    if (parentDepth >= config.fieldMaxDepth) return;
    final branchType = _pickBranchType();
    final name = PisarVocab.pickBranchName(rng, branchType);
    final node = await fieldLayer.createNode(
      journal,
      name: name,
      parentId: parentId,
      at: at,
    );
    state.fieldDepth[node.id] = parentDepth + 1;
    state.fieldParent[node.id] = parentId;
    state.leafFields.remove(parentId);
    state.leafFields.add(node.id);
    state.branchFieldCount++;
    _branchTypes[node.id] = branchType;
  }

  /// Renames a random non-root field.
  Future<void> _renameField(int at) async {
    final candidates = state.fieldDepth.keys
        .where((id) => (state.fieldDepth[id] ?? 0) > 0)
        .toList();
    final id = _pickFrom(candidates);
    if (id == null) return;
    final branchType = _branchTypes[id] ?? 'ruin';
    final name = PisarVocab.pickBranchName(rng, branchType);
    await fieldLayer.renameNode(journal, id, name, at: at);
  }

  /// Attaches a branch to a different leaf, avoiding self-cycles. The
  /// field's own depth is left unchanged: it is a DAG, not a tree, and
  /// the attachment only affects parent links.
  Future<void> _attachField(int at) async {
    final nodes = state.fieldDepth.keys.toList();
    if (nodes.length < 2) return;
    final childId = _pickFrom(nodes)!;
    final parentId = _pickFrom(nodes)!;
    if (childId == parentId) return;
    await fieldLayer.attachNode(journal, childId, parentId, at: at);
  }

  /// Detaches a branch from one of its parents, provided it has more than
  /// one (otherwise the branch would become orphaned, which the plan
  /// treats as invalid).
  Future<void> _detachField(int at) async {
    final childId = _pickFrom(state.fieldParent.keys.toList());
    if (childId == null) return;
    final parentId = state.fieldParent[childId];
    if (parentId == null) return;
    await fieldLayer.detachNode(journal, childId, parentId, at: at);
    state.fieldParent.remove(childId);
  }

  /// Deletes a leaf field, provided more than one leaf remains. Children
  /// (there are none by construction) would be reparented by the layer;
  /// here the guard ensures the tree never collapses to nothing.
  Future<void> _deleteField(int at) async {
    if (state.leafFields.length <= 1) return;
    final id = _pickFrom(state.leafFields.toList());
    if (id == null) return;
    await fieldLayer.deleteNode(journal, id, at: at);
    state.leafFields.remove(id);
    state.fieldDepth.remove(id);
    state.fieldParent.remove(id);
    _branchTypes.remove(id);
  }

  // -- Routine actions. --------------------------------------------------

  /// Creates a routine under a random leaf, applying an archetype
  /// template. Distribution comes from PisarTuning (60/20/10/5/5 by
  /// default): normal, abandoned, scheduled, deleted, or already
  /// running.
  ///
  /// The scheduled branch captures the schedule it just set in a local
  /// so the plan state carries the same value the layer has. Reading
  /// routine.scheduledAt here would look at the object returned by
  /// createRoutine, before setSchedule has had a chance to update it.
  Future<void> _createRoutine(int at) async {
    final leafId = _pickFrom(state.leafFields.toList());
    if (leafId == null) return;
    final archetype = _pickArchetype();
    final branchType = _branchTypes[leafId] ?? 'ruin';
    final name = (archetype == 'normal' || archetype == 'abandoned')
        ? PisarVocab.pickRoutineName(rng, branchType)
        : PisarVocab.pickArchetypeName(rng, archetype);

    final routine = await routineLayer.createRoutine(
      journal,
      fieldParents: [leafId],
      at: at,
    );
    await routineLayer.renameRoutine(journal, routine.id, name, at: at);

    // Assign a plot with the configured probability so the routine's
    // traces read as one story rather than a random collection of notes.
    if (rng.nextDouble() < PisarTuning.plotProbability) {
      _routinePlots[routine.id] = PisarVocab.pickPlot(rng);
    }

    int? scheduledAt;
    switch (archetype) {
      case 'scheduled':
        scheduledAt =
            at +
            PisarTuning.secondsPerDay *
                (1 + rng.nextInt(PisarTuning.scheduleFutureMaxDays));
        await routineLayer.setSchedule(
          journal,
          routine.id,
          scheduledAt,
          journalAt: at,
        );
      case 'running':
        await routineLayer.startBlock(journal, routine.id, 'work', at: at);
      case 'deleted':
        await routineLayer.deleteRoutine(journal, routine.id, at: at);
        return;
      default:
        break;
    }

    state.routines[routine.id] = PlanRoutine(
      id: routine.id,
      archetype: archetype,
      completed: false,
      fieldParents: [leafId],
      scheduledAt: scheduledAt,
      runningBlockKind: archetype == 'running' ? 'work' : null,
    );
  }

  /// Renames a random unfinished routine.
  Future<void> _renameRoutine(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final branchType = _branchTypeForRoutine(r);
    final name = PisarVocab.pickRoutineName(rng, branchType);
    await routineLayer.renameRoutine(journal, r.id, name, at: at);
  }

  /// Duplicates a random routine.
  Future<void> _duplicateRoutine(int at) async {
    final candidates = state.routines.values.toList();
    final src = _pickFrom(candidates);
    if (src == null) return;
    final copy = await routineLayer.duplicateRoutine(
      journal,
      src.id,
      at: at,
      createdAt: at,
    );
    if (copy == null) return;
    state.routines[copy.id] = PlanRoutine(
      id: copy.id,
      archetype: src.archetype,
      completed: false,
      fieldParents: List<int>.from(src.fieldParents),
    );
  }

  /// Deletes an unfinished routine; drops it from the plan state.
  Future<void> _deleteRoutine(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    await routineLayer.deleteRoutine(journal, r.id, at: at);
    state.routines.remove(r.id);
    _routinePlots.remove(r.id);
    state.traces.removeWhere((_, t) => t.parentRoutineId == r.id);
  }

  /// Attaches a routine to an additional leaf.
  Future<void> _attachRoutineField(int at) async {
    final routines = state.routines.values.toList();
    final leaves = state.leafFields.toList();
    if (routines.isEmpty || leaves.isEmpty) return;
    final r = _pickFrom(routines)!;
    final leafId = _pickFrom(leaves)!;
    if (r.fieldParents.contains(leafId)) return;
    await routineLayer.attachToField(journal, r.id, leafId, at: at);
    r.fieldParents.add(leafId);
  }

  /// Detaches a routine from one of its fields, if it has more than one.
  Future<void> _detachRoutineField(int at) async {
    final candidates = state.routines.values
        .where((r) => r.fieldParents.length > 1)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final leafId = _pickFrom(r.fieldParents);
    if (leafId == null) return;
    await routineLayer.detachFromField(journal, r.id, leafId, at: at);
    r.fieldParents.remove(leafId);
  }

  // -- Trace actions. ----------------------------------------------------

  /// Creates one trace of a randomly chosen kind under a random unfinished
  /// routine. Quotas from config.tracesByType are depleted as kinds are
  /// used; when all are depleted the picker defaults to text.
  ///
  /// The plan records the same kind the layer just created, so that
  /// applicability predicates (text edits, checklist edits, both rewrites)
  /// correctly exclude file-based and geo traces from text operations.
  /// Recording 'text' for media and geo traces would let text operations
  /// select them and either fail on the layer or corrupt their body.
  Future<void> _createTrace(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final kind = _pickTraceKind();
    final slot = _pickSlot();
    final length = _pickNoteLength();
    final plot = _routinePlots[r.id];

    switch (kind) {
      case 'text':
        final plotNote = plot != null
            ? PisarVocab.pickPlotNote(rng, plot, slot)
            : '';
        final text = plotNote.isNotEmpty
            ? plotNote
            : PisarVocab.pickNote(rng, slot, length);
        final id = await traceLayer.createText(
          journal,
          slot: slot,
          text: text,
          parents: [r.id],
          at: at,
        );
        state.traces[id] = PlanTrace(
          id: id,
          kind: 'text',
          slot: slot,
          parentRoutineId: r.id,
          hasText: text.isNotEmpty,
        );
      case 'checklist':
        final items = PisarVocab.pickChecklist(rng, 3 + rng.nextInt(4));
        final id = await traceLayer.createChecklist(
          journal,
          slot: slot,
          items: items,
          parents: [r.id],
          at: at,
        );
        state.traces[id] = PlanTrace(
          id: id,
          kind: 'checklist',
          slot: slot,
          parentRoutineId: r.id,
        );
      case 'media':
        final mediaKind = _pickFrom(config.mediaKinds) ?? 'photo';
        final base = PisarVocab.pickMediaName(rng, mediaKind);
        final ext = _extensionFor(mediaKind);
        final fileName = '${base}_${_genHex(3)}$ext';
        final filePath = p.join(mediaDir.path, fileName);
        File(filePath).writeAsBytesSync(_stubBytes(config.mediaBytes));
        final file = TraceFile(kind: mediaKind, path: filePath, name: fileName);
        final id = await traceLayer.attachFile(
          journal,
          objectId: r.id,
          slot: slot,
          file: file,
          at: at,
        );
        if (!state.traces.containsKey(id)) {
          state.traces[id] = PlanTrace(
            id: id,
            kind: 'media',
            slot: slot,
            parentRoutineId: r.id,
          );
        }
      case 'geo':
        final lat =
            PisarTuning.geoBaseLat +
            rng.nextInt(PisarTuning.geoSpanTenThousandths) / 10000;
        final lon =
            PisarTuning.geoBaseLon +
            rng.nextInt(PisarTuning.geoSpanTenThousandths) / 10000;
        final acc =
            PisarTuning.geoAccuracyFloor +
            rng.nextInt(PisarTuning.geoAccuracyRangeTenths) / 10;
        final file = TraceFile(
          kind: MediaKind.geo,
          path: '',
          name: 'geo_${_genHex(3)}',
          lat: lat,
          lon: lon,
          acc: acc,
        );
        final id = await traceLayer.attachFile(
          journal,
          objectId: r.id,
          slot: slot,
          file: file,
          at: at,
        );
        if (!state.traces.containsKey(id)) {
          state.traces[id] = PlanTrace(
            id: id,
            kind: 'geo',
            slot: slot,
            parentRoutineId: r.id,
          );
        }
    }
  }

  /// Appends text to a random text trace.
  Future<void> _updateTraceText(int at) async {
    final candidates = state.traces.values
        .where((t) => t.kind == 'text')
        .toList();
    final t = _pickFrom(candidates);
    if (t == null) return;
    final slot = t.slot;
    final length = _pickNoteLength();
    final text = '${t.id}:${PisarVocab.pickNote(rng, slot, length)}';
    await traceLayer.updateText(journal, t.id, text, at: at);
    t.hasText = true;
  }

  /// Replaces items of a random checklist trace with a fresh set.
  Future<void> _updateTraceItems(int at) async {
    final candidates = state.traces.values
        .where((t) => t.kind == 'checklist')
        .toList();
    final t = _pickFrom(candidates);
    if (t == null) return;
    final texts = PisarVocab.pickChecklist(rng, 2 + rng.nextInt(5));
    final items = [
      for (var i = 0; i < texts.length; i++)
        TraceItem(
          text: texts[i],
          done: rng.nextDouble() < PisarTuning.checklistDoneProbability,
        ),
    ];
    await traceLayer.updateItems(journal, t.id, items, at: at);
  }

  /// Marks a trace deleted.
  Future<void> _deleteTrace(int at) async {
    final t = _pickFrom(state.traces.values.toList());
    if (t == null) return;
    await traceLayer.remove(journal, t.id, at: at);
    state.traces.remove(t.id);
  }

  /// Attaches a trace to an additional leaf.
  Future<void> _attachTraceField(int at) async {
    final traces = state.traces.values.toList();
    final leaves = state.leafFields.toList();
    if (traces.isEmpty || leaves.isEmpty) return;
    final t = _pickFrom(traces)!;
    final leafId = _pickFrom(leaves)!;
    await traceLayer.attachToField(journal, t.id, leafId, at: at);
  }

  // -- Temporal actions. -------------------------------------------------

  /// Starts a random block on an unfinished routine that is not already
  /// running anything.
  Future<void> _startBlock(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed && r.runningBlockKind == null)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final kind = _pickBlockKind();
    await routineLayer.startBlock(journal, r.id, kind, at: at);
    r.runningBlockKind = kind;
  }

  /// Pauses the running block of a random routine.
  Future<void> _pauseBlock(int at) async {
    final candidates = state.routines.values
        .where((r) => r.runningBlockKind != null)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final kind = r.runningBlockKind!;
    await routineLayer.pauseBlock(journal, r.id, kind, at: at);
    r.runningBlockKind = null;
  }

  /// Completes a random unfinished routine.
  Future<void> _completeRoutine(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    await routineLayer.setCompleted(journal, r.id, true, at: at);
    r.completed = true;
    r.runningBlockKind = null;
  }

  /// Reopens a random completed routine.
  Future<void> _reopenRoutine(int at) async {
    final candidates = state.routines.values.where((r) => r.completed).toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    await routineLayer.setCompleted(journal, r.id, false, at: at);
    r.completed = false;
  }

  /// Schedules a routine into the future. Keeps the routine's
  /// `scheduledAt` in the plan so future edit actions find it.
  Future<void> _scheduleFuture(int at) async {
    final candidates = state.routines.values
        .where(
          (r) =>
              !r.completed &&
              r.scheduledAt == null &&
              r.runningBlockKind == null,
        )
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final schedAt =
        at +
        PisarTuning.secondsPerDay *
            (1 + rng.nextInt(PisarTuning.scheduleFutureMaxDays));
    await routineLayer.setSchedule(journal, r.id, schedAt, journalAt: at);
    r.scheduledAt = schedAt;
  }

  /// Schedules a routine into the recent past, producing an overdue state.
  Future<void> _schedulePast(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed && r.scheduledAt == null)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    // Offset lies within [minHours, maxHours) in the past. With the
    // default bounds, that is one to twenty-five hours back.
    const minOffset =
        PisarTuning.schedulePastMinHours * PisarTuning.secondsPerHour;
    const maxOffset =
        PisarTuning.schedulePastMaxHours * PisarTuning.secondsPerHour;
    final schedAt = at - minOffset - rng.nextInt(maxOffset - minOffset);
    await routineLayer.setSchedule(journal, r.id, schedAt, journalAt: at);
    r.scheduledAt = schedAt;
  }

  /// Sets a notice on a routine that already has a schedule.
  Future<void> _setNotice(int at) async {
    final candidates = state.routines.values
        .where((r) => r.scheduledAt != null && !r.noticeSet)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final seconds =
        PisarTuning.noticeStepSeconds *
        (1 + rng.nextInt(PisarTuning.noticeMaxSteps));
    await routineLayer.setNotice(journal, r.id, seconds, at: at);
    r.noticeSet = true;
  }

  /// Clears a notice from a routine that has one.
  Future<void> _clearNotice(int at) async {
    final candidates = state.routines.values.where((r) => r.noticeSet).toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    await routineLayer.clearNotice(journal, r.id, at: at);
    r.noticeSet = false;
  }

  // -- Edit actions. -----------------------------------------------------

  /// Overwrites a block's elapsed time on a random routine.
  Future<void> _editBlockTime(int at) async {
    final candidates = state.routines.values.toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final kind = _pickBlockKind();
    final seconds = rng.nextInt(PisarTuning.blockTimeEditMaxSeconds);
    await routineLayer.setBlockTime(
      journal,
      r.id,
      kind,
      seconds,
      timeEdited: true,
      at: at,
    );
  }

  /// Overwrites a routine's scheduled time, keeping the notice in place.
  Future<void> _editSchedule(int at) async {
    final candidates = state.routines.values
        .where((r) => r.scheduledAt != null)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final schedAt =
        at +
        PisarTuning.secondsPerDay *
            (1 + rng.nextInt(PisarTuning.scheduleFutureMaxDays));
    await routineLayer.setSchedule(journal, r.id, schedAt, journalAt: at);
    r.scheduledAt = schedAt;
  }

  /// Overwrites a notice's lead time.
  Future<void> _editNotice(int at) async {
    final candidates = state.routines.values
        .where((r) => r.scheduledAt != null && r.noticeSet)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final seconds =
        PisarTuning.noticeStepSeconds *
        (1 + rng.nextInt(PisarTuning.noticeMaxSteps));
    await routineLayer.setNotice(journal, r.id, seconds, at: at);
  }

  /// Appends to a random text trace's body.
  Future<void> _editText(int at) async {
    final candidates = state.traces.values
        .where((t) => t.kind == 'text' && t.hasText)
        .toList();
    final t = _pickFrom(candidates);
    if (t == null) return;
    final addition = PisarVocab.pickNote(rng, t.slot, NoteLength.short);
    if (addition.isEmpty) return;
    final current = traceLayer.find(t.id)?.text ?? '';
    final updated = current.isEmpty ? addition : '$current $addition';
    await traceLayer.updateText(journal, t.id, updated, at: at);
  }

  /// Replaces the items of a checklist trace with a fresh set.
  Future<void> _editChecklist(int at) async {
    final candidates = state.traces.values
        .where((t) => t.kind == 'checklist')
        .toList();
    final t = _pickFrom(candidates);
    if (t == null) return;
    final texts = PisarVocab.pickChecklist(rng, 2 + rng.nextInt(5));
    final items = [
      for (var i = 0; i < texts.length; i++)
        TraceItem(
          text: texts[i],
          done: rng.nextDouble() < PisarTuning.checklistDoneProbability,
        ),
    ];
    await traceLayer.updateItems(journal, t.id, items, at: at);
  }

  // -- Operational actions. ----------------------------------------------

  /// Applies one month of series history through OperationalLayer, which
  /// writes both the persisted series and a journal row. The month is
  /// drawn from the current cursor time, so the series lands where the
  /// cursor stands. Increments the applied-months counter so the action
  /// table can stop once config.seriesMonths is reached.
  Future<void> _applySeriesMonth(int at) async {
    final dt = DateTime.fromMillisecondsSinceEpoch(at * 1000, isUtc: true);
    final days = <int, int>{};
    for (var d = 1; d <= PisarTuning.seriesDays; d++) {
      if (rng.nextDouble() < PisarTuning.seriesSkipProbability) continue;
      days[d] = rng.nextInt(PisarTuning.secondsPerDay);
    }
    if (days.isEmpty) return;
    final out = <String, int>{};
    for (final e in days.entries) {
      out[e.key.toString()] = e.value;
    }
    await journal.log(
      type: JournalType.actor,
      body: jsonEncode({
        'action': 'period_month',
        'kind': 'bort',
        'field_id': 0,
        'year': dt.year,
        'month': dt.month,
        'days': out,
      }),
      time: at,
    );
    final s = settings.series['bort'];
    if (s != null) await s.saveNow();
    state.seriesMonthsApplied++;
  }

  // -- Shift boundaries. -------------------------------------------------

  /// Pauses every running block at [at]. Called by [run] when the cursor
  /// reports a shift ending. Individual pauses are wrapped so a single
  /// layer error does not abort the boundary.
  Future<void> _pauseAllRunning(int at) async {
    final running = state.routines.values
        .where((r) => r.runningBlockKind != null)
        .toList();
    for (final r in running) {
      final kind = r.runningBlockKind!;
      try {
        await routineLayer.pauseBlock(journal, r.id, kind, at: at);
        r.runningBlockKind = null;
      } catch (_) {}
    }
  }

  // -- Pickers and helpers. ----------------------------------------------

  /// Returns a uniformly random element of [items], or null when empty.
  T? _pickFrom<T>(List<T> items) {
    if (items.isEmpty) return null;
    return items[rng.nextInt(items.length)];
  }

  /// Picks a branch type for a new branch node.
  String _pickBranchType() {
    const types = PisarVocab.branchTypes;
    return types[rng.nextInt(types.length)];
  }

  /// Picks a routine archetype. Distribution comes from PisarTuning:
  /// normal, abandoned, scheduled, deleted, running, in that order.
  /// Thresholds are cumulative; a single uniform draw maps to one kind.
  String _pickArchetype() {
    final r = rng.nextDouble();
    if (r < PisarTuning.archetypeNormalBelow) return 'normal';
    if (r < PisarTuning.archetypeAbandonedBelow) return 'abandoned';
    if (r < PisarTuning.archetypeScheduledBelow) return 'scheduled';
    if (r < PisarTuning.archetypeDeletedBelow) return 'deleted';
    return 'running';
  }

  /// Picks a slot from the six slots that routine traces can occupy.
  String _pickSlot() {
    const slots = [
      RoutineBlock.prep,
      RoutineBlock.transit,
      RoutineBlock.work,
      RoutineBlock.idle,
      RoutineBlock.closeout,
      'note',
    ];
    return slots[rng.nextInt(slots.length)];
  }

  /// Picks a block kind for start/pause/edit actions. Restricted to the
  /// five timer-bearing slots, since 'note' is a trace slot, not a block.
  String _pickBlockKind() {
    const kinds = RoutineBlock.kinds;
    return kinds[rng.nextInt(kinds.length)];
  }

  /// Picks a note length tier. Thresholds come from PisarTuning; short
  /// and medium dominate, long notes are rare on purpose, since a
  /// journal that is all long prose reads worse than a mixed one.
  NoteLength _pickNoteLength() {
    final r = rng.nextDouble();
    if (r < PisarTuning.noteLengthShortBelow) return NoteLength.short;
    if (r < PisarTuning.noteLengthMediumBelow) return NoteLength.medium;
    return NoteLength.long;
  }

  /// Picks a trace kind from the remaining quotas; when all are depleted,
  /// returns 'text'. Decrements the chosen quota.
  String _pickTraceKind() {
    var total = 0;
    for (final v in _remainingTraces.values) {
      if (v > 0) total += v;
    }
    if (total <= 0) return 'text';
    var roll = rng.nextInt(total);
    for (final e in _remainingTraces.entries) {
      if (e.value <= 0) continue;
      if (roll < e.value) {
        _remainingTraces[e.key] = max(0, e.value - 1);
        return e.key;
      }
      roll -= e.value;
    }
    _remainingTraces['text'] = max(0, (_remainingTraces['text'] ?? 1) - 1);
    return 'text';
  }

  /// Resolves a routine's branch type through its parent leaf. Used to
  /// pick a themed name for rename and duplicate actions.
  String _branchTypeForRoutine(PlanRoutine r) {
    if (r.fieldParents.isEmpty) return 'ruin';
    return _branchTypes[r.fieldParents.first] ?? 'ruin';
  }

  /// Maps a media kind to a file extension. Unknown kinds fall back to
  /// '.bin', which the importer treats as a file attachment.
  String _extensionFor(String mediaKind) {
    switch (mediaKind) {
      case MediaKind.photo:
        return '.jpg';
      case MediaKind.audio:
        return '.m4a';
      case MediaKind.video:
        return '.mp4';
      case MediaKind.file:
        return '.bin';
      default:
        return '.bin';
    }
  }

  /// Produces a small hex string, used to make media file names unique
  /// without consulting the filesystem.
  String _genHex(int bytes) {
    final buf = StringBuffer();
    for (var i = 0; i < bytes; i++) {
      buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }

  /// Produces [n] deterministic bytes for a media stub. Content does not
  /// matter; the importer only checks that a file is present with the
  /// right extension.
  List<int> _stubBytes(int n) => List<int>.generate(n, (_) => rng.nextInt(256));
}
