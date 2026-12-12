# Changelog

[русская версия](CHANGELOG_ru.md)

Notable changes are recorded here in human-readable form. The repository has
no release tags to establish a complete published-version history, so older
releases are not reconstructed from incomplete commit messages. `0.1.2+23` in
`pubspec.yaml` is the current package/build version, not evidence that a
release was published.

## [Unreleased]

### Added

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
  `RoutineLayer.duplicateRoutine()`. These allow test harnesses to simulate
  historical event flows without altering production behavior.
- Added `tools/argen.dart`, `tools/argen_smoker.dart`, and
  `tools/argen_vox.json` (the argen test-data generator, its smoke harness, and
  a Roadside Picnic themed vocabulary). The generator uses a single historical
  cursor, event-driven field operations, and configurable density and trace
  multipliers. They replace the earlier `tool/generate_test_journal.dart`.
- Added filtering of the routines list to show currently running routines,
  with their field ancestry and ordering by recent action.
- Added left-handed layout support and expanded controls for appearance,
  interface, and timer behavior.
- Added a unified media timeline in Rubka and language-selection controls.
- Added an optional `at` parameter to the mutating operations of `FieldLayer`,
  `RoutineLayer`, `TraceLayer`, and `OperationalLayer`, and to `ImportService`,
  threaded through to `journal.log(time: at)`. This lets test harnesses replay
  history without distorting wall-clock times; the `RoutineAccess`,
  `TraceAccess`, and `OperationalAccess` interfaces and their test stubs were
  aligned with the new parameter.
- Added `tools/pisar/`, the pisar test-data generator that replaces the
  removed argen: ten Dart files — configuration, state, vocabulary, cursor,
  action table, executor, injections, export, pipeline, and smoke harness.
  The `PisarConfig` scale factor `k` grows the horizon and the density
  log-linearly, and an optional `journalEntries` value acts as a final cap on
  total rows. Generator and smoke harness share `tools/pisar/pisar_state.json`,
  which stores `origin_key` and `seq`, so the passes reserve non-overlapping
  ranges. The Roadside Picnic vocabulary is embedded in Dart
  (`pisar_vocab.dart`) with plot threads and slot-keyed notes in three
  lengths; the `shift`/`off` state machine in `pisar_cursor.dart` walks the
  historical window; the action table pairs each action kind with a weight
  and an applicability predicate.
- Added an import self-check to the pisar pipeline: row counts, non-empty
  routine names, and trace presence are verified against a fresh database;
  injected import conflicts are captured in the `dlo.json` document while
  unresolved and then resolved as `keep_existing`, so compaction is not
  blocked.
- Added `TODO.md` and `TODO_ru.md` (an actionable checklist derived from
  `ROADMAP.md`); removed `2DO.md` and `2DO_ru.md`; rebuilt `ROADMAP.md` and
  `ROADMAP_ru.md` around pieces 2–5 of the interface plan.
- Added `dataRefreshTickProvider` with the `bumpDataRefresh` helper. The
  incoming-archive import handler bumps the tick after a root-level import,
  and the Rubka data panel refreshes its size and conflict-count views in
  response, even when off-screen. Import, export, and delete-all operations
  run behind a progress dialog, with indeterminate phases for import and
  delete-all.

- Added inline injections to the nightscribe plan: the cycle rolls a per-step
  failure and conflict probability and writes the disputable rows itself,
  `injectionsEnabled` gates the whole block, and the clean and raw passes stay
  free of injections by construction rather than by an empty DLO.
- Added `base_time` to `nightscribe_config.json` and `NightscribeConfig`
  (`null` means the current day); the routine quota rose from `2 * d` to
  `20 * d` and the `scheduleRoutine` base weight from 15 to 150.
- Added thread archetypes to the nightscribe vocabulary (`ThreadArchetype`:
  inspection, chase, interrogation, incident, routine shift): twelve threads,
  twenty routine names, and eleven checklist sets grouped by archetype.
- Added disputed-row preservation to compaction: `CompactResult` carries
  `preservedEntries` and `preserveErrors`, and every `disputable` row is
  re-inserted through `journal.importEntry` with its original `origin_key` and
  `seq`.

### Changed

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
  compatibility) rather than throwing a projection failure.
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

### Fixed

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

### In progress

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