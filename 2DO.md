# Active work plan: journal identity and DLO

Status: DLO/seq implementation is complete. Focused tests and the project
suite excluding the deliberately deferred `routine_plate_test.dart` pass.
DLO and import-conflict export is wired through Rubka. Performance baselines
and device-level identity/backup checks remain follow-up validation. This file
tracks the active work; the project-wide status index remains
[`TODO.md`](TODO.md).

## Agreed contracts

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

## Implementation sequence

### 1. Identity registry and sequence allocation — implemented

- Add Drift origin registry and journal envelope columns while preserving
  SQLite IDs, ordering, and projection cursors.
- Add Android Keystore and Windows Credential Manager adapters with explicit
  failure handling and database-lineage semantics.
- Allocate sequence and insert journal rows in one transaction; enforce
  `(origin_id, seq)` uniqueness. Never reset the counter during compaction.
- Test repeated startup, concurrent writes, rollback, schema upgrade, clean
  database identity rotation, mismatch handling, and key formatting.

Current status: schema v6, local origin registry, protected Android/Windows
stores, and transactional sequence allocation are implemented. Allocation,
rollback, migration, identity mismatch, restart, and platform release-build
checks have passed.

### 2. Durable DLO and projection health — implemented

- Persist dead letters keyed by source event and projection, including failure
  stage, reason, timestamps, and retry attempts.
- Persist projection health atomically with DLO state. Keep source rows
  unchanged, pause only the failed projection, and let independent projections
  proceed.
- Preserve unresolved DLO during compaction and prevent deletion of source
  entries until the failure is resolved.
- Expose degraded projections, source event keys, reasons, and rebuild actions
  in Rubka.
- Focused tests cover malformed JSON, unknown routine actions, storage
  failures, independent projections, later events, and compaction/deletion
  guards.

### 3. Ordered retry and recovery — implemented

- Rebuild the affected projection from an empty state by replaying the journal
  in source order; never apply an old failed event on top of later projected
  state.
- Clear DLO and degraded state only after a successful rebuild through the
  latest journal entry.
- Report retry failures and retain the persisted failure state for another
  attempt.

Focused tests cover restoration before the failed event and successful
ordered replay through the latest entry.

### 4. Archive and compaction boundaries

- Keep the current ZIP contract explicitly state-oriented. Do not claim that
  it preserves event provenance or provides history synchronization.
- If portable journal history is introduced later, version its archive
  contract, preserve source event keys, and allocate new local keys only for
  new local events. Never export local secrets or allocator state.
- Verify compaction does not reuse sequence values and retains DLO state.
- DLO and import-conflict export is wired: `DloArchive` and `buildDloCopy`
  produce one JSON document from Rubka; `ImportConflictDialog` completes the
  conflict review flow.
- Remaining: serialize `JournalLayer.reclaimSpace` against an active pump and
  a concurrent transaction; ensure `JournalCompactor.compact` surfaces a
  clear error instead of returning to `_compress` with `result == null` when
  `clearEntries` throws on unresolved DLO. `_compress` now surfaces the error
  through `showNotice`, but the guard inside `compact` is still a follow-up.

### 5. Reliability and performance validation

- Measure startup/replay and append overhead on small, typical, and large
  journals; set thresholds from observed baselines.
- Verify Android and Windows builds, update/restart, backup exclusion, clean
  database behavior, state import/export, and recovery after replay faults.
- Device-level identity persistence/backup exclusion and measured
  small/typical/large journal performance remain validation follow-ups.
- `tool/generate_test_journal.dart` provides deterministic small, typical, and
  large journals (vary `fieldRoots`, `fieldBranches`, `routines`,
  `journalEntries`); wire its output into the baseline runs.
- Investigate the deferred `routine_plate_test.dart` stall as a separate
  follow-up; it was intentionally excluded from this task's test run.

## Completion criteria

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

The known `routine_plate_test.dart` file-level stall remains deferred to a
separate follow-up; retain its existing tests.