// tools/pisar/pisar_tuning.dart
// Single source of truth for every numeric knob in pisar.
//
// The file holds three classes. PisarTuning carries the constants
// that shape the fixture: time arithmetic, schedule and notice
// ranges, archetype and length distributions, geo anchors, injection
// constants, smoker defaults, seed mixing, and the output-directory
// marker set. PisarArtifacts carries the names of files and
// directories pisar writes and reads. PisarWeights carries the
// action weights. Nothing here imports from the rest of pisar, so
// the file reads and edits standalone; every value is a plain
// constant that other files reference by name.
//
// Convention: durations are in unix seconds unless the name says
// otherwise (minutes for shift and off bounds, days for horizon and
// schedule ranges). Weights are relative; the picker renormalises
// across the applicable kinds on every draw, so absolute scale does
// not matter, only ratios within one call.

/// Names of the files and directories pisar writes and reads.
///
/// A separate class from PisarTuning because these are identity
/// strings, not numeric knobs: they belong to the file-system
/// contract, not to the shape of the fixture. Grouping them here keeps
/// every path visible in one place and lets the output-marker set in
/// PisarTuning stay in sync with the artifacts it protects.
class PisarArtifacts {
  const PisarArtifacts._();

  // -- Database and state. ---------------------------------------------

  /// Name of the SQLite database each fixture opens. Part of the
  /// output-marker set, so a directory that contains it is recognised
  /// as a previous pisar output.
  static const String databaseFile = 'polyrutina.sqlite';

  /// Name of the state data.json stub the export writes alongside the
  /// journal copy. The name is fixed by the state ZIP contract; the
  /// stub's contents are not a full export.
  static const String stateStubFile = 'data.json';

  /// Name of the persisted pisar state (origin_key, seq, generation).
  /// Shared between pisar.dart and pisar_smoker.dart.
  static const String stateFile = 'pisar_state.json';

  // -- Exports. --------------------------------------------------------

  /// Name of the journal-copy ZIP.
  static const String journalZipFile = 'pisar_journal_copy.zip';

  /// Name of the parameter record written before export and carried
  /// inside the ZIP. Self-describing run metadata.
  static const String genParamsFile = 'gen-params.json';

  /// Name of the DLO document. Written before compaction, so disputed
  /// letters and unresolved conflicts are captured while their source
  /// rows still exist.
  static const String dloFile = 'dlo.json';

  // -- Reports. --------------------------------------------------------

  /// Name of the human-readable per-run report.
  static const String reportFile = 'report.md';

  /// Name of the machine-readable per-run summary. Also written per
  /// pass by the smoker.
  static const String goldenFile = 'golden.json';

  // -- Directories. ----------------------------------------------------

  /// Subdirectory of an output root that holds the database and the
  /// layer state.
  static const String genDirName = 'gen';

  /// Subdirectory of an output root that holds the loose export parts
  /// and the ZIP.
  static const String exportsDirName = 'exports';

  /// Subdirectory of an output root that holds media stubs.
  static const String mediaDirName = 'media';

  /// Subdirectory of an output root used to verify an import in a
  /// fresh DB.
  static const String verifyDirName = 'verify';

  /// Subdirectory of a pass root used by the smoker to verify an
  /// import in a fresh DB.
  static const String importDirName = 'import';

  // -- Smoker pass names. ----------------------------------------------
  //
  // Three passes, each reserving a non-overlapping seq window in the
  // shared state file. The names are stable because report lines and
  // directory listings reference them.

  /// Name of the clean pass (no injections, compaction, roundtrip).
  static const String cleanPassDir = 'clean';

  /// Name of the raw pass (no injections, no compaction), kept only
  /// when PISAR_KEEP_RAW is set.
  static const String rawPassDir = 'raw';

  /// Name of the dirty pass (injections, compaction).
  static const String dirtyPassDir = 'dirty';
}

/// Numeric constants for pisar, grouped by subsystem.
///
/// Each section carries a block comment explaining the group's role,
/// and each value carries a note about what it controls. Values that
/// look arbitrary were chosen to keep the fixture well-shaped rather
/// than to match a specific external number.
class PisarTuning {
  const PisarTuning._();

  // -- Time arithmetic. ------------------------------------------------
  //
  // Calendar quantities are applied to unix seconds. The base constants
  // below are the only place where these conversions live; callers
  // multiply or divide by them rather than writing 86400 or 3600
  // inline. The remaining constants bound edge cases: a shift may
  // never be shorter than one minute, a notice sits on a ten-minute
  // grid, and a series month is populated for twenty-eight days so
  // the shortest calendar month always fits without clipping.

  /// Seconds in one calendar day. Used for horizon, schedule, and
  /// overdue arithmetic.
  static const int secondsPerDay = 86400;

  /// Seconds in one hour. Used for overdue-schedule bounds and for
  /// block-time edit bounds.
  static const int secondsPerHour = 3600;

  /// Seconds in one minute. Used to convert the shift and off bounds
  /// (configured in minutes) into the seconds the cursor works in.
  static const int secondsPerMinute = 60;

  /// Minimum shift length, seconds. Guarantees that a drawn shift is
  /// non-degenerate even when the configured shift bound is tiny.
  static const int minShiftSeconds = 60;

  /// Notice lead-time step, seconds. A notice is a multiple of this
  /// value, so lead times sit on a ten-minute grid.
  static const int noticeStepSeconds = 600;

  /// Days populated per series month. Twenty-eight is the shortest
  /// calendar month, so a month always fits without clipping.
  static const int seriesDays = 28;

  // -- Schedule and notice ranges. ------------------------------------
  //
  // Scheduling draws uniformly within these ranges. A future schedule
  // lands between one and seven days ahead, so a fixture always has a
  // visible horizon of pending work. An overdue schedule lands between
  // one and twenty-five hours in the past, producing a backlog a
  // projection can observe. A notice lead time is one to six steps
  // (ten to sixty minutes). A block-time edit spans zero to one hour,
  // matching a typical correction.

  /// Maximum future schedule offset, days. A future schedule lands
  /// between one and this many days ahead of the cursor.
  static const int scheduleFutureMaxDays = 7;

  /// Minimum overdue schedule offset, hours. An overdue schedule lands
  /// at least this far in the past.
  static const int schedulePastMinHours = 1;

  /// Maximum overdue schedule offset, hours. Combined with the minimum,
  /// an overdue schedule lands one to twenty-five hours in the past.
  static const int schedulePastMaxHours = 25;

  /// Maximum notice lead time, expressed as a number of notice steps.
  /// Six steps of ten minutes each give a one-hour ceiling; the
  /// minimum is one step.
  static const int noticeMaxSteps = 6;

  /// Maximum block-time edit, seconds. One hour matches a typical
  /// correction without producing implausibly long blocks.
  static const int blockTimeEditMaxSeconds = 3600;

  // -- Distributions. -------------------------------------------------
  //
  // Archetype shares control the mix of routine kinds created: normal,
  // abandoned, scheduled, pre-deleted, or already running. The shares
  // are cumulative thresholds on a single uniform draw, so they sum to
  // one. The plot probability controls how often a routine is assigned
  // a story thread; when a plot is present, its traces read as one
  // story rather than unrelated notes. Note-length thresholds split a
  // uniform draw into short, medium, and long, with short and medium
  // dominating by design. The checklist-done share controls how often
  // a freshly drawn checklist item is checked. The series-skip share
  // leaves roughly a quarter of a month's days blank, so a series
  // reads as real usage rather than a full grid.

  /// Cumulative threshold for a normal archetype. Below this share on
  /// a uniform draw, the routine is normal.
  static const double archetypeNormalBelow = 0.60;

  /// Cumulative threshold for an abandoned archetype.
  static const double archetypeAbandonedBelow = 0.80;

  /// Cumulative threshold for a scheduled archetype.
  static const double archetypeScheduledBelow = 0.90;

  /// Cumulative threshold for a pre-deleted archetype.
  static const double archetypeDeletedBelow = 0.95;

  /// Probability that a newly created routine is assigned a plot.
  /// Below this share the routine draws its slot texts from the plot's
  /// beats; above it, from the free lists.
  static const double plotProbability = 0.30;

  /// Cumulative threshold for a short note.
  static const double noteLengthShortBelow = 0.55;

  /// Cumulative threshold for a medium note. Above this share the note
  /// is long; long notes are rare on purpose.
  static const double noteLengthMediumBelow = 0.90;

  /// Probability that a freshly drawn checklist item is marked done.
  /// High by design: a checklist in a log usually reads as mostly
  /// finished.
  static const double checklistDoneProbability = 0.95;

  /// Probability that a single day of a series month is left blank.
  /// Applied per day; roughly a quarter of the month ends up empty.
  static const double seriesSkipProbability = 0.25;

  // -- Geo anchors. ----------------------------------------------------
  //
  // Base coordinates and a small jitter produce plausible but fake
  // geographic fixes. The jitter is expressed in ten-thousandths of a
  // degree, giving about a kilometre of variation; the accuracy
  // expression yields five to fifteen metres, matching a consumer GPS
  // fix. The values are not meant to point anywhere real, only to be
  // well-formed.

  /// Base latitude, degrees. Every geo fix jitters around this value.
  static const double geoBaseLat = 55.0;

  /// Base longitude, degrees. Every geo fix jitters around this value.
  static const double geoBaseLon = 37.0;

  /// Jitter span, ten-thousandths of a degree. The offset is drawn
  /// uniformly from [0, span) and divided by ten thousand.
  static const int geoSpanTenThousandths = 1000;

  /// Accuracy floor, metres. Combined with the range below, the
  /// reported accuracy is five to fifteen metres.
  static const double geoAccuracyFloor = 5.0;

  /// Accuracy range, tenths of a metre. The offset is drawn uniformly
  /// from [0, range) and divided by ten.
  static const int geoAccuracyRangeTenths = 100;

  // -- Injection constants. --------------------------------------------
  //
  // A dangling-target injection points at an id far above any
  // plausible real id, so it can never accidentally resolve. The
  // conflict-name template produces names recognisable in a dump
  // without colliding with real routine names.

  /// Base id for a dangling-target injection. Far above any plausible
  /// real journal id; the index is added on top.
  static const int danglingTargetBase = 999999;

  /// Name prefix for a synthetic import conflict. The index is
  /// appended; the prefix marks the entry as injected at a glance.
  static const String conflictNamePrefix = 'conflict_';

  // -- Smoker defaults. ------------------------------------------------
  //
  // Used by pisar_smoker when the corresponding PISAR_* environment
  // variable is unset. They match pisar.dart's own defaults where the
  // two tools overlap, so a bare run from either tool yields the same
  // fixture.

  /// Default k for the smoker. One is the smallest fixture: roughly a
  /// week at low density.
  static const double smokerDefaultK = 1.0;

  /// Default seed for the smoker. Seven is arbitrary but stable.
  static const int smokerDefaultSeed = 7;

  /// Default journal target for the smoker. Zero disables the target;
  /// the k-derived quotas shape the fixture instead.
  static const int smokerDefaultEntries = 0;

  /// Default output directory for the smoker.
  static const String smokerDefaultOut = 'build/pisar';

  /// Whether the smoker keeps the raw (uncompacted, uninjected) pass.
  /// Off by default; kept only when PISAR_KEEP_RAW is set.
  static const bool smokerDefaultKeepRaw = false;

  // -- Seed mixing. ----------------------------------------------------
  //
  // The generator runs independent random streams from one seed: cursor,
  // plan, and injection. Each XOR mask separates the streams so a plan
  // action and a cursor step that happen to draw the same uniform value
  // still produce different concrete numbers. The masks are the same
  // across pisar and pisar_smoker, so both tools derive the same
  // trajectories from the same seed.
  //
  // pisar.dart uses only planSeedXor; it reuses the plan RNG for its
  // injection pass. pisar_smoker.dart uses both, because it drives
  // injections from a separate stream so the plan and the injections
  // cannot accidentally share a draw.

  /// XOR mask for the plan stream. Applied to cfg.seed to derive the
  /// picker's RNG, keeping it independent of the cursor stream.
  static const int planSeedXor = 0xCAFE;

  /// XOR mask for the injection stream. Applied to cfg.seed to derive
  /// the injector's RNG, keeping it independent of both the cursor and
  /// the plan.
  static const int injectionSeedXor = 0xBEEF;

  // -- Output markers. -------------------------------------------------
  //
  // The clean step refuses to wipe a directory unless at least one of
  // the marker names below is present, so a stray --clean against a
  // wrong path cannot delete unrelated files. The same set is used by
  // pisar.dart to decide whether a directory looks like a previous
  // output.

  /// Marker names that identify a directory as a pisar output. The
  /// clean step refuses to wipe a directory with none of them. Names
  /// come from PisarArtifacts, so a marker and the artifact it
  /// protects cannot drift apart.
  static const Set<String> outputMarkers = {
    PisarArtifacts.databaseFile,
    PisarArtifacts.genDirName,
    PisarArtifacts.exportsDirName,
    PisarArtifacts.mediaDirName,
    PisarArtifacts.reportFile,
    PisarArtifacts.goldenFile,
  };
}

/// Action weights for the pisar picker.
///
/// Weights are relative; the picker renormalises across the applicable
/// kinds on every draw, so the absolute scale is irrelevant, only
/// ratios within one call. The current design makes trace creation the
/// dominant action: the journal's body is a growing collection of
/// notes and checklists attached to routines. Routine lifecycle and
/// content edits follow at a lower cadence, enough to keep a steady
/// population of live routines and a visible stream of corrections.
/// Structural and operational actions trail at 0.05, present but rare.
/// The two trace text paths are kept distinct: editText appends to a
/// body, while updateTraceText rewrites it with a prefix.
class PisarWeights {
  const PisarWeights._();

  // -- Trace content. --------------------------------------------------
  //
  // Creation dominates the mix. Both text paths and both checklist
  // paths are kept at observable weights; the appending and the
  // rewriting form are distinct journal operations by design.

  /// Weight for creating a trace under a random unfinished routine.
  static const double createTrace = 7.0;

  /// Weight for appending text to a text trace.
  static const double editText = 0.5;

  /// Weight for rewriting a text trace body with a prefix.
  static const double updateTraceText = 0.5;

  /// Weight for replacing the items of a checklist trace (bulk path).
  static const double updateTraceItems = 1.0;

  /// Weight for editing the items of a checklist trace.
  static const double editChecklist = 1.0;

  // -- Routine lifecycle. ----------------------------------------------
  //
  // Creation and completion are the two poles of a routine's life;
  // both are needed to keep the population stable. Reopen, duplicate,
  // and delete trail at 0.05.

  /// Weight for creating a routine under a random leaf.
  static const double createRoutine = 1.0;

  /// Weight for completing a routine.
  static const double completeRoutine = 0.95;

  /// Weight for reopening a completed routine.
  static const double reopenRoutine = 0.05;

  /// Weight for duplicating a routine.
  static const double duplicateRoutine = 0.05;

  /// Weight for deleting an unfinished routine.
  static const double deleteRoutine = 0.05;

  // -- Routine structure. ----------------------------------------------

  /// Weight for renaming an unfinished routine.
  static const double renameRoutine = 0.1;

  /// Weight for attaching a routine to an additional leaf.
  static const double attachRoutineField = 0.05;

  /// Weight for detaching a routine from one of its leaves.
  static const double detachRoutineField = 0.05;

  // -- Blocks, schedules, and notices. ---------------------------------
  //
  // Blocks dominate this group; a routine's life is mostly start and
  // pause. Schedules and notices are secondary. The edit actions at
  // the end overwrite a block time, a schedule, or a notice lead time
  // on an existing routine; they are distinct from the corresponding
  // set actions by intent, not by effect.

  /// Weight for starting a block on an idle routine.
  static const double startBlock = 0.6;

  /// Weight for pausing a running block.
  static const double pauseBlock = 0.3;

  /// Weight for scheduling a routine into the future.
  static const double scheduleFuture = 0.2;

  /// Weight for scheduling a routine into the recent past.
  static const double schedulePast = 0.05;

  /// Weight for overwriting a routine's scheduled time.
  static const double editSchedule = 0.05;

  /// Weight for setting a notice on a scheduled routine.
  static const double setNotice = 0.1;

  /// Weight for clearing a notice.
  static const double clearNotice = 0.05;

  /// Weight for overwriting a routine's notice lead time.
  static const double editNotice = 0.05;

  /// Weight for overwriting a block's elapsed time.
  static const double editBlockTime = 0.1;

  // -- Fields. ---------------------------------------------------------
  //
  // The field tree is seeded once at the start of a run; every field
  // action here is a rare adjustment to it. All five trail at 0.05,
  // so a monthly fixture sees a handful of structural changes rather
  // than a growing tree.

  /// Weight for creating a branch field under a random leaf.
  static const double createField = 0.05;

  /// Weight for renaming a non-root field.
  static const double renameField = 0.05;

  /// Weight for attaching a field to an additional parent.
  static const double attachField = 0.05;

  /// Weight for detaching a field from one of its parents.
  static const double detachField = 0.05;

  /// Weight for deleting a leaf field.
  static const double deleteField = 0.05;

  // -- Trace structure. ------------------------------------------------

  /// Weight for deleting a trace.
  static const double deleteTrace = 0.05;

  /// Weight for attaching a trace to an additional leaf.
  static const double attachTraceField = 0.05;

  // -- Operational. ----------------------------------------------------

  /// Weight for applying one month of series history.
  static const double applySeriesMonth = 0.05;
}
