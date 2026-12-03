# Project status

Status reviewed: 2026-12-02. This list combines the current code, recent work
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
- Journal identity (`origin_key + seq`) and durable DLO are implemented.
  Focused validation and the project test suite excluding the deliberately
  deferred `routine_plate_test.dart` pass. Failed projections are persisted,
  isolated from independent projections, and can be rebuilt in journal order
  from Rubka. Device-level identity/backup checks and performance baselines
  remain follow-ups. [`2DO.md`](2DO.md) is the live plan and acceptance
  checklist; keep this file as the high-level status index.

## Next: verify before changing

- Define conflict handling for repeated archive imports:
  - Chosen direction for the first version: three-way merge against a common
    base. Automatically combine non-overlapping changes and require a user
    choice for conflicting changes; never silently overwrite an unresolved
    conflict.
  - A matching routine source key is currently treated as a duplicate and
    skipped regardless of whether the archive contains newer edits; the key
    identifies origin, not a revision.
  - A logically similar routine with a different source key is imported as a
    separate routine. Field nodes are reused by matching name/root status,
    while imported parent links are added. Conflicting monthly series are
    overwritten by the imported month rather than summed.
  - Design revision ancestry/common-base metadata and stable identities for
    routines, traces, checklist items, field links, and deletions. Define merge
    rules for routine properties, blocks, traces/media, fields, and monthly
    series; design a review flow and cover repeated entries within one archive.
- Investigate the reproducible `routine_plate_test.dart` suite stall:
  - The trace-strip test passes alone, but hangs in `pumpWidget` after the
    preceding test switches a routine from stopped to running.
  - Explicitly unmounting the widget tree in teardown did not remove the hang.
  - Identify the retained ticker, provider/listener, animation, or other
    test-fixture state; make the combined/file-level run finish reliably.
- Validate durable replay failure handling:
  - DLO tests cover malformed JSON, unknown routine actions, persistence,
    isolation of independent projections, ordered retry, and source retention.
  - Add cases for valid JSON with invalid shape/field types and unknown field
    or trace actions where supported. Corrections with missing targets remain
    an intentional no-op and have a regression test.
- Verify feature memory state when persistence fails:
  - Inject journal insert failures into operations that mutate first, including
    routine rename/flags/delete, field rename/link changes, and trace edits.
  - After each failure, compare the live model, indexes, cache, and journal.
  - Choose and test one consistent rule: persist before publishing the change,
    or restore the previous in-memory state on failure. Grouped operations
    must also remain atomic.
- Verify serialization of journal maintenance and replay:
  - `reclaimSpace` currently delegates directly to the repository; test it
    against an active `JournalLayer` pump and a concurrent append/transaction.
  - Ensure checkpoint/VACUUM never runs inside a write transaction and that
    compaction cannot lose or omit an entry arriving during the rebuild.
  - Surface maintenance failures rather than silently reporting success.
- Establish performance baselines before optimizing:
  - Measure cold replay, cache/index rebuild, routine-list rebuild, and
    compaction using repeatable small, typical, and large journals.
  - Record entry/object counts and elapsed time; identify a project-specific
    acceptable startup and interaction budget before setting thresholds.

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

- `flutter analyze` passed after the journal replay/compaction changes.
- Focused compaction, trace replay, field replay, and journal rollback tests
  passed.
- The `routine_plate_test.dart` trace-strip test passes alone in about four
  seconds. The whole file and a run pairing it with the preceding timer-state
  test stall during `pumpWidget`; the cause is not yet known.
- A full `flutter test` run also stalled in that suite after more than three
  minutes without progress and was stopped.
- The Android release APK now builds successfully with the app-root archive
  handler. Device verification of cold- and warm-start opening remains.

