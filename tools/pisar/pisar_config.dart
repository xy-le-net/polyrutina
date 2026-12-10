// tools/pisar/pisar_config.dart
// Coefficient configuration for the pisar event-journal generator.
//
// Division of labour: this file holds the parameters of a single run
// (k, seed, quotas, cadence, toggles) and the k-derived scaling that
// turns k into quotas. The fixed numeric constants of the fixture's
// shape (calendar arithmetic, schedule and notice ranges, archetype
// and length distributions, geo anchors, injection constants, action
// weights, smoker defaults, output markers) live in pisar_tuning.dart,
// so a balance change touches one file and a shape change touches the
// other.
//
// The primary knob is [k], a scale factor on a log-linear axis
// (1, 10, 100, 1000). It drives both the horizon (timeSpanDays) and
// the density of content (routines, traces, fields): higher k produces
// a longer history with more entities per day. Individual quotas may
// be overridden explicitly; when omitted, they are derived from k.
// journalEntries, when positive, acts as a final target for total rows
// after k-based scaling; when zero, the plan runs to the horizon end
// and the k-derived quotas determine the shape of the fixture.
//
// Every quota below is a hard upper bound: the action table stops
// creating that kind once the bound is reached, so a run cannot exceed
// the declared shape no matter how long the horizon is.
//
// Two levers thin the action stream without changing the shape of the
// fixture: userTapSec (upper bound on cursor step, default 2345
// seconds; the average step is about half this) and
// actionProbabilityPerMoment (fraction of applicable moments that
// actually act, default 1.0). Either alone is enough; the second is
// kept for finer control over a specific run.
//
// Rate at the current defaults (shift=600, off=1200, tap=2345):
//   cycle = 15 h, 1.6 cycles/day
//   tap_avg = 1173 s, moments/shift = 15.4
//   cursor moments/day = 24.6
//   actions/day ≈ 25 with about 70% applicability
//   journal rows/day ≈ 25 (one row per action on average)
//
// To reach 100+ actions/day with the same shift and off, pass
// --tap-sec=550: the cursor then produces about 65 moments per shift
// and about 105 actions per day. The two settings are inversely
// related; both cannot be chosen at once.

import 'dart:math';

/// Piecewise log-linear interpolation across four control points at
/// k = 1, 10, 100, 1000. Values between control points are interpolated
/// linearly in log10(k), so the growth from k=1 to k=10 is smooth
/// rather than stepwise. Values below 1 clamp to the first control
/// point, values above 1000 clamp to the last.
int _logLerp(double k, int v1, int v10, int v100, int v1000) {
  if (k <= 1) return v1;
  final t = (log(k) / ln10).clamp(0.0, 3.0);
  if (t <= 1) return (v1 + (v10 - v1) * t).round();
  if (t <= 2) return (v10 + (v100 - v10) * (t - 1)).round();
  return (v100 + (v1000 - v100) * (t - 2)).round();
}

/// Parameters of a single pisar run.
///
/// Construction accepts every field with an optional override; when an
/// override is omitted, the field falls back to a k-derived default
/// (for quotas) or to a fixed default (for cadence and toggles). The
/// constructor is deliberately explicit rather than reflective: a
/// caller reading PisarConfig sees every parameter in one place, and
/// [coefficientsJson] serialises exactly the same set.
///
/// The class is immutable; the parse and scale helpers return new
/// instances rather than mutating an existing one.
class PisarConfig {
  PisarConfig({
    // -- Primary scale factor. -----------------------------------------
    /// Log-linear scale factor. Drives horizon and density: k=1 is a
    /// small week-long fixture, k=10 a month-long one, k=100 a quarter,
    /// k=1000 a year. Explicit overrides on individual quotas take
    /// precedence; when omitted, the quota is derived from this value.
    this.k = 10.0,
    // -- Core. ---------------------------------------------------------
    /// Where the generated tree, media, and exports are written.
    required this.outputDir,

    /// Stable RNG seed. Also derives the deterministic base time.
    required this.seed,

    /// Target row count after k-derived scaling. Zero means "no
    /// target": the plan runs to the horizon end and the k-derived
    /// quotas shape the fixture. When positive, quotas are scaled
    /// proportionally so the estimate matches the target; quotas
    /// remain hard caps on top.
    int? journalEntries,
    // -- Field tree quotas. --------------------------------------------
    /// Number of root field nodes, seeded once at the start of a run.
    /// Roots are the top of the field tree; branches hang under them.
    int? fieldRoots,

    /// Hard upper bound on branch (child) field nodes; the plan stops
    /// creating branches once the counter reaches this value. Sized to
    /// spread over the horizon rather than bunch up in the first day.
    int? fieldBranches,

    /// Maximum field tree depth. Bounded to [2, 8]: below two, an
    /// attach action could not exist; above eight, the tree reads as a
    /// deep maze without adding real variety.
    int? fieldMaxDepth,
    // -- Routine quota. ------------------------------------------------
    /// Hard upper bound on live routines; the plan stops creating and
    /// duplicating once the count reaches this value. Deletions and
    /// completions free up room, so the cap bounds the steady state
    /// rather than the total number of creations.
    int? routines,
    // -- Trace quotas. -------------------------------------------------
    /// Soft quotas per trace kind (text, checklist, media, geo). The
    /// picker draws from remaining counts and falls back to text when
    /// all are depleted. Soft, unlike the hard caps above: reaching
    /// zero only shifts the mix.
    Map<String, int>? tracesByType,
    // -- Injection quotas. ---------------------------------------------
    /// Injection quotas per supported failure kind. Each key names a
    /// failure shape in pisar_injections.dart; the value is how many
    /// rows of that shape to inject.
    Map<String, int>? errorsByType,
    // -- Media stubs. --------------------------------------------------
    /// Kinds of media drawn for media traces. Matches MediaKind.
    List<String>? mediaKinds,

    /// Size of each media stub, in bytes. Content does not matter to
    /// the importer; the size only affects ZIP weight.
    int? mediaBytes,
    // -- Diagnostic quotas. --------------------------------------------
    /// Synthetic import conflicts to record. Each clones an existing
    /// journal identity with a divergent body.
    int? importConflictCount,

    /// Dead-letter entries to record. Capped by the number of injected
    /// failures; a larger value is silently clipped.
    int? dloFailureCount,

    /// Compaction passes to run after generation. More than one pass
    /// checks idempotency: the second must not change the entry count.
    int? compactionCycles,
    // -- Time machine. -------------------------------------------------
    /// Historical window, in days. The horizon ends at the current
    /// wall-clock time, so generated history always ends today.
    int? timeSpanDays,

    /// Upper bound on cursor step within a shift, in seconds. The
    /// average step is about half this value; together with
    /// userShiftMin and userOffMin it controls how densely actions are
    /// spaced. A larger value yields fewer actions over the same
    /// horizon.
    int? userTapSec,

    /// Upper bound on shift length, minutes. The average shift is
    /// about half this value (plus thirty seconds), so a setting of 600
    /// yields shifts of roughly five hours.
    int? userShiftMin,

    /// Upper bound on off-pause length, minutes. The average off is
    /// about half this value, so a setting of 1200 yields pauses of
    /// roughly ten hours.
    int? userOffMin,
    // -- Series and export toggles. ------------------------------------
    /// Hard upper bound on monthly series rows; the plan stops
    /// applying series once the counter reaches this value.
    int? seriesMonths,

    /// Probability that a cursor moment with an applicable kind
    /// produces an action. 1.0 means every applicable moment acts;
    /// 1/N thins the action stream by roughly N without changing the
    /// shape of the fixture. Set via --action-density=N. Kept as an
    /// alternative to userTapSec for finer control; at 1.0 (the
    /// default) it does nothing.
    double? actionProbabilityPerMoment,

    /// Whether to export a journal-copy ZIP.
    bool? includeFullCopy,

    /// Whether to export a state data.json stub.
    bool? includeStateZip,

    /// Whether to emit trace corrections.
    bool? includeCorrections,

    /// Whether to emit import resolutions.
    bool? includeImportResolution,

    /// Default UI locale recorded in the plan.
    String? locale,
    // -- Operational flags. --------------------------------------------
    /// When true, the generator plans but writes no journal rows.
    this.validateOnly = false,

    /// When true, progress is written to stdout at each phase boundary.
    this.verbose = true,

    /// When true, the output directory is cleared before generation.
    this.clean = true,
  }) : journalEntries = journalEntries ?? 0,
       fieldRoots = fieldRoots ?? _logLerp(k, 3, 5, 7, 10),
       // Bumped from 7 to 30 so the branch quota is not exhausted
       // inside the first day. At ~25 actions/day the createField
       // share is small enough that branches distribute over the
       // horizon rather than bunching up at the start.
       fieldBranches = fieldBranches ?? _logLerp(k, 30, 90, 270, 800),
       fieldMaxDepth = (fieldMaxDepth ?? _logLerp(k, 3, 5, 7, 8)).clamp(2, 8),
       // Bumped from 15 to 60 so the routine cap is not the binding
       // constraint. With 25 actions/day and typical lifetimes of a
       // couple of days, steady state is a handful of live routines;
       // 60 leaves ample room for churn and for 5 creations/day.
       routines = routines ?? _logLerp(k, 60, 200, 700, 2000),
       tracesByType =
           tracesByType ??
           {
             'text': _logLerp(k, 20, 80, 300, 1000),
             'checklist': _logLerp(k, 12, 50, 200, 700),
             'media': _logLerp(k, 10, 40, 150, 500),
             'geo': _logLerp(k, 4, 15, 50, 200),
           },
       errorsByType =
           errorsByType ??
           const {
             'malformed_json': 3,
             'unknown_routine_action': 2,
             'unknown_field_action': 2,
             'unknown_trace_action': 2,
             'wrong_type': 3,
             'dangling_target': 2,
           },
       mediaKinds = mediaKinds ?? const ['photo', 'audio', 'video', 'file'],
       mediaBytes = mediaBytes ?? 64,
       importConflictCount = importConflictCount ?? 8,
       dloFailureCount = dloFailureCount ?? 14,
       compactionCycles = compactionCycles ?? 1,
       timeSpanDays = timeSpanDays ?? _logLerp(k, 7, 30, 90, 365),
       // Sparse cadence: long shifts, long offs, tens of minutes per
       // tap. With shift=600, off=1200, tap=2345 the cursor produces
       // roughly 25 journal rows per day (see the header comment for
       // the arithmetic). To reach 105/day with the same shift and
       // off, pass --tap-sec=550.
       userTapSec = userTapSec ?? 2345,
       userShiftMin = userShiftMin ?? 600,
       userOffMin = userOffMin ?? 1200,
       seriesMonths = seriesMonths ?? _logLerp(k, 2, 4, 6, 12),
       actionProbabilityPerMoment = (actionProbabilityPerMoment ?? 1.0).clamp(
         0.0,
         1.0,
       ),
       includeFullCopy = includeFullCopy ?? true,
       includeStateZip = includeStateZip ?? true,
       includeCorrections = includeCorrections ?? true,
       includeImportResolution = includeImportResolution ?? false,
       locale = locale ?? 'ru';

  // -- Operational flags (per run, not persisted). --------------------
  //
  // These do not enter coefficientsJson: they describe how this
  // invocation should behave, not how the fixture should be shaped.
  // Persisting them would make a run's mode sticky across invocations.

  /// Where the generated tree, media, and exports are written.
  final String outputDir;

  /// When true, the generator plans but writes no journal rows. Useful
  /// for checking that the action table and the executor agree without
  /// spending time on SQLite writes.
  final bool validateOnly;

  /// When true, progress is written to stdout at each phase boundary.
  /// Silence is preferable in CI, where only the exit code matters.
  final bool verbose;

  /// When true, the output directory is cleared before generation. A
  /// safety check refuses to wipe a directory that does not look like
  /// a previous pisar output (markers come from PisarTuning).
  final bool clean;

  // -- Primary scale factor. ------------------------------------------

  /// Log-linear scale factor. Drives horizon and density: k=1 is a
  /// small week-long fixture, k=10 a month-long one, k=100 a quarter,
  /// k=1000 a year. Explicit overrides on individual quotas take
  /// precedence; when omitted, the quota is derived from this value.
  final double k;

  // -- Core quota and seed. -------------------------------------------

  /// Stable RNG seed. Also derives the deterministic base time.
  final int seed;

  /// Target row count after k-derived scaling. Zero means "no target":
  /// the plan runs to the horizon end and the k-derived quotas shape
  /// the fixture. When positive, quotas are scaled proportionally so
  /// the estimate matches the target; quotas remain hard caps on top.
  final int journalEntries;

  // -- Field tree quotas (k-derived unless overridden). ---------------

  /// Number of root field nodes, seeded once at the start of a run.
  final int fieldRoots;

  /// Hard upper bound on branch nodes; the plan stops creating
  /// branches once the counter reaches this value.
  final int fieldBranches;

  /// Maximum field tree depth, bounded to [2, 8].
  final int fieldMaxDepth;

  // -- Routine quota. --------------------------------------------------

  /// Hard upper bound on live routines; the plan stops creating and
  /// duplicating once the count reaches this value. Deletions and
  /// completions free up room, so the cap bounds the steady state
  /// rather than the total number of creations.
  final int routines;

  // -- Trace quotas. ---------------------------------------------------

  /// Soft quotas per kind: the picker draws from remaining counts and
  /// falls back to text when all are depleted.
  final Map<String, int> tracesByType;

  // -- Injection quotas. -----------------------------------------------

  /// Injection quotas per supported failure kind.
  final Map<String, int> errorsByType;

  // -- Media stubs. ----------------------------------------------------

  /// Kinds of media drawn for media traces.
  final List<String> mediaKinds;

  /// Size of each media stub, in bytes.
  final int mediaBytes;

  // -- Diagnostic quotas. ----------------------------------------------

  /// Synthetic import conflicts to record.
  final int importConflictCount;

  /// Dead-letter entries to record (capped by injected failures).
  final int dloFailureCount;

  /// Compaction passes to run after generation.
  final int compactionCycles;

  // -- Time machine. ---------------------------------------------------

  /// Historical window, in days.
  final int timeSpanDays;

  /// Upper bound on cursor step within a shift, in seconds. The
  /// average step is about half this value; together with
  /// userShiftMin and userOffMin it controls how densely actions are
  /// spaced. A larger value yields fewer actions over the same
  /// horizon.
  final int userTapSec;

  /// Upper bound on shift length, minutes. The average shift is about
  /// half this value (plus thirty seconds), so a setting of 600 yields
  /// shifts of roughly five hours.
  final int userShiftMin;

  /// Upper bound on off-pause length, minutes. The average off is
  /// about half this value, so a setting of 1200 yields pauses of
  /// roughly ten hours.
  final int userOffMin;

  /// Probability that a cursor moment with an applicable kind produces
  /// an action. 1.0 means every applicable moment acts; 1/N thins the
  /// action stream by roughly N without changing the shape of the
  /// fixture. Set via --action-density=N. Kept as an alternative to
  /// userTapSec for finer control; at 1.0 (the default) it does
  /// nothing.
  final double actionProbabilityPerMoment;

  // -- Series and export toggles. --------------------------------------

  /// Hard upper bound on monthly series rows; the plan stops applying
  /// series once the counter reaches this value.
  final int seriesMonths;

  /// Whether to export a journal-copy ZIP.
  final bool includeFullCopy;

  /// Whether to export a state data.json stub.
  final bool includeStateZip;

  /// Whether to emit trace corrections.
  final bool includeCorrections;

  /// Whether to emit import resolutions.
  final bool includeImportResolution;

  /// Default UI locale recorded in the plan.
  final String locale;

  /// Serialises the coefficient map; k goes first so the scale factor
  /// is visible at a glance. Operational flags are omitted; they are
  /// per-run choices, not recurring configuration. Persisted only to
  /// gen-params and to the per-run report; state does not read it
  /// back.
  Map<String, dynamic> coefficientsJson() => {
    'k': k,
    'journal_entries': journalEntries,
    'field_roots': fieldRoots,
    'field_branches': fieldBranches,
    'field_max_depth': fieldMaxDepth,
    'routines': routines,
    'traces_by_type': tracesByType,
    'errors_by_type': errorsByType,
    'seed': seed,
    'media_bytes': mediaBytes,
    'media_kinds': mediaKinds,
    'import_conflict_count': importConflictCount,
    'dlo_failure_count': dloFailureCount,
    'compaction_cycles': compactionCycles,
    'time_span_days': timeSpanDays,
    'user_tap_sec': userTapSec,
    'user_shift_min': userShiftMin,
    'user_off_min': userOffMin,
    'series_months': seriesMonths,
    'action_probability_per_moment': actionProbabilityPerMoment,
    'include_full_copy': includeFullCopy,
    'include_state_zip': includeStateZip,
    'include_corrections': includeCorrections,
    'include_import_resolution': includeImportResolution,
    'locale': locale,
  };

  /// Interleaves human-readable descriptions so the resulting JSON is
  /// self-documenting. Description keys are filtered out on reload.
  static Map<String, dynamic> annotate(Map<String, dynamic> config) {
    final out = <String, dynamic>{};
    final desc = coefficientDescriptions();
    for (final e in config.entries) {
      out[e.key] = e.value;
      if (desc.containsKey(e.key)) {
        out['${e.key}_description'] = desc[e.key];
      }
    }
    return out;
  }

  /// Human-readable descriptions keyed by coefficient name. Kept in
  /// step with coefficientsJson; a key added there and forgotten here
  /// simply goes unannotated, which is harmless.
  static Map<String, String> coefficientDescriptions() => const {
    'k':
        'Scale factor on a log-linear axis (1, 10, 100, 1000); drives '
        'horizon and density.',
    'journal_entries':
        'Approximate target for total journal rows; when positive, '
        'quotas are scaled to match. Zero means run to the horizon end.',
    'field_roots': 'Number of root field nodes (seeded once at start).',
    'field_branches':
        'Hard upper bound on branch (child) field nodes; the plan stops '
        'creating branches once reached. Sized to spread over the horizon.',
    'field_max_depth': 'Maximum field tree depth.',
    'routines':
        'Hard upper bound on live routines; the plan stops creating and '
        'duplicating once reached. Deletions free up room.',
    'traces_by_type':
        'Soft quotas per trace kind (text, checklist, media, geo); once '
        'depleted the picker falls back to text.',
    'errors_by_type': 'Injection quotas per supported failure kind.',
    'seed': 'RNG seed; also derives the deterministic base time.',
    'media_bytes': 'Size of each media stub, in bytes.',
    'media_kinds': 'Media kinds drawn for media traces.',
    'import_conflict_count': 'Synthetic import conflicts to record.',
    'dlo_failure_count':
        'Dead-letter entries to record (capped by injected failures).',
    'compaction_cycles': 'Compaction passes to run after generation.',
    'time_span_days': 'Historical window, in days.',
    'user_tap_sec':
        'Upper bound on cursor step within a shift, seconds; the average '
        'step is about half this value. With shift=600 and off=1200, '
        'tap=2345 yields about 25 actions/day; tap=550 yields about 105.',
    'user_shift_min':
        'Upper bound on shift length, minutes; the average shift is about '
        'half this value (plus thirty seconds).',
    'user_off_min':
        'Upper bound on off-pause length, minutes; the average off is '
        'about half this value.',
    'series_months':
        'Hard upper bound on monthly series rows; the plan stops applying '
        'series once reached.',
    'action_probability_per_moment':
        'Fraction of applicable cursor moments that produce an action; '
        '1.0 means act every moment, 1/N thins by N.',
    'include_full_copy': 'Whether to export a journal-copy ZIP.',
    'include_state_zip': 'Whether to export a state data.json stub.',
    'include_corrections': 'Whether to emit trace corrections.',
    'include_import_resolution': 'Whether to emit import resolutions.',
    'locale': 'Default UI locale recorded in the plan.',
  };

  /// Parses command-line arguments. Recognized: --output, --seed, --k,
  /// --journal-entries, --small (equivalent to --journal-entries=77),
  /// --clean/--keep, --quiet, --validate-only, --time-span-days,
  /// --tap-sec, --action-density. Unknown arguments are silently
  /// ignored, matching argen.
  ///
  /// Note: the parse path defaults k to 1.0 while the constructor
  /// defaults it to 10.0. This is deliberate: a bare invocation of the
  /// tool produces the smallest useful fixture, while the constructor
  /// default suits callers (the smoker, tests) that pick their own k.
  static PisarConfig parse(List<String> args) {
    String? output;
    int? seed;
    double? k;
    int? journalEntries;
    int? timeSpanDays;
    int? tapSec;
    double? actionProbabilityPerMoment;
    bool clean = true;
    bool verbose = true;
    bool validateOnly = false;
    for (final arg in args) {
      if (arg.startsWith('--output=')) {
        output = arg.substring(9);
      } else if (arg.startsWith('--seed=')) {
        seed = int.tryParse(arg.substring(7));
      } else if (arg.startsWith('--k=')) {
        k = double.tryParse(arg.substring(4));
      } else if (arg.startsWith('--journal-entries=')) {
        journalEntries = int.tryParse(arg.substring(18));
      } else if (arg.startsWith('--time-span-days=')) {
        timeSpanDays = int.tryParse(arg.substring(16));
      } else if (arg.startsWith('--tap-sec=')) {
        tapSec = int.tryParse(arg.substring(10));
      } else if (arg.startsWith('--action-density=')) {
        final n = double.tryParse(arg.substring(18));
        if (n != null && n > 0) actionProbabilityPerMoment = 1.0 / n;
      } else if (arg == '--clean') {
        clean = true;
      } else if (arg == '--keep') {
        clean = false;
      } else if (arg == '--quiet') {
        verbose = false;
      } else if (arg == '--validate-only') {
        validateOnly = true;
      } else if (arg == '--small') {
        journalEntries = 77;
      }
    }
    return PisarConfig(
      k: k ?? 1.0,
      outputDir: output ?? 'build/pisar',
      seed: seed ?? 0xBEEF,
      journalEntries: journalEntries,
      timeSpanDays: timeSpanDays,
      userTapSec: tapSec,
      actionProbabilityPerMoment: actionProbabilityPerMoment,
      validateOnly: validateOnly,
      clean: clean,
      verbose: verbose,
    );
  }
}

/// Rough count of journal rows a config will produce. Used only by
/// scaleConfigToTarget; k-derived quotas are already roughly sized, so
/// the estimate is a coarse guide, not an exact prediction.
///
/// The coefficients below (two rows per branch, six per routine, two
/// per series month) are the only place these multipliers live; a
/// rebalancing of the action table that changes rows-per-entity would
/// invalidate the estimate and should update these numbers too.
int estimatePisarEntries(PisarConfig cfg) {
  final fieldEntries = cfg.fieldRoots + 2 * cfg.fieldBranches;
  final routineEntries = cfg.routines * 6;
  final totalTraces = cfg.tracesByType.values.fold<int>(0, (a, b) => a + b);
  final corrections = (cfg.includeCorrections && totalTraces > 0)
      ? (totalTraces < 10 ? totalTraces : 10)
      : 0;
  final traceEntries = totalTraces + corrections;
  final errorEntries = cfg.errorsByType.values.fold<int>(0, (a, b) => a + b);
  final seriesEntries = cfg.seriesMonths * 2;
  return fieldEntries +
      routineEntries +
      traceEntries +
      errorEntries +
      seriesEntries;
}

/// Returns a copy of cfg whose quota fields are scaled so that the
/// estimated journal size matches target. k is preserved so subsequent
/// derivations still see the original scale; non-quota fields (seed,
/// media kinds, toggles, time-machine parameters) pass through
/// unchanged, because scaling the horizon or cadence would change the
/// shape of the history, not just its size.
/// actionProbabilityPerMoment is preserved as-is; it is an explicit
/// density lever, not a shape parameter.
PisarConfig scaleConfigToTarget(PisarConfig cfg, int target) {
  final estimated = estimatePisarEntries(cfg);
  if (estimated <= 0 || target <= 0) return cfg;
  final ratio = target / estimated;
  int scale(int v, {int min = 0}) => (v * ratio).round().clamp(min, 1 << 30);
  return PisarConfig(
    k: cfg.k,
    outputDir: cfg.outputDir,
    seed: cfg.seed,
    journalEntries: cfg.journalEntries,
    fieldRoots: scale(cfg.fieldRoots, min: 1),
    fieldBranches: scale(cfg.fieldBranches, min: 0),
    fieldMaxDepth: cfg.fieldMaxDepth,
    routines: scale(cfg.routines, min: 1),
    tracesByType: {
      for (final e in cfg.tracesByType.entries) e.key: scale(e.value, min: 0),
    },
    errorsByType: {
      for (final e in cfg.errorsByType.entries) e.key: scale(e.value, min: 0),
    },
    mediaKinds: cfg.mediaKinds,
    mediaBytes: cfg.mediaBytes,
    importConflictCount: cfg.importConflictCount,
    dloFailureCount: cfg.dloFailureCount,
    compactionCycles: cfg.compactionCycles,
    timeSpanDays: cfg.timeSpanDays,
    userTapSec: cfg.userTapSec,
    userShiftMin: cfg.userShiftMin,
    userOffMin: cfg.userOffMin,
    seriesMonths: scale(cfg.seriesMonths, min: 0),
    actionProbabilityPerMoment: cfg.actionProbabilityPerMoment,
    includeFullCopy: cfg.includeFullCopy,
    includeStateZip: cfg.includeStateZip,
    includeCorrections: cfg.includeCorrections,
    includeImportResolution: cfg.includeImportResolution,
    locale: cfg.locale,
    validateOnly: cfg.validateOnly,
    verbose: cfg.verbose,
    clean: cfg.clean,
  );
}
