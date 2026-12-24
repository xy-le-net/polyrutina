# Conventions

Agreed conventions, completion conditions, and archive boundaries. These
sections were moved out of `ROADMAP.md` to keep the roadmap focused on state,
plan, and open questions. The roadmap links here.

## Scope

- Server synchronization is in design (see [`SYNC.md`](SYNC.md) and
  [`SYNC_API.md`](SYNC_API.md)); real-time collaboration is the next stage
  after synchronization. Until then the ZIP archive is the manual exchange and
  merge mode (see the archive boundaries below).
- Concurrent edit merging and collaborative conflict resolution are not
  implemented yet; the design of the journal exchange is in [`SYNC.md`](SYNC.md).
- Local secrets and allocator state are never exported.

## Agreed conventions (journal identity and DLO)

- Every journal row has an immutable `origin_key.seq` identity. The separator
  is a dot, and `seq` is rendered as twenty decimal digits with leading zeros.
- The SQLite row identifier remains the local ordering key, projection cursor,
  and object link. It is not a portable event identity.
- Local origin belongs to the database lineage. A normal app update preserves
  origin and sequence counter. A database without local origin starts a new
  origin, even if Windows Credential Manager still holds an old credential.
- Android stores origin material through Android Keystore; Windows uses a
  per-user generic credential in Windows Credential Manager. Neither is
  included in a state ZIP. Lost or mismatched identity must fail visibly; it
  never silently reassigns existing journal rows.
- The registry stores each origin key once; journal rows reference its compact
  local identifier and store an integer `seq`. The uniqueness scope is
  `(origin_id, seq)`.
- Sequence allocation happens in the SQLite transaction that inserts the
  journal row. `seq` is an integer; its external form is twenty digits. The
  allocator resumes at `max(seq) + 1` when that exceeds the stored counter. It
  does not reserve ranges.
- Event identity is envelope metadata, not part of event bodies in JSON.
  `Routine.sourceKey` remains separate from journal identity.
- The current state ZIP remains a state transfer and manual exchange; import
  creates local journal rows with the receiving database's origin. It does
  not transfer the source installation identity or its allocator.
- Pre-release database compatibility is dropped: until release the schema
  changes without migration shims, legacy upgrades are not maintained, and
  existing databases are not migrated; on `onUpgrade` from an old schema a
  `StateError` is thrown with advice to recreate the database. The agreed
  test-data order is: export state, install clean, import state, and produce a
  fresh export.
- Replay failures and unknown actions are stored as diagnostics without
  changing source rows: a throwing row or damaged body is marked `disputable`
  and skipped, an unknown action is recorded as `noop`; nothing blocks,
  degrades, or pauses a projection. An unauthorized action (role or target) is
  muted and disputed: not applied, recorded as a `disputable` diagnostic with
  the reason. Failure to save diagnostic information is reported visibly. The
  `journal_dead_letters` table name is historical; individual records are
  diagnostic.
- A server-side conflict (same `origin_key`/`origin_seq`, different hash or
  signature) mutes and disputes the incoming event; the server writes a
  `dispute` event (type 8) signed with the server key; the keeper resolves it
  (`resolve_dispute`: `keep_existing` or `dead_letter`).
- `JournalType`: trace 0, routine 1, timer 2, actor 3, bort 4, field 5,
  template 6, import 7, dispute 8. `field` (was `fieldNode`) and `import` (was
  `importResolution`) are renamed; `import` covers import and conflict
  resolution.
- Roles and grants: the role belongs to the user; `roles` is a container of
  named sets with `grants` (atomic rights and grouped sets); `set_roles` /
  `set_grants` are signed `actor` events written by the keeper; the journal is
  the source of truth, the server stores `users.roles` for reference.

## Test quarantine

- `dart run tools/go.dart quarantine` (or `dart run tools/audit/test.dart`) runs
  each `*_test.dart` file under `test/` in isolation with a per-file timeout; a
  file that fails or times out is quarantined. See
  [`../tools/TOOLS.md`](../tools/TOOLS.md) for the ledger and `--repass`.
- a quarantined file moves to `test/_invalid/`, preserving its relative path,
  and its name is deactivated: `foo_test.dart` becomes `foo_test_._dart`. the
  trailing `_` keeps the file out of both the test runner's `*_test.dart` glob
  and the analyzer's `*.dart` glob. the captured output is stored next to it
  (`…_._dart.txt`), and the ledger `tools/audit/test.md` records the original
  path, reason, date, and quarantined path.
- `test/_invalid/` is skipped on traversal, so a second run does not touch what
  has already been quarantined; on a name collision a numeric postfix is
  inserted (`foo_test_2_._dart`, then `_3`, and so on).
- `dart run tools/go.dart quarantine --repass` re-runs quarantined files: a
  file that now passes is restored to its original location (if free) and its
  ledger entry removed; a file that still fails stays quarantined with reason,
  date, and output refreshed.
- a quarantined test is invalid, not deferred: it is to be rewritten or
  deleted, not left to rot. the quarantine is a holding pen, not an archive.

## Completion conditions (journal identity and DLO)

- New entries receive unique, immutable `origin_key.seq` identities; values
  are not reused after restart, failed appends, or compaction.
- Identity mismatch never silently reassigns origin.
- Diagnostics (`disputable` and `noop`) are stored durably without changing
  source rows; nothing blocks, degrades, or pauses a projection.
- A throwing row or damaged body is marked `disputable` and skipped; an
  unknown action is recorded as a `noop` diagnostic; an unauthorized action is
  muted and disputed; `disputable` rows are preserved through compaction.
- Rubka shows a diagnostics pult with bracketed counters (disputable, import
  conflicts, noop), each opening a list dialog; there is no retry control.
- DLO (version 2) and import conflicts export as one JSON document with three
  sections (`disputable`, `conflicts`, `noop`); the conflict dialog offers
  `keep_existing`, `choose_new`, `merge`, and `dead_letter`, with `dead_letter`
  leaving the conflict visible.
- State ZIP import and export are described accurately and never transfer
  local installation identity.
- Focused tests, `flutter analyze`, and all non-quarantined test files pass;
  quarantined files under `test/_invalid/` are not run. Android and Windows
  release builds passed during implementation; device-level checks and
  performance baselines remain follow-up work.

## Archive and compaction boundaries

- The ZIP archive is the manual exchange and merge mode: individual routines,
  individual fields and branches, and the full state are exported and
  imported; repeated imports are protected by source key; simultaneous edits
  are not merged, and conflicts are reviewed one at a time.
- The archive does not preserve event origin and does not deliver history
  synchronization: import creates local journal rows with the receiving
  database's origin and does not transfer the source installation identity or
  its allocator.
- Server synchronization is in design ([`SYNC.md`](SYNC.md),
  [`SYNC_API.md`](SYNC_API.md)): the server is the source of truth for the
  shared journal, keeps the append-only event log, and orders the same events
  rather than replacing them; real-time collaboration is the next stage after
  synchronization. Tooling is in [`../tools/TOOLS.md`](../tools/TOOLS.md); the
  test-data generator is in
  [`../tools/nightscribe/NIGHTSCRIBE.md`](../tools/nightscribe/NIGHTSCRIBE.md).
- If portable journal history is introduced later, version its archive
  contract, preserve source event keys, and assign new local keys only to new
  local events. Never export local secrets or allocator state.