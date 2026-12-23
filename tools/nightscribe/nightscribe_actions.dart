// tools/nightscribe/nightscribe_actions.dart
// Action table: every action kind with a base weight read from
// NightscribeConfig.weights and a hard cap gate driven by
// NightscribePlanState.
//
// There are no grow/shrink multipliers any more: the target is a
// ceiling — once a counter reaches its target the corresponding
// action's weight becomes zero, which keeps the counts from
// overrunning. The adaptive callbacks below are simple gates returning
// 1.0 (allowed) or 0.0 (blocked); the plan adds a small ±20 % random
// variation to the weight ratios at pick time, so the run is not
// perfectly deterministic.
//
// Repeat series replaced the former notice fields: `setRepeat` sets the
// period (and optionally the end date), `clearRepeat` zeroes it;
// `answerTick` acknowledges the last tick (clears overdue), `snoozeTick`
// re-schedules the reminder for the same unanswered tick.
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
  static const String setRepeat = 'setRepeat';
  static const String clearRepeat = 'clearRepeat';
  static const String answerTick = 'answerTick';
  static const String snoozeTick = 'snoozeTick';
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
    setRepeat,
    clearRepeat,
    answerTick,
    snoozeTick,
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
  bool hasRepeat;
  bool overdue;
  bool completed;
  int flags;

  /// Scheduled time in unix seconds, or null when not scheduled.
  int? scheduledAt;

  PlanRoutine({
    required this.id,
    required this.name,
    this.lastBlockKind = '',
    this.running = false,
    this.hasTraces = false,
    this.hasScheduled = false,
    this.hasRepeat = false,
    this.overdue = false,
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

  /// Reachable roots (fields) and branches (non-root reachable nodes).
  int roots = 0;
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

  /// Total trace count (all kinds) — updated by the plan in sync.
  /// The cap gate for trace creation compares it against targetTraces.
  int totalTraces = 0;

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
  int get repeatCount => routines.values.where((r) => r.hasRepeat).length;
  int get overdueCount => routines.values.where((r) => r.overdue).length;
  int get traceCount => traces.length;
  int get openChecklistItems =>
      traces.values.fold(0, (s, t) => s + t.openItems);

  bool get hasChecklist => traces.values.any((t) => t.kind == 'checklist');

  bool get anyInWork => routines.values.any(
    (r) => r.running && r.lastBlockKind == RoutineBlock.work,
  );
}

// ================================================================
// Action table
// ================================================================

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

class NightscribeActionTable {
  final List<NightscribeActionSpec> specs;
  final NightscribeConfig config;

  NightscribeActionTable._(this.specs, this.config);

  factory NightscribeActionTable.standard(NightscribeConfig config) {
    final w = config.weights;
    double base(String kind) => w[kind] ?? 0.0;

    // Hard gates (cap checks): 1.0 allowed, 0.0 blocked.
    double g(bool ok) => ok ? 1.0 : 0.0;

    return NightscribeActionTable._(<NightscribeActionSpec>[
      // Block 1 — structural. Roots (fields) use `roots` vs targetFields;
      // branches use `branches` vs targetBranches. createFieldNode is
      // allowed while either is below cap (it creates a root first, then
      // branches).
      NightscribeActionSpec(
        kind: ActionKind.createFieldNode,
        base: base(ActionKind.createFieldNode),
        adaptive: (s) => g(
          s.roots < s.targetFields || s.branches < s.targetBranches,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.renameFieldNode,
        base: base(ActionKind.renameFieldNode),
        adaptive: (s) => g(s.branches > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachNode,
        base: base(ActionKind.attachNode),
        adaptive: (s) => g(s.branches > 0 && s.branches < s.targetBranches),
      ),
      NightscribeActionSpec(
        kind: ActionKind.detachNode,
        base: base(ActionKind.detachNode),
        adaptive: (s) => g(s.branches > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.deleteNode,
        base: base(ActionKind.deleteNode),
        adaptive: (s) => g(s.branches > 0),
      ),

      // Block 2 — routine.
      NightscribeActionSpec(
        kind: ActionKind.createRoutine,
        base: base(ActionKind.createRoutine),
        adaptive: (s) => g(s.routines.length < s.targetRoutines),
      ),
      NightscribeActionSpec(
        kind: ActionKind.renameRoutine,
        base: base(ActionKind.renameRoutine),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),
      NightscribeActionSpec(
        kind: ActionKind.deleteRoutine,
        base: base(ActionKind.deleteRoutine),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),
      NightscribeActionSpec(
        kind: ActionKind.duplicateRoutine,
        base: base(ActionKind.duplicateRoutine),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.routines.length < s.targetRoutines,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.completeRoutine,
        base: base(ActionKind.completeRoutine),
        adaptive: (s) => g(s.openCount > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.reopenRoutine,
        base: base(ActionKind.reopenRoutine),
        adaptive: (s) => g(s.completedCount > 0),
      ),

      // Block 3 — schedule, repeat, and flags.
      NightscribeActionSpec(
        kind: ActionKind.scheduleRoutine,
        base: base(ActionKind.scheduleRoutine),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.scheduledCount < s.routines.length,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.scheduleNightCall,
        base: base(ActionKind.scheduleNightCall),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),
      NightscribeActionSpec(
        kind: ActionKind.clearSchedule,
        base: base(ActionKind.clearSchedule),
        adaptive: (s) => g(s.scheduledCount > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.setRepeat,
        base: base(ActionKind.setRepeat),
        adaptive: (s) => g(
          s.scheduledCount > 0 && s.repeatCount < s.scheduledCount,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.clearRepeat,
        base: base(ActionKind.clearRepeat),
        adaptive: (s) => g(s.repeatCount > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.answerTick,
        base: base(ActionKind.answerTick),
        adaptive: (s) => g(s.overdueCount > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.snoozeTick,
        base: base(ActionKind.snoozeTick),
        adaptive: (s) => g(s.overdueCount > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagUrgent,
        base: base(ActionKind.flagUrgent),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagImportant,
        base: base(ActionKind.flagImportant),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagEmergency,
        base: base(ActionKind.flagEmergency),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagComplex,
        base: base(ActionKind.flagComplex),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),

      // Block 4 — timer.
      NightscribeActionSpec(
        kind: ActionKind.startBlock,
        base: base(ActionKind.startBlock),
        adaptive: (s) => g(s.routines.isNotEmpty && s.runningCount == 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.pauseBlock,
        base: base(ActionKind.pauseBlock),
        adaptive: (s) => g(s.runningCount > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.setBlockTime,
        base: base(ActionKind.setBlockTime),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),
      NightscribeActionSpec(
        kind: ActionKind.toggleBlockMutex,
        base: base(ActionKind.toggleBlockMutex),
        adaptive: (s) => g(s.routines.isNotEmpty),
      ),

      // Block 5 — traces (creation gated on totalTraces cap).
      NightscribeActionSpec(
        kind: ActionKind.writeTextTrace,
        base: base(ActionKind.writeTextTrace),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.totalTraces < s.targetTraces,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.createChecklist,
        base: base(ActionKind.createChecklist),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.totalTraces < s.targetTraces,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.addChecklistItem,
        base: base(ActionKind.addChecklistItem),
        adaptive: (s) => g(s.hasChecklist),
      ),
      NightscribeActionSpec(
        kind: ActionKind.markChecklistItem,
        base: base(ActionKind.markChecklistItem),
        adaptive: (s) => g(s.openChecklistItems > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.updateChecklistItems,
        base: base(ActionKind.updateChecklistItems),
        adaptive: (s) => g(s.openChecklistItems > 0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachPhoto,
        base: base(ActionKind.attachPhoto),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.mediaPhotos < s.targetPhoto,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachAudio,
        base: base(ActionKind.attachAudio),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.mediaAudios < s.targetAudio,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachVideo,
        base: base(ActionKind.attachVideo),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.mediaVideos < s.targetVideo,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachGeo,
        base: base(ActionKind.attachGeo),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.mediaGeos < s.targetGeo,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachFile,
        base: base(ActionKind.attachFile),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.mediaFiles < s.targetFile,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.removeTrace,
        base: base(ActionKind.removeTrace),
        adaptive: (s) => g(s.totalTraces > 0),
      ),

      // Block 6 — shift.
      NightscribeActionSpec(
        kind: ActionKind.startShift,
        base: base(ActionKind.startShift),
        adaptive: (s) => g(s.shiftPhase == 'off'),
      ),
      NightscribeActionSpec(
        kind: ActionKind.stopShift,
        base: base(ActionKind.stopShift),
        adaptive: (s) => g(s.shiftPhase == 'shift'),
      ),

      // Block 7 — plot.
      NightscribeActionSpec(
        kind: ActionKind.verifyLicense,
        base: base(ActionKind.verifyLicense),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.totalTraces < s.targetTraces,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.openPortal,
        base: base(ActionKind.openPortal),
        adaptive: (s) => g(
          !s.portalOpen &&
              s.routines.isNotEmpty &&
              s.totalTraces < s.targetTraces,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.closePortal,
        base: base(ActionKind.closePortal),
        adaptive: (s) => g(
          s.portalOpen &&
              s.mediaGeos < s.targetGeo &&
              s.mediaAudios < s.targetAudio,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.nightCall,
        base: base(ActionKind.nightCall),
        adaptive: (s) => g(!s.callActive),
      ),
      NightscribeActionSpec(
        kind: ActionKind.respondToCall,
        base: base(ActionKind.respondToCall),
        adaptive: (s) => g(s.callActive),
      ),
      NightscribeActionSpec(
        kind: ActionKind.spawnOther,
        base: base(ActionKind.spawnOther),
        adaptive: (s) => g(s.others.length < s.targetOthers),
      ),
      NightscribeActionSpec(
        kind: ActionKind.negotiateOther,
        base: base(ActionKind.negotiateOther),
        adaptive: (s) => g(
          s.others.isNotEmpty && s.totalTraces < s.targetTraces,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.apprehendOther,
        base: base(ActionKind.apprehendOther),
        adaptive: (s) => g(
          s.others.isNotEmpty && s.totalTraces < s.targetTraces,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.writeObservation,
        base: base(ActionKind.writeObservation),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.totalTraces < s.targetTraces,
        ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.writeReport,
        base: base(ActionKind.writeReport),
        adaptive: (s) => g(
          s.routines.isNotEmpty && s.totalTraces < s.targetTraces,
        ),
      ),
    ], config);
  }

  /// Applicable weights for [state] at the given hour multiplier. Each
  /// weight is base × gate × hourMult; the plan adds the ±20 % random
  /// variation when picking.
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
  /// Unused by the plan (which has its own picker with ±20 % variation),
  /// kept for API completeness.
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