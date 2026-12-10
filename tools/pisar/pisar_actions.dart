// tools/pisar/pisar_actions.dart
// Action table for pisar: every action kind, its weight, and the
// predicate that decides whether it is currently applicable.
//
// The table is deliberately a pure function over PisarPlanState: the
// plan snapshot carries just enough (field nodes, routines, traces) to
// evaluate preconditions without touching application layers. The
// executor that calls the layers lives in pisar_plan.dart, so this
// file remains testable in isolation.
//
// Weights are drawn from PisarWeights in pisar_tuning.dart, which
// carries the numeric values together with their rationale. The
// current design makes trace creation the dominant action: the
// journal's body is a growing collection of notes and checklists
// attached to routines. Routine lifecycle and content edits follow at
// a lower cadence, enough to keep a steady population of live
// routines and a visible stream of corrections. Structural and
// operational actions trail at 0.05, present but rare: the field tree
// is seeded once at the start and only adjusted afterwards.
//
// Hard caps (maxRoutines, maxBranchFields, maxSeriesMonths) are
// filled by the plan from the config; a kind whose cap is reached
// becomes inapplicable, so the picker renormalises onto the remaining
// kinds.

import 'dart:math';

import 'pisar_tuning.dart';

/// Every action pisar can perform at a cursor moment.
///
/// The list mirrors the plan's action groups: structural (create/rename/
/// attach/detach/delete entities), temporal (blocks, completion,
/// schedule, notices), and edits (time, text, checklist, schedule,
/// notice). Each kind has exactly one executor branch in
/// pisar_plan.dart.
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
/// effects need are carried; everything else lives in RoutineLayer and
/// is read by the executor.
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

/// Snapshot of everything the table and the executor track. The
/// snapshot is the single source of truth for the plan; it is built up
/// by the executor as actions succeed, and each action kind updates it
/// in place.
///
/// Caps default to "unbounded" so the table can be exercised without a
/// plan; PisarPlan fills them from the config at construction.
class PisarPlanState {
  PisarPlanState();

  /// Root field nodes, in creation order.
  final List<int> rootFields = [];

  /// Branch nodes with their depth and parent. Used for depth-capped
  /// attachment and detach preconditions.
  final Map<int, int> fieldDepth = {};
  final Map<int, int> fieldParent = {};

  /// Leaf nodes: branches with no children. Recomputed lazily whenever
  /// a new branch is attached; kept as a set of ids.
  final Set<int> leafFields = {};

  /// All routines, by id. Completed and abandoned routines stay here;
  /// the executor filters by state when choosing a target.
  final Map<int, PlanRoutine> routines = {};

  /// All traces, by id.
  final Map<int, PlanTrace> traces = {};

  /// Hard caps derived from the config; the picker skips a kind whose
  /// cap is reached. Defaults are effectively infinite so tests that
  /// build a bare state without a plan still see every kind as
  /// applicable.
  int maxRoutines = 1 << 30;
  int maxBranchFields = 1 << 30;
  int maxSeriesMonths = 1 << 30;

  /// Monotonic counters that back the caps above. They count the
  /// number of creations, not the number of live entities, so a delete
  /// followed by a create cannot push the fixture past its declared
  /// shape.
  int branchFieldCount = 0;
  int seriesMonthsApplied = 0;

  /// Tracks how many times each action failed during the run. Used by
  /// the generator to surface silent layer errors in golden.json and
  /// report.md.
  final Map<PisarActionKind, int> actionFailures = {};
}

/// One row of the action table: a kind, its weight, and the predicate
/// that decides whether it is currently applicable. Weight is a
/// relative number; the picker renormalises across applicable kinds,
/// so a sum below one is not a problem.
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

/// The action table. Weights are read from PisarWeights; this file
/// holds only the applicability predicates, so the numeric balance is
/// edited in one place (pisar_tuning.dart) and the structural shape of
/// the table (which kinds exist, what each requires) stays here.
///
/// Renormalisation makes the absolute scale irrelevant; weights only
/// matter relative to each other within the same call.
class PisarActionTable {
  const PisarActionTable._();

  /// All known actions, with their weights and preconditions. A kind
  /// whose precondition is not met is simply skipped; if none is
  /// applicable, [pick] returns null and the caller moves to the next
  /// cursor moment.
  static final List<PisarActionSpec> actions = [
    // -- Structural: fields. ------------------------------------------
    //
    // The tree is seeded once at the start of a run; every field
    // action here is a rare adjustment. All five trail at 0.05.
    PisarActionSpec(
      kind: PisarActionKind.createField,
      weight: PisarWeights.createField,
      applicable: (s) =>
          s.leafFields.isNotEmpty && s.branchFieldCount < s.maxBranchFields,
    ),
    PisarActionSpec(
      kind: PisarActionKind.renameField,
      weight: PisarWeights.renameField,
      applicable: (s) => s.fieldDepth.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.attachField,
      weight: PisarWeights.attachField,
      applicable: (s) => s.fieldDepth.length >= 2,
    ),
    PisarActionSpec(
      kind: PisarActionKind.detachField,
      weight: PisarWeights.detachField,
      applicable: (s) => s.fieldDepth.isNotEmpty && s.fieldParent.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.deleteField,
      weight: PisarWeights.deleteField,
      applicable: (s) => s.leafFields.length > 1,
    ),
    // -- Structural: routines. ----------------------------------------
    PisarActionSpec(
      kind: PisarActionKind.createRoutine,
      weight: PisarWeights.createRoutine,
      applicable: (s) =>
          s.leafFields.isNotEmpty && s.routines.length < s.maxRoutines,
    ),
    PisarActionSpec(
      kind: PisarActionKind.renameRoutine,
      weight: PisarWeights.renameRoutine,
      applicable: (s) => s.routines.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.duplicateRoutine,
      weight: PisarWeights.duplicateRoutine,
      applicable: (s) =>
          s.routines.isNotEmpty && s.routines.length < s.maxRoutines,
    ),
    PisarActionSpec(
      kind: PisarActionKind.deleteRoutine,
      weight: PisarWeights.deleteRoutine,
      applicable: (s) => s.routines.values.any((r) => !r.completed),
    ),
    PisarActionSpec(
      kind: PisarActionKind.attachRoutineField,
      weight: PisarWeights.attachRoutineField,
      applicable: (s) => s.routines.isNotEmpty && s.leafFields.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.detachRoutineField,
      weight: PisarWeights.detachRoutineField,
      applicable: (s) =>
          s.routines.values.any((r) => r.fieldParents.length > 1),
    ),
    // -- Structural: traces. ------------------------------------------
    //
    // Creation dominates the mix; edits and updates follow at lower
    // weights. The two text paths are kept distinct by design: editText
    // appends to a body, updateTraceText rewrites it with a prefix.
    PisarActionSpec(
      kind: PisarActionKind.createTrace,
      weight: PisarWeights.createTrace,
      applicable: (s) => s.routines.values.any((r) => !r.completed),
    ),
    PisarActionSpec(
      kind: PisarActionKind.updateTraceText,
      weight: PisarWeights.updateTraceText,
      applicable: (s) =>
          s.traces.values.any((t) => t.kind == 'text' && t.hasText),
    ),
    PisarActionSpec(
      kind: PisarActionKind.updateTraceItems,
      weight: PisarWeights.updateTraceItems,
      applicable: (s) => s.traces.values.any((t) => t.kind == 'checklist'),
    ),
    PisarActionSpec(
      kind: PisarActionKind.deleteTrace,
      weight: PisarWeights.deleteTrace,
      applicable: (s) => s.traces.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.attachTraceField,
      weight: PisarWeights.attachTraceField,
      applicable: (s) => s.traces.isNotEmpty && s.leafFields.isNotEmpty,
    ),
    // -- Temporal: routine blocks. ------------------------------------
    //
    // A routine's life is mostly start and pause; both kinds stay well
    // above the structural tail.
    PisarActionSpec(
      kind: PisarActionKind.startBlock,
      weight: PisarWeights.startBlock,
      applicable: (s) => s.routines.values.any(
        (r) => !r.completed && r.runningBlockKind == null,
      ),
    ),
    PisarActionSpec(
      kind: PisarActionKind.pauseBlock,
      weight: PisarWeights.pauseBlock,
      applicable: (s) =>
          s.routines.values.any((r) => r.runningBlockKind != null),
    ),
    // -- Temporal: routine lifecycle. ---------------------------------
    //
    // Completion trails creation slightly, so the population drifts
    // toward unfinished over a run but does not starve the trace
    // stream. Reopen, duplicate and delete all sit at 0.05.
    PisarActionSpec(
      kind: PisarActionKind.completeRoutine,
      weight: PisarWeights.completeRoutine,
      applicable: (s) => s.routines.values.any((r) => !r.completed),
    ),
    PisarActionSpec(
      kind: PisarActionKind.reopenRoutine,
      weight: PisarWeights.reopenRoutine,
      applicable: (s) => s.routines.values.any((r) => r.completed),
    ),
    PisarActionSpec(
      kind: PisarActionKind.scheduleFuture,
      weight: PisarWeights.scheduleFuture,
      applicable: (s) => s.routines.values.any(
        (r) =>
            !r.completed && r.scheduledAt == null && r.runningBlockKind == null,
      ),
    ),
    PisarActionSpec(
      kind: PisarActionKind.schedulePast,
      weight: PisarWeights.schedulePast,
      applicable: (s) =>
          s.routines.values.any((r) => !r.completed && r.scheduledAt == null),
    ),
    PisarActionSpec(
      kind: PisarActionKind.setNotice,
      weight: PisarWeights.setNotice,
      applicable: (s) =>
          s.routines.values.any((r) => r.scheduledAt != null && !r.noticeSet),
    ),
    PisarActionSpec(
      kind: PisarActionKind.clearNotice,
      weight: PisarWeights.clearNotice,
      applicable: (s) => s.routines.values.any((r) => r.noticeSet),
    ),
    // -- Edits. --------------------------------------------------------
    //
    // Overwrite actions on an existing routine. Each is a distinct
    // journal operation from its corresponding set action by intent,
    // not by effect.
    PisarActionSpec(
      kind: PisarActionKind.editBlockTime,
      weight: PisarWeights.editBlockTime,
      applicable: (s) => s.routines.isNotEmpty,
    ),
    PisarActionSpec(
      kind: PisarActionKind.editSchedule,
      weight: PisarWeights.editSchedule,
      applicable: (s) => s.routines.values.any((r) => r.scheduledAt != null),
    ),
    PisarActionSpec(
      kind: PisarActionKind.editNotice,
      weight: PisarWeights.editNotice,
      applicable: (s) =>
          s.routines.values.any((r) => r.scheduledAt != null && r.noticeSet),
    ),
    PisarActionSpec(
      kind: PisarActionKind.editText,
      weight: PisarWeights.editText,
      applicable: (s) =>
          s.traces.values.any((t) => t.kind == 'text' && t.hasText),
    ),
    PisarActionSpec(
      kind: PisarActionKind.editChecklist,
      weight: PisarWeights.editChecklist,
      applicable: (s) => s.traces.values.any((t) => t.kind == 'checklist'),
    ),
    // -- Operational. --------------------------------------------------
    PisarActionSpec(
      kind: PisarActionKind.applySeriesMonth,
      weight: PisarWeights.applySeriesMonth,
      applicable: (s) =>
          s.routines.isNotEmpty && s.seriesMonthsApplied < s.maxSeriesMonths,
    ),
  ];

  /// Weighted random pick among currently applicable actions. Returns
  /// null when nothing is applicable, which the executor treats as a
  /// signal to skip the moment and step the cursor forward. The pick
  /// uses [rng.nextDouble] times the total weight, so the same seed and
  /// the same snapshot always produce the same choice.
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

  /// Returns the list of kinds currently applicable. Useful for tests
  /// and diagnostics; the picker does not use it directly.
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
