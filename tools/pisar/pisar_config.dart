// tools/pisar/pisar_config.dart
// Coefficient configuration for the pisar event-journal generator.
//
// The primary knob is [k], a scale factor on a log-linear axis
// (1, 10, 100, 1000). It drives both the horizon (timeSpanDays) and the
// density of content (routines, traces, fields): higher k produces a
// longer history with more entities per day. Individual quotas may be
// overridden explicitly; when omitted, they are derived from k.
// journalEntries, when positive, acts as a final cap on total rows after
// k-based scaling; when zero, the plan runs to the horizon end and the
// k-derived quotas determine the shape of the fixture.

import 'dart:math';

/// Piecewise log-linear interpolation across four control points at
/// k = 1, 10, 100, 1000. Values between control points are interpolated
/// linearly in log10(k), so the growth from k=1 to k=10 is smooth rather
/// than stepwise. Values below 1 clamp to the first control point.
int _logLerp(double k, int v1, int v10, int v100, int v1000) {
  if (k <= 1) return v1;
  final t = (log(k) / ln10).clamp(0.0, 3.0);
  if (t <= 1) return (v1 + (v10 - v1) * t).round();
  if (t <= 2) return (v10 + (v100 - v10) * (t - 1)).round();
  return (v100 + (v1000 - v100) * (t - 2)).round();
}

class PisarConfig {
  PisarConfig({
    this.k = 1.0,
    required this.outputDir,
    required this.seed,
    int? journalEntries,
    int? fieldRoots,
    int? fieldBranches,
    int? fieldMaxDepth,
    int? routines,
    Map<String, int>? tracesByType,
    Map<String, int>? errorsByType,
    List<String>? mediaKinds,
    int? mediaBytes,
    int? importConflictCount,
    int? dloFailureCount,
    int? compactionCycles,
    int? timeSpanDays,
    int? userTapSec,
    int? userShiftMin,
    int? userOffMin,
    int? seriesMonths,
    bool? includeFullCopy,
    bool? includeStateZip,
    bool? includeCorrections,
    bool? includeImportResolution,
    String? locale,
    this.validateOnly = false,
    this.verbose = true,
    this.clean = true,
  }) : journalEntries = journalEntries ?? 0,
       fieldRoots = fieldRoots ?? _logLerp(k, 3, 5, 7, 10),
       fieldBranches = fieldBranches ?? _logLerp(k, 7, 15, 33, 80),
       fieldMaxDepth = (fieldMaxDepth ?? _logLerp(k, 3, 5, 7, 8)).clamp(2, 8),
       routines = routines ?? _logLerp(k, 15, 60, 200, 700),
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
       userTapSec = userTapSec ?? 120,
       userShiftMin = userShiftMin ?? 45,
       userOffMin = userOffMin ?? 20,
       seriesMonths = seriesMonths ?? _logLerp(k, 2, 4, 6, 12),
       includeFullCopy = includeFullCopy ?? true,
       includeStateZip = includeStateZip ?? true,
       includeCorrections = includeCorrections ?? true,
       includeImportResolution = includeImportResolution ?? false,
       locale = locale ?? 'ru';

  // -- Operational flags (per run, not persisted). -------------------------

  /// Where the generated tree, media, and exports are written.
  final String outputDir;

  /// When true, the generator plans but writes no journal rows.
  final bool validateOnly;

  /// When true, progress is written to stdout at each phase boundary.
  final bool verbose;

  /// When true, the output directory is cleared before generation.
  final bool clean;

  // -- Primary scale factor. -----------------------------------------------

  /// Log-linear scale factor. Drives horizon and density: k=1 is a small
  /// week-long fixture, k=10 a month-long one, k=100 a quarter, k=1000 a
  /// year. Explicit overrides on individual quotas take precedence; when
  /// omitted, the quota is derived from this value.
  final double k;

  // -- Core quota and seed. ------------------------------------------------

  /// Stable RNG seed. Also derives the deterministic base time.
  final int seed;

  /// Target row count after k-derived scaling. Zero means "no target":
  /// the plan runs to the horizon end and the k-derived quotas shape the
  /// fixture.
  final int journalEntries;

  // -- Field tree quotas (k-derived unless overridden). --------------------

  final int fieldRoots;
  final int fieldBranches;
  final int fieldMaxDepth;

  // -- Routine quota. ------------------------------------------------------

  final int routines;

  // -- Trace quotas. -------------------------------------------------------

  final Map<String, int> tracesByType;

  // -- Injection quotas. ---------------------------------------------------

  final Map<String, int> errorsByType;

  // -- Media stubs. --------------------------------------------------------

  final List<String> mediaKinds;
  final int mediaBytes;

  // -- Diagnostic quotas. --------------------------------------------------

  final int importConflictCount;
  final int dloFailureCount;
  final int compactionCycles;

  // -- Time machine. -------------------------------------------------------

  final int timeSpanDays;
  final int userTapSec;
  final int userShiftMin;
  final int userOffMin;

  // -- Series and export toggles. ------------------------------------------

  final int seriesMonths;
  final bool includeFullCopy;
  final bool includeStateZip;
  final bool includeCorrections;
  final bool includeImportResolution;
  final String locale;

  /// Serializes the coefficient map; k goes first so the scale factor is
  /// visible at a glance. Operational flags are omitted; they are per-run
  /// choices, not recurring configuration.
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

  static Map<String, String> coefficientDescriptions() => const {
    'k':
        'Scale factor on a log-linear axis (1, 10, 100, 1000); drives '
        'horizon and density.',
    'journal_entries':
        'Target total of journal rows; 0 means run to horizon end.',
    'field_roots': 'Number of root field nodes.',
    'field_branches': 'Upper bound on branch (child) field nodes.',
    'field_max_depth': 'Maximum field tree depth.',
    'routines': 'Number of routines to emit.',
    'traces_by_type': 'Trace quotas per kind (text, checklist, media, geo).',
    'errors_by_type': 'Injection quotas per supported failure kind.',
    'seed': 'RNG seed; also derives the deterministic base time.',
    'media_bytes': 'Size of each media stub, in bytes.',
    'media_kinds': 'Media kinds drawn for media traces.',
    'import_conflict_count': 'Synthetic import conflicts to record.',
    'dlo_failure_count':
        'Dead-letter entries to record (capped by injected failures).',
    'compaction_cycles': 'Compaction passes to run after generation.',
    'time_span_days': 'Historical window, in days.',
    'user_tap_sec': 'Upper bound on tap spacing within a shift, seconds.',
    'user_shift_min': 'Upper bound on shift length, minutes.',
    'user_off_min': 'Upper bound on off-pause length, minutes.',
    'series_months': 'Monthly series rows emitted at the tail.',
    'include_full_copy': 'Whether to export a journal-copy ZIP.',
    'include_state_zip': 'Whether to export a state data.json stub.',
    'include_corrections': 'Whether to emit trace corrections.',
    'include_import_resolution': 'Whether to emit import resolutions.',
    'locale': 'Default UI locale recorded in the plan.',
  };

  /// Rebuilds a config from a coefficient map. Every field is read if
  /// present; fields absent from the map fall through to k-derived
  /// defaults in the constructor, so deleting a field from the state JSON
  /// is enough to make it re-derive from k.
  static PisarConfig fromCoefficients(
    Map<String, dynamic> json, {
    required String outputDir,
    required bool clean,
    required bool verbose,
  }) {
    int? i(String key) => (json[key] as num?)?.toInt();
    double? d(String key) => (json[key] as num?)?.toDouble();
    bool? b(String key) => json[key] as bool?;
    Map<String, int>? mi(String key) {
      final raw = json[key];
      if (raw is! Map) return null;
      return {
        for (final e in raw.entries) e.key.toString(): (e.value as num).toInt(),
      };
    }

    return PisarConfig(
      k: d('k') ?? 1.0,
      outputDir: outputDir,
      seed: i('seed') ?? 0xBEEF,
      journalEntries: i('journal_entries'),
      fieldRoots: i('field_roots'),
      fieldBranches: i('field_branches'),
      fieldMaxDepth: i('field_max_depth'),
      routines: i('routines'),
      tracesByType: mi('traces_by_type'),
      errorsByType: mi('errors_by_type'),
      mediaKinds: (json['media_kinds'] as List?)
          ?.map((e) => e.toString())
          .toList(),
      mediaBytes: i('media_bytes'),
      importConflictCount: i('import_conflict_count'),
      dloFailureCount: i('dlo_failure_count'),
      compactionCycles: i('compaction_cycles'),
      timeSpanDays: i('time_span_days'),
      userTapSec: i('user_tap_sec'),
      userShiftMin: i('user_shift_min'),
      userOffMin: i('user_off_min'),
      seriesMonths: i('series_months'),
      includeFullCopy: b('include_full_copy'),
      includeStateZip: b('include_state_zip'),
      includeCorrections: b('include_corrections'),
      includeImportResolution: b('include_import_resolution'),
      locale: json['locale'] as String?,
      validateOnly: false,
      verbose: verbose,
      clean: clean,
    );
  }

  /// Parses command-line arguments. Recognized: --output, --seed, --k,
  /// --journal-entries, --small (equivalent to --journal-entries=77),
  /// --clean/--keep, --quiet, --validate-only. Unknown arguments are
  /// silently ignored, matching argen.
  static PisarConfig parse(List<String> args) {
    String? output;
    int? seed;
    double? k;
    int? journalEntries;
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
      validateOnly: validateOnly,
      clean: clean,
      verbose: verbose,
    );
  }
}

/// Rough count of journal rows a config will produce. Used only by
/// scaleConfigToTarget; k-derived quotas are already roughly sized, so
/// the estimate is a coarse guide, not an exact prediction.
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
/// media kinds, toggles, time-machine parameters) pass through unchanged,
/// because scaling the horizon or cadence would change the shape of the
/// history, not just its size.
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
