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
  }) : _remainingTraces = Map<String, int>.from(config.tracesByType);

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
  Future<void> run() async {
    await _seedRoots(cursor.horizonStart);
    cursor.start();
    final target = config.journalEntries;
    var checked = 0;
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
      if (kind == null) continue;
      await _execute(kind, m.at);
    }
  }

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

  /// Creates one branch under a random leaf, subject to depth cap.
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
    try {
      await fieldLayer.attachNode(journal, childId, parentId, at: at);
    } catch (_) {
      // Cycle or duplicate edge: ignored; the plan is unchanged.
    }
  }

  /// Detaches a branch from one of its parents, provided it has more than
  /// one (otherwise the branch would become orphaned, which the plan
  /// treats as invalid).
  Future<void> _detachField(int at) async {
    final childId = _pickFrom(state.fieldParent.keys.toList());
    if (childId == null) return;
    final parentId = state.fieldParent[childId];
    if (parentId == null) return;
    try {
      await fieldLayer.detachNode(journal, childId, parentId, at: at);
      state.fieldParent.remove(childId);
    } catch (_) {}
  }

  /// Deletes a leaf field, provided more than one leaf remains. Children
  /// (there are none by construction) would be reparented by the layer;
  /// here the guard ensures the tree never collapses to nothing.
  Future<void> _deleteField(int at) async {
    if (state.leafFields.length <= 1) return;
    final id = _pickFrom(state.leafFields.toList());
    if (id == null) return;
    try {
      await fieldLayer.deleteNode(journal, id, at: at);
      state.leafFields.remove(id);
      state.fieldDepth.remove(id);
      state.fieldParent.remove(id);
      _branchTypes.remove(id);
    } catch (_) {}
  }

  // -- Routine actions. --------------------------------------------------

  /// Creates a routine under a random leaf, applying an archetype
  /// template. Distribution mirrors argen: 60% normal, 20% abandoned,
  /// 10% scheduled, 5% deleted, 5% running.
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

    // Assign a plot with 30% probability so the routine's traces read as
    // one story rather than a random collection of notes.
    if (rng.nextDouble() < 0.30) {
      _routinePlots[routine.id] = PisarVocab.pickPlot(rng);
    }

    switch (archetype) {
      case 'scheduled':
        final schedAt = at + 86400 * (1 + rng.nextInt(7));
        await routineLayer.setSchedule(
          journal,
          routine.id,
          schedAt,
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
      scheduledAt: archetype == 'scheduled' ? routine.scheduledAt : null,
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
    try {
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
    } catch (_) {}
  }

  /// Deletes an unfinished routine; drops it from the plan state.
  Future<void> _deleteRoutine(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    try {
      await routineLayer.deleteRoutine(journal, r.id, at: at);
      state.routines.remove(r.id);
      _routinePlots.remove(r.id);
      state.traces.removeWhere((_, t) => t.parentRoutineId == r.id);
    } catch (_) {}
  }

  /// Attaches a routine to an additional leaf.
  Future<void> _attachRoutineField(int at) async {
    final routines = state.routines.values.toList();
    final leaves = state.leafFields.toList();
    if (routines.isEmpty || leaves.isEmpty) return;
    final r = _pickFrom(routines)!;
    final leafId = _pickFrom(leaves)!;
    if (r.fieldParents.contains(leafId)) return;
    try {
      await routineLayer.attachToField(journal, r.id, leafId, at: at);
      r.fieldParents.add(leafId);
    } catch (_) {}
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
    try {
      await routineLayer.detachFromField(journal, r.id, leafId, at: at);
      r.fieldParents.remove(leafId);
    } catch (_) {}
  }

  // -- Trace actions. ----------------------------------------------------

  /// Creates one trace of a randomly chosen kind under a random unfinished
  /// routine. Quotas from config.tracesByType are depleted as kinds are
  /// used; when all are depleted the picker defaults to text.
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
        await traceLayer.attachFile(
          journal,
          objectId: r.id,
          slot: slot,
          file: file,
          at: at,
        );
        final attached = traceLayer.findFirstByKindSlot(
          r.id,
          TraceKind.text,
          slot,
        );
        if (attached != null && !state.traces.containsKey(attached.id)) {
          state.traces[attached.id] = PlanTrace(
            id: attached.id,
            kind: 'text',
            slot: slot,
            parentRoutineId: r.id,
          );
        }
      case 'geo':
        final lat = 55.0 + rng.nextInt(1000) / 10000;
        final lon = 37.0 + rng.nextInt(1000) / 10000;
        final acc = 5.0 + rng.nextInt(100) / 10;
        final file = TraceFile(
          kind: MediaKind.geo,
          path: '',
          name: 'geo_${_genHex(3)}',
          lat: lat,
          lon: lon,
          acc: acc,
        );
        await traceLayer.attachFile(
          journal,
          objectId: r.id,
          slot: slot,
          file: file,
          at: at,
        );
        final attached = traceLayer.findFirstByKindSlot(
          r.id,
          TraceKind.text,
          slot,
        );
        if (attached != null && !state.traces.containsKey(attached.id)) {
          state.traces[attached.id] = PlanTrace(
            id: attached.id,
            kind: 'text',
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
    try {
      await traceLayer.updateText(journal, t.id, text, at: at);
      t.hasText = true;
    } catch (_) {}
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
        TraceItem(text: texts[i], done: rng.nextDouble() < 0.95),
    ];
    try {
      await traceLayer.updateItems(journal, t.id, items, at: at);
    } catch (_) {}
  }

  /// Marks a trace deleted.
  Future<void> _deleteTrace(int at) async {
    final t = _pickFrom(state.traces.values.toList());
    if (t == null) return;
    try {
      await traceLayer.remove(journal, t.id, at: at);
      state.traces.remove(t.id);
    } catch (_) {}
  }

  /// Attaches a trace to an additional leaf.
  Future<void> _attachTraceField(int at) async {
    final traces = state.traces.values.toList();
    final leaves = state.leafFields.toList();
    if (traces.isEmpty || leaves.isEmpty) return;
    final t = _pickFrom(traces)!;
    final leafId = _pickFrom(leaves)!;
    try {
      await traceLayer.attachToField(journal, t.id, leafId, at: at);
    } catch (_) {}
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
    try {
      await routineLayer.startBlock(journal, r.id, kind, at: at);
      r.runningBlockKind = kind;
    } catch (_) {}
  }

  /// Pauses the running block of a random routine.
  Future<void> _pauseBlock(int at) async {
    final candidates = state.routines.values
        .where((r) => r.runningBlockKind != null)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final kind = r.runningBlockKind!;
    try {
      await routineLayer.pauseBlock(journal, r.id, kind, at: at);
      r.runningBlockKind = null;
    } catch (_) {}
  }

  /// Completes a random unfinished routine.
  Future<void> _completeRoutine(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    try {
      await routineLayer.setCompleted(journal, r.id, true, at: at);
      r.completed = true;
      r.runningBlockKind = null;
    } catch (_) {}
  }

  /// Reopens a random completed routine.
  Future<void> _reopenRoutine(int at) async {
    final candidates = state.routines.values.where((r) => r.completed).toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    try {
      await routineLayer.setCompleted(journal, r.id, false, at: at);
      r.completed = false;
    } catch (_) {}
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
    final schedAt = at + 86400 * (1 + rng.nextInt(7));
    try {
      await routineLayer.setSchedule(journal, r.id, schedAt, journalAt: at);
      r.scheduledAt = schedAt;
    } catch (_) {}
  }

  /// Schedules a routine into the recent past, producing an overdue state.
  Future<void> _schedulePast(int at) async {
    final candidates = state.routines.values
        .where((r) => !r.completed && r.scheduledAt == null)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final schedAt = at - 3600 - rng.nextInt(86400);
    try {
      await routineLayer.setSchedule(journal, r.id, schedAt, journalAt: at);
      r.scheduledAt = schedAt;
    } catch (_) {}
  }

  /// Sets a notice on a routine that already has a schedule.
  Future<void> _setNotice(int at) async {
    final candidates = state.routines.values
        .where((r) => r.scheduledAt != null && !r.noticeSet)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final seconds = 600 * (1 + rng.nextInt(6));
    try {
      await routineLayer.setNotice(journal, r.id, seconds, at: at);
      r.noticeSet = true;
    } catch (_) {}
  }

  /// Clears a notice from a routine that has one.
  Future<void> _clearNotice(int at) async {
    final candidates = state.routines.values.where((r) => r.noticeSet).toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    try {
      await routineLayer.clearNotice(journal, r.id, at: at);
      r.noticeSet = false;
    } catch (_) {}
  }

  // -- Edit actions. -----------------------------------------------------

  /// Overwrites a block's elapsed time on a random routine.
  Future<void> _editBlockTime(int at) async {
    final candidates = state.routines.values.toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final kind = _pickBlockKind();
    final seconds = rng.nextInt(3600);
    try {
      await routineLayer.setBlockTime(
        journal,
        r.id,
        kind,
        seconds,
        timeEdited: true,
        at: at,
      );
    } catch (_) {}
  }

  /// Overwrites a routine's scheduled time, keeping the notice in place.
  Future<void> _editSchedule(int at) async {
    final candidates = state.routines.values
        .where((r) => r.scheduledAt != null)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final schedAt = at + 86400 * (1 + rng.nextInt(7));
    try {
      await routineLayer.setSchedule(journal, r.id, schedAt, journalAt: at);
      r.scheduledAt = schedAt;
    } catch (_) {}
  }

  /// Overwrites a notice's lead time.
  Future<void> _editNotice(int at) async {
    final candidates = state.routines.values
        .where((r) => r.scheduledAt != null && r.noticeSet)
        .toList();
    final r = _pickFrom(candidates);
    if (r == null) return;
    final seconds = 600 * (1 + rng.nextInt(6));
    try {
      await routineLayer.setNotice(journal, r.id, seconds, at: at);
    } catch (_) {}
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
    try {
      await traceLayer.updateText(journal, t.id, updated, at: at);
    } catch (_) {}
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
        TraceItem(text: texts[i], done: rng.nextDouble() < 0.95),
    ];
    try {
      await traceLayer.updateItems(journal, t.id, items, at: at);
    } catch (_) {}
  }

  // -- Operational actions. ----------------------------------------------

  /// Applies one month of series history through OperationalLayer, which
  /// writes both the persisted series and a journal row. The month is
  /// drawn from the current cursor time, so the series lands where the
  /// cursor stands.
  Future<void> _applySeriesMonth(int at) async {
    final dt = DateTime.fromMillisecondsSinceEpoch(at * 1000, isUtc: true);
    final days = <int, int>{};
    for (var d = 1; d <= 28; d++) {
      if (rng.nextInt(4) == 0) continue;
      days[d] = rng.nextInt(86400);
    }
    if (days.isEmpty) return;
    try {
      // Write the journal row directly and await it. OperationalLayer's
      // applySeriesMonth fires _logSeriesMonth without awaiting, which
      // leaves a pending future that can run after the fixture has been
      // disposed; doing the write here keeps the plan synchronous.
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
      // The series projection schedules its own save but does not await
      // it; flush here so nothing survives past the plan.
      final s = settings.series['bort'];
      if (s != null) await s.saveNow();
      state.seriesApplied = true;
    } catch (_) {}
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

  /// Picks a routine archetype. Distribution matches argen: 60/20/10/5/5.
  String _pickArchetype() {
    final r = rng.nextDouble();
    if (r < 0.60) return 'normal';
    if (r < 0.80) return 'abandoned';
    if (r < 0.90) return 'scheduled';
    if (r < 0.95) return 'deleted';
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

  /// Picks a note length tier. Short and medium dominate; long notes are
  /// rare on purpose, since a journal that is all long prose reads worse
  /// than a mixed one.
  NoteLength _pickNoteLength() {
    final r = rng.nextDouble();
    if (r < 0.55) return NoteLength.short;
    if (r < 0.90) return NoteLength.medium;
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
        _remainingTraces[e.key] = e.value - 1;
        return e.key;
      }
      roll -= e.value;
    }
    _remainingTraces['text'] = (_remainingTraces['text'] ?? 1) - 1;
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
