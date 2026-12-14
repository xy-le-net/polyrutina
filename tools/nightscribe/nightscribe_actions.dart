// tools/nightscribe/nightscribe_actions.dart
// Action table: every action kind with a base weight and an adaptive
// multiplier read from the current plan state. There are no hard "only
// if" gates — a kind that is physically impossible (close a portal
// that does not exist, pause a block that is not running) has weight
// zero; every other kind keeps a floor so editing, supplementing, and
// planning always remain possible. Weights are relative and are
// renormalized across applicable kinds at each cursor step.
//
// Multipliers:
//   grow(current, target, floor) — 1 below target, tails to floor above.
//   shrink(current, target) — 1 at target, capped at 1 above, floors 0.1.
//   threadMult(kind)       — 2.0 when an active thread's next beat is
//                            this kind, else 1.0.
//   writeObsMult           — 2.0 for a thread beat, 0.2 for a routine
//                            that is neither in work nor thread-driven,
//                            else 1.0.
//   closePortalMult        — 1 + portalAgeSteps / 3 while a portal is
//                            open, else 0 (physically impossible).
//
// pulseBort is not in the table: it is a silent activity marker the
// executor calls alongside any other action that touched the app.

import 'dart:math';

import 'package:polyrutina/features/routines/domain/routine.dart';

import 'nightscribe_vocab.dart';

/// Action kind identifiers; kept as strings so reports and golden files
/// stay readable.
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
  static const String flagBusted = 'flagBusted';

  static const String startBlock = 'startBlock';
  static const String pauseBlock = 'pauseBlock';
  static const String setBlockTime = 'setBlockTime';
  static const String toggleBlockMutex = 'toggleBlockMutex';

  static const String writeTextTrace = 'writeTextTrace';
  static const String createChecklist = 'createChecklist';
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
  static const String flagPortalBusted = 'flagPortalBusted';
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
    flagBusted,
    startBlock,
    pauseBlock,
    setBlockTime,
    toggleBlockMutex,
    writeTextTrace,
    createChecklist,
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
    flagPortalBusted,
    nightCall,
    respondToCall,
    spawnOther,
    negotiateOther,
    apprehendOther,
    writeObservation,
    writeReport,
  ];
}

/// Minimal projection of one routine that the predicates read.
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

  /// The scheduled time in unix seconds, or null when not scheduled.
  /// Used by the executor to pick a completion target with a probability
  /// biased toward routines outside the near-horizon window.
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

  /// True if any routine is currently in the work block.
  bool get anyInWork => routines.values.any(
    (r) => r.running && r.lastBlockKind == RoutineBlock.work,
  );
}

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

double _grow(int current, int target, {double floor = 0.1}) {
  if (target <= 0) return 1.0;
  return max(floor, (target - current) / target);
}

double _shrink(int current, int target) {
  if (target <= 0) return 1.0;
  return min(1.0, max(0.1, current / target));
}

double _threadMult(NightscribePlanState s, String kind) {
  for (final t in s.threads) {
    if (t.nextBeatKind == kind) return 2.0;
  }
  return 1.0;
}

double _writeObsMult(NightscribePlanState s) {
  for (final t in s.threads) {
    if (t.nextBeatKind == ActionKind.writeObservation) return 2.0;
  }
  if (!s.anyInWork) return 0.2;
  return 1.0;
}

/// Action table and picker. Built once per plan.
class NightscribeActionTable {
  final List<NightscribeActionSpec> specs;

  NightscribeActionTable(this.specs);

  /// The default table, encoding the full plan from the design notes.
  factory NightscribeActionTable.standard() {
    return NightscribeActionTable([
      // Block 1 — structural.
      NightscribeActionSpec(
        kind: ActionKind.createFieldNode,
        base: 60,
        adaptive: (s) => _grow(s.fields, s.targetFields, floor: 0.02),
      ),
      NightscribeActionSpec(
        kind: ActionKind.renameFieldNode,
        base: 5,
        adaptive: (s) => _shrink(s.fields, s.targetFields),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachNode,
        base: 20,
        adaptive: (s) => _grow(s.branches, s.targetBranches, floor: 0.02),
      ),
      NightscribeActionSpec(
        kind: ActionKind.detachNode,
        base: 3,
        adaptive: (s) => _shrink(s.branches, s.targetBranches),
      ),
      NightscribeActionSpec(
        kind: ActionKind.deleteNode,
        base: 2,
        adaptive: (s) => _shrink(s.fields, s.targetFields) * 0.5,
      ),

      // Block 2 — routine.
      NightscribeActionSpec(
        kind: ActionKind.createRoutine,
        base: 30,
        adaptive: (s) => _grow(s.routines.length, s.targetRoutines),
      ),
      NightscribeActionSpec(
        kind: ActionKind.renameRoutine,
        base: 8,
        adaptive: (s) => _shrink(s.routines.length, s.targetRoutines),
      ),
      NightscribeActionSpec(
        kind: ActionKind.deleteRoutine,
        base: 3,
        adaptive: (s) => _shrink(s.routines.length, s.targetRoutines) * 0.3,
      ),
      NightscribeActionSpec(
        kind: ActionKind.duplicateRoutine,
        base: 3,
        adaptive: (s) => _shrink(s.completedCount, s.targetRoutines),
      ),
      NightscribeActionSpec(
        kind: ActionKind.completeRoutine,
        base: 2,
        adaptive: (s) => min(1.0, s.openCount.toDouble() / 2.0),
      ),
      NightscribeActionSpec(
        kind: ActionKind.reopenRoutine,
        base: 10,
        adaptive: (s) => _shrink(s.completedCount, s.targetRoutines),
      ),

      // Block 3 — schedule and flags. Scheduling is deliberately heavy:
      // the executor spreads schedule assignments across all incomplete
      // routines, so a heavier base raises the count of scheduled
      // routines without concentrating on one. Flag weights were
      // reduced by an order of magnitude: they were flooding the
      // action pool and starving productive work.
      NightscribeActionSpec(
        kind: ActionKind.scheduleRoutine,
        base: 200,
        adaptive: (s) => _grow(s.scheduledCount, s.routines.length),
      ),
      NightscribeActionSpec(
        kind: ActionKind.scheduleNightCall,
        base: 8,
        adaptive: (s) => s.callActive ? 0.5 : 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.clearSchedule,
        base: 3,
        adaptive: (s) => _shrink(s.scheduledCount, s.routines.length),
      ),
      NightscribeActionSpec(
        kind: ActionKind.setNotice,
        base: 6,
        adaptive: (s) => _grow(s.noticeCount, s.scheduledCount),
      ),
      NightscribeActionSpec(
        kind: ActionKind.clearNotice,
        base: 2,
        adaptive: (s) => _shrink(s.noticeCount, s.routines.length),
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagUrgent,
        base: 0.25,
        adaptive: (_) => 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagImportant,
        base: 0.3,
        adaptive: (_) => 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagEmergency,
        base: 0.1,
        adaptive: (_) => 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagComplex,
        base: 0.15,
        adaptive: (_) => 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagBusted,
        base: 0.05,
        adaptive: (_) => 1.0,
      ),

      // Block 4 — timer.
      NightscribeActionSpec(
        kind: ActionKind.startBlock,
        base: 10,
        adaptive: (s) => s.routines.isEmpty
            ? 0.0
            : min(
                5.0,
                (1.0 - s.runningCount / s.routines.length) *
                    max(1, s.routines.length),
              ),
      ),
      NightscribeActionSpec(
        kind: ActionKind.pauseBlock,
        base: 20,
        adaptive: (s) => s.runningCount == 0 ? 0.0 : s.runningCount * 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.setBlockTime,
        base: 3,
        adaptive: (s) => s.routines.isEmpty ? 0.0 : 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.toggleBlockMutex,
        base: 5,
        adaptive: (s) => s.runningCount > 1 ? 1.0 : 0.5,
      ),

      // Block 5 — traces.
      NightscribeActionSpec(
        kind: ActionKind.writeTextTrace,
        base: 30,
        adaptive: (s) => _threadMult(s, ActionKind.writeTextTrace),
      ),
      NightscribeActionSpec(
        kind: ActionKind.createChecklist,
        base: 8,
        adaptive: (s) => s.routines.isEmpty ? 0.0 : 1.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.updateChecklistItems,
        base: 15,
        adaptive: (s) {
          final open = s.openChecklistItems;
          if (open == 0) return 0.0;
          return min(2.0, 1.0 + open * 0.2);
        },
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachPhoto,
        base: 20,
        adaptive: (s) => _grow(s.mediaPhotos, s.targetPhoto),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachAudio,
        base: 10,
        adaptive: (s) => _grow(s.mediaAudios, s.targetAudio),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachVideo,
        base: 6,
        adaptive: (s) => _grow(s.mediaVideos, s.targetVideo),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachGeo,
        base: 8,
        adaptive: (s) => _grow(s.mediaGeos, s.targetGeo),
      ),
      NightscribeActionSpec(
        kind: ActionKind.attachFile,
        base: 4,
        adaptive: (s) => _grow(s.mediaFiles, s.targetFile),
      ),
      NightscribeActionSpec(
        kind: ActionKind.removeTrace,
        base: 2,
        adaptive: (s) => _shrink(s.traceCount, s.targetTraces),
      ),

      // Block 6 — shift.
      NightscribeActionSpec(
        kind: ActionKind.startShift,
        base: 20,
        adaptive: (s) => s.shiftPhase == 'off' ? 10.0 : 0.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.stopShift,
        base: 20,
        adaptive: (s) => s.shiftPhase == 'shift' ? 10.0 : 0.0,
      ),

      // Block 7 — plot.
      NightscribeActionSpec(
        kind: ActionKind.verifyLicense,
        base: 6,
        adaptive: (s) => _threadMult(s, ActionKind.verifyLicense),
      ),
      NightscribeActionSpec(
        kind: ActionKind.openPortal,
        base: 4,
        adaptive: (s) =>
            s.portalOpen ? 0.0 : _threadMult(s, ActionKind.openPortal),
      ),
      NightscribeActionSpec(
        kind: ActionKind.closePortal,
        base: 30,
        adaptive: (s) => s.portalOpen ? (1.0 + s.portalAgeSteps / 3.0) : 0.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.flagPortalBusted,
        base: 5,
        adaptive: (s) => s.portalOpen ? 1.0 : 0.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.nightCall,
        base: 8,
        adaptive: (s) =>
            s.callActive ? 0.5 : _threadMult(s, ActionKind.nightCall),
      ),
      NightscribeActionSpec(
        kind: ActionKind.respondToCall,
        base: 12,
        adaptive: (s) => s.callActive ? 1.5 : 0.0,
      ),
      NightscribeActionSpec(
        kind: ActionKind.spawnOther,
        base: 5,
        adaptive: (s) =>
            _grow(s.others.length, s.targetOthers) *
            _threadMult(s, ActionKind.spawnOther),
      ),
      NightscribeActionSpec(
        kind: ActionKind.negotiateOther,
        base: 8,
        adaptive: (s) =>
            s.others.isEmpty ? 0.0 : _threadMult(s, ActionKind.negotiateOther),
      ),
      NightscribeActionSpec(
        kind: ActionKind.apprehendOther,
        base: 4,
        adaptive: (s) =>
            s.others.isEmpty ? 0.0 : _threadMult(s, ActionKind.apprehendOther),
      ),
      const NightscribeActionSpec(
        kind: ActionKind.writeObservation,
        base: 15,
        adaptive: _writeObsMult,
      ),
      NightscribeActionSpec(
        kind: ActionKind.writeReport,
        base: 5,
        adaptive: (s) => _threadMult(s, ActionKind.writeReport),
      ),
    ]);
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
