# Architecture Decision Records

This file records decisions that are visible in the current implementation.
The entries are retrospective: they document the rationale that can be
established from the code and project notes, not a claim that every choice was
formally approved on the date shown. Entries are ordered newest first; the ADR
number is a stable identifier, not a date.

## ADR-010: Drop pre-release database compatibility

- **Status:** Accepted; implemented
- **Context:** The schema evolved through v7 with in-place upgrades and
  pre-v7 fallbacks in the repository. The application is not released; the
  upgrade machinery costs code and attention without serving any user yet.
- **Decision:** Until release the schema is whatever the current code
  defines; legacy upgrade branches and pre-v7 fallbacks are not maintained.
  On `onUpgrade` from an old schema a `StateError` is thrown with advice to
  recreate the database; `_upgradeToV7` and the legacy branches are removed;
  `onCreate` creates the v7 schema. The test-data order is: export state,
  install clean, import state, produce a fresh export.
- **Rationale:** Pre-release compatibility is a maintenance burden without a
  beneficiary; dropping it keeps the code honest and the schema simple. The
  agreed rule «до релиза — без обратной совместимости» is followed.
- **Consequences:** Existing databases are not migrated; they are recreated.
  Schema changes are applied without migration shims. After release the
  policy is revisited (a later ADR) with a proper migration contract.

## ADR-009: Nothing blocks — disputable rows and noop diagnostics

- **Status:** Accepted; implemented
- **Context:** The blocking model (ADR-007) paused a projection on a
  non-disputed failure, required a manual `retryProjection`, and kept
  `FieldLayer` and `RoutineLayer` strict while `TraceLayer` was lenient. One
  malformed or forward-compatible entry could stall a projection and block
  compaction although the rest of the history was valid.
- **Decision:** Remove the blocking machinery (`degradedProjections`,
  `projectionFailures`, `retryProjection`, `_blockedLayers`,
  `JournalProjectionHealth`, `resolved_at` in the dead-letter table). When a
  projection throws or a row body is unreadable, mark the row
  `JournalFlag.disputable`, record a diagnostic (`kind = disputable`), skip
  the row, and advance the cursor. An unrecognized action in any of the three
  projections records a `noop` diagnostic and changes nothing. An unauthorized
  action (wrong role or target) is muted and disputed: not applied, recorded
  as `disputable` with the reason. A server-side conflict is handled the same
  way: the incoming event is muted and disputed, the server writes a `dispute`
  event (type 8) signed with the server key, and the keeper resolves it
  (`resolve_dispute`: `keep_existing` or `dead_letter`). All three projections
  follow the lenient path. Diagnostics live in the repurposed
  `journal_dead_letters` table (`kind`, `action`); `resolved_at` remains in
  `journal_import_conflicts` only. Compaction is not blocked; `disputable`
  rows are preserved through compaction. The DLO is version 2 with three
  sections (`disputable`, `conflicts`, `noop`); Rubka shows a diagnostics pult
  with bracketed counters and no retry.
- **Rationale:** Availability of the projection outweighs strictness: a damaged
  or unknown entry is isolated and visible in diagnostics without freezing the
  whole projection or blocking maintenance.
- **Consequences:** There is no projection health state and no retry. The
  `journal_dead_letters` table name is historical; records are diagnostic.
  `disputable` rows survive compaction with their identity intact. Import
  conflicts stay self-sufficient (`existing_*` columns), so `clearEntries()` no
  longer refuses on them.

## ADR-008: Event time is a parameter of the journal append

- **Status:** Accepted; implemented
- **Context:** Historically, `JournalLayer.log()` assigned `DateTime.now()` to
  every new entry. This made deterministic replay and historical data
  generation impossible without system-level time spoofing, as all events
  appeared to occur at the exact moment they were written.
- **Decision:** Add an optional `time` parameter to `JournalLayer.log()` and
  `JournalRepository.insert()`. When provided, this value is used as the
  event's timestamp in the journal. Production UI code omits this parameter
  and defaults to the wall clock. Similarly, `RoutineLayer.duplicateRoutine()`
  accepts an optional `createdAt` to set the new routine's creation time.
- **Rationale:** Test harnesses (like `nightscribe`) need to simulate a linear,
  historical flow of events over a long horizon. Injecting the historical
  time at the application layer allows accurate testing of compaction, replay,
  and DLO scenarios without altering the production behavior.
- **Consequences:** Test harnesses must now explicitly manage a logical cursor
  and pass it down. The invariant `created_at <= e.time` becomes verifiable.
  The UI continues to use the wall clock by default, preserving its behavior.

## ADR-007: Disputed failures do not block projections

- **Status:** Superseded by ADR-009 (was: accepted; implemented)
- **Context:** When applying a journal entry throws, the journal layer must
  isolate the failure to preserve data integrity. However, some malformed or
  exploratory entries (e.g., generated by testing harnesses or representing
  forward-compatible actions) are marked as disputable. Blocking the entire
  projection on such an entry prevents subsequent valid history from being
  processed.
- **Decision:** If a failing entry carries `JournalFlag.disputable`, record a
  dead letter for diagnostic export (DLO) but do not degrade the projection
  and do not pause its cursor. The projection advances to the next entry. For
  non-disputed entries, the projection pauses and the barrier remains until a
  retry succeeds.
- **Rationale:** Disputed entries represent recoverable or non-critical
  anomalies. Allowing the projection to continue maintains system availability
  and ensures recent valid data is still visible to the user.
- **Consequences:** The DLO may contain entries that did not actually block
  the projection. The `retryProjection` mechanism is only applicable to
  unresolved non-disputed failures.

## ADR-006: Give journal entries a database-lineage identity

- **Status:** Accepted; implemented
- **Context:** Local SQLite IDs are useful ordering and projection cursors, but
  they can collide when histories are combined and do not identify their
  installation of origin.
- **Decision:** Keep SQLite IDs and add an immutable `origin_key.seq` identity.
  Store a per-database origin in OS-protected storage, a local origin registry
  and integer counter in SQLite, and allocate the counter with each append in
  the same transaction. Use a period separator and format `seq` as 20 decimal
  digits outside the database.
- **Rationale:** A transactional counter avoids reservation gaps and prevents
  concurrent writers from receiving the same identity. Binding origin to the
  database lineage preserves it across upgrades while a clean database starts
  a new origin.
- **Consequences:** Android uses Android Keystore-protected storage and
  Windows uses Credential Manager. A missing/mismatched protected identity
  must stop startup explicitly. The current state ZIP does not transfer
  journal history or local identity. `Routine.sourceKey` remains independent.
  Replay failures and unknown actions are recorded as diagnostics without
  modifying source rows (see ADR-009). Pre-release database compatibility is
  dropped (see ADR-010).

## ADR-005: Use ZIP archives for manual transfer

- **Status:** Accepted (retrospective)
- **Context:** Users need to move routines and associated data between
  devices without a synchronization service.
- **Decision:** Export structured JSON and referenced media into a ZIP archive.
  Give each exported routine a source key based on its originating device,
  first-run timestamp, and routine ID. Import remaps field IDs locally and
  skips an already-imported source key.
- **Rationale:** An archive is portable through ordinary file sharing and can
  carry both structured data and media.
- **Consequences:** The source key prevents duplicate imports but does not
  merge edits or resolve conflicts. Exchange is manual; server sync is in
  design ([`SYNC.md`](SYNC.md)) and real-time collaboration is the next stage
  after it.
- **Note:** The archive is also expected under server synchronization: the
  data set goes into the archive, while the accompanying media catch up with
  it, neither affecting integrity nor slowing the transfer.

## ADR-004: Represent field relationships as a DAG

- **Status:** Accepted (retrospective)
- **Context:** A field can participate in more than one grouping, while cycles
  would make ancestry traversal ambiguous.
- **Decision:** Store both parent and child IDs on field nodes and allow
  multiple parents, with cycle checks when attaching nodes.
- **Rationale:** This supports shared context without forcing every field into
  one exclusive tree.
- **Consequences:** Link mutations must keep both directions consistent.
  Traversals must tolerate repeated visits and guard against malformed cached
  graphs.

## ADR-003: Compute elapsed time from timestamps

- **Status:** Accepted (retrospective)
- **Context:** Routine timers must continue to represent elapsed time across
  UI refreshes without writing a journal event every second.
- **Decision:** Persist accumulated seconds and a start timestamp for a running
  block. Derive its current duration from the timestamp; use the app ticker to
  refresh presentation only.
- **Rationale:** The measured duration does not depend on ticker cadence and
  avoids high-frequency storage writes.
- **Consequences:** Start, pause, edit, and completion transitions must preserve
  timestamp and accumulator semantics. Tests should use explicit timestamps
  rather than wall-clock sleeps.

## ADR-002: Organize application code by feature and layer

- **Status:** Accepted (retrospective)
- **Context:** The application has independent routines, fields, traces,
  settings, and export/import capabilities, with shared infrastructure.
- **Decision:** Keep feature code under
  `lib/features/<feature>/{domain,application,data,presentation}`; place
  cross-feature infrastructure in `lib/core/` and reusable UI/helpers in
  `lib/shared/`. Resolve dependencies through Riverpod providers and expose
  feature access ports where consumers need an abstraction.
- **Rationale:** Feature ownership limits cross-feature coupling and lets
  domain behavior be tested without building the full UI.
- **Consequences:** Domain and data layers must not depend on other features;
  domain code must not import Flutter. The architectural test enforces these
  boundaries.

## ADR-001: Keep a local journal as the primary record

- **Status:** Accepted (retrospective)
- **Context:** Routines, fields, traces, and timer actions need a durable,
  replayable history without requiring a server.
- **Decision:** Store typed JSON events in a local SQLite journal. Let
  feature-owned layers project relevant journal entries into in-memory state,
  and persist JSON snapshots with the last processed journal ID to accelerate
  startup.
- **Rationale:** A single append-oriented record stream handles the app's
  varied event bodies, while projections keep domain behavior within feature
  ownership. Local use remains independent of network availability.
- **Consequences:** Journal replay and snapshot compatibility are data
  integrity concerns. Compaction must preserve the state required to rebuild
  projections. The decision does not obstruct synchronization: the journal
  intake mechanism implies refreshing state regardless of where the rows come
  from. Server synchronization is in design ([`SYNC.md`](SYNC.md)); real-time
  collaboration is the next stage after it.