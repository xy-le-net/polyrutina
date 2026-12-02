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
- Recent interface work: left-handed layout, routine expansion controls,
  active-routine filtering, Rubka/media presentation, and haptic/input
  refinements.

## In progress

- Android: open a ZIP export from a file provider/share target and route it to
  the existing import flow. Native intent handling and Dart handoff are present
  in the current worktree, but `flutter build apk --release` did not complete;
  validate the build and cold-start/warm-start file-open paths before treating
  this as done.

## Next: verify before changing

- Reproduce journal replay and compaction edge cases identified in
  `_polyx/work-plan.md`: parent/child restoration, corrections with missing
  targets, replay from an empty trace cache, and link preservation after
  compaction.
- Determine how malformed or unprocessable journal entries should be surfaced
  instead of silently skipped; first verify the current behavior with focused
  tests.
- Verify in-memory state consistency when a journal transaction fails or rolls
  back.
- Review serialization between `reclaimSpace`, journal pumping, and active
  transactions.
- Profile journal replay, cache/index rebuilding, and routine-list rebuilds
  before making performance changes.

## Deferred by product decision

- Additional tick/timer slot types.
- Geotracks and richer text comments attached to geo traces.

## Future design, not implementation commitments

- Server synchronization and real-time collaboration.
- Global IDs, delivery/retry/idempotency rules, conflict handling, tombstones,
  identity/permissions, and compatibility rules for compacted journals.
- Local/server dead-letter handling for entries that cannot be replayed.
- Offline map caching, as a separate concern from journal synchronization.

## Validation note

- The recent Dart analyzer run for the routine-list filter reported no issues.
- An Android release build for the current archive-opening integration stalled
  and did not produce a verified APK.
- A prior run of the full `routine_plate_test.dart` suite hung at its last test,
  although that test passed in isolation. Recheck if the suite is touched.

