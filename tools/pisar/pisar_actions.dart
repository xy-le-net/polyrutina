// tools/pisar/pisar_actions.dart
// Action table for pisar: every action kind, its weight, and the predicate
// that decides whether it is currently applicable.
//
// The table is deliberately a pure function over PisarPlanState: the plan
// snapshot carries just enough (field nodes, routines, traces) to evaluate
// preconditions without touching application layers. The executor that
// calls the layers lives in pisar_plan.dart, so this file remains testable
// in isolation.
//
// Weights are calibrated so that routines live long enough to accumulate
// several traces: createTrace dominates completeRoutine, and edits are
// frequent enough that traces do not stay untouched.

import 'dart:math';

/// Every action pisar can perform at a cursor moment.
///
/// The list mirrors the plan's action groups: structural (create/rename/
/// attach/detach/delete entities), temporal (blocks, completion, schedule,
/// notices), and edits (time, text, checklist, schedule, notice). Each
/// kind has exactly one executor branch in pisar_plan.dart.
enum PisarActionKind {
  // Structural: fields.
  createField,
  renameField,
  attachField,
  detachField,
  deleteField,
  // Structural: routines.
  createRoutine,
  renameRoutine,
  duplicateRoutine,
  deleteRoutine,
  attachRoutineField,
  detachRoutineField,
  // Structural: traces.
  createTrace,
  updateTraceText,
  updateTraceItems,
  deleteTrace,
  attachTraceField,
  // Temporal: routine blocks.
  startBlock,
  pauseBlock,
  // Temporal: routine lifecycle.
  completeRoutine,
  reopenRoutine,
  scheduleFuture,
  schedulePast,
  setNotice,
  clearNotice,
  // Edits.
  editBlockTime,
  editSchedule,
  editNotice,
  editText,
  editChecklist,
  // Operational.
  applySeriesMonth,
}

/// One routine as the plan sees it. Only the fields preconditions and
/// effects need are carried; everything else lives in RoutineLayer and is
/// read by the executor.
class PlanRoutine {
  PlanRoutine({
    required this.id,
    required this.archetype,
    required this.completed,
    required this.fieldParents,
    this.scheduledAt,
    this.runningBlockKind,
    this.noticeSet = false,
  });

  final int id;
  final String archetype;
  bool completed;
  List<int> fieldParents;
  int? scheduledAt;
  String? runningBlockKind;
  bool noticeSet;
}

/// One trace as the plan sees it. Text and checklist traces share this
/// shape; the executor reads kind to decide which update applies.
class PlanTrace {
  PlanTrace({
    required this.id,
    required this.kind,
    required this.slot,
    required this.parentRoutineId,
    this.hasText = false,
  });

  final int id;
  final String kind;
  final String slot;
  final int parentRoutineId;
  bool hasText;
}

/// Snapshot of everything the table and the executor track. The snapshot
/// is the single source of truth for the plan; it is built up by the
/// executor as actions succeed, and each action kind updates it in place.
class PisarPlanState {
  PisarPlanState();

  /// Root field nodes, in creation order.
  final List<int> rootFields = [];

  /// Branch nodes with their depth and parent. Used for depth-capped
  /// attachment and detach preconditions.
  final Map<int, int> fieldDepth = {};
  final Map<int, int> fieldParent = {};

  /// Leaf nodes: branches with no children. Recomputed lazily whenever a
  /// new branch is attached; kept as a set of ids.
  final Set<int> leafFields = {};

  /// All routines, by id. Completed and abandoned routines stay here; the
  /// executor filters by state when choosing a target.
  final Map<int, PlanRoutine> routines = {};

  /// All traces, by id.
  final Map<int, PlanTrace> traces = {};

  /// True once at least one monthly series row has been applied.
  bool seriesApplied = false;

  /// Tracks how many times each action failed during the run. Used by the
  /// generator to surface silent layer errors in golden.json and report.md.
  final Map<PisarActionKind, int> actionFailures = {};
}

/// One row of the action table: a kind, its weight, and the predicate that
/// decides whether it is currently applicable. Weight is a relative
/// number; the picker renormalizes across applicable kinds, so a sum
/// below one is not a problem.
class PisarActionSpec {
  const PisarActionSpec({
    required this.kind,
    required this.weight,
    required this.applicable,
  });

  final PisarActionKind kind;
  final double weight;
  final bool Function(PisarPlanState state) applicable;
}

/// The action table. Weights are drawn from the plan and grouped so the
/// relative balance is readable: temporal actions dominate (a routine's
/// life is mostly start/pause/complete), structural actions are rare,
/// edits trail both. Renormalization makes the absolute scale irrelevant;
/// weights only matter relative to each other within the same call.
class PisarActionTable {
  const PisarActionTable._();

  /// All known actions, with their weights and preconditions. A kind whose
  /// precondition is not met is simply skipped; if none is applicable,
  /// [pick] returns null and the caller moves to the next cursor moment.
  static final List<PisarActionSpec> actions = [
    // -- Structural: fields. --------------------------------------------
    PisarActionSpec(
      kind: PisarActionKind.createField,
      weight: 0.20,
      applicable: (s) => s.rootFields.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.renameField,
      weight: 0.10,
      applicable: (s) => s.fieldDepth.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.attachField,
      weight: 0.10,
      applicable: (s) => s.fieldDepth.length >= 2,
    ),
    PisarActionSpec(
      kind: PisarActionKind.detachField,
      weight: 0.10,
      applicable: (s) => s.fieldDepth.isNotEmpty && s.fieldParent.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.deleteField,
      weight: 0.05,
      applicable: (s) => s.leafFields.length > 1,
    ),
    // -- Structural: routines. ------------------------------------------
    PisarActionSpec(
      kind: PisarActionKind.createRoutine,
      weight: 0.30,
      applicable: (s) => s.leafFields.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.renameRoutine,
      weight: 0.15,
      applicable: (s) => s.routines.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.duplicateRoutine,
      weight: 0.10,
      applicable: (s) => s.routines.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.deleteRoutine,
      weight: 0.10,
      applicable: (s) => s.routines.values.any((r) => !r.completed),
    ),
    PisarActionSpec(
      kind: PisarActionKind.attachRoutineField,
      weight: 0.10,
      applicable: (s) => s.routines.isNotEmpty && s.leafFields.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.detachRoutineField,
      weight: 0.05,
      applicable: (s) =>
          s.routines.values.any((r) => r.fieldParents.length > 1),
    ),
    // -- Structural: traces. --------------------------------------------
    //
    // Creating traces must outweigh completing routines, otherwise each
    // routine finishes before it can accumulate a history. The weight
    // below is calibrated so that roughly half a dozen traces land per
    // routine on average.
    PisarActionSpec(
      kind: PisarActionKind.createTrace,
      weight: 2.50,
      applicable: (s) => s.routines.values.any((r) => !r.completed),
    ),
    PisarActionSpec(
      kind: PisarActionKind.updateTraceText,
      weight: 0.30,
      applicable: (s) =>
          s.traces.values.any((t) => t.kind == 'text' && t.hasText),
    ),
    PisarActionSpec(
      kind: PisarActionKind.updateTraceItems,
      weight: 0.30,
      applicable: (s) => s.traces.values.any((t) => t.kind == 'checklist'),
    ),
    PisarActionSpec(
      kind: PisarActionKind.deleteTrace,
      weight: 0.05,
      applicable: (s) => s.traces.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.attachTraceField,
      weight: 0.05,
      applicable: (s) => s.traces.isNotEmpty && s.leafFields.isNotEmpty,
    ),
    // -- Temporal: routine blocks. --------------------------------------
    PisarActionSpec(
      kind: PisarActionKind.startBlock,
      weight: 0.60,
      applicable: (s) => s.routines.values.any(
        (r) => !r.completed && r.runningBlockKind == null,
      ),
    ),
    PisarActionSpec(
      kind: PisarActionKind.pauseBlock,
      weight: 0.30,
      applicable: (s) =>
          s.routines.values.any((r) => r.runningBlockKind != null),
    ),
    // -- Temporal: routine lifecycle. -----------------------------------
    //
    // Completion is the terminal act; keeping it near one means routines
    // complete at a healthy rate without starving trace accumulation.
    PisarActionSpec(
      kind: PisarActionKind.completeRoutine,
      weight: 1.00,
      applicable: (s) => s.routines.values.any((r) => !r.completed),
    ),
    PisarActionSpec(
      kind: PisarActionKind.reopenRoutine,
      weight: 0.10,
      applicable: (s) => s.routines.values.any((r) => r.completed),
    ),
    PisarActionSpec(
      kind: PisarActionKind.scheduleFuture,
      weight: 0.60,
      applicable: (s) => s.routines.values.any(
        (r) =>
            !r.completed && r.scheduledAt == null && r.runningBlockKind == null,
      ),
    ),
    PisarActionSpec(
      kind: PisarActionKind.schedulePast,
      weight: 0.05,
      applicable: (s) =>
          s.routines.values.any((r) => !r.completed && r.scheduledAt == null),
    ),
    PisarActionSpec(
      kind: PisarActionKind.setNotice,
      weight: 0.10,
      applicable: (s) =>
          s.routines.values.any((r) => r.scheduledAt != null && !r.noticeSet),
    ),
    PisarActionSpec(
      kind: PisarActionKind.clearNotice,
      weight: 0.02,
      applicable: (s) => s.routines.values.any((r) => r.noticeSet),
    ),
    // -- Edits. ----------------------------------------------------------
    PisarActionSpec(
      kind: PisarActionKind.editBlockTime,
      weight: 0.50,
      applicable: (s) => s.routines.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.editSchedule,
      weight: 0.15,
      applicable: (s) => s.routines.values.any((r) => r.scheduledAt != null),
    ),
    PisarActionSpec(
      kind: PisarActionKind.editNotice,
      weight: 0.05,
      applicable: (s) =>
          s.routines.values.any((r) => r.scheduledAt != null && r.noticeSet),
    ),
    PisarActionSpec(
      kind: PisarActionKind.editText,
      weight: 0.30,
      applicable: (s) =>
          s.traces.values.any((t) => t.kind == 'text' && t.hasText),
    ),
    PisarActionSpec(
      kind: PisarActionKind.editChecklist,
      weight: 0.30,
      applicable: (s) => s.traces.values.any((t) => t.kind == 'checklist'),
    ),
    // -- Operational. ---------------------------------------------------
    PisarActionSpec(
      kind: PisarActionKind.applySeriesMonth,
      weight: 0.05,
      applicable: (s) => s.routines.isNotEmpty,
    ),
  ];

  /// Weighted random pick among currently applicable actions. Returns
  /// null when nothing is applicable, which the executor treats as a
  /// signal to skip the moment and step the cursor forward. The pick uses
  /// [rng.nextDouble] times the total weight, so the same seed and the
  /// same snapshot always produce the same choice.
  static PisarActionKind? pick(Random rng, PisarPlanState state) {
    var total = 0.0;
    for (final spec in actions) {
      if (spec.weight > 0 && spec.applicable(state)) total += spec.weight;
    }
    if (total <= 0) return null;
    var roll = rng.nextDouble() * total;
    for (final spec in actions) {
      if (spec.weight <= 0 || !spec.applicable(state)) continue;
      roll -= spec.weight;
      if (roll <= 0) return spec.kind;
    }
    // Numerical drift: fall back to the last applicable kind.
    for (final spec in actions.reversed) {
      if (spec.weight > 0 && spec.applicable(state)) return spec.kind;
    }
    return null;
  }

  /// Returns the spec for a kind. Used by the executor to reach the
  /// weight when it wants to report which actions were considered.
  static PisarActionSpec byKind(PisarActionKind kind) =>
      actions.firstWhere((s) => s.kind == kind);

  /// Returns the list of kinds currently applicable. Useful for tests and
  /// diagnostics; the picker does not use it directly.
  static List<PisarActionKind> applicableKinds(PisarPlanState state) => [
    for (final spec in actions)
      if (spec.weight > 0 && spec.applicable(state)) spec.kind,
  ];
}

/// Free helper: the plan's temporal actions include both "complete" and
/// "start", and the caller benefits from knowing whether at least one
/// routine is mid-flight. The executor uses this to decide whether to
/// pause running blocks at a shift boundary.
bool hasRunningRoutine(PisarPlanState state) =>
    state.routines.values.any((r) => r.runningBlockKind != null);
