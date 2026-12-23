// tools/nightscribe/nightscribe_config.dart
// Typed run configuration for nightscribe.
//
// Parameters are ordered from the most global to the most local:
//   1. identity and scale        — seed, k, d, kDays, compactions, output
//   2. cursor cadence            — shift/off lengths, step range, hour density
//   3. quota formulas            — derived targets (fields, branches, routines,
//                                  traces, media, others, threads)
//   4. action weights            — relative frequency of each action kind
//   5. probabilities and gates   — injections, picker, completion, checklists
//   6. behaviour flags           — sticky incompletes, conflict satellite
//
// Each field is commented with its effect and, where applicable, with the
// formula it feeds. JSON override policy: any named field can be set in
// nightscribe_config.json using snake_case keys (e.g. `k_days`,
// `conflict_satellite_rows`); missing keys keep the defaults recorded
// here. The `weights` map is merged. Unknown weight keys produce a stderr
// warning. No environment variables are read; to reset the shared state
// file, delete tools/nightscribe/nightscribe_state.json.

import 'dart:convert';
import 'dart:io';

/// Days for one horizon unit (k). Default 32; overridden by the
/// `k_days` key of nightscribe_config.json at load time.
int kDays = 32;

// k_days bounds. Default and floor: 32/16. Ceiling: 2048.
const int kDaysDefault = 32;
const int kDaysMin = 16;
const int kDaysMax = 2048;

class NightscribeConfig {
  // ================================================================
  // 1. Identity and scale
  // ================================================================

  /// Deterministic RNG seed. The whole run derives from this value.
  final int seed;

  /// Horizon multiplier: horizon = k · kDays days. Scales every quota
  /// below (fields, branches, routines, media, compactions, ...).
  final int k;

  /// Density: target journal rows per day is d·10. Drives the derived
  /// quotas and the media/others/threads counts.
  final int d;

  /// How many mid-run compactions per horizon unit (year): actual count
  /// is `compactions · k`; plus one final at the end. Milestones at
  /// i/(N+1), i = 1..N.
  final int compactions;

  /// Output directory for ZIPs, DLO, tree dumps, and reports.
  final Directory out;

  /// Keep the raw-pass ZIPs (state + copy) after the run. When false,
  /// they are deleted; the raw pass itself is always executed.
  final bool keepRaw;

  /// Write a JSON tree dump after each pass. Default true.
  final bool dumpTree;

  /// Report locale tag. Default ru.
  final String locale;

  /// Explicit horizon end in unix seconds; null = midnight following
  /// today (local). Pinned once per pass.
  final int? baseTime;

  // ================================================================
  // 2. Cursor cadence
  // ================================================================

  /// Shift length in seconds (default 8 h). Phase 'shift' accumulates
  /// the shift series.
  final int shiftLengthSec;

  /// Off-period length in seconds (default 16 h).
  final int offLengthSec;

  /// Minimum step between cursor moments (seconds).
  final int minStepSec;

  /// Maximum step between cursor moments (seconds).
  final int maxStepSec;

  /// Hour-band density multipliers; the action weight is multiplied by
  /// one of these depending on the local hour of the cursor moment.
  final double hourMultNight;
  final double hourMultMorning;
  final double hourMultDay;
  final double hourMultEvening;

  // ================================================================
  // 3. Quota formulas
  // ================================================================

  /// Number of field roots (fields are the roots):
  /// `(2 + k) · d`.
  final int targetFields;

  /// Number of branches (non-root field nodes):
  /// `targetFields · (2 + d)`.
  final int targetBranches;

  /// Max depth of the field tree: `1 + d`.
  final int targetDepth;

  /// Routines per day, a decreasing distribution over 1..7 days: with
  /// probability share `routineShare1..7` a day gets 1..7 routines,
  /// scaled by k. `targetRoutines` = expected total over the horizon.
  final double routineShare1;
  final double routineShare2;
  final double routineShare3;
  final double routineShare4;
  final double routineShare5;
  final double routineShare6;
  final double routineShare7;

  /// Expected routines over the horizon (derived at construction from
  /// the share distribution and timeSpanDays): sum of the expected
  /// daily routines times timeSpanDays.
  final int targetRoutines;

  /// Traces per routine: 1..2 (a routine gets one or two traces). The
  /// trace count target is derived from targetRoutines.
  final int tracesPerRoutineMin;
  final int tracesPerRoutineMax;

  /// Derived trace target: `targetRoutines · average` of the range.
  final int targetTraces;

  /// Media targets derived from the routine count (not from d alone):
  /// photo = targetRoutines, audio = targetRoutines ~/ 2,
  /// video = targetRoutines ~/ 4, geo = targetRoutines ~/ 2,
  /// file = targetRoutines ~/ 4.
  final int targetPhoto;
  final int targetAudio;
  final int targetVideo;
  final int targetGeo;
  final int targetFile;

  /// Number of checklist traces per routine: a linear probability
  /// between 0.2 and 3.0 per routine (checked against a random draw).
  final double checklistsPerRoutineMin;
  final double checklistsPerRoutineMax;

  /// Checklist item count per checklist: 1..12.
  final int checklistItemsMin;
  final int checklistItemsMax;

  /// Share of checklist items picked (done) on creation: 70..100 %.
  final double checklistItemsPickedMinShare;

  /// Others (the Other beings) and plot threads per run.
  final int targetOthers;
  final int targetThreads;

  // ================================================================
  // 4. Action weights
  // ================================================================

  /// Relative frequency of each action kind. The picker normalizes the
  /// applicable weights (base × gate × hour density) and adds a ±20 %
  /// random variation. See nightscribe_actions.dart for the gates.
  final Map<String, double> weights;

  static const Map<String, double> defaultWeights = {
    // -- Structural --
    'createFieldNode': 60,
    'renameFieldNode': 5,
    'attachNode': 20,
    'detachNode': 1,
    'deleteNode': 4,
    // -- Routine --
    'createRoutine': 100, //qq 30>> 100
    'renameRoutine': 8,
    'deleteRoutine': 3,
    'duplicateRoutine': 0.5,
    'completeRoutine': 20,
    'reopenRoutine': 0.5,
    // -- Schedule and flags --
    'scheduleRoutine': 20, //200>> 20
    'scheduleNightCall': 8,
    'clearSchedule': 3,
    'setRepeat': 6,
    'clearRepeat': 2,
    'answerTick': 15,
    'snoozeTick': 6,
    'flagUrgent': 0.25,
    'flagImportant': 0.3,
    'flagEmergency': 0.1,
    'flagComplex': 0.15,
    // -- Timer --
    'startBlock': 10,
    'pauseBlock': 20,
    'setBlockTime': 3,
    'toggleBlockMutex': 5,
    // -- Traces --
    'writeTextTrace': 30,
    'createChecklist': 8,
    'addChecklistItem': 10,
    'markChecklistItem': 9,
    'updateChecklistItems': 2,
    'attachPhoto': 20,
    'attachAudio': 10,
    'attachVideo': 6,
    'attachGeo': 8,
    'attachFile': 4,
    'removeTrace': 2,
    // -- Shift --
    'startShift': 20,
    'stopShift': 20,
    // -- Plot --
    'verifyLicense': 6,
    'openPortal': 4,
    'closePortal': 30,
    'nightCall': 8,
    'respondToCall': 12,
    'spawnOther': 5,
    'negotiateOther': 8,
    'apprehendOther': 4,
    'writeObservation': 15,
    'writeReport': 5,
  };

  // ================================================================
  // 5. Probabilities and gates
  // ================================================================

  /// Per-step probability of an inline failure injection (disputable
  /// row or noop diagnostic).
  final double failureProbability;

  /// Per-step probability of an inline import conflict.
  final double conflictProbability;

  /// Per-step probability of trying to spawn a new plot thread (while
  /// threads are below target).
  final double threadCreationProbability;

  /// Routine picker: top-K past and future routines used to compute the
  /// proximity weights.
  final int pickerTopK;

  /// Routine picker: exponential decay constant, seconds.
  final double pickerTau;

  /// Routine picker: multiplier for future routines relative to past.
  final double pickerFutureMult;

  /// Routine picker: weight floor for advancing actions.
  final double pickerAdvancingBase;

  /// Routine picker: weight floor for editing actions.
  final double pickerEditingBase;

  /// Routine picker: slope of the editing weight.
  final double pickerEditingScale;

  /// Completion picker (which routine to complete): weight for an
  /// unscheduled routine.
  final double completionUnscheduled;

  /// Weight for an overdue-scheduled routine.
  final double completionOverdue;

  /// Weight for a routine scheduled within `completionNearDays`.
  final double completionNearScheduled;

  /// Weight for a routine scheduled beyond `completionNearDays`.
  final double completionFarScheduled;

  /// Near-horizon in days for the completion classification.
  final int completionNearDays;

  /// Hour of day at which a scheduled night call is due (22).
  final int nightCallHour;

  /// Lead time in seconds for a night-call notice (1800).
  final int nightCallNoticeSec;

  /// Long-vs-medium distribution for text traces (0.3 = long).
  final double textTraceLongShare;

  /// Share of routines attached to a root field instead of a uniformly
  /// chosen reachable node.
  final double routineRootShare;

  /// Share of freshly created checklists that get one random open item
  /// ticked on the next cursor step.
  final double checklistNextStepProbability;

  /// Group-creation/group-mark probability for checklists: with this
  /// share, 2–3 items are added or marked at once; otherwise just 1.
  final double checklistGroupProbability;

  // ================================================================
  // 6. Behaviour flags
  // ================================================================

  /// Share of newly seen routines that are flagged once and never
  /// completed (sticky incompletes).
  final double stickyIncompleteShare;

  /// Number of mutated rows in the conflict satellite ZIP:
  /// `1 + k + d`. Each mutated row, when imported after the main copy,
  /// yields one import conflict for manual resolution.
  final int conflictSatelliteRows;

  // ================================================================
  // Constructor
  // ================================================================

  const NightscribeConfig({
    required this.seed,
    required this.k,
    required this.d,
    required this.compactions,
    required this.out,
    required this.keepRaw,
    required this.dumpTree,
    required this.locale,
    required this.baseTime,
    required this.shiftLengthSec,
    required this.offLengthSec,
    required this.minStepSec,
    required this.maxStepSec,
    required this.hourMultNight,
    required this.hourMultMorning,
    required this.hourMultDay,
    required this.hourMultEvening,
    required this.targetFields,
    required this.targetBranches,
    required this.targetDepth,
    required this.routineShare1,
    required this.routineShare2,
    required this.routineShare3,
    required this.routineShare4,
    required this.routineShare5,
    required this.routineShare6,
    required this.routineShare7,
    required this.targetRoutines,
    required this.tracesPerRoutineMin,
    required this.tracesPerRoutineMax,
    required this.targetTraces,
    required this.targetPhoto,
    required this.targetAudio,
    required this.targetVideo,
    required this.targetGeo,
    required this.targetFile,
    required this.checklistsPerRoutineMin,
    required this.checklistsPerRoutineMax,
    required this.checklistItemsMin,
    required this.checklistItemsMax,
    required this.checklistItemsPickedMinShare,
    required this.targetOthers,
    required this.targetThreads,
    required this.weights,
    required this.failureProbability,
    required this.conflictProbability,
    required this.threadCreationProbability,
    required this.pickerTopK,
    required this.pickerTau,
    required this.pickerFutureMult,
    required this.pickerAdvancingBase,
    required this.pickerEditingBase,
    required this.pickerEditingScale,
    required this.completionUnscheduled,
    required this.completionOverdue,
    required this.completionNearScheduled,
    required this.completionFarScheduled,
    required this.completionNearDays,
    required this.nightCallHour,
    required this.nightCallNoticeSec,
    required this.textTraceLongShare,
    required this.routineRootShare,
    required this.checklistNextStepProbability,
    required this.checklistGroupProbability,
    required this.stickyIncompleteShare,
    required this.conflictSatelliteRows,
  });

  // ================================================================
  // Derived getters
  // ================================================================

  /// Horizon span in days: `k · kDays`.
  int get timeSpanDays => k * kDays;
  int get schedulingDepthSec => timeSpanDays * 24 * 3600;
  int get rowsPerDay => d * 10;
  int get scheduleWindowDepthDays => timeSpanDays;
  int get completionNearSec => completionNearDays * 86400;

  /// Actual number of mid-run compactions: `compactions · d· k`; plus one
  /// final at the end.
  int get effectiveCompactions => compactions * d * k;

  /// Expected routines per day from the share distribution (before the
  /// k factor).
  double get expectedRoutinesPerDay =>
      routineShare1 * 1 +
      routineShare2 * 2 +
      routineShare3 * 3 +
      routineShare4 * 4 +
      routineShare5 * 5 +
      routineShare6 * 6 +
      routineShare7 * 7;

  // ================================================================
  // copyWith
  // ================================================================

  static const Object _unset = Object();

  NightscribeConfig copyWith({
    int? seed,
    int? k,
    int? d,
    int? compactions,
    Directory? out,
    bool? keepRaw,
    bool? dumpTree,
    String? locale,
    Object? baseTime = _unset,
    int? shiftLengthSec,
    int? offLengthSec,
    int? minStepSec,
    int? maxStepSec,
    double? hourMultNight,
    double? hourMultMorning,
    double? hourMultDay,
    double? hourMultEvening,
    int? targetFields,
    int? targetBranches,
    int? targetDepth,
    double? routineShare1,
    double? routineShare2,
    double? routineShare3,
    double? routineShare4,
    double? routineShare5,
    double? routineShare6,
    double? routineShare7,
    int? targetRoutines,
    int? tracesPerRoutineMin,
    int? tracesPerRoutineMax,
    int? targetTraces,
    int? targetPhoto,
    int? targetAudio,
    int? targetVideo,
    int? targetGeo,
    int? targetFile,
    double? checklistsPerRoutineMin,
    double? checklistsPerRoutineMax,
    int? checklistItemsMin,
    int? checklistItemsMax,
    double? checklistItemsPickedMinShare,
    int? targetOthers,
    int? targetThreads,
    Map<String, double>? weights,
    double? failureProbability,
    double? conflictProbability,
    double? threadCreationProbability,
    int? pickerTopK,
    double? pickerTau,
    double? pickerFutureMult,
    double? pickerAdvancingBase,
    double? pickerEditingBase,
    double? pickerEditingScale,
    double? completionUnscheduled,
    double? completionOverdue,
    double? completionNearScheduled,
    double? completionFarScheduled,
    int? completionNearDays,
    int? nightCallHour,
    int? nightCallNoticeSec,
    double? textTraceLongShare,
    double? routineRootShare,
    double? checklistNextStepProbability,
    double? checklistGroupProbability,
    double? stickyIncompleteShare,
    int? conflictSatelliteRows,
  }) {
    return NightscribeConfig(
      seed: seed ?? this.seed,
      k: k ?? this.k,
      d: d ?? this.d,
      compactions: compactions ?? this.compactions,
      out: out ?? this.out,
      keepRaw: keepRaw ?? this.keepRaw,
      dumpTree: dumpTree ?? this.dumpTree,
      locale: locale ?? this.locale,
      baseTime: identical(baseTime, _unset) ? this.baseTime : baseTime as int?,
      shiftLengthSec: shiftLengthSec ?? this.shiftLengthSec,
      offLengthSec: offLengthSec ?? this.offLengthSec,
      minStepSec: minStepSec ?? this.minStepSec,
      maxStepSec: maxStepSec ?? this.maxStepSec,
      hourMultNight: hourMultNight ?? this.hourMultNight,
      hourMultMorning: hourMultMorning ?? this.hourMultMorning,
      hourMultDay: hourMultDay ?? this.hourMultDay,
      hourMultEvening: hourMultEvening ?? this.hourMultEvening,
      targetFields: targetFields ?? this.targetFields,
      targetBranches: targetBranches ?? this.targetBranches,
      targetDepth: targetDepth ?? this.targetDepth,
      routineShare1: routineShare1 ?? this.routineShare1,
      routineShare2: routineShare2 ?? this.routineShare2,
      routineShare3: routineShare3 ?? this.routineShare3,
      routineShare4: routineShare4 ?? this.routineShare4,
      routineShare5: routineShare5 ?? this.routineShare5,
      routineShare6: routineShare6 ?? this.routineShare6,
      routineShare7: routineShare7 ?? this.routineShare7,
      targetRoutines: targetRoutines ?? this.targetRoutines,
      tracesPerRoutineMin: tracesPerRoutineMin ?? this.tracesPerRoutineMin,
      tracesPerRoutineMax: tracesPerRoutineMax ?? this.tracesPerRoutineMax,
      targetTraces: targetTraces ?? this.targetTraces,
      targetPhoto: targetPhoto ?? this.targetPhoto,
      targetAudio: targetAudio ?? this.targetAudio,
      targetVideo: targetVideo ?? this.targetVideo,
      targetGeo: targetGeo ?? this.targetGeo,
      targetFile: targetFile ?? this.targetFile,
      checklistsPerRoutineMin:
          checklistsPerRoutineMin ?? this.checklistsPerRoutineMin,
      checklistsPerRoutineMax:
          checklistsPerRoutineMax ?? this.checklistsPerRoutineMax,
      checklistItemsMin: checklistItemsMin ?? this.checklistItemsMin,
      checklistItemsMax: checklistItemsMax ?? this.checklistItemsMax,
      checklistItemsPickedMinShare:
          checklistItemsPickedMinShare ?? this.checklistItemsPickedMinShare,
      targetOthers: targetOthers ?? this.targetOthers,
      targetThreads: targetThreads ?? this.targetThreads,
      weights: weights ?? this.weights,
      failureProbability: failureProbability ?? this.failureProbability,
      conflictProbability: conflictProbability ?? this.conflictProbability,
      threadCreationProbability:
          threadCreationProbability ?? this.threadCreationProbability,
      pickerTopK: pickerTopK ?? this.pickerTopK,
      pickerTau: pickerTau ?? this.pickerTau,
      pickerFutureMult: pickerFutureMult ?? this.pickerFutureMult,
      pickerAdvancingBase: pickerAdvancingBase ?? this.pickerAdvancingBase,
      pickerEditingBase: pickerEditingBase ?? this.pickerEditingBase,
      pickerEditingScale: pickerEditingScale ?? this.pickerEditingScale,
      completionUnscheduled:
          completionUnscheduled ?? this.completionUnscheduled,
      completionOverdue: completionOverdue ?? this.completionOverdue,
      completionNearScheduled:
          completionNearScheduled ?? this.completionNearScheduled,
      completionFarScheduled:
          completionFarScheduled ?? this.completionFarScheduled,
      completionNearDays: completionNearDays ?? this.completionNearDays,
      nightCallHour: nightCallHour ?? this.nightCallHour,
      nightCallNoticeSec: nightCallNoticeSec ?? this.nightCallNoticeSec,
      textTraceLongShare: textTraceLongShare ?? this.textTraceLongShare,
      routineRootShare: routineRootShare ?? this.routineRootShare,
      checklistNextStepProbability:
          checklistNextStepProbability ?? this.checklistNextStepProbability,
      checklistGroupProbability:
          checklistGroupProbability ?? this.checklistGroupProbability,
      stickyIncompleteShare:
          stickyIncompleteShare ?? this.stickyIncompleteShare,
      conflictSatelliteRows:
          conflictSatelliteRows ?? this.conflictSatelliteRows,
    );
  }

  // ================================================================
  // Construction from JSON
  // ================================================================

  factory NightscribeConfig.fromJson(Map<String, dynamic> json) {
    final k = _int(json, 'k', 1);
    final d = _int(json, 'd', 1);
    final kDaysCfg = _int(json, 'k_days', kDaysDefault);
    kDays = kDaysCfg.clamp(kDaysMin, kDaysMax);
    if (kDays != kDaysCfg) {
      stderr.writeln(
        'nightscribe: k_days=$kDaysCfg out of bounds '
        '[$kDaysMin..$kDaysMax], clamped to $kDays',
      );
    }

    // Routine-per-day shares (1..7), default 40/25/15/10/5/3/2 %.
    final s1 = _dbl(json, 'routine_share_1', 0.40);
    final s2 = _dbl(json, 'routine_share_2', 0.25);
    final s3 = _dbl(json, 'routine_share_3', 0.15);
    final s4 = _dbl(json, 'routine_share_4', 0.10);
    final s5 = _dbl(json, 'routine_share_5', 0.05);
    final s6 = _dbl(json, 'routine_share_6', 0.03);
    final s7 = _dbl(json, 'routine_share_7', 0.02);

    final traceMin = _int(json, 'traces_per_routine_min', 1);
    final traceMax = _int(json, 'traces_per_routine_max', 2);
    final ckMin = _dbl(json, 'checklists_per_routine_min', 0.2);
    final ckMax = _dbl(json, 'checklists_per_routine_max', 3.0);
    final ckItemsMin = _int(json, 'checklist_items_min', 1);
    final ckItemsMax = _int(json, 'checklist_items_max', 12);
    final ckPicked = _dbl(json, 'checklist_items_picked_min_share', 0.7);

    final timeSpanDays = k * kDays;
    final expPerDay =
        (s1 * 1 + s2 * 2 + s3 * 3 + s4 * 4 + s5 * 5 + s6 * 6 + s7 * 7);
    final targetRoutines = (expPerDay * k * timeSpanDays).round();
    final avgTraces = (traceMin + traceMax) / 2;
    final targetTraces = (targetRoutines * avgTraces).round();
    final targetPhoto = targetRoutines;
    final targetAudio = targetRoutines ~/ 2;
    final targetVideo = targetRoutines ~/ 4;
    final targetGeo = targetRoutines ~/ 2;
    final targetFile = targetRoutines ~/ 4;

    return NightscribeConfig(
      seed: _int(json, 'seed', 2024),
      k: k,
      d: d,
      compactions: _int(json, 'compactions', 1).clamp(0, 999),
      out: Directory(_str(json, 'out', 'tools/nightscribe/out')),
      keepRaw: _bool(json, 'keep_raw', false),
      dumpTree: _bool(json, 'dump_tree', true),
      locale: _str(json, 'locale', 'ru'),
      baseTime: (json['base_time'] as num?)?.toInt(),

      shiftLengthSec: _int(json, 'shift_length_sec', 8 * 3600),
      offLengthSec: _int(json, 'off_length_sec', 16 * 3600),
      minStepSec: _int(json, 'min_step_sec', 2),
      maxStepSec: _int(json, 'max_step_sec', 3600),
      hourMultNight: _dbl(json, 'hour_mult_night', 1.5),
      hourMultMorning: _dbl(json, 'hour_mult_morning', 1.0),
      hourMultDay: _dbl(json, 'hour_mult_day', 0.5),
      hourMultEvening: _dbl(json, 'hour_mult_evening', 1.2),

      targetFields: (2 + k) * d,
      targetBranches: (2 + k) * d * (2 + d),
      targetDepth: 1 + d,

      routineShare1: s1,
      routineShare2: s2,
      routineShare3: s3,
      routineShare4: s4,
      routineShare5: s5,
      routineShare6: s6,
      routineShare7: s7,
      targetRoutines: targetRoutines,
      tracesPerRoutineMin: traceMin,
      tracesPerRoutineMax: traceMax,
      targetTraces: targetTraces,
      targetPhoto: targetPhoto,
      targetAudio: targetAudio,
      targetVideo: targetVideo,
      targetGeo: targetGeo,
      targetFile: targetFile,
      checklistsPerRoutineMin: ckMin,
      checklistsPerRoutineMax: ckMax,
      checklistItemsMin: ckItemsMin,
      checklistItemsMax: ckItemsMax,
      checklistItemsPickedMinShare: ckPicked,

      targetOthers: d,
      targetThreads: 1 + d ~/ 3,

      weights: _mergeWeights(json['weights']),

      failureProbability: _dbl(json, 'failure_probability', 0.005),
      conflictProbability: _dbl(json, 'conflict_probability', 0.005),
      threadCreationProbability: _dbl(
        json,
        'thread_creation_probability',
        0.02,
      ),
      pickerTopK: _int(json, 'picker_top_k', 5),
      pickerTau: _dbl(json, 'picker_tau', 86400),
      pickerFutureMult: _dbl(json, 'picker_future_mult', 0.3),
      pickerAdvancingBase: _dbl(json, 'picker_advancing_base', 0.1),
      pickerEditingBase: _dbl(json, 'picker_editing_base', 0.5),
      pickerEditingScale: _dbl(json, 'picker_editing_scale', 0.5),
      completionUnscheduled: _dbl(json, 'completion_unscheduled', 1.0),
      completionOverdue: _dbl(json, 'completion_overdue', 0.3),
      completionNearScheduled: _dbl(json, 'completion_near_scheduled', 0.05),
      completionFarScheduled: _dbl(json, 'completion_far_scheduled', 0.05),
      completionNearDays: _int(json, 'completion_near_days', 5),
      nightCallHour: _int(json, 'night_call_hour', 22),
      nightCallNoticeSec: _int(json, 'night_call_notice_sec', 1800),
      textTraceLongShare: _dbl(json, 'text_trace_long_share', 0.3),
      routineRootShare: _dbl(json, 'routine_root_share', 0.1),
      checklistNextStepProbability: _dbl(
        json,
        'checklist_next_step_probability',
        0.7,
      ),
      checklistGroupProbability: _dbl(json, 'checklist_group_probability', 0.7),

      stickyIncompleteShare: _dbl(json, 'sticky_incomplete_share', 0.03),
      conflictSatelliteRows: _int(json, 'conflict_satellite_rows', 1 + k + d),
    );
  }

  static Future<NightscribeConfig> load([String? path]) async {
    final target = File(path ?? 'tools/nightscribe/nightscribe_config.json');
    if (!await target.exists()) {
      return NightscribeConfig.fromJson(const <String, dynamic>{});
    }
    final raw = await target.readAsString();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('nightscribe_config.json must be an object');
    }
    return NightscribeConfig.fromJson(decoded);
  }

  // ================================================================
  // Helpers
  // ================================================================

  static int _int(Map<String, dynamic> j, String k, int def) =>
      (j[k] as num?)?.toInt() ?? def;
  static double _dbl(Map<String, dynamic> j, String k, double def) =>
      (j[k] as num?)?.toDouble() ?? def;
  static String _str(Map<String, dynamic> j, String k, String def) =>
      (j[k] as String?) ?? def;
  static bool _bool(Map<String, dynamic> j, String k, bool def) =>
      (j[k] as bool?) ?? def;

  /// Merge a caller-supplied weights map over `defaultWeights`; unknown
  /// keys are added but warned about.
  static Map<String, double> _mergeWeights(Object? raw) {
    final out = Map<String, double>.from(defaultWeights);
    if (raw is Map) {
      for (final key in raw.keys) {
        final name = key.toString();
        final v = (raw[key] as num?)?.toDouble();
        if (v == null || v < 0) continue;
        if (!defaultWeights.containsKey(name)) {
          stderr.writeln(
            'nightscribe: unknown weight key "$name" (not in defaults)',
          );
        }
        out[name] = v;
      }
    }
    return out;
  }

  @override
  String toString() =>
      'NightscribeConfig(seed: $seed, k: $k, d: $d, kDays: $kDays, '
      'compactions: $compactions (effective: $effectiveCompactions), '
      'out: ${out.path}, keepRaw: $keepRaw, dumpTree: $dumpTree, '
      'locale: $locale, baseTime: $baseTime, '
      'fields: $targetFields, branches: $targetBranches, '
      'depth: $targetDepth, routines: $targetRoutines, '
      'traces: $targetTraces, '
      'media: photo=$targetPhoto audio=$targetAudio video=$targetVideo '
      'geo=$targetGeo file=$targetFile, '
      'others: $targetOthers, threads: $targetThreads, '
      'weights: ${weights.length} entries, '
      'injections: f=$failureProbability c=$conflictProbability, '
      'satellite rows: $conflictSatelliteRows)';
}
