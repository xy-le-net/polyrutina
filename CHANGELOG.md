# Changelog

Notable changes are recorded here in human-readable form. The repository has
no release tags to establish a complete published-version history, so older
releases are not reconstructed from incomplete commit messages. `0.1.2+23` in
`pubspec.yaml` is the current package/build version, not evidence that a
release was published.

Updates are prepended at the top of this file, each block carrying a date and
time mark; older entries are never reordered below newer ones.

## [Unreleased]

### 2026-12-14 14:00 — documentation moved to MD/; protocols renamed; audit script

Documentation is consolidated under `MD/`; the overview, the operating
instruction, and the change log stay at the root. English-only documents
remain; the only Russian counterpart is `MD/README_RU.md`. The merge-marker
conflicts in `ADR.md`, `GLOSSARY.md`, `ROADMAP.md`, `AGENTS.md`, and
`LIBRARY_MAP.md` were resolved in favour of the `ui_wrx` branch (now merged to
main), with the HEAD wording kept for the `trace_layer.dart` entry in
`LIBRARY_MAP.md` and for the required-reading block in `AGENTS.md`.

- `AGENTS.md` — required reading rewritten for `MD/`; `TODO.md` and all
  `*_ru.md` except `README_RU.md` removed; ZIP described as the manual exchange
  and merge mode; `TraceLayer` lenient path and the strict field/routine paths
  recorded; documentation-revision rule added (compare `last modified`
  baselines, remind at session start when stale, `MD/_INBOX.md` as the
  register of incoming corrections); `tools/` section reduced.
- `MD/ARCHITECTURE.md` — relative links re-rooted from `MD/` (`../lib`,
  `../test`, `../pubspec.yaml`); archive exchange section rewritten; lenient
  trace path recorded and opposed to strict projections; tick-list recorded as
  a planned trace kind.
- `MD/ROADMAP.md` — `TODO.md` row removed; nightscribe duplicate entries
  merged and the «tools not committed» line dropped; `in progress` reduced to
  «checks passed, tuning continues»; the deferred `trace_layer.dart` decision
  removed; piece 3 second slice and media ghosts added; tick-list added to
  planned work; export of individual fields and branches added to work in
  progress; archive boundaries rewritten.
- `MD/LIBRARY_MAP.md` — links re-rooted; `tools/` section reduced; entries for
  the second slice (routines tab, plate, block view, trace field, pult sheet,
  block, Rubka data, report, media viewer, media row, `pult_mosaic.dart`)
  added; `md_audit.dart` mentioned.
- `MD/GLOSSARY.md` — nightscribe row taken from `ui_wrx`; tick-list term
  added; lenient-path term added; ZIP wording changed to manual exchange and
  merge; repository map updated for `MD/`.
- `MD/JOURNOPS.md` — duplicate journal format sections merged; missing
  routine operations block restored; trace operations aligned with the code
  (creation without `action`, corrections with `target`); compaction row
  preservation of `disputable` rows recorded.
- `MD/UI_FLOWS.md` — links re-rooted; archive section rewritten as manual
  exchange; tick-list and field/branch export mentioned.
- `MD/ADR.md`, `MD/EXAMPLES.md` — merge markers cleared; ADR-005 note taken
  from `ui_wrx`; examples unchanged except for the exchange note.
- `MD/ACP.md`, `MD/GTP.md` — renamed from `agent-code-protocol.md` and
  `genprox-text-protocol.md`; content unchanged.
- `MD/README_RU.md` — renamed from `README_ru.md`, links re-rooted; the
  reduced Russian overview follows the English `README.md`.
- `README.md` — reduced to the core: purpose, journal and identity, data flow,
  features, archive exchange, projection failures, status, follow-ups,
  documentation index.
- `tools/audit/libmap.dart` — added: parses the `last modified` baselines
  from `MD/LIBRARY_MAP.md`, walks `lib/`, and accumulates the pending updates
  (modified with their actual mtime, new, deleted) in `tools/audit/libmap.md`
  next to the script; a separate tool applies that file to the map.
- `MD/_INBOX.md` — replaces the former `inbox.md`; the inbox work item is
  applied to the affected documents (routine list pults, block mosaics, Rubka
  data rows, media viewer fixes, diagnosed causes, deferred media ghosts).
- removed: `TODO.md`, `TODO_ru.md`, `README_ru.md`, `AGENTS_ru.md`,
  `ARCHITECTURE_ru.md`, `ROADMAP_ru.md`, `CHANGELOG_ru.md`,
  `LIBRARY_MAP_ru.md`, `inbox.md`, `agent-code-protocol.md`,
  `genprox-text-protocol.md`.

**Consequences.** one documentation root under `MD/`; relative links inside
`MD/` point up one level to the source tree; the root keeps `README.md`,
`AGENTS.md`, and `CHANGELOG.md`; the revision audit is reproducible via
`dart run tools/md_audit.dart`.

### 2026-12-13 19:20 — nightscribe rework; disputable rows preserved through compaction

Ten files were touched across nine editing sessions: six under
`tools/nightscribe/`, one under `lib/features/export_import/application/`, plus
two JSON configuration files and one auxiliary import in the compactor.

- `nightscribe_config.json` — the per-key comments were recast as «recommended
  default …, value here …», and a `base_time` key with the value `null` was
  added, meaning «the date of the current day». The divergence of the actual
  `k = 10` from the recommended `3`, and of `d = 2` from `3`, is now explicit.
- `nightscribe_config.dart` — a nullable `baseTime` field is parsed as
  `(json['base_time'] as num?)?.toInt()`, and an absent key leaves the plan to
  compute the date from the current day. `targetRoutines` changed from `2 * d`
  to `20 * d`, without which the raised scheduling weight would have hit a
  ceiling of four routines at `d = 2`; `toString` was extended with `baseTime`
  and the absent-file fallback aligned with the new formula.
- `nightscribe_actions.dart` — the base weight of `scheduleRoutine` was raised
  from fifteen to a hundred fifty. `_grow` gained a named `floor` parameter
  defaulting to `0.1`, with structural creations passing `0.02` so the graph
  does not run ahead of the quota; `_shrink` is capped at one through
  `min(1.0, …)`, having previously grown without bound above the target,
  contrary to its own description.
- `nightscribe_vocab.dart` — a five-value `ThreadArchetype` enum was added
  (inspection, pursuit, interrogation, incident, routine shift); `PlotThread`
  gained a required `archetype`, while `routineName` remains the preferred name
  so the earlier plan keeps working. The thread list grew from six to twelve,
  spread across the archetypes; routine names grew from ten to twenty and are
  split by archetype in `routineNamesByArchetype`, the flat `routineNames`
  remaining their union so `pickName(rng, routineNames)` is unbroken.
  Checklists grew from four sets to eleven; the `pickRoutineName` and
  `pickChecklistItemsForArchetype` pickers were added.
- `nightscribe_injections.dart` — three public entry points were introduced:
  `injectOneFailure` (a random kind of four, with the time `at`),
  `recordDeadLetter` (a wrapper over the private helper), and
  `injectOneConflict` (cloning a row with a divergent body, returning `null` on
  failure). `runInjections` is kept as a batch helper but is marked as unused by
  the plan; the injected conflict `sourceId` became
  `900000 + rng.nextInt(100000)`, so rare in-pass injections do not collide.
- `nightscribe_plan.dart` — the largest block. An `injectionsEnabled`
  constructor flag gates the injection block, leaving clean and raw passes free
  of it; `baseTime` comes from `config.baseTime ?? deterministicBaseTime()`.
  Each moment rolls a failure (0.003) or a conflict (0.0008); trace and template
  write an explicit letter, while the routine and field projections throw
  themselves, and dead letters are not deferred — the model is honest: the
  projection threw, the layer recorded. Routine selection became weighted: the
  maps `_routineLastTouch` and `_routineScheduledAt`, `_pickRoutineWeighted`
  over the five nearest past and five nearest future touches, a contribution of
  `exp(-d/τ)` with τ of a day, a `0.3` multiplier for the future, weights
  `0.1 + prox` for advancing actions and `0.5 + (1 − prox) · 0.5` for edits;
  the `_advanceRoutine` and `_editRoutine` wrappers replaced `_currentRoutine`
  everywhere. `_tryCreateThread` matches by exact name, then by the archetype
  pool, then creates a new routine from the pool, with an optional decorative
  rename at probability `0.1`. `_updateChecklistItems` now decrements at most
  two items instead of all at once; `flagPortalBusted` sets
  `JournalFlag.busted` rather than `complexOp`. The counters
  `actionsExecuted`, `unknownActions`, `blocksAttempted/Succeeded/Failed`, and
  `injectedFailures/DeadLetters/Conflicts` are public; `_execute` gained a
  `default` branch with a counter and a log, and the empty `catch` blocks around
  `startBlock`, `toggleBlockMutex`, and `respondToCall` were replaced by
  counters and stderr logging under `verbose`. Status messages are tied to shift
  endings through `_totalShiftEnds` and `_shiftEndsPerLog`.
- `nightscribe.dart` — `runOnePass` passes `injectionsEnabled: inject`, the
  `runInjections` call and `injectionReport` are gone, and `writeDlo` runs after
  compaction and only under `inject`. `NightscribePassResult` was extended with
  `injectedDeadLetters`, `actionsExecuted`, `unknownActions`, the block
  counters, and `facts`; `facts` is copied, so the report holds no reference
  into the disarmed plan.
- `nightscribe_export.dart` — both export functions return
  `({String path, int media})`, where `media` is the length of the list actually
  added to the archive. `exportBoth` no longer scans the directory by the
  `media_` prefix, an old approach that yielded zeros because inside the ZIP the
  files sit under other names.
- `nightscribe_smoker.dart` — `_withCompactions` threads `baseTime`, removing
  the analyzer error «missing required argument». `PassSummary` was extended
  with the pass result fields, including `factsCounts`, which are diagnostic
  because `_writeReport` clears the categories. Clean and raw verification now
  also requires zero `failures`, `conflicts`, and `injectedDeadLetters`, so the
  disabling of injections is checked by the plan counters and not merely by an
  empty DLO. The `_isInjectionArtifact` filter lets a dirty pass through when it
  fails only on the `__nightscribe_injected_` and `__nightscribe_conflict`
  markers, and a non-zero `unknownActions` count fails the smoke run, since it
  means a desynchronization between the table and the executor.
- `journal_compactor.dart` — `CompactResult` was extended with
  `preservedEntries` and `preserveErrors`, both defaulting to empty so earlier
  calls do not break. Every row flagged `disputable` is collected before
  `clearEntries()` and fed back through `journal.importEntry(e)` at the end of
  the transaction — the only known path that accepts ready-made `originKey` and
  `seq`. A conflict or an exception is written to `preserveErrors` and the
  transaction continues: half preserved is better than the fall of the whole
  compaction. Dead letters are not carried over by hand: a `reread()` after the
  transaction lets the projections throw again on the disputable rows, and
  `recordProjectionFailure` creates fresh letters.

**Consequences.** the number of scheduled routines grows by roughly an order of
magnitude through the `20d` formula and the scheduling weight of 150; injections
are spread across the whole horizon and survive compaction with their
`origin_key` and `seq` intact; routine selection no longer strikes at the first
unfinished routine but distributes by proximity weights with an asymmetry in
favour of the past; twelve threads activate without depending on an exact
routine name; status messages by shift endings give ten progress points across
the horizon; clean and raw passes are guaranteed free of injections at the plan
level, and not merely by an absent DLO.

### Earlier [Unreleased] work

#### Added

- Added immutable `origin_key.seq` journal identities with transactional
  per-database sequence allocation and protected Android/Windows origin
  storage.
- Added durable projection failure records, isolated projection recovery, and
  Rubka controls to inspect and rebuild a failed projection.
- Added `DloArchive` (`lib/features/export_import/application/dlo_archive.dart`)
  and `buildDloCopy`
  (`lib/features/export_import/presentation/dlo_report.dart`) so unresolved
  projection failures and import conflicts can be exported as one JSON
  document from Rubka.
- Added `ImportConflictDialog` and `ImportConflictChoice`
  (`lib/features/export_import/presentation/import_conflict_dialog.dart`),
  completing the import-conflict review flow that was referenced but missing.
- Added an optional `time` parameter to `JournalLayer.log()` and
  `JournalRepository.insert()`, and an optional `createdAt` parameter to
  `RoutineLayer.duplicateRoutine()`; the mutating operations of `FieldLayer`,
  `RoutineLayer`, `TraceLayer`, and `OperationalLayer`, and `ImportService`,
  accept an optional `at` parameter threaded to `journal.log(time: at)`. The
  `RoutineAccess`, `TraceAccess`, and `OperationalAccess` interfaces and their
  test stubs were aligned. These allow test harnesses to replay history without
  distorting wall-clock times.
- Added `dataRefreshTickProvider` with the `bumpDataRefresh` helper. The
  incoming-archive import handler bumps the tick after a root-level import, and
  the Rubka data panel refreshes its size and conflict-count views in response,
  even when off-screen. Import, export, and delete-all operations run behind a
  progress dialog, with indeterminate phases for import and delete-all.
- Added filtering of the routines list to show currently running routines,
  with their field ancestry and ordering by recent action.
- Added left-handed layout support and expanded controls for appearance,
  interface, and timer behavior; a unified media timeline in Rubka and
  language-selection controls.
- Added the test-data generator lineage: `tools/argen.dart` and
  `tools/argen_smoker.dart` replaced the earlier
  `tool/generate_test_journal.dart`; argen was replaced by `tools/pisar/`
  (ten Dart files, an import self-check, and a shared state file) and pisar in
  turn by `tools/nightscribe/`. The per-file details of the current generator
  are in the dated block above.
- Added an import self-check to the pisar pipeline: row counts, non-empty
  routine names, and trace presence are verified against a fresh database;
  injected import conflicts are captured in the `dlo.json` document while
  unresolved and then resolved as `keep_existing`, so compaction is not
  blocked.
- Rebuilt `ROADMAP.md` around pieces 2–5 of the interface plan; the
  `TODO.md` checklist and the `2DO.md` files were later removed.

#### Changed

- Unified routine-slot and Rubka control layouts, including expansion
  behavior.
- Highlighted unfinished routine checklists in the trace indicators and paired
  routine elapsed time with its own control.
- Improved routine trace indicators, calendar labels, media previews, and
  responsive text/control alignment.
- Clarified media sizing and cleanup controls in Rubka.
- Compression (`RubkaData._compress`) now surfaces the compaction error
  instead of silently reporting the journal as already optimal.
- `JournalRepository.clearEntries()` now correctly evaluates only *unresolved*
  import conflicts (`resolved_at IS NULL`) as blocking, allowing compaction
  after conflicts are resolved.
- `TraceLayer` now treats unrecognized trace actions as a no-op (forward
  compatibility) rather than throwing a projection failure; `FieldLayer` and
  `RoutineLayer` remain strict.
- Reduced the root pult by a quarter and consolidated it to a single
  multiplier (`ControlRow.rootSizeFactor`); the plate carries separate
  pointer chips — an icon and a count — for non-empty traces and for each
  media kind, the media chip opening the viewer at the last file of its kind;
  an unclosed checklist signals through the traces chip by both icon and
  color.
- The first launch opens Rubka with the control and interface sections
  expanded, later launches open the calendar, and a cache reset restores the
  first-launch layout; photo series defaults to off.
- Rebalanced the pisar content weights: trace creation raised to 2.50, routine
  completion slowed to 1.00, text and checklist edits raised to 0.30, and the
  checkbox-close probability raised to 95%. The generation horizon is anchored
  to `DateTime.now()`, so events end on the current day, and `baseTime` is
  captured once for all three smoke-harness passes.
- Test harnesses no longer start the journal pump in the background
  (`journal.start()` removed from the fixtures), so the `pump`/`dispose` race
  no longer breaks teardown or leaves dangling futures.
- Compaction goes through the single `JournalCompactor.compact` path.
- Nightscribe routine selection became probabilistic: the five nearest past and
  the five nearest future routines carry decaying weight with a 0.3 multiplier
  on the future, advancing actions favour near routines and edits favour
  distant ones.
- The nightscribe exporters return the number of files actually added to each
  archive, and `exportBoth` no longer scans the output directory by the
  `media_` prefix, which reported zeros.
- `grow` takes a `floor` parameter (default 0.1, 0.02 for structural creations)
  and `shrink` is capped at one, so both match their documented behavior.
- The smoke harness checks zero `failures`, `conflicts`, and
  `injectedDeadLetters` for the clean and raw passes, skips injection artifacts
  in the dirty pass, and fails on a non-zero `unknownActions` counter.

#### Fixed

- Fixed the blocking analyzer errors that prevented release builds:
  `Variable<int?>` in `journal_repository.dart` was replaced with a two-branch
  SQL update that writes `resolved_at = NULL` for `dead_letter` resolutions and
  a concrete timestamp otherwise; `buildDloCopy`, `ImportConflictChoice`, and
  `ImportConflictDialog` are now defined; the ambiguous `buildDloCopy` import
  in `rubka_data.dart` is resolved with explicit `show` clauses.
- Fixed the projection blocking behavior for disputed failures: when
  `journal_layer.pump` encounters a `disputable` failure, it records it in the
  DLO but no longer prevents the projection from processing subsequent
  entries.
- Removed `use_build_context_synchronously` warnings in the import-conflict
  review and merge dialogs by guarding every post-`await` context use with
  `mounted`.
- Preserved manually edited timer state during relevant import/replay paths.
- Removed empty text traces after their last media item is removed.
- Corrected routine and trace duplication behavior.
- Reused existing fields during archive import to prevent field duplication.
- Preserved field parent-child links when compacting the journal.
- Fixed the scale control plateau above 1.4 and shortened cold-start splash
  readiness for incoming archives.
- Process incoming archive paths at the app root, independently of whether
  Rubka's data section is expanded.
- Reworked import confirmation and result summaries for clear counts and
  archive acceptance details.
- Added soft, normal, and strong haptic feedback settings, selectable by
  long-pressing the vibration control.
- Fixed Android notification initialization to use the app's configured icon.
- Improved haptic feedback and input behavior for interface controls.
- Fixed `DriftJournalRepository.insert()` silently dropping its `time`
  argument, which made replayed rows fall back to the wall clock.
- Fixed duplicated media paths on export. The journal copy collects each
  media file once per (`origin_key`, `source_path`) pair; routine copies skip
  repeated paths and suffix colliding file names.
- Replaced the empty `catch` blocks around `startBlock`, `toggleBlockMutex`,
  and `respondToCall` with counters and a verbose log, and added a `default`
  branch to the plan executor.
- `_updateChecklistItems` now decrements `closeCount` by at most two items
  instead of closing the whole list at once, and `flagPortalBusted` sets
  `JournalFlag.busted` rather than `complexOp`.

#### In progress

- Android file-opening support for exported ZIP archives is being integrated.
  Incoming archives are now handled outside the collapsible Rubka data panel,
  and the release APK builds; cold- and warm-start device verification remains.
- Serializing `reclaimSpace` against an active `JournalLayer` pump and a
  concurrent transaction. The current repository `reclaimSpace` runs
  `wal_checkpoint(TRUNCATE)`, `VACUUM`, and `PRAGMA optimize` directly; the
  coordination flag is planned.
- Persisting feature memory atomically with the journal: rename, flags,
  delete, field link changes, and trace edits mutate the in-memory model
  before `journal.log` succeeds, and a failed insert leaves the model ahead
  of the journal. A consistent rule (persist before publish, or roll back on
  failure) is being chosen.
- Rolling back `journal_media_mappings` on a failed journal-copy import; the
  current rollback deletes saved media files but leaves the mapping rows.
- Export of individual fields and branches: planned alongside the existing
  export of individual routines and the full state; the ZIP archive is the
  manual exchange and merge mode.