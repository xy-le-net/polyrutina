# Roadmap

[русская версия](ROADMAP_ru.md)

Project status and active work plan. Status reviewed: 2026-12-04.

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
  storage (schema v6, origin registry, Android Keystore and Windows Credential
  Manager adapters, identity-mismatch handling, restart and platform
  release-build checks).
- Durable projection failure records (DLO), isolated projection recovery, and
  Rubka controls to inspect and rebuild a failed projection.
- Ordered retry rebuilds the affected projection from an empty state by
  replaying the journal in source order; DLO and degraded state clear only
  after a successful rebuild through the latest journal entry.
- DLO and import-conflict JSON export (`DloArchive`, `buildDloCopy`).
- Import-conflict review dialog (`ImportConflictDialog`,
  `ImportConflictChoice`), wired into Rubka's data panel.
- `resolveImportConflict` writes `resolved_at = NULL` for `dead_letter`
  resolutions and a concrete timestamp otherwise.
- `RubkaData._compress` surfaces compaction errors instead of reporting the
  journal as already optimal.
- Recent interface work: left-handed layout, routine expansion controls,
  active-routine filtering, Rubka/media presentation, and haptic/input
  refinements.
- Deterministic test-data generator replaced: `tools/argen.dart` (pipeline
  runner) and `tools/argen_smoker.dart` (session-based generator and two-pass
  smoke harness) supersede the removed `tool/generate_test_journal.dart`. The
  dirty pass currently fails: with mid-run compactions no injection survives
  to produce a DLO, so the `dirty pass should produce DLO` check does not hold.

## In progress

- Stabilize the argen smoke harness: reconcile mid-run compaction annihilation
  with the dirty-pass expectation that the DLO is non-empty (either defer one
  injection past the last compaction or relax the check against
  `plan.golden.failuresByProjection`).

- Android: open a ZIP export from a file provider/share target and route it to
  the existing import flow. Incoming paths are consumed by an app-root
  handler, independently of whether Rubka's data block is expanded. Cold-start
  opening was confirmed on an earlier build; the release APK now builds
  successfully. Install this APK and verify both cold- and warm-start paths on
  device.
- Serializing `reclaimSpace` against an active `JournalLayer` pump and a
  concurrent transaction. `DriftJournalRepository.reclaimSpace` runs
  `wal_checkpoint(TRUNCATE)`, `VACUUM`, and `PRAGMA optimize` directly;
  `JournalLayer.reclaimSpace` delegates without a maintenance lock. A
  `_maintenance` flag or an operation queue in `JournalLayer` is planned.
- `JournalCompactor.compact` should surface a clear error instead of returning
  to `_compress` with `result == null` when `clearEntries` throws on unresolved
  DLO. `_compress` now surfaces the error through `showNotice`, but the guard
  inside `compact` remains open.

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
  - Verify compaction does not reuse sequence values and retains DLO state.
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
- Investigate the deferred `routine_plate_test.dart` file-level stall as a
  separate follow-up; it is intentionally excluded from focused test runs and
  its existing tests are retained.

## Archive and compaction boundaries

- Keep the current ZIP contract explicitly state-oriented. Do not claim that
  it preserves event provenance or provides history synchronization.
- If portable journal history is introduced later, version its archive
  contract, preserve source event keys, and allocate new local keys only for
  new local events. Never export local secrets or allocator state.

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

## Agreed contracts (journal identity and DLO)

- Every journal row has an immutable `origin_key.seq` identity. The delimiter
  is a period and `seq` is rendered as 20 decimal digits with leading zeroes.
- SQLite's row ID remains the local ordering key, projection cursor, and object
  link. It is not the portable event identity.
- The database lineage owns its local origin. A normal app update keeps the
  origin and sequence counter. A database with no local origin starts a new
  origin, even if Windows Credential Manager retains an older credential.
- Android stores origin material using Android Keystore; Windows uses a
  per-user Generic Credential in Windows Credential Manager. Neither is
  included in the state ZIP. A lost or mismatched identity must fail visibly;
  it must never relabel existing journal rows silently.
- A registry stores each origin key once; journal rows refer to its compact
  local ID and store an integer `seq`. The unique scope is `(origin_id, seq)`.
- Sequence allocation is a SQLite transaction with the journal insert.
  `seq` is an INTEGER and its external representation is 20 digits. The
  allocator resumes at `max(seq) + 1` if that is greater than its stored
  counter. It does not reserve ranges.
- Event identity is envelope metadata, not part of event JSON bodies.
  `Routine.sourceKey` remains separate from journal identity.
- The existing state ZIP remains a state transfer, not event-history sync.
  Import creates local journal events with the receiving database's origin.
  It does not carry the source installation identity or its allocator.
- Existing schema rows are upgraded in place with their current database
  origin and `seq = SQLite id`; no synthetic legacy origin or general history
  backfill is required. The agreed test-data workflow is export state, install
  cleanly, import state, and create a fresh export.
- Replay failures are stored in DLO without changing source rows. DLO
  recording also marks the affected projection degraded before processing
  continues; failure to persist the diagnostic stops processing visibly.

## Completion criteria (journal identity and DLO)

- New entries receive unique, immutable `origin_key.seq` identities; values
  are not reused after restart, failed appends, or compaction.
- Existing database upgrades preserve rows and bodies; identity mismatch never
  silently reassigns an origin.
- Projection failures are durably recorded and visibly degrade the affected
  projection while leaving source rows unchanged and independent processing
  available.
- Retry rebuilds in source order and clears DLO/health state only after
  verified success.
- Rubka shows unresolved projection failures and provides an explicit rebuild
  action.
- DLO and import conflicts are exportable as one JSON document; the conflict
  review dialog offers `keep_existing`, `choose_new`, `merge`, and
  `dead_letter`, and `dead_letter` keeps the conflict visible.
- State ZIP import/export is described accurately and never transfers local
  installation identity.
- Focused tests, `flutter analyze`, and all test files except the deliberately
  deferred `routine_plate_test.dart` pass. Android/Windows release builds
  passed during implementation; device-level checks and performance baselines
  remain follow-ups.

## Estimate and scope

Initial estimate: **7–13 engineering days** for local identity, DLO, recovery,
tests, and archive-boundary work. Re-estimate if portable journal history or
collaborative synchronization is added. Server synchronization, concurrent
edit merging, and collaborative conflict resolution are out of scope.

## Validation note

- `flutter analyze` passes after the DLO and conflict-dialog additions.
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
