// tools/nightscribe/nightscribe_config.dart
// Parses tools/nightscribe/nightscribe_config.json into a typed config.
// No environment variables are read; every run parameter lives in the
// JSON file. Missing keys fall back to defaults recorded here.
//
// k — horizon in months: the generator walks the past k months and may
//     schedule routines up to k months into the future. Default 3.
// d — density: target journal rows per day is d * 10. Also drives the
//     derived quotas for fields, branches, routines, traces, media,
//     Others, and plot threads. Default 3.
// seed — deterministic RNG seed. Default 2024.
// compactions — how many mid-run compactions the pipeline performs.
//     Default 1.
// out — output directory for ZIPs and reports, relative to the working
//     directory or absolute. Default tools/nightscribe/out.
// keep_raw — keep the raw (uncompacted) ZIP of the raw pass. Default
//     false.
// locale — report locale tag. Default ru.
//
// To reset the shared state file, delete tools/nightscribe/
// nightscribe_state.json; there is no reset flag, because a flag left
// on would wipe state on every run.

import 'dart:convert';
import 'dart:io';

/// Typed run configuration. Derived quotas are computed once at load.
class NightscribeConfig {
  /// RNG seed for the whole run.
  final int seed;

  /// Horizon in months: past window and scheduling depth.
  final int k;

  /// Density coefficient: target journal rows per day is d * 10.
  final int d;

  /// How many mid-run compactions the pipeline performs.
  final int compactions;

  /// Output directory for ZIPs and reports.
  final Directory out;

  /// Keep the raw (uncompacted) ZIP from the raw pass.
  final bool keepRaw;

  /// Report locale tag.
  final String locale;

  // ---- Derived quotas from d ----

  /// Fields and branches: d each.
  final int targetFields;
  final int targetBranches;

  /// Routines: 2d in flight.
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

  const NightscribeConfig({
    required this.seed,
    required this.k,
    required this.d,
    required this.compactions,
    required this.out,
    required this.keepRaw,
    required this.locale,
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

  /// Horizon in days, derived from months (thirty days each).
  int get timeSpanDays => k * 30;

  /// Scheduling depth in seconds, derived from months.
  int get schedulingDepthSec => k * 30 * 24 * 3600;

  /// Target journal rows per day.
  int get rowsPerDay => d * 10;

  /// Builds a config from a parsed JSON map, applying defaults per key.
  factory NightscribeConfig.fromJson(Map<String, dynamic> json) {
    final seed = (json['seed'] as num?)?.toInt() ?? 2024;
    final k = (json['k'] as num?)?.toInt() ?? 3;
    final d = (json['d'] as num?)?.toInt() ?? 3;
    final compactions = (json['compactions'] as num?)?.toInt() ?? 1;
    final outPath = (json['out'] as String?) ?? 'tools/nightscribe/out';
    final keepRaw = (json['keep_raw'] as bool?) ?? false;
    final locale = (json['locale'] as String?) ?? 'ru';

    return NightscribeConfig(
      seed: seed,
      k: k,
      d: d,
      compactions: compactions < 0 ? 0 : compactions,
      out: Directory(outPath),
      keepRaw: keepRaw,
      locale: locale,
      // Derived quotas from d; see the header for the formulas.
      targetFields: d,
      targetBranches: d,
      targetRoutines: 2 * d,
      targetTraces: 6 * d,
      targetPhoto: 4 * d,
      targetAudio: 2 * d,
      targetVideo: d,
      targetGeo: 2 * d,
      targetFile: d,
      targetOthers: d,
      targetThreads: 1 + (d ~/ 3),
    );
  }

  /// A short human-readable summary for run logs.
  @override
  String toString() =>
      'NightscribeConfig(seed: $seed, k: $k, d: $d, '
      'compactions: $compactions, out: ${out.path}, '
      'keepRaw: $keepRaw, locale: $locale)';

  /// Reads the config from [path] and returns a typed instance. A missing
  /// file returns defaults; the caller logs the fact, not this method.
  static Future<NightscribeConfig> load([String? path]) async {
    final target = File(path ?? 'tools/nightscribe/nightscribe_config.json');
    if (!await target.exists()) {
      // Directory is not a const constructor, so this call is not const;
      // the constructor itself remains const for callers that can pass
      // compile-time constants.
      return NightscribeConfig(
        seed: 2024,
        k: 3,
        d: 3,
        compactions: 1,
        out: Directory('tools/nightscribe/out'),
        keepRaw: false,
        locale: 'ru',
        targetFields: 3,
        targetBranches: 3,
        targetRoutines: 6,
        targetTraces: 18,
        targetPhoto: 12,
        targetAudio: 6,
        targetVideo: 3,
        targetGeo: 6,
        targetFile: 3,
        targetOthers: 3,
        targetThreads: 2,
      );
    }
    final raw = await target.readAsString();
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('nightscribe_config.json must be an object');
    }
    return NightscribeConfig.fromJson(decoded);
  }
}
