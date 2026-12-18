# Conventions

Agreed conventions, completion conditions, and archive boundaries. These
sections were moved out of `ROADMAP.md` to keep the roadmap focused on state,
plan, and open questions. The roadmap links here.

## Scope

- Server synchronization, concurrent edit merging, and collaborative conflict
  resolution are out of scope; the ZIP archive is the manual exchange and merge
  mode (see the archive boundaries below).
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
- Existing schema rows are upgraded in place with the current database origin
  and `seq = SQLite id`; synthetic origin or universal history backfill is not
  required. The agreed test-data order is: export state, install clean, import
  state, and produce a fresh export.
- Replay failures are stored in DLO without changing source rows. A DLO record
  also marks the affected projection degraded before processing continues;
  failure to save this diagnostic information stops processing visibly.

## Completion conditions (journal identity and DLO)

- New entries receive unique, immutable `origin_key.seq` identities; values
  are not reused after restart, failed appends, or compaction.
- Upgrades of an existing database preserve rows and bodies; identity mismatch
  never silently reassigns origin.
- Projection failures are stored durably and visibly degrade the affected
  projection, leaving source rows unchanged and independent processing
  available.
- Retry restores in source order and clears DLO and health state only after
  verified success.
- Rubka shows unresolved projection failures and provides an explicit recovery
  action.
- DLO and import conflicts export as one JSON document; the conflict dialog
  offers `keep_existing`, `choose_new`, `merge`, and `dead_letter`, with
  `dead_letter` leaving the conflict visible.
- State ZIP import and export are described accurately and never transfer
  local installation identity.
- Focused tests, `flutter analyze`, and all test files except the deliberately
  deferred `routine_plate_test.dart` pass. Android and Windows release builds
  passed during implementation; device-level checks and performance baselines
  remain follow-up work.

## Archive and compaction boundaries

- The ZIP archive is the manual exchange and merge mode: individual routines,
  individual fields and branches, and the full state are exported and
  imported; repeated imports are protected by source key; simultaneous edits
  are not merged, and conflicts are reviewed one at a time.
- The archive does not preserve event origin and does not deliver history
  synchronization: import creates local journal rows with the receiving
  database's origin and does not transfer the source installation identity or
  its allocator.
- If portable journal history is introduced later, version its archive
  contract, preserve source event keys, and assign new local keys only to new
  local events. Never export local secrets or allocator state.