// tools/nightscribe/nightscribe_config.dart
// Typed run configuration for nightscribe. EVERY tunable parameter
// lives in this file: identity, scale, cursor cadence, action weights,
// adaptive multipliers, plan-behaviour probabilities and thresholds,
// and the derived quotas. Comments above each field (or, for the
// weights map, on the same line) state the meaning and the recommended
// default.
//
// Override policy. tools/nightscribe/nightscribe_config.json can set
// any of the named fields below; keys are the field name in
// snake_case (e.g. `shift_length_sec`, `failure_probability`,
// `completion_near_days`). A missing key falls back to the default
// recorded here. The `weights` map is merged: any individual key
// present in the JSON replaces that kind's base, missing keys keep the
// default. There is no environment-variable channel and no reset flag —
// to reset the shared state file, delete
// tools/nightscribe/nightscribe_state.json.

import 'dart:convert';
import 'dart:io';

class NightscribeConfig {
  // ================================================================
  // Identity and scale
  // ================================================================

  /// Deterministic RNG seed. The whole run derives from this value.
  final int seed;

  /// Horizon in months: walks past `k*30` days, schedules up to
  /// `k*30` days ahead. Default 3.
  final int k;

  /// Density: target journal rows per day is `d*10`. Drives every
  /// derived quota below. Default 3.
  final int d;

  /// How many mid-run compactions the pipeline performs per horizon
  /// month. Actual count is `compactions * k` (see effectiveCompactions);
  /// the plan runs them at distributed progress milestones and one more
  /// at the end. Default 1.
  final int compactions;

  /// Output directory for ZIPs, DLO, tree dumps, and reports.
  final Directory out;

  /// Keep the raw (uncompacted) ZIP of the raw pass. Default false.
  final bool keepRaw;

  /// Write a JSON dump of the field/routine tree after export. Default
  /// true.
  final bool dumpTree;

  /// Report locale tag. Default ru.
  final String locale;

  /// Explicit horizon end in unix seconds; null = current date's
  /// midnight (the following day). Set for reproducible runs across
  /// calendar days.
  final int? baseTime;

  // ================================================================
  // Cursor — historical walk cadence
  // ================================================================

  /// Shift length in seconds (default 8 h).
  final int shiftLengthSec;

  /// Off-period length in seconds (default 16 h).
  final int offLengthSec;

  /// Minimum step in seconds between cursor moments (default 2 s).
  final int minStepSec;

  /// Maximum step in seconds between cursor moments (default 3600 s).
  final int maxStepSec;

  /// Density multipliers per hour band. Defaults: night 1.5, morning
  /// 1.0, day 0.5, evening 1.2.
  final double hourMultNight;
  final double hourMultMorning;
  final double hourMultDay;
  final double hourMultEvening;

  // ================================================================
  // Base weights per action kind
  // ================================================================

  final Map<String, double> weights;

  static const Map<String, double> defaultWeights = {
    // -- Structural --
    'createFieldNode': 60,
    'renameFieldNode': 5,
    'attachNode': 20,
    'detachNode': 1,
    'deleteNode': 2,
    // -- Routine --
    'createRoutine': 30,
    'renameRoutine': 8,
    'deleteRoutine': 3,
    'duplicateRoutine': 3,
    'completeRoutine': 20,
    'reopenRoutine': 10,
    // -- Schedule and flags --
    'scheduleRoutine': 200,
    'scheduleNightCall': 8,
    'clearSchedule': 3,
    'setNotice': 6,
    'clearNotice': 2,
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
  // Adaptive multipliers
  // ================================================================

  /// `grow(current, target)` floor (default 0.0).
  final double growFloor;

  /// Tighter floor for field and branch kinds (default 0.0).
  final double growFloorTight;

  /// `shrink(current, target)` floor (default 0.1).
  final double shrinkFloor;

  /// `shrink` ceiling (default 1.0).
  final double shrinkCeil;

  /// Multiplier when an active thread's next beat matches the kind
  /// (default 2.0).
  final double threadMult;

  /// Multiplier for `writeObservation` when it is a thread beat
  /// (default 2.0).
  final double writeObsMult;

  /// Multiplier for `writeObservation` outside a thread and outside the
  /// work block (default 0.2).
  final double writeObsDecay;

  /// `closePortal` growth per portal-age step (default 1/3).
  final double closePortalGrowth;

  /// Cap on `startBlock` adaptive (default 5.0).
  final double startBlockCap;

  // ================================================================
  // Plan behaviour
  // ================================================================

  /// Per-step probability of an inline failure injection (default 0.005).
  final double failureProbability;

  /// Per-step probability of an inline import conflict (default 0.005).
  final double conflictProbability;

  /// Per-step probability of trying to spawn a new thread (default 0.02).
  final double threadCreationProbability;

  /// Routine picker: top-K past and future routines (default 5).
  final int pickerTopK;

  /// Routine picker: decay constant, seconds (default 86400).
  final double pickerTau;

  /// Routine picker: multiplier for future relative to past (0.3).
  final double pickerFutureMult;

  /// Routine picker: weight floor for advancing actions (0.1).
  final double pickerAdvancingBase;

  /// Routine picker: weight floor for editing actions (0.5).
  final double pickerEditingBase;

  /// Routine picker: slope of the editing weight (0.5).
  final double pickerEditingScale;

  /// Completion weight for unscheduled routines (1.0).
  final double completionUnscheduled;

  /// Completion weight for overdue-scheduled routines (0.3).
  final double completionOverdue;

  /// Completion weight for routines scheduled within
  /// `completionNearDays` (default 0.05).
  final double completionNearScheduled;

  /// Completion weight for routines scheduled beyond
  /// `completionNearDays` (default 0.05).
  final double completionFarScheduled;

  /// Near-horizon for completion classification (5 days). With equal
  /// near/far weights (0.05/0.05) it does not currently distinguish;
  /// kept so a future differentiation can be a single-number change.
  final int completionNearDays;

  /// Scheduling: skip the first N days after "now" (default 6).
  final int scheduleSkipDays;

  /// Notices: minutes-before range [min, max].
  final int noticeMinMinutes;
  final int noticeMaxMinutes;

  /// Hour of day at which a scheduled night call is due (22).
  final int nightCallHour;

  /// Lead time in seconds for a night-call notice (1800).
  final int nightCallNoticeSec;

  /// Long-vs-medium distribution for text traces (0.3).
  final double textTraceLongShare;

  /// Share of routines attached to the root field instead of a uniformly
  /// chosen reachable node (default 0.1).
  final double routineRootShare;

  /// Share of freshly created checklists that get one random open item
  /// ticked on the next cursor step (default 0.7); the rest stay open
  /// for the normal flow.
  final double checklistNextStepProbability;

  /// Group-creation / group-mark probability for checklists: with this
  /// share, 2–3 items are added or marked at once; otherwise just 1
  /// (default 0.7).
  final double checklistGroupProbability;

  // ================================================================
  // Derived quotas (from d, computed once)
  // ================================================================

  /// Fields: the plan seeds three fields (root plus two branches); the
  /// target is `3 + d` so the tree can grow beyond the seed.
  final int targetFields;
  final int targetBranches;

  /// Maximum depth of the field tree: never below 3.
  final int targetDepth;

  /// Routines: 5*d*k.
  final int targetRoutines;

  /// Traces: 6d overall.
  final int targetTraces;

  /// Media per kind: photo 4d, audio 2d, video d, geo 2d, file d.
  final int targetPhoto;
  final int targetAudio;
  final int targetVideo;
  final int targetGeo;
  final int targetFile;

  /// Others and threads: d Others and 1 + floor(d/3) threads.
  final int targetOthers;
  final int targetThreads;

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
    required this.weights,
    required this.growFloor,
    required this.growFloorTight,
    required this.shrinkFloor,
    required this.shrinkCeil,
    required this.threadMult,
    required this.writeObsMult,
    required this.writeObsDecay,
    required this.closePortalGrowth,
    required this.startBlockCap,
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
    required this.scheduleSkipDays,
    required this.noticeMinMinutes,
    required this.noticeMaxMinutes,
    required this.nightCallHour,
    required this.nightCallNoticeSec,
    required this.textTraceLongShare,
    required this.routineRootShare,
    required this.checklistNextStepProbability,
    required this.checklistGroupProbability,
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

  // ================================================================
  // Derived getters
  // ================================================================

  int get timeSpanDays => k * 30;
  int get schedulingDepthSec => k * 30 * 24 * 3600;
  int get rowsPerDay => d * 10;
  int get scheduleWindowDepthDays => k * 30;
  int get scheduleSkipSec => scheduleSkipDays * 86400;
  int get completionNearSec => completionNearDays * 86400;

  /// Actual number of mid-run compactions: `compactions * k`. The plan
  /// runs them at distributed milestones and one more at the end.
  int get effectiveCompactions => compactions * k;

  // ================================================================
  // copyWith
  // ================================================================

  static const Object _unset = Object();

  /// Returns a copy of this config with the named fields replaced.
  /// Fields not supplied keep their current value. For [baseTime],
  /// passing null explicitly clears the override.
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
    Map<String, double>? weights,
    double? growFloor,
    double? growFloorTight,
    double? shrinkFloor,
    double? shrinkCeil,
    double? threadMult,
    double? writeObsMult,
    double? writeObsDecay,
    double? closePortalGrowth,
    double? startBlockCap,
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
    int? scheduleSkipDays,
    int? noticeMinMinutes,
    int? noticeMaxMinutes,
    int? nightCallHour,
    int? nightCallNoticeSec,
    double? textTraceLongShare,
    double? routineRootShare,
    double? checklistNextStepProbability,
    double? checklistGroupProbability,
    int? targetFields,
    int? targetBranches,
    int? targetDepth,
    int? targetRoutines,
    int? targetTraces,
    int? targetPhoto,
    int? targetAudio,
    int? targetVideo,
    int? targetGeo,
    int? targetFile,
    int? targetOthers,
    int? targetThreads,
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
      weights: weights ?? this.weights,
      growFloor: growFloor ?? this.growFloor,
      growFloorTight: growFloorTight ?? this.growFloorTight,
      shrinkFloor: shrinkFloor ?? this.shrinkFloor,
      shrinkCeil: shrinkCeil ?? this.shrinkCeil,
      threadMult: threadMult ?? this.threadMult,
      writeObsMult: writeObsMult ?? this.writeObsMult,
      writeObsDecay: writeObsDecay ?? this.writeObsDecay,
      closePortalGrowth: closePortalGrowth ?? this.closePortalGrowth,
      startBlockCap: startBlockCap ?? this.startBlockCap,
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
      scheduleSkipDays: scheduleSkipDays ?? this.scheduleSkipDays,
      noticeMinMinutes: noticeMinMinutes ?? this.noticeMinMinutes,
      noticeMaxMinutes: noticeMaxMinutes ?? this.noticeMaxMinutes,
      nightCallHour: nightCallHour ?? this.nightCallHour,
      nightCallNoticeSec: nightCallNoticeSec ?? this.nightCallNoticeSec,
      textTraceLongShare: textTraceLongShare ?? this.textTraceLongShare,
      routineRootShare: routineRootShare ?? this.routineRootShare,
      checklistNextStepProbability:
          checklistNextStepProbability ?? this.checklistNextStepProbability,
      checklistGroupProbability:
          checklistGroupProbability ?? this.checklistGroupProbability,
      targetFields: targetFields ?? this.targetFields,
      targetBranches: targetBranches ?? this.targetBranches,
      targetDepth: targetDepth ?? this.targetDepth,
      targetRoutines: targetRoutines ?? this.targetRoutines,
      targetTraces: targetTraces ?? this.targetTraces,
      targetPhoto: targetPhoto ?? this.targetPhoto,
      targetAudio: targetAudio ?? this.targetAudio,
      targetVideo: targetVideo ?? this.targetVideo,
      targetGeo: targetGeo ?? this.targetGeo,
      targetFile: targetFile ?? this.targetFile,
      targetOthers: targetOthers ?? this.targetOthers,
      targetThreads: targetThreads ?? this.targetThreads,
    );
  }

  // ================================================================
  // Construction from JSON
  // ================================================================

  factory NightscribeConfig.fromJson(Map<String, dynamic> json) {
    final k = _int(json, 'k', 3);
    final d = _int(json, 'd', 3);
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

      weights: _mergeWeights(json['weights']),

      growFloor: _dbl(json, 'grow_floor', 0.1),
      growFloorTight: _dbl(json, 'grow_floor_tight', 0.05),
      shrinkFloor: _dbl(json, 'shrink_floor', 0.1),
      shrinkCeil: _dbl(json, 'shrink_ceil', 1.0),
      threadMult: _dbl(json, 'thread_mult', 2.0),
      writeObsMult: _dbl(json, 'write_obs_mult', 2.0),
      writeObsDecay: _dbl(json, 'write_obs_decay', 0.2),
      closePortalGrowth: _dbl(json, 'close_portal_growth', 1.0 / 3.0),
      startBlockCap: _dbl(json, 'start_block_cap', 5.0),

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
      scheduleSkipDays: _int(json, 'schedule_skip_days', 6),
      noticeMinMinutes: _int(json, 'notice_min_minutes', 5),
      noticeMaxMinutes: _int(json, 'notice_max_minutes', 60),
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

      targetFields: 3 + d,
      targetBranches: 2 + (d ~/ 5),
      targetDepth: 3,
      targetRoutines: 5 * d * k,
      targetTraces: 6 * d,
      targetPhoto: 4 * d,
      targetAudio: 2 * d,
      targetVideo: d,
      targetGeo: 2 * d,
      targetFile: d,
      targetOthers: d,
      targetThreads: 1 + d ~/ 3,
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

  /// Merge a caller-supplied weights map over `defaultWeights`.
  static Map<String, double> _mergeWeights(Object? raw) {
    final out = Map<String, double>.from(defaultWeights);
    if (raw is Map) {
      for (final key in raw.keys) {
        final v = (raw[key] as num?)?.toDouble();
        if (v != null && v >= 0) out[key.toString()] = v;
      }
    }
    return out;
  }

  @override
  String toString() =>
      'NightscribeConfig(seed: $seed, k: $k, d: $d, '
      'compactions: $compactions (effective: $effectiveCompactions), '
      'out: ${out.path}, keepRaw: $keepRaw, dumpTree: $dumpTree, '
      'locale: $locale, baseTime: $baseTime, weights: ${weights.length} '
      'entries, cursor: ${shiftLengthSec}s+${offLengthSec}s '
      'step $minStepSec..${maxStepSec}s, '
      'injections: f=$failureProbability c=$conflictProbability, '
      'targets: fields=$targetFields branches=$targetBranches '
      'depth=$targetDepth routines=$targetRoutines, '
      'routineRootShare=$routineRootShare, '
      'checklist: nextStep=$checklistNextStepProbability '
      'group=$checklistGroupProbability)';
}
