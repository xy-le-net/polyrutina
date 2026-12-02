# Active work plan: journal identity and DLO

Status: agreed design direction; implementation has not started. Track current
work here and keep [`TODO.md`](TODO.md) as the project-wide status index.

## Agreed constraints

- Every journal entry gets an immutable composite identity:
  `origin_key.seq`. Keep the SQLite row ID for local ordering and projection
  cursors; do not replace it.
- New installations generate an opaque UUID `origin_key` once and keep it in
  OS-backed secure storage, excluded from backup and archive transfer. Define
  the Windows equivalent before implementation; Android uses Keystore, and
  Apple platforms use Keychain if/when supported.
- `seq` is a monotonically increasing, fixed-width decimal value with leading
  zeroes. Reserve sequence ranges durably and allocate them atomically with
  appends. Recover from the journal maximum plus a safety reserve without
  reusing a previously issued value.
- Keep origin identity and mutable user/device display names separate.
- Store identity in each journal entry's envelope, not in its JSON body.
  Leave existing bodies readable and unchanged.
- Migrate old entries to a stable synthetic origin such as
  `legacy-<installation>-0`; assign sequence values deterministically in
  reverse chronological order. Keep the migration repeatable and crash-safe.
- Preserve entry identity when transferring journal data. Never transfer the
  receiving installation's identity or sequence allocator.
- A replay failure must leave its source journal entry unchanged and
  available for retry. Persist the error and mark the affected projection
  degraded before continuing. Continue processing independent projections and
  later valid entries; do not silently claim a degraded projection is healthy.
- If durable error recording fails, stop safely and surface the storage error;
  never skip the source entry without a durable diagnostic.

## Implementation sequence

### 0. Freeze contracts and migration cases

- Confirm envelope field names, uniqueness scope, delimiter (`.`), fixed
  sequence width/range, reserve policy, overflow behavior, and legacy-key
  derivation.
- Specify secure identity storage and backup exclusion for Android and
  Windows; keep any future platform mapping explicit.
- Document append, crash/restart, archive transfer, compaction, and migration
  behavior before changing persisted formats.

### 1. Add installation identity and sequence allocation

- Add a small platform-backed identity store with a one-time UUID creation
  path and explicit read/write failures.
- Add durable sequence-reservation metadata outside compactable journal rows.
- Serialize allocation with journal append and enforce uniqueness at storage
  level. Keep local SQLite IDs and existing cursor semantics.
- Test repeated startup, simultaneous appends, crashes inside a reserved
  range, exhausted range, and storage failure.

### 2. Migrate journal envelopes safely

- Add the composite key to new journal envelopes without changing event bodies.
- Backfill existing rows with the stable legacy origin and deterministic
  fixed-width sequence values.
- Make migration transactional or resumable, and verify it is safe to rerun.
- Test old database opening, interruption/restart, uniqueness, ordering,
  compaction, and snapshot cursor compatibility.

### 3. Add durable dead-letter and projection health state

- Persist dead-letter records keyed by source entry and projection, including
  immutable source identity, failure stage/reason, timestamps, and retry state.
- Persist projection health alongside the failure record so a crash cannot
  leave a failed projection appearing healthy.
- Keep the source journal row byte-for-byte unchanged. Continue unrelated
  projections and later valid entries while exposing the affected projection
  as degraded.
- Ensure compaction preserves unresolved dead letters and the last clean
  replay point needed to rebuild a projection.
- Test malformed JSON, valid JSON with invalid shape/types, unknown actions
  and types, missing correction targets, disk/write failures, and later valid
  events.

### 4. Implement ordered retry and recovery

- Retry by rebuilding the affected projection from a known-good snapshot or
  journal boundary in source order; do not apply an old failed event on top of
  later projected state.
- Clear the dead-letter record and degraded status only after a successful
  rebuild with no remaining failures for that projection.
- Keep retry idempotent across process interruption and report persistent
  failures explicitly.
- Add a small operator-facing status/retry entry point in Rubka only after the
  persistence and recovery contract is stable.

### 5. Preserve identity through archive transfer

- Version the archive contract for portable event identity and define how the
  current state-oriented ZIP format carries provenance.
- Preserve source `origin_key` and `seq` for transferred records; allocate
  fresh local identities only for genuinely new local journal events created
  by import.
- Never export installation secrets, the receiving installation identity, or
  its sequence-reservation state.
- Keep older archives importable and test repeated imports for idempotency.

### 6. Validate reliability and performance

- Add migration, allocator, dead-letter, retry, compaction, and archive
  compatibility tests before enabling the new format by default.
- Measure startup/replay and append overhead on small, typical, and large
  journals. Set regression limits from measured baselines.
- Verify Android and Windows builds and exercise upgrade, restart, backup
  exclusion, archive import/export, and recovery from a real replay fault.
- Only then unblock the deferred `routine_plate_test.dart` investigation.

## Completion criteria

- New entries have unique, stable `origin_key.seq` values; sequence values are
  never reused after restart, failed appends, or compaction.
- Existing databases migrate without changing event bodies or losing entries.
- A projection error is durably recorded, visibly marks that projection
  degraded, leaves its source entry unchanged, and does not stop independent
  processing.
- Retrying rebuilds in order and clears health/dead-letter state only on
  verified success.
- Archive transfer preserves event provenance but never copies local
  installation identity.
- Focused tests, `flutter analyze`, full `flutter test`, and Android/Windows
  release builds pass, or any platform limitation is explicitly recorded.

## Estimate and scope

Initial estimate: **7–13 engineering days** for the local implementation,
including migration, tests, recovery, and archive compatibility. Re-estimate
after contract freeze and platform secure-storage investigation.

Server synchronization, concurrent-edit merging, and collaborative conflict
resolution are explicitly out of scope. The known
`routine_plate_test.dart` file-level stall remains deferred until the DLO/seq
implementation is complete; retain its existing tests.
