// tools/nightscribe/nightscribe_actions.dart
// Action table: every action kind with a base weight read from
// NightscribeConfig.weights and an adaptive multiplier driven by
// NightscribePlanState and the adaptive coefficients from
// NightscribeConfig. All tuning lives in NightscribeConfig; this file
// no longer carries per-kind literals.
//
// Weights are relative and renormalised across applicable kinds at each
// cursor step. Physically impossible kinds (close a portal that does
// not exist, pause a block that is not running) return zero; every
// other kind keeps a floor driven by the grow/shrink coefficients in
// config, so editing, supplementing, and planning always remain
// possible.
//
// Checklists are item-level: createChecklist seeds a list (1–3 items
// with a group roll), addChecklistItem adds one or a small group to an
// existing list, markChecklistItem ticks one or a small group, and
// updateChecklistItems remains as a rare batch fallback. The group and
// next-step probabilities live in the config.
//
// `pulseBort` is not in the table: it is a silent activity marker the
// executor calls alongside any other action that touched the app.

import 'dart:math';

import 'package:polyrutina/features/routines/domain/routine.dart';

import 'nightscribe_config.dart';
import 'nightscribe_vocab.dart';

// ================================================================
// Action kinds and plan-state projections
// ================================================================

/// Action kind identifiers; kept as strings so reports and golden files
/// stay readable and so the weights map in NightscribeConfig can be
/// keyed by the same names.
class ActionKind {
  static const String createFieldNode = 'createFieldNode';
  static const String renameFieldNode = 'renameFieldNode';
  static const String attachNode = 'attachNode';
  static const String detachNode = 'detachNode';
  static const String deleteNode = 'deleteNode';

  static const String createRoutine = 'createRoutine';
  static const String renameRoutine = 'renameRoutine';
  static const String deleteRoutine = 'deleteRoutine';
  static const String duplicateRoutine = 'duplicateRoutine';
  static const String completeRoutine = 'completeRoutine';
  static const String reopenRoutine = 'reopenRoutine';

  static const String scheduleRoutine = 'scheduleRoutine';
  static const String scheduleNightCall = 'scheduleNightCall';
  static const String clearSchedule = 'clearSchedule';
  static const String setNotice = 'setNotice';
  static const String clearNotice = 'clearNotice';
  static const String flagUrgent = 'flagUrgent';
  static const String flagImportant = 'flagImportant';
  static const String flagEmergency = 'flagEmergency';
  static const String flagComplex = 'flagComplex';

  static const String startBlock = 'startBlock';
  static const String pauseBlock = 'pauseBlock';
  static const String setBlockTime = 'setBlockTime';
  static const String toggleBlockMutex = 'toggleBlockMutex';

  static const String writeTextTrace = 'writeTextTrace';
  static const String createChecklist = 'createChecklist';
  static const String addChecklistItem = 'addChecklistItem';
  static const String markChecklistItem = 'markChecklistItem';
  static const String updateChecklistItems = 'updateChecklistItems';
  static const String attachPhoto = 'attachPhoto';
  static const String attachAudio = 'attachAudio';
  static const String attachVideo = 'attachVideo';
  static const String attachGeo = 'attachGeo';
  static const String attachFile = 'attachFile';
  static const String removeTrace = 'removeTrace';

  static const String startShift = 'startShift';
  static const String stopShift = 'stopShift';

  static const String verifyLicense = 'verifyLicense';
  static const String openPortal = 'openPortal';
  static const String closePortal = 'closePortal';
  static const String nightCall = 'nightCall';
  static const String respondToCall = 'respondToCall';
  static const String spawnOther = 'spawnOther';
  static const String negotiateOther = 'negotiateOther';
  static const String apprehendOther = 'apprehendOther';
  static const String writeObservation = 'writeObservation';
  static const String writeReport = 'writeReport';

  static const List<String> all = [
    createFieldNode,
    renameFieldNode,
    attachNode,
    detachNode,
    deleteNode,
    createRoutine,
    renameRoutine,
    deleteRoutine,
    duplicateRoutine,
    completeRoutine,
    reopenRoutine,
    scheduleRoutine,
    scheduleNightCall,
    clearSchedule,
    setNotice,
    clearNotice,
    flagUrgent,
    flagImportant,
    flagEmergency,
    flagComplex,
    startBlock,
    pauseBlock,
    setBlockTime,
    toggleBlockMutex,
    writeTextTrace,
    createChecklist,
    addChecklistItem,
    markChecklistItem,
    updateChecklistItems,
    attachPhoto,
    attachAudio,
    attachVideo,
    attachGeo,
    attachFile,
    removeTrace,
    startShift,
    stopShift,
    verifyLicense,
    openPortal,
    closePortal,
    nightCall,
    respondToCall,
    spawnOther,
    negotiateOther,
    apprehendOther,
    writeObservation,
    writeReport,
  ];
}

/// Minimal projection of one routine the predicates read.
class PlanRoutine {
  int id;
  String name;
  String lastBlockKind;
  bool running;
  bool hasTraces;
  bool hasScheduled;
  bool hasNotice;
  bool completed;
  int flags;

  /// Scheduled time in unix seconds, or null when not scheduled. The
  /// completion picker uses it to weight routines by how near or far
  /// their deadline sits.
  int? scheduledAt;

  PlanRoutine({
    required this.id,
    required this.name,
    this.lastBlockKind = '',
    this.running = false,
    this.hasTraces = false,
    this.hasScheduled = false,
    this.hasNotice = false,
    this.completed = false,
    this.flags = 0,
    this.scheduledAt,
  });
}

/// Minimal projection of one trace.
class PlanTrace {
  final int id;
  final int routineId;
  final String kind;
  final String slot;
  int openItems;

  PlanTrace({
    required this.id,
    required this.routineId,
    required this.kind,
    required this.slot,
    this.openItems = 0,
  });
}

/// One active plot thread bound to a routine and to an Other.
class PlanThread {
  final PlotThread thread;
  int nextBeat;
  int routineId;
  final String otherKind;
  final String otherName;

  PlanThread({
    required this.thread,
    required this.routineId,
    required this.otherKind,
    required this.otherName,
    this.nextBeat = 0,
  });

  bool get done => nextBeat >= thread.beats.length;
  String get nextBeatKind => done ? '' : thread.beats[nextBeat];
}

/// Snapshot of the plan the predicates read.
class NightscribePlanState {
  final int targetFields;
  final int targetBranches;
  final int targetDepth;
  final int targetRoutines;
  final int targetTraces;
  final int targetPhoto;
  final int targetAudio;
  final int targetVideo;
  final int targetGeo;
  final int targetFile;
  final int targetOthers;
  final int targetThreads;

  int fields = 0;
  int branches = 0;

  /// Live routines indexed by id for O(1) lookup.
  final Map<int, PlanRoutine> routines = {};
  final Map<int, PlanTrace> traces = {};
  final List<PlanThread> threads = [];
  final List<({String kind, String name})> others = [];

  int mediaPhotos = 0;
  int mediaAudios = 0;
  int mediaVideos = 0;
  int mediaGeos = 0;
  int mediaFiles = 0;

  bool portalOpen = false;
  int portalAgeSteps = 0;
  bool callActive = false;
  String shiftPhase = 'off';

  /// Cumulative facts per category, never cleared by a report.
  int totalPortals = 0;
  int totalLicenses = 0;
  int totalApprehensions = 0;

  NightscribePlanState({
    required this.targetFields,
    required this.targetBranches,
    required this.targetDepth,
    required this.targetRoutines,
    required this.targetTraces,
    required this.targetPhoto,
    required this.targetAudio,
    required this.targetVideo,
    required this.targetGeo,
    required this.targetFile,
    required this.targetOthers,
    required this.targetThreads,
  });

  int get runningCount => routines.values.where((r) => r.running).length;
  int get openCount => routines.values.where((r) => !r.completed).length;
  int get completedCount => routines.values.where((r) => r.completed).length;
  int get scheduledCount => routines.values.where((r) => r.hasScheduled).length;
  int get noticeCount => routines.values.where((r) => r.hasNotice).length;
  int get traceCount => traces.length;
  int get openChecklistItems =>
      traces.values.fold(0, (s, t) => s + t.openItems);

  /// True if any checklist trace exists (open or fully marked).
  bool get hasChecklist => traces.values.any((t) => t.kind == 'checklist');

  /// True if any routine is currently in the work block.
  bool get anyInWork => routines.values.any(
    (r) => r.running && r.lastBlockKind == RoutineBlock.work,
  );
}

// ================================================================
// Action table
// ================================================================

/// One row of the action table.
class NightscribeActionSpec {
  final String kind;
  final double base;
  final double Function(NightscribePlanState state) adaptive;

  const NightscribeActionSpec({
    required this.kind,
    required this.base,
    required this.adaptive,
  });

  double weight(NightscribePlanState s, double hourMult) =>
      base * adaptive(s) * hourMult;
}

/// Action table and picker. Built once per plan from a NightscribeConfig.
class NightscribeActionTable {
  final List<NightscribeActionSpec> specs;
  final NightscribeConfig config;

  NightscribeActionTable._(this.specs, this.config);

  /// The default table. Base weights come from `config.weights`; the
  /// adaptive coefficients come from the config's grow/shrink/thread/
  /// observation/portal/cap fields.
  factory NightscribeActionTable.standard(NightscribeConfig config) {
    final w = config.weights;
    double base(String kind) => w[kind] ?? 0.0;

    // grow(current, target) with a floor; returns 1.0 when the target
    // is non-positive (nothing to shrink against).
    double grow(int current, int target, {double? floor}) {
      if (target <= 0) return 1.0;
      return max(floor ?? config.growFloor, (target - current) / target);
    }

    // Tighter floor for field and branch kinds.
    double growTight(int current, int target) =>
        grow(current, target, floor: config.growFloorTight);

    // shrink(current, target) floored below and capped above.
    double shrink(int current, int target) {
      if (target <= 0) return 1.0;
      return min(config.shrinkCeil, max(config.shrinkFloor, current / target));
    }

    // Doubling when an active thread's next beat matches the kind.
    double threadMult(NightscribePlanState s, String kind) {
      for (final t in s.threads) {
        if (t.nextBeatKind == kind) return config.threadMult;
      }
      return 1.0;
    }

    // writeObservation: boosted on a thread beat, decayed outside work
    // and outside a thread, otherwise neutral.
    double writeObsMult(NightscribePlanState s) {
      for (final t in s.threads) {
        if (t.nextBeatKind == ActionKind.writeObservation) {
          return config.writeObsMult;
        }
      }
      if (!s.anyInWork) return config.writeObsDecay;
      return 1.0;
    }

    return NightscribeActionTable._(<NightscribeActionSpec>[
      // Block 1 — structural.
      NightscribeActionSpec(
        kind: ActionKind.createFieldNode,
        base: base(ActionKind.createFieldNode),
        adaptive: (s) => growTight(s.fields, s.targetFields),
      ),
      NightscribeActionSpec(
        kind: ActionKind.renameFieldNode,
        base: base(ActionKind.renameFieldNode),
        adaptive: (s) => shrink(s.fields, s.targetFields),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachNode,
        base: base(ActionKind.attachNode),
        adaptive: (s) => growTight(s.branches, s.targetBranches),
      ),
      NightscribeActionSpec(
        kind: ActionKind.detachNode,
        base: base(ActionKind.detachNode),
        adaptive: (s) => shrink(s.branches, s.targetBranches),
      ),
      NightscribeActionSpec(
        kind: ActionKind.deleteNode,
        base: base(ActionKind.deleteNode),
        adaptive: (s) => shrink(s.fields, s.targetFields) * 0.5,
      ),

      // Block 2 — routine.
      NightscribeActionSpec(
        kind: ActionKind.createRoutine,
        base: base(ActionKind.createRoutine),
        adaptive: (s) => grow(s.routines.length, s.targetRoutines),
      ),
      NightscribeActionSpec(
        kind: ActionKind.renameRoutine,
        base: base(ActionKind.renameRoutine),
        adaptive: (s) => shrink(s.routines.length, s.targetRoutines),
      ),
      NightscribeActionSpec(
        kind: ActionKind.deleteRoutine,
        base: base(ActionKind.deleteRoutine),
        adaptive: (s) => shrink(s.routines.length, s.targetRoutines) * 0.3,
      ),
      NightscribeActionSpec(
        kind: ActionKind.duplicateRoutine,
        base: base(ActionKind.duplicateRoutine),
        adaptive: (s) => shrink(s.completedCount, s.targetRoutines),
      ),
      NightscribeActionSpec(
        kind: ActionKind.completeRoutine,
        base: base(ActionKind.completeRoutine),
        adaptive: (s) => min(3.0, s.openCount.toDouble() / 2.0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.reopenRoutine,
        base: base(ActionKind.reopenRoutine),
        adaptive: (s) => shrink(s.completedCount, s.targetRoutines),
      ),

      // Block 3 — schedule and flags.
      NightscribeActionSpec(
        kind: ActionKind.scheduleRoutine,
        base: base(ActionKind.scheduleRoutine),
        adaptive: (s) => grow(s.scheduledCount, s.routines.length),
      ),
      NightscribeActionSpec(
        kind: ActionKind.completeRoutine,
        base: base(ActionKind.completeRoutine),
        adaptive: (s) => min(3.0, s.openCount.toDouble() / 2.0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.scheduleNightCall,
        base: base(ActionKind.scheduleNightCall),
        adaptive: (s) => s.callActive ? 0.5 : 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.clearSchedule,
        base: base(ActionKind.clearSchedule),
        adaptive: (s) => shrink(s.scheduledCount, s.routines.length),
      ),
      NightscribeActionSpec(
        kind: ActionKind.setNotice,
        base: base(ActionKind.setNotice),
        adaptive: (s) => grow(s.noticeCount, s.scheduledCount),
      ),
      NightscribeActionSpec(
        kind: ActionKind.clearNotice,
        base: base(ActionKind.clearNotice),
        adaptive: (s) => shrink(s.noticeCount, s.routines.length),
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagUrgent,
        base: base(ActionKind.flagUrgent),
        adaptive: (_) => 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagImportant,
        base: base(ActionKind.flagImportant),
        adaptive: (_) => 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagEmergency,
        base: base(ActionKind.flagEmergency),
        adaptive: (_) => 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagComplex,
        base: base(ActionKind.flagComplex),
        adaptive: (_) => 1.0,
      ),

      // Block 4 — timer.
      NightscribeActionSpec(
        kind: ActionKind.startBlock,
        base: base(ActionKind.startBlock),
        adaptive: (s) => s.routines.isEmpty
            ? 0.0
            : min(
                config.startBlockCap,
                (1.0 - s.runningCount / s.routines.length) *
                    max(1, s.routines.length),
              ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.pauseBlock,
        base: base(ActionKind.pauseBlock),
        adaptive: (s) => s.runningCount == 0 ? 0.0 : s.runningCount * 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.setBlockTime,
        base: base(ActionKind.setBlockTime),
        adaptive: (s) => s.routines.isEmpty ? 0.0 : 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.toggleBlockMutex,
        base: base(ActionKind.toggleBlockMutex),
        adaptive: (s) => s.runningCount > 1 ? 1.0 : 0.5,
      ),

      // Block 5 — traces.
      NightscribeActionSpec(
        kind: ActionKind.writeTextTrace,
        base: base(ActionKind.writeTextTrace),
        adaptive: (s) => threadMult(s, ActionKind.writeTextTrace),
      ),
      NightscribeActionSpec(
        kind: ActionKind.createChecklist,
        base: base(ActionKind.createChecklist),
        adaptive: (s) => s.routines.isEmpty ? 0.0 : 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.addChecklistItem,
        base: base(ActionKind.addChecklistItem),
        adaptive: (s) => s.hasChecklist ? 1.0 : 0.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.markChecklistItem,
        base: base(ActionKind.markChecklistItem),
        adaptive: (s) => s.openChecklistItems == 0 ? 0.0 : 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.updateChecklistItems,
        base: base(ActionKind.updateChecklistItems),
        adaptive: (s) {
          final open = s.openChecklistItems;
          if (open == 0) return 0.0;
          return min(2.0, 1.0 + open * 0.2);
        },
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachPhoto,
        base: base(ActionKind.attachPhoto),
        adaptive: (s) => grow(s.mediaPhotos, s.targetPhoto),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachAudio,
        base: base(ActionKind.attachAudio),
        adaptive: (s) => grow(s.mediaAudios, s.targetAudio),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachVideo,
        base: base(ActionKind.attachVideo),
        adaptive: (s) => grow(s.mediaVideos, s.targetVideo),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachGeo,
        base: base(ActionKind.attachGeo),
        adaptive: (s) => grow(s.mediaGeos, s.targetGeo),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachFile,
        base: base(ActionKind.attachFile),
        adaptive: (s) => grow(s.mediaFiles, s.targetFile),
      ),
      NightscribeActionSpec(
        kind: ActionKind.removeTrace,
        base: base(ActionKind.removeTrace),
        adaptive: (s) => shrink(s.traceCount, s.targetTraces),
      ),

      // Block 6 — shift.
      NightscribeActionSpec(
        kind: ActionKind.startShift,
        base: base(ActionKind.startShift),
        adaptive: (s) => s.shiftPhase == 'off' ? 10.0 : 0.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.stopShift,
        base: base(ActionKind.stopShift),
        adaptive: (s) => s.shiftPhase == 'shift' ? 10.0 : 0.0,
      ),

      // Block 7 — plot.
      NightscribeActionSpec(
        kind: ActionKind.verifyLicense,
        base: base(ActionKind.verifyLicense),
        adaptive: (s) => threadMult(s, ActionKind.verifyLicense),
      ),
      NightscribeActionSpec(
        kind: ActionKind.openPortal,
        base: base(ActionKind.openPortal),
        adaptive: (s) =>
            s.portalOpen ? 0.0 : threadMult(s, ActionKind.openPortal),
      ),
      NightscribeActionSpec(
        kind: ActionKind.closePortal,
        base: base(ActionKind.closePortal),
        adaptive: (s) => s.portalOpen
            ? 1.0 + s.portalAgeSteps * config.closePortalGrowth
            : 0.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.nightCall,
        base: base(ActionKind.nightCall),
        adaptive: (s) =>
            s.callActive ? 0.5 : threadMult(s, ActionKind.nightCall),
      ),
      NightscribeActionSpec(
        kind: ActionKind.respondToCall,
        base: base(ActionKind.respondToCall),
        adaptive: (s) => s.callActive ? 1.5 : 0.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.spawnOther,
        base: base(ActionKind.spawnOther),
        adaptive: (s) =>
            grow(s.others.length, s.targetOthers) *
            threadMult(s, ActionKind.spawnOther),
      ),
      NightscribeActionSpec(
        kind: ActionKind.negotiateOther,
        base: base(ActionKind.negotiateOther),
        adaptive: (s) =>
            s.others.isEmpty ? 0.0 : threadMult(s, ActionKind.negotiateOther),
      ),
      NightscribeActionSpec(
        kind: ActionKind.apprehendOther,
        base: base(ActionKind.apprehendOther),
        adaptive: (s) =>
            s.others.isEmpty ? 0.0 : threadMult(s, ActionKind.apprehendOther),
      ),
      NightscribeActionSpec(
        kind: ActionKind.writeObservation,
        base: base(ActionKind.writeObservation),
        adaptive: writeObsMult,
      ),
      NightscribeActionSpec(
        kind: ActionKind.writeReport,
        base: base(ActionKind.writeReport),
        adaptive: (s) => threadMult(s, ActionKind.writeReport),
      ),
    ], config);
  }

  /// Applicable weights for [state] at the given hour multiplier.
  List<({String kind, double weight})> applicable(
    NightscribePlanState state,
    double hourMult,
  ) {
    final out = <({String kind, double weight})>[];
    for (final spec in specs) {
      final w = spec.weight(state, hourMult);
      if (w > 0) out.add((kind: spec.kind, weight: w));
    }
    return out;
  }

  /// Picks one kind with probability proportional to its weight.
  String? pick(Random rng, NightscribePlanState state, double hourMult) {
    final pool = applicable(state, hourMult);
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
}
