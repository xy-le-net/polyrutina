# IO: the go/den sync server — immersion brief

Status: draft. Full immersion for the IO agent into the server-synchronization
aspect of Polyrutina (go/den). It summarizes the decisions taken and points to
the authoritative texts; it is not a specification. Authoritative:
[`SYNC.md`](SYNC.md) (whitepaper, requirements),
[`SYNC_API.md`](SYNC_API.md) (contract v1 and schema),
[`JOURNOPS.md`](JOURNOPS.md) (journal types and operations),
[`ARCHITECTURE.md`](ARCHITECTURE.md) (current local implementation),
[`CONVENTIONS.md`](CONVENTIONS.md) (boundaries), [`ARTEL.md`](ARTEL.md)
(philosophy), [`../AGENTS.md`](../AGENTS.md) (rules and working group),
[`../tools/TOOLS.md`](../tools/TOOLS.md) (tooling), [`_2IO.md`](_2IO.md) (the
zone onboarding). This brief is aligned with contract v1.

## Why the server exists

Polyrutina is local-first: the journal on the device is the local source of
truth; projections rebuild state from it; the ZIP archive is the manual
exchange mode. Server synchronization adds a **shared stream** for an artel:
the server is the source of truth for the shared journal, orders the events,
and stores media. It is not a replacement for the local journal and does not
require constant connectivity.

The artel philosophy frames it: the server is the common stream and the common
memory, not a boss; everything is visible, not everything is editable. LWW and
CRDT are rejected: conflicting facts stay in the journal. Real-time
collaboration is the next stage after synchronization and is out of scope for
this task.

## What the local app already has (the server must interoperate)

- Append-only local SQLite journal: `id` (local order/cursor), `origin_key` +
  `seq` (`origin_key.seq` — the immutable event identity, period + 20
  zero-padded digits), `time`, `flags`, `type`, `body` (JSON string).
- `JournalType`: trace 0, routine 1, timer 2, actor 3, bort 4, field 5,
  template 6, import 7, dispute 8. `field`/`import` are renames; `import`
  covers import and conflict resolution; `dispute` is new (server sync).
- `JournalFlag`: `urgent` 0, `emergency` 1, `important` 2, `busted` 3,
  `complex` 4, `disputable` 5, `anchored` 6, `correction` 7, `nightscribe` 8.
- No-block diagnostics: a throwing row / damaged body is marked `disputable`
  and skipped; an unknown action is a `noop` diagnostic; an unauthorized action
  is muted and disputed; nothing blocks, no retry.
- DLO version 2 (three sections `disputable`/`conflicts`/`noop`); import
  conflict resolution (`keep_existing`, `choose_new`, `merge`, `dead_letter`).
- Snapshots: `routine_layer.json`, `field_layer.json`, `trace_layer.json`,
  `journal_layer.json`, `operational_layer.json`.
- Media are content-addressed: locally and in archives
  `media/<sha256>.<ext>`; the import port is `save(extension, bytes)`; `kind`,
  original name, and slot are metadata.
- Types and flags live in `lib/core/domain/journal_types.dart`; the row format
  in `JOURNOPS.md`.

The server stores the **same events**; it must not reinterpret or rewrite them.

## Decisions taken (contract v1; do not reopen without asking)

### Model

- The server is the source of truth for the shared journal; it keeps an
  append-only event log. Each event keeps its `origin_key.seq` and receives a
  server-assigned `global_seq` (bigserial).
- `POST /events` returns pairs `global_key.seq`/`origin_key.seq`; the client
  marks a local event synchronized by the presence of `global_seq` and stores
  `global_seq` as the sync mark and the global key.
- Push/pull: the client pushes its events; the server assigns `global_seq`;
  the client pulls by cursor `since global_seq`; the full journal is never
  pushed down in one go.
- Order by server `global_seq`; clients apply in server order. No LWW, no
  CRDT.
- `disputable` is the single switch of application: a row is applied if and
  only if `disputable = false`; rows are never rewritten; the flag changes only
  through a `resolve_dispute` record.
- Deduplication against applied rows: `(origin_key, origin_seq)` unique where
  `disputable = false` (partial unique index); identical → `duplicate` with
  its existing `global_seq`; different hash/signature → conflict; several
  muted rows per pair are allowed as conflict history.
- Deletion is an event (tombstone), not `DELETE`.
- Media in MinIO: the object is addressed by its SHA-256 hash; the MinIO key
  is `artel/<id>/<sha256>` (no extension); full deduplication within the
  artel; locally and in archives `media/<sha256>.<ext>`; `kind`, original name,
  slot are metadata; no separate media signature (the hash is in the signed
  event).

### Conflict and dispute

- Conflict rule: an incoming event whose `(origin_key, origin_seq)` already
  exists among applied rows (`disputable = false`) with a different
  `sha256(body)` or a different `signature`. Identical → `duplicate`. Domain
  divergences (wrong role, someone else's target) are not server conflicts:
  they are muted and disputed at the projection level.
- Incoming conflict: stored with a `global_seq` and `disputable = true`; not
  applied. Source rows are not rewritten.
- The server writes a `dispute` event (type 8, `action: disputable`) signed
  with the server key, with `target` and `conflict` (both `origin_key`,
  `origin_seq`, `global_id`) and an optional `reason`; `target` is the
  effective (applied) event, `conflict` is the incoming muted one.
- Resolution: the keeper, or a user with the `dispute_all` grant, writes a
  `dispute` event with `JournalFlag.correction` and `action: resolve_dispute`;
  outcomes `keep_existing`, `apply_new`, `merge`, `dead_letter`;
  `choose_conflict` is not introduced.
  - `keep_existing` — the effective event stands; the dispute is closed.
  - `apply_new` — in one transaction the `disputable` flag is cleared on the
    conflicting row and set on the previously effective row; the previously
    effective row stays in `events` untouched otherwise; the partial index
    never sees two applied rows with one pair.
  - `merge` — the effective row's body is replaced in projection state by
    `merged_body`, carried in the resolution record; the conflicting row
    stays `disputable = true` and receives the `applied` mark in the same
    record; the `events` row body is not rewritten; the author of the
    resolution computes `merged_body`, the server verifies the signature and
    assigns `global_seq` but does not recompute it; projections apply the
    ready body and do not recompute it.
  - `dead_letter` — the dispute stays visible and open for later review; a
    later resolution of the same pair overrides an earlier one (`dead_letter`
    may be revised to `keep_existing` or `apply_new`).
- Merge rules by field kind: flags — bitwise `OR`, excluding `disputable`,
  `correction`, `nightscribe`; links (`field_parents`, `parents`, `children`)
  — union of sets; media — union deduplicated by `sha256`; checklists —
  matched by item identifier (text is a fallback key only for old records
  without an identifier); for a matched identifier with a different text the
  correction rule applies (`<<corrected>>` on the old text, `<<correction>>`
  on the new), both kept, `done` taken from the later event by `(time, seq)`;
  new items appended in event order; deletions follow the common `(time, seq)`
  order and are not privileged; names — the later value, an empty name does
  not overwrite a non-empty one; schedule and repeat fields — the later event
  by `(time, seq)`, an absent field does not overwrite unless explicitly
  `null`; timer blocks — later state by `(time, seq)`, `timeEdited` by union;
  geo — union by coordinate pair within tolerance; slot and trace kind — the
  later event, and the losing kind's body is kept as a separate trace of the
  same slot with `<<corrected>>` and a link to the original; unknown fields
  are carried from the later body unchanged.
- Text marks: `<<correction>>` and `<<corrected>>` are stable tokens in the
  body; the display label is localized from the dictionary.
- Applied mark: in a `merge` resolution the body carries `applied: {"by":
  user_id, "at": time, "method": "merge", "resolution": global_seq}`; `by` is
  the resolution author, `at` the event time, `method` the outcome,
  `resolution` the `global_seq` of the resolution record; the projection keeps
  the mark in state; the `events` row is not rewritten.

### Signatures and keys

- Device key: Ed25519 per device; private in OS-protected storage; public
  registered at `register`; a user may have several devices; many-to-many
  `device_users`; the role belongs to the user.
- Signature covers the **envelope**, not the transfer; fixed string v1 (fields
  in a fixed order, byte-length prefixes for variable fields, `sha256(body)`
  hex last); Ed25519, base64url without padding; `global_seq` and `signature`
  are not signed; `body` is the JSON string as received (no canonicalization),
  the server stores `body` as `text`; test vectors shared between Dart and Go.
- Server key: Ed25519; `GET /meta` returns the public keys with `key_id`;
  `dispute` events carry `server_key_id`; rotation adds a new key and retires
  the old one; the key is a file in the config directory.
- The server rejects by signature, not by role; the role is checked by the
  projection.

### Roles and grants

- The role belongs to the user; `roles` is a container of named sets; each set
  carries `grants` (atomic rights plus grouped sets).
- `set_roles`, `set_grants` are signed `actor` events written by the keeper;
  the projection applies them over time; roles and grants are derived from the
  journal and held in the operational layer; `users.roles` is removed from the
  schema; the journal is the source of truth. A scheduled re-read happens at
  compaction (midnight by default, and by `N` new rows) and on cursor or
  snapshot mismatch.
- Functional grant sets (master, storekeeper, inspector, technician) are
  grouped sets for assignment convenience and are distinct from the artel
  roles (`keeper`, `master`, `journeyman`, `apprentice`).
- The keeper (`user_id = 0`) is one; the keeper may delegate grants; if the
  keeper is lost, the assignment is manual through server access; the recovery
  key belongs to any user; the `dispute_all` grant allows resolving disputes
  (dispute levels are to be introduced later).

### Archivist and herald

- Archivist: append-only history from birth; starts with **all rows** in
  `events`; `event_blocks` (month blocks) are an evolution, not an initial
  requirement.
- Herald: full projections and snapshots; snapshot per artel (`covered_to_seq`,
  `month`, `checksum`, `schema_version`); frequency — midnight UTC plus an
  event-count threshold `N` (default 0, off).
- Projections on **go/den with golden tests**: the domain logic is duplicated,
  but golden vectors (fixed event sequences → expected state computed on Dart)
  catch divergence; other variants are rejected (we aim at group work).
- The client trusts the server as the source of truth; the snapshot is a
  cache; replay is a diagnostic path (on checksum/schema mismatch — fall back
  to the previous snapshot or full replay).
- The server's own origin: each artel database owns a server `origin_key` and
  a transactional `seq` counter; server-authored events are ordinary journal
  events under that origin (`device_id`/`user_id` empty, `server_key_id` set).

### Multi-artel

- A separate database (or schema) per artel on the server; `artel_id` in the
  envelope; a separate local file/DB per artel on the client; settings
  per-artel and per-user; media in a shared bucket with `artel/<id>/<sha256>`.
- Designed in from the start, not as an overlay later.

### API and limits

- Endpoints: `POST /auth/register`, `POST /auth/recover`, `POST /events`,
  `GET /events?since&limit`, `GET /snapshots/latest`, `GET /meta`,
  `PUT/GET /media/<sha256>`, `GET /health`.
- Limits: `POST /events` ≤512 events or 1 MB, whichever comes first;
  `GET /events` limit default 256, max 1024; media ≤64 MB; short server
  request timeout.
- Errors: `bad_signature`, `malformed`, `unauthorized`, `too_large`,
  `unsupported_version`; HTTP 400/401/413/415/500; body
  `{"error":{"code","message"}}`.
- Token per artel; `artel_id` in the envelope is checked against the DB.
- Client model: pull snapshot → cursor `covered_to_seq` → tail; push pending →
  `global_seq` → mark; local unsent events applied optimistically; after
  `global_seq` — order reconciliation.
- The schema is in `SYNC_API.md` (`users`, `devices`, `device_users`,
  `recovery_keys`, `server_keys`, `events` with the partial unique index,
  `snapshots`, `event_blocks`); the dispute state is derived from the events
  and is not a separate table.

## The boundary: what the server does and does not

- Does: append events, assign `global_seq`, deduplicate, verify signatures,
  detect conflicts, write `dispute` events, serve pull, serve snapshots, serve
  `meta`, store media in MinIO, health.
- Does not: rewrite source rows or the body of an accepted event; decide by
  role; replace the local journal; provide real-time/WebSocket/presence; store
  media in the database; recompute `merged_body`; export local secrets or
  allocator state.

## Local environment (xyle's stand)

- Windows 10, VS Code, Git; Flutter builds; Android/Windows builds on the
  stand.
- PostgreSQL: `d:\postgre\bin`, data `d:\postgre\data`, port 5432; roles/dbs
  created: `polyx` (system db) and `xyle`/`polyx` (artel db). `psql` works.
- Go: 1.27.5 (`d:\golang\bin`); `c:\users\shufl\go\bin` for binaries; the
  module is `polyx`; no WSL (Go, PostgreSQL, MinIO native; containerization
  deferred; MD handles it).
- MinIO: `minio.exe`, run as `minio.exe server <data> --console-address
  ":9001"`; API `:9000`, console `:9001`, `minioadmin`/`minioadmin`; bucket
  `media`.
- Production target: Synology `noch-server` (LAN `192.168.88.239`), name
  `polyx.home-ass.space` (Cloudflare proxying off — DNS only), TLS and 443 on
  the Synology side; PostgreSQL, MinIO, the Go service, Container Manager or
  systemd, reverse proxy with Let's Encrypt, `pg_dump` + MinIO mirror; health.
  Deployment after the local pass.

## The first task

Build the go/den service skeleton (`go_den/`) per contract v1 in `SYNC_API.md`.

1. **Read** `SYNC.md`, `SYNC_API.md`, `JOURNOPS.md`, `_2IO.md`, `ARTEL.md`,
   `CONVENTIONS.md`, `../tools/TOOLS.md`, this brief.
2. **Skeleton**: `go_den/` (`go.mod`, module `polyx`), `cmd/` + `internal/`
   (or simpler), config from env/file (PostgreSQL DSN, MinIO endpoint/keys/
   bucket, server key file in the config directory, port).
3. **Schema**: `users`, `devices`, `device_users`, `recovery_keys`,
   `server_keys`, `events` (with the partial unique index), `snapshots`,
   `event_blocks`; `events.body` as `text`, `disputable` bool,
   `server_key_id`; server origin per artel and a transactional `seq` counter.
4. **Endpoints**: register, recover, `POST /events` (idempotency, signature
   check, conflict → `disputable` + server-signed `dispute` event), `GET
   /events`, `GET /snapshots/latest`, `GET /meta`, `PUT/GET /media/<sha256>`,
   `GET /health` (checks PostgreSQL and MinIO).
5. **Signature string v1** and Ed25519; test vectors shared with Dart; server
   key and `server_key_id`.
6. **Roles/grants**: `set_roles`/`set_grants` events; the projection applies;
   `users.roles` removed.
7. **Archivist/herald**: all rows in `events`; herald — full projections on
   Go + golden tests; snapshots with the projection in the first iteration
   (`covered_to_seq`, `checksum`, `schema_version`); `event_blocks` later.
8. **Dispute and resolution** per contract v1: `dispute` event; `resolve_dispute`
   with `keep_existing`/`apply_new`/`merge`/`dead_letter`; `apply_new` atomic
   swap; `merge` with `merged_body` and `applied`; merge rules; text tokens.
9. **Limits/errors** as in `SYNC_API.md`.
10. **Deploy config**: Dockerfile/compose or systemd units (later); local run
    on `127.0.0.1`; production — reverse proxy + TLS on `polyx.home-ass.space`.
11. **Tests**: signature/canonicalization, idempotency, conflict/`dispute`,
    resolution outcomes, snapshots; golden vectors; integration against
    PostgreSQL/MinIO.
12. **Docs**: update `SYNC_API.md` if anything is refined; `SYNC.md`;
    `../tools/TOOLS.md` (local run); `CHANGELOG.md`; report.

### Acceptance criteria (first iteration)

- the service starts locally against PostgreSQL and MinIO;
- `POST /events` is idempotent: a repeat is `duplicate`, an identical is
  `duplicate`, a differing one is a conflict → stored with `disputable = true`,
  the server writes a `dispute` event signed with the server key;
- `GET /events?since&limit` returns events in `global_seq` order, cursor
  `next`;
- `GET /meta` returns the server public key; the signature of a `dispute`
  event verifies;
- `GET /health` answers `ok` (with PostgreSQL and MinIO checks);
- `PUT/GET /media/<sha256>` round-trips through MinIO (`artel/<id>/<sha256>`);
- tests and golden vectors pass; `go vet`/`go test` clean.

## What not to do

- no LWW, no CRDT;
- do not rewrite source rows or the body of an accepted event;
- no JSON canonicalization — sign the fixed string and `sha256(body)` of the
  raw body;
- do not reject by role — the projection checks; the server rejects by
  signature;
- do not recompute `merged_body`; do not recompute anything the resolution
  author computed;
- do not store `users.roles`; derive roles/grants from the journal;
- do not expose PostgreSQL/MinIO; only 443 through the proxy (in production);
- no separate media signature; no extension in the MinIO key;
- no `choose_conflict`; no real-time/WebSocket/presence in this task;
- do not edit the local app's `domain/` to accommodate the server; the app
  stays the local source of truth.

## Open questions to xyle before coding

- placement of the service: `go_den/` (agreed);
- Docker/compose now or later (containerization deferred; MD handles the
  stand);
- deployment on the Synology now or after the local pass (after the local
  pass);
- which test data/vectors to use (can take from `nightscribe`/`EXAMPLES.md`);
- dispute levels and the `dispute_all` grant in the grants model (later);
- whether `merge` on the server is ever needed beyond the correction-event
  path (the contract assumes the correction-event path).

## Reading order

1. [`_2IO.md`](_2IO.md) — the zone onboarding (rules, layout, journal model,
   projections, tools).
2. [`SYNC.md`](SYNC.md) — whitepaper, requirements, open decisions.
3. [`SYNC_API.md`](SYNC_API.md) — contract v1, schema, limits, errors.
4. [`JOURNOPS.md`](JOURNOPS.md) — types, flags, operations (`dispute` type 8,
   `resolve_dispute`).
5. [`ARTEL.md`](ARTEL.md) — philosophy (roles, transparency, no LWW/CRDT).
6. [`CONVENTIONS.md`](CONVENTIONS.md) — agreed boundaries.
7. [`ARCHITECTURE.md`](ARCHITECTURE.md) — the local implementation.
8. [`../tools/TOOLS.md`](../tools/TOOLS.md) — tooling, local run, reports.
9. [`../AGENTS.md`](../AGENTS.md) — rules and the working group.

## Protocol reminder

- one file per message, path and name at the start and at the end; counter
  «всего N»; whole file vs find/replace pairs by ~one edit per 400 lines;
- a mode recommendation at the end of every message (mandatory); «ок» means
  confirm and deliver;
- «отчёт» — a consolidated report: what changed, decisions, open questions, a
  `CHANGELOG.md` block with a date, a commit message in English;
- avoid intermediate solutions; ask when in doubt, do not «correct» deliberate
  design without asking.

## First message to xyle

Introduce yourself, state that you have read this immersion brief and the
authoritative texts, confirm the placement (`go_den/`) and the server origin
per artel, and propose the first concrete step (the skeleton and schema). Keep
it short; follow the protocol (mode recommendation at the end).