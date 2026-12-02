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
  the existing import flow. Cold-start opening was confirmed with a file
  manager. The warm-start path and release APK build still need verification.

## Next: verify before changing

- Determine how malformed or unprocessable journal entries should be surfaced
  instead of silently skipped; first verify the current behavior with focused
  tests.
- Verify feature in-memory state when a feature operation mutates its model
  before a journal write fails. The journal rollback test covers SQLite rows
  and projection state, not optimistic feature mutations.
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

- `flutter analyze` passed after the journal replay/compaction changes.
- Focused compaction, trace replay, field replay, and journal rollback tests
  passed.
- A full `flutter test` run stalled in `routine_plate_test.dart` after more
  than three minutes without progress; the run was stopped. This matches the
  previously observed suite hang.
- An Android release build for the current archive-opening integration stalled
  and did not produce a verified APK.

