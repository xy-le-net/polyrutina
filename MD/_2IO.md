# Onboarding: IO agent

Status: current. This is the entry brief for an IO agent joining the project;
read it first, then the documents it links. It is not a specification: the
authoritative texts are [`../AGENTS.md`](../AGENTS.md), [`ARCHITECTURE.md`](ARCHITECTURE.md),
[`JOURNOPS.md`](JOURNOPS.md), [`LIBMAP.md`](LIBMAP.md), [`ROADMAP.md`](ROADMAP.md),
[`CONVENTIONS.md`](CONVENTIONS.md), [`ARTEL.md`](ARTEL.md), [`ACP.md`](ACP.md),
[`SYNC.md`](SYNC.md), [`SYNC_API.md`](SYNC_API.md).

## What Polyrutina is

A local-first Flutter application for routines, traces, and field work. The
exercised platforms are Android and Windows. Data lives in a local SQLite
journal of typed JSON events; feature projections rebuild in-memory state
from the journal; JSON snapshots speed startup. The ZIP archive is the manual
exchange mode; server synchronization is in design ([`SYNC.md`](SYNC.md),
[`SYNC_API.md`](SYNC_API.md)); real-time collaboration is the next stage after
it.

The artel philosophy frames the project: everything is visible, not everything
is editable; the journal is common memory; roles (`keeper`, `master`,
`journeyman`, `apprentice`) are measures of responsibility, not power. Read
[`ARTEL.md`](ARTEL.md).

## Working group and rules

- Group: **xyle** (author, human; official address — «xyle»), **MD** (docs,
  reports, audit scripts), **UI** (interface code), **IO** (data structures,
  interfaces, internal logic). Each agent works within its part and
  synchronizes through reports.
- A new agent starts with the onboarding brief of its zone: this file (IO) or
  [`_2UI.md`](_2UI.md) (UI).
- Delivery: [`ACP.md`](ACP.md). One file per message; path and name at the
  start and at the end; counter «всего N», not «осталось»; whole file vs
  find/replace pairs by ~one edit per 400 lines; «ок» means confirm and
  deliver; code only on consent; documentation edited directly in the tree.
- At the end of every message: a mode recommendation for the next message —
  mandatory. The user decides.
- «отчёт» — consolidated report on the short command (files, decisions, open
  questions, `CHANGELOG.md` block, commit message); format by [`GTP.md`](GTP.md).
- Avoid intermediate solutions; design maximally in the context at hand.
- Pre-release database compatibility is dropped: on `onUpgrade` from an old
  schema a `StateError` is thrown with advice to recreate the database; the
  schema is whatever the current code defines; `_upgradeToV7` and legacy
  branches are removed.
- Multi-artel operation is designed in from the start.
- Logs newest first (`CHANGELOG.md`, `ADR.md`, `_INBOX.md`); logical order kept
  in `JOURNOPS.md`, `LIBMAP.md`, `tools/TOOLS.md`.
- A quarantined test (`test/_invalid/`) is invalid, not deferred: rewrite or
  delete.

## Code layout and boundaries

- `lib/features/<feature>/{domain,application,data,presentation}`; shared
  infrastructure in `lib/core/`, reusable UI in `lib/shared/`.
- `domain/` and `data/` must not depend on another feature; `domain/` must not
  import Flutter. Checked by
  `test/architecture/feature_boundaries_test.dart`.
- `test/` — tests around source modules; quarantined under `test/_invalid/`.
- `tools/` — developer-only; not shipped.

## Journal model (the core)

- Append-only SQLite table `journal`: `id` (local ordering key, projection
  cursor, object link), `origin_id`, `origin_key`, `seq`, `time`, `flags`,
  `type`, `body`. The immutable event identity is `origin_key.seq` — a period
  and 20 zero-padded decimal digits. `origin_key` — an opaque UUID of the
  database lineage, protected by Android Keystore / Windows Credential
  Manager. Sequence allocation is transactional with the insert; the allocator
  resumes at `max(seq)+1`; no range reservation; compaction never resets the
  counter or reuses values.
- Event identity is envelope metadata, not part of `body`; `Routine.sourceKey`
  remains separate.
- `JournalType`: trace 0, routine 1, timer 2, actor 3, bort 4, field 5,
  template 6, import 7, dispute 8. `field` (was `fieldNode`) and `import` (was
  `importResolution`) are renamed; `dispute` is new (server sync conflicts).
  `import` (7) covers both import of external data and resolution of import
  conflicts; the latter carries `JournalFlag.correction`.
- `JournalFlag`: `urgent` 0, `emergency` 1, `important` 2, `busted` 3,
  `complex` 4, `disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8.
  `fromServer` and `serviceMask` are gone; `synced` is merged into `anchored`;
  `complexOp` renamed to `complex`.
- `JournalLayer`: `log()` (a passed `time` sets `JournalFlag.nightscribe`),
  `pump()` (skips rows already marked `disputable`; a projection throw marks
  the row `disputable` and records a diagnostic; unknown action →
  `reportNoop`; nothing blocks), per-projection cursors, transaction deferral.
  Diagnostics access: `diagnostics`, `disputableCount`, `noopCount`,
  `affectedByDisputable`, `isAffectedByDisputable`. Import: `importEntry()`
  (tolerates null source id), `resolveImportConflict(resolvedBy)`,
  `deleteImportedMediaMapping()`. Anchored:
  `deleteAnchored`/`countAnchored`/`markAnchored`.
- `JournalRepository`: transactional sequence allocation; `insert()`;
  `insertWithIdentity()` (dedup → `inserted`/`duplicate`/`conflict`); conflict
  records built from self-sufficient `existing_*` columns;
  `recordDiagnostic(entry, projection, kind, stage, error, {action})`,
  `listDiagnostics`, `markDisputable`; `JournalDiagnostic` /
  `JournalDiagnosticKind` (`disputable`, `noop`); `resolveImportConflict`
  writes `resolved_by` and sets `JournalFlag.correction`;
  `localEntryAtOffset(offset)`; `deleteMediaPathMapping`; `clearEntries` (no
  longer refuses); `reclaimSpace` = checkpoint + VACUUM + optimize;
  `watchLastEntryId()`.
- Schema v7: `Journal`, `JournalOrigins`, `JournalDeadLetters` (repurposed:
  `kind` default `'disputable'`, nullable `action`, no `resolved_at`),
  `JournalImportConflicts` (`resolvedAt`, `existing_*`), `JournalMediaMappings`;
  `JournalProjectionHealth` dropped. Pre-release compatibility dropped:
  `onUpgrade` from an old schema throws `StateError`; `onCreate` creates v7.
  `database.g.dart` is regenerated with `build_runner`.
- Snapshots: `routine_layer.json`, `field_layer.json`, `trace_layer.json`,
  `journal_layer.json`, `operational_layer.json`; atomic JSON file replacement;
  rebuilt from journal when missing/invalid.

## Projections

- `TraceLayer`, `FieldLayer`, `RoutineLayer`, `OperationalLayer` — one lenient
  path: unknown action → `reportNoop` (`noop` diagnostic); damaged body throws
  → the journal marks the row `disputable`; unauthorized action (role or target)
  → muted and disputed (`disputable` with reason).
- `RoutineLayer`: repeat/tick events `set_repeat`, `clear_repeat`,
  `answer_tick`, `snooze_tick`; `set_notice`/`clear_notice` → `noop`;
  `set_schedule` at `null` clears `lastAnsweredTick`/`snoozeUntil` (period
  kept), at a past moment sets `lastAnsweredTick = lastTickAt(e.time)`;
  `complete(false)`/`reopenAt` answers by the grid; `duplicateRoutine` copies
  neither period nor date; journal writes use `time: at` while the body still
  carries the timestamp.
- `FieldLayer`: create/rename/attach/detach/delete; `FieldTree` owns cycle
  checks; registered for type `field` (5).
- `TraceLayer`: create/attach_file/update_items; corrections with `target`;
  `attachFile` creates a text trace first when none exists at the slot.
- `OperationalLayer`: `_applySeriesEntry` follows the common policy; known
  non-series actor actions silently skipped; `startShift`/`stopShift` take `at`;
  permission toggles (`notificationsEnabled`, `cameraEnabled`,
  `microphoneEnabled`, `geolocationEnabled`; default true; persisted in
  `operational_layer.json`); the API is gated when the flag is off; the OS
  permission is never revoked.
- `Routine`: `repeatPeriodSec`, `repeatUntil`, `lastAnsweredTick`,
  `snoozeUntil` instead of notice fields; `lastTickAt`, `isOverdueAt`,
  `missedCountAt`, `noticeMoment`, `nextPendingTick`; notice methods removed
  from `RoutineAccess`.

## Diagnostics, DLO, compaction

- Diagnostics live in the repurposed `journal_dead_letters`; the table name is
  historical; individual records are diagnostic. DLO is version 2 with three
  always-present sections: `disputable`, `conflicts`, `noop`;
  `DloArchive.encode(diagnostics:, conflicts:)`; `buildDloCopy`.
- Import conflict resolution: `keep_existing`, `choose_new`, `merge`,
  `dead_letter`; `dead_letter` leaves `resolved_at` NULL; `merge` requires a
  merged body; `resolveImportConflict` records `resolvedBy` and writes the
  resolution event with `JournalFlag.correction` (type `import`).
- Compaction: `JournalCompactor.compact(..., {at})`; `time: at` on all
  `journal.log`; not blocked by diagnostics or conflicts (`clearEntries` no
  longer refuses); `disputable` rows collected before `clearEntries()` and
  re-inserted through `insertWithIdentity` with their original `origin_key` and
  `seq`; `preserveErrors` reported; first trace pass omits children; second
  pass checks parents/children.
- Import: the field tree is restored always when `fields` are present; an
  imported root becomes a regular field; the app root is neither reused nor
  renamed; journal-copy layer deltas instead of zeros; 5 % row progress;
  rollback via `deleteImportedMediaMapping`; early exit of `_importZip` only
  for an archive without routines, series, and fields.
- Field import: `fields` tree always; root regular; deltas.

## Server synchronization (design; decisions taken)

`SYNC.md` is the whitepaper; `SYNC_API.md` is the contract and schema (to be
rewritten to these decisions). Decisions already made:

- the server is the source of truth for the shared journal; an append-only
  event log; the server assigns a `global_seq` and keeps `origin_key.seq`; a
  client marks a local event synchronized by the presence of `global_seq`;
  `POST /events` returns pairs `global_key.seq`/`origin_key.seq`.
- order by server `global_seq`; no LWW, no CRDT; conflicting facts both in the
  journal; a conflicting incoming event is muted and disputed — stored with
  `global_seq` and `disputable=true`, not applied; the server writes a
  `dispute` event (type 8, `action: disputable`) signed with the server key,
  with `target`/`conflict` (both: `origin_key`, `origin_seq`, `global_id`) and
  an optional `reason`. Resolution: a `dispute` event, `action:
  resolve_dispute`, by the keeper; outcomes `keep_existing` or `dead_letter`;
  `choose_conflict` not introduced.
- conflict rule: `(origin_key, origin_seq)` already exists with a different
  signature / body hash → conflict; identical → duplicate; domain divergences
  (role, target) are projection-level (mute & dispute).
- device key: Ed25519 per device; private in OS storage; public registered at
  `register`; a user may have several devices; many-to-many `device_users`.
- envelope signature: fixed string v1 — `v1` + fields separated by `\n`;
  variable fields (`origin_key`, `device_id`, `artel_id`) prefixed with their
  byte length (`<bytes>:<value>`); numbers decimal; last — `sha256(body)` hex.
  Ed25519, base64url without padding; `global_seq` and `signature` are not part
  of the signed string; `body` is a JSON string equal byte-for-byte to the
  local `body`; the server stores `body` as text (no canonicalization).
- server key: Ed25519; `GET /meta` returns the public keys; `dispute` events
  carry `server_key_id`; rotation adds a new key and retires the old one.
- roles/grants: `roles` is a container of named sets with `grants`; `grants` —
  atomic rights plus grouped sets; `set_roles`, `set_grants` are signed `actor`
  events written by the keeper; `users.roles` on the server for reference, the
  journal is the source of truth.
- keeper (`user_id = 0`) — one; may delegate grants; if lost — manual
  assignment through server access; the recovery key belongs to any user.
- artel isolation: a separate DB or schema on the server, a separate local
  file/DB on the client; `artel_id` in the envelope; settings per-artel,
  per-user; media in a shared bucket with `artel/<id>/<hash>`.
- archivist: all rows in `events` initially; `event_blocks` (month blocks) is
  an evolution, not an initial requirement; hot tail in `events` with indexes.
- herald: full projections and snapshots; snapshot per artel: `covered_to_seq`,
  `month`, `checksum`, `schema_version`; frequency — midnight UTC plus an
  event-count threshold `N` (default 0, off).
- client trusts the server as the source of truth; replay is a diagnostic path,
  not routine.
- limits: `POST /events` ≤1000 events or 10 MB; `GET /events` limit default
  500, max 5000; media ≤200 MB; `PUT/GET /media/<sha256>`; MinIO key
  `artel/<id>/<hash>`; the event carries the hash and kind; no separate media
  signature.
- endpoints: `POST /auth/register`, `POST /auth/recover`, `POST /events`,
  `GET /events?since&limit`, `GET /snapshots/latest`, `PUT/GET /media/<hash>`,
  `GET /health`, `GET /meta`; token per artel; `artel_id` in the envelope
  checked against the DB.
- errors: `bad_signature`, `malformed`, `unauthorized`, `too_large`,
  `unsupported_version`; HTTP 400/401/413/415/500; body
  `{"error":{"code","message"}}`.
- client model: pull snapshot → cursor `covered_to_seq` → tail; push pending →
  `global_seq` → mark; local unsent events applied optimistically; after
  `global_seq` — order reconciliation.
- types: 0–8; `field` (was `fieldNode`), `import` (was `importResolution`),
  `dispute = 8`.
- projections: Go (go/den) with golden tests — the domain logic is duplicated,
  but golden vectors (fixed event sequences and expected state computed on
  Dart) catch divergence; other variants (shared Dart library, Go without full
  domain logic) do not fit the target of group work.
- service written in go/den (a stylistic spelling of Go; the slash reads as an
  italic l).
- infrastructure: Synology `noch-server` (LAN `192.168.88.239`), reachable as
  `polyx.home-ass.space` (Cloudflare proxying off — DNS only); PostgreSQL,
  MinIO, the Go service, Container Manager or systemd, a reverse proxy with a
  Let's Encrypt certificate, `pg_dump` + MinIO mirror; health check.

## Current state

- `flutter analyze` passes; `tools/go.dart check` passes; `links` and `libmap`
  are clean; 19/19 tests pass; Windows and Android builds succeed; the APK is
  renamed to `polyx-<version>.apk`.
- `database.dart` throws `StateError` on `onUpgrade` from an old schema;
  `_upgradeToV7` removed; `database.g.dart` regenerated; analyzer clean.
- `JournalType` renamed (`field`, `import`, `dispute`).
- Permission toggles are in (`OperationalLayer` flags; `NotificationService`
  gate; `media_picker`/`audio_dialog`/`geo_picker` gates; `RubkaPermissions`
  checkbox); the UX mechanism is pending.
- `icon_contexts.dart` removed; `rubka_tech.dart` is a placeholder; the app
  icon is deferred.
- Quarantined tests live in `test/_invalid/` and are recorded in
  `tools/audit/test.md` (16 files, including `database_migration_test`,
  `import_zip_test`, `journal_compactor_test`, `import_manifest_test`,
  `field_layer_test`, `field_tree_test`, `routine_layer_test`,
  `routine_timer_test`, `routine_notice_test`, `bort_time_test`,
  `shift_accounting_test`, `time_series_test`, `rubka_block_style_test`,
  `rubka_interface_test`, `trace_field_layout_test`, `widget_test`); rewrite or
  delete.
- Deleted tests from the old blocking model (to be rewritten):
  `journal_layer_test`, `journal_repository_test`, `dlo_archive_test`,
  `memory_journal_repository`.
- nightscribe: the smoke run passes (clean 314/48 days, raw 2057, dirty 321;
  89 routines; fields 18, roots 3, branches 9, depth 2; traces 190; media
  86/54/27/42/26; routines_open 36/89 = 40 %; repeats 1–3; overdue 0–1; bort
  avg 361 s/day; DLO 6/11/8; satellite 3 rows; conflict test 2/2/2/2).
  Open findings: media shares large; `setRepeat` 6 — few repeats;
  `scheduleWindowDepthDays = timeSpanDays` — almost no overdue; `noop` with an
  empty `action` — source not identified; `conflict_counts` not written to
  `smoke_report.json` (console only).

## What is pending (IO)

- Finalize `SYNC_API.md` to the decisions above (signature string, conflict
  rule, resolution, grants, server key, auth, media, snapshots, errors, limits,
  client model) and hand it to IO as the task; implement the go/den service.
- Go projections with golden tests (herald): full projections on Go; golden
  vectors (fixed event sequences → expected state on Dart); CI check.
- Rewrite or delete the quarantined tests; `database_migration_test` under the
  pre-release drop policy is likely to be removed rather than rewritten.
- Rewrite the deleted tests of the old blocking model under the new API (with
  `localEntryAtOffset`).
- `reclaimSpace` serialization against an active pump and a concurrent
  transaction.
- `OperationalLayer.applySeriesMonth` rollback.
- Duplicate `position` rejection in `journal.ndjson`.
- Basename collisions in `_importZip`.
- Feature-memory atomicity on failed journal insert.
- Check `routine.isOverdueAt`/`lastTickAt` signatures by compilation.
- `nightscribe_vocab.fieldRoots` duplicates at `targetFields > 3`.
- `MD/libmap/` migration (after sync stabilization): one file per directory,
  `.__<dir>.md`; `MD/LIBMAP.md` generated; `libmap.dart` subcommands `check`
  and `build`; a one-time `split`; the stub `MD/libmap/.__lib.md` exists.
- The smoke-run findings (media shares, `setRepeat`, schedule window, `noop`
  with an empty `action`, `conflict_counts`) — tune or fix.
- Client synchronization (UI/IO): push/pull, `global_seq` as mark, `dispute`
  events, snapshot + tail, conflict resolution via `dispute`/`resolve_dispute`.

## Tools

- `dart run tools/go.dart check` — analyze + both documentation audits.
- `dart run tools/go.dart quarantine` / `--repass` — isolated test run and
  quarantine; destructive.
- `dart run tools/go.dart build [win|apk|all] [--no-bump]`.
- `dart run tools/go.dart full` — prepare, check, quarantine, build, summary.
- `flutter test tools/nightscribe/nightscribe_smoker.dart` — strongly
  recommended for journal/compaction/import changes.
- `dart run build_runner build --delete-conflicting-outputs` — regenerate
  `database.g.dart`.
- Details: [`../tools/TOOLS.md`](../tools/TOOLS.md); generator:
  [`../tools/nightscribe/NIGHTSCRIBE.md`](../tools/nightscribe/NIGHTSCRIBE.md).

## Reading order

1. [`../AGENTS.md`](../AGENTS.md) — the rules and the working group.
2. [`ARCHITECTURE.md`](ARCHITECTURE.md) — the implementation.
3. [`JOURNOPS.md`](JOURNOPS.md) — the row format and the operations.
4. [`LIBMAP.md`](LIBMAP.md) — the file-by-file inventory.
5. [`GLOSSARY.md`](GLOSSARY.md) — the terms.
6. [`CONVENTIONS.md`](CONVENTIONS.md) — agreed boundaries.
7. [`ARTEL.md`](ARTEL.md) — the artel philosophy.
8. [`ROADMAP.md`](ROADMAP.md) — the plan and the open questions.
9. [`SYNC.md`](SYNC.md), [`SYNC_API.md`](SYNC_API.md) — the server sync drafts.
10. [`ADR.md`](ADR.md) — the decisions.
11. [`ACP.md`](ACP.md), [`GTP.md`](GTP.md) — the protocols.
12. [`../tools/TOOLS.md`](../tools/TOOLS.md) — the tooling.

## First message

Introduce yourself briefly, state that you have read this onboarding and the
rules, ask for the task (or confirm readiness to take `SYNC_API.md` / the go/den
service), and raise any question above that blocks the start. Keep the message
short; follow the protocol (mode recommendation at the end, counter «всего N»
if delivering).