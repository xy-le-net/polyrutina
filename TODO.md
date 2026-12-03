# Project status

Status reviewed: 2026-12-03. This list combines the current code, recent work
notes in `_polyx/`, and the active unverified platform work. Proposed risks
below are investigation items, not confirmed defects.

## Done

- Local journal with routine, field, and trace projections and JSON snapshots.
- Routine timers, scheduling, completion, fields, traces, media, calendar, and
  separate shift accounting.
- Manual ZIP export/import with referenced media and repeat-import protection
  by source key.
- Journal compaction rebuilds field links in a second pass, preserving edges
  regardless of node creation order.
- Trace replay from an empty cache and corrections with missing targets have
  focused regression coverage.
- Immutable `origin_key.seq` journal identities with transactional
  per-database sequence allocation and protected Android/Windows origin
  storage.
- Durable projection failure records, isolated projection recovery, and Rubka
  controls to inspect and rebuild a failed projection.
- DLO and import-conflict JSON export (`DloArchive`, `buildDloCopy`).
- Import-conflict review dialog (`ImportConflictDialog`,
  `ImportConflictChoice`), wired into Rubka's data panel.
- `resolveImportConflict` writes `resolved_at = NULL` for `dead_letter`
  resolutions and a concrete timestamp otherwise; the `Variable<int?>`
  analyzer error that blocked release builds is gone.
- `buildDloCopy`, `ImportConflictChoice`, `ImportConflictDialog` analyzer
  errors that blocked release builds are resolved; `rubka_data.dart` imports
  them with explicit `show` clauses.
- `use_build_context_synchronously` warnings in the conflict review and merge
  dialogs are removed by guarding post-`await` context use with `mounted`.
- `RubkaData._compress` surfaces compaction errors instead of reporting the
  journal as already optimal.
- Deterministic test journal generator (`tool/generate_test_journal.dart`).
- Recent interface work: left-handed layout, routine expansion controls,
  active-routine filtering, Rubka/media presentation, and haptic/input
  refinements.

## In progress

- Android: open a ZIP export from a file provider/share target and route it to
  the existing import flow. Incoming paths are now consumed by an app-root
  handler, independently of whether Rubka's data block is expanded.
  Cold-start opening was confirmed on an earlier build; the release APK now
  builds successfully. Install this APK and verify both cold- and warm-start
  paths on device.
- Serializing `reclaimSpace` against an active `JournalLayer` pump and a
  concurrent transaction. `DriftJournalRepository.reclaimSpace` runs
  `wal_checkpoint(TRUNCATE)`, `VACUUM`, and `PRAGMA optimize` directly;
  `JournalLayer.reclaimSpace` delegates without a maintenance lock. A
  `_maintenance` flag or an operation queue in `JournalLayer` is planned.

## Next: verify before changing

- Verify feature memory state when persistence fails:
  - Inject journal insert failures into operations that mutate first,
    including routine rename/flags/delete, field rename/link changes, and
    trace edits.
  - After each failure, compare the live model, indexes, cache, and journal.
  - Choose and test one consistent rule: persist before publishing the change,
    or restore the previous in-memory state on failure. Grouped operations
    must also remain atomic.
- Verify journal maintenance against replay:
  - Ensure checkpoint/VACUUM never runs inside a write transaction and that
    compaction cannot lose or omit an entry arriving during the rebuild.
  - Surface maintenance failures rather than silently reporting success.
- Rolling back `journal_media_mappings` on a failed journal-copy import: the
  current rollback deletes saved media files but leaves the mapping rows.
  Add a `deleteMediaPathMapping` (or `clearMappingsForOrigin`) and use it in
  `_rollback` of `ArchiveImportService._importJournalCopy`.
- Duplicate `position` values in a `journal.ndjson` archive are not rejected
  by `JournalArchiveFormat.decode`; add a `positions` set check.
- Baseline-name collisions in `_importZip` (data.json path) let two media
  files with the same basename in different archive subfolders collide;
  switch `needed` and `extracted` to the archive-relative path.
- `OperationalLayer.applySeriesMonth` is called inside
  `ArchiveImportService._importZip`'s transaction but saves the series
  outside it; on rollback the series remain changed. Defer `saveNow` until
  after the journal transaction, or roll back the series on failure.
- Establish performance baselines before optimizing:
  - Measure cold replay, cache/index rebuild, routine-list rebuild, and
    compaction using repeatable small, typical, and large journals.
  - Record entry/object counts and elapsed time; identify a project-specific
    acceptable startup and interaction budget before setting thresholds.
  - `tool/generate_test_journal.dart` already produces deterministic small,
    typical, and large journals by varying its counts; wire its output into
    the baseline runs.

## Accessibility plan

1. Audit screen-reader semantics across screens: `label`, `hint`, `sortKey`,
   `liveRegion`, `MergeSemantics`, focus order, and timer-state announcements.
   Field-test routine start/pause/stop, naming, media attachment, and stage
   editing with TalkBack on Android and VoiceOver on iOS; track gaps separately.
   Include blind users after the audit and before a voice-command beta.
2. Ensure signals do not rely on color alone: use shape, size, and text, with
   color as reinforcement. Add short, distinct audio/haptic feedback for start,
   pause, stop, errors, and import conflicts; avoid continuous sound. Add a
   pre-release checklist for focus, labels, announcements, contrast, haptics,
   and screen-reader use with voice commands disabled.
3. Consider voice only after the solo core is stable and manual import-conflict
   resolution is in place. Keep it optional and complementary: press-and-hold,
   local recognition, context-aware intents, repeated confirmation for
   destructive actions, and two or three likely alternatives when unclear.
   Screen-reader access remains primary; hardware controls and keyboard remain
   fallbacks. Voice is not intended for precise editing of names, numbers, or
   routine stages.

## Deferred by product decision

- Additional tick/timer slot types.
- Geotracks and richer text comments attached to geo traces.

## Future design, not implementation commitments

- Server synchronization and real-time collaboration.
- Global IDs, delivery/retry/idempotency rules, conflict handling, tombstones,
  identity/permissions, and compatibility rules for compacted journals.
- Server-side dead-letter handling for entries that cannot be replayed.
- Offline map caching, as a separate concern from journal synchronization.

## Validation note

- `flutter analyze` passes after the DLO, conflict-dialog, and test-generator
  additions.
- Focused compaction, trace replay, field replay, and journal rollback tests
  passed.
- The `routine_plate_test.dart` trace-strip test passes alone in about four
  seconds. The whole file and a run pairing it with the preceding timer-state
  test stall during `pumpWidget`; the cause is not yet known and the file is
  intentionally deferred.
- A full `flutter test` run also stalled in that suite after more than three
  minutes without progress and was stopped.
- The Android release APK now builds successfully with the app-root archive
  handler. Device verification of cold- and warm-start opening remains.
- `tool/generate_test_journal.dart` produces deterministic journals for small,
  typical, and large configurations; partial archive parts are written to
  `<output>/exports/`.