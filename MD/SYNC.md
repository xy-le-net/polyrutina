# Server synchronization (draft)

Status: draft. This is the whitepaper and the requirements for server
synchronization, not a final specification; the contract and the database
schema live in [`SYNC_API.md`](SYNC_API.md) (draft; to be rewritten to the
decisions below). The artel philosophy is in [`ARTEL.md`](ARTEL.md); agreed
boundaries in [`CONVENTIONS.md`](CONVENTIONS.md); the current local
implementation in [`ARCHITECTURE.md`](ARCHITECTURE.md); the journal operations
in [`JOURNOPS.md`](JOURNOPS.md); tooling in
[`../tools/TOOLS.md`](../tools/TOOLS.md).

## Purpose and boundaries

Polyrutina is local-first; the journal remains the local source of truth for a
device. Server synchronization adds a shared stream: the server is the source
of truth for the shared journal, orders the events, and stores media. It is
not a replacement for the local journal and does not require constant
connectivity.

Out of scope for this stage: real-time collaboration (the next stage after
synchronization), LWW, CRDT, presence, WebSocket fan-out, collaborative
editing. The manual ZIP archive remains the exchange and merge mode until
synchronization is deployed.

## Model

- **The server is the source of truth** for the shared journal. It keeps an
  append-only event log. Each event keeps its immutable `origin_key.seq`
  identity and receives a server-assigned global sequence (`global_seq`).
- **Event identity and sync mark.** `origin_key.seq` identifies the event in
  its database lineage; `global_seq` identifies it in the shared stream. A
  client marks a local event synchronized by the presence of `global_seq`; the
  server returns the pairs `global_key.seq`/`origin_key.seq` on `POST /events`,
  and the client stores `global_seq` as the sync mark and the global key.
- **Push and pull.** A client pushes its local events; the server assigns
  `global_seq` and stores them. A client pulls events after a cursor
  (`since global_seq`). The full journal is never pushed down in one go.
- **Order.** The server assigns a monotonic `global_seq`; clients apply events
  in server order. There is no LWW and no CRDT: conflicting facts stay in the
  journal. When an incoming event conflicts with an existing one (same
  `origin_key`/`origin_seq`, different hash or signature), the incoming event
  is **muted and disputed**: stored with `global_seq` and `disputable = true`,
  not applied. The server writes a `dispute` event (type 8, `action:
  disputable`) signed with the server key, with `target` and `conflict` (both
  `origin_key`, `origin_seq`, `global_id`) and an optional `reason`. The keeper
  resolves it (`resolve_dispute`: `keep_existing` or `dead_letter`). The source
  rows are not rewritten. Domain divergences (role, target) are muted and
  disputed at the projection level.
- **Idempotency.** The server deduplicates by `(origin_key, origin_seq)`; a
  repeated delivery does not create a second row; identical is `duplicate`,
  different hash/signature is a conflict.
- **Deletion** is an event (a tombstone), not a `DELETE`.
- **Media** lives in MinIO; events refer to a content hash; the bucket is
  shared with the prefix `artel/<id>/<hash>`. The server does not store media
  in the database; no separate media signature (the hash is in the signed
  event).

## Signatures and roles

- **Device key.** Each device has an Ed25519 key pair; the private key is in
  OS-protected storage (like the origin: Android Keystore, Windows Credential
  Manager), the public key is registered on the server at `register`. A user
  may have several devices; a device may act for several users (many-to-many
  `device_users`). The role belongs to the user.
- **Envelope signature.** A fixed string v1 is signed: `v1` plus the fields in
  a fixed order separated by `\n`; variable fields (`origin_key`, `device_id`,
  `artel_id`) are prefixed with their byte length (`<bytes>:<value>`); numbers
  are decimal; the last part is `sha256(body)` hex. Ed25519, base64url without
  padding. `global_seq` and `signature` are not part of the signed string.
  `body` is a JSON string equal byte-for-byte to the local `body`; the server
  stores `body` as text (no canonicalization). The server verifies the
  signature, assigns `global_seq`, and returns it; the signature is kept and
  may be re-checked on pull.
- **Server key.** Ed25519; `GET /meta` returns the public keys; `dispute`
  events carry `server_key_id`; rotation adds a new key and retires the old
  one.
- **Roles and grants.** Role changes are signed journal events (`set_roles`,
  `set_grants`, `actor`); the projection applies them over time and keeps the
  roles by cursor, so it can tell the rights at the moment of an event.
  `roles` is a container of named sets; each set carries `grants` (atomic
  rights plus grouped sets). The keeper (`user_id = 0`) is one and may delegate
  grants; `users.roles` on the server is for reference, the journal is the
  source of truth. If the keeper is lost, the assignment is manual through
  server access. The recovery key belongs to any user; it is for regaining
  access, not for signing events; the first registered device becomes the
  keeper.
- **Server rejects by signature, not by role.** An unauthorized action (wrong
  role or someone else's target) is muted and disputed: not applied, recorded
  as a `disputable` diagnostic with the reason.

## Archivist and herald

The server has two roles (two modules of one binary, or two processes — open):

- **archivist** — append-only history from birth: raw events, the source of
  truth. Starts with all rows in `events`; month blocks (`event_blocks`) are
  an evolution, not an initial requirement: the hot tail stays in `events`
  with indexes, older months are packed into compressed blocks and unpacked on
  demand. Nothing is lost; older months are simply compressed.
- **herald** — operational projections and snapshots for fast access. It
  consumes accepted events in `global_seq` order, keeps full projections, and
  writes periodic snapshots (`covered_to_seq`, `month`, `checksum`,
  `schema_version`). A client receives the latest snapshot plus the tail of
  events after `covered_to_seq`, then new events. Snapshot frequency: midnight
  UTC plus an event-count threshold `N` (default 0, i.e. off; the useful `N` is
  to be tuned in practice). Snapshots are per-artel. Projections on Go (go/den)
  with golden tests: the domain logic is duplicated, but golden vectors
  (fixed event sequences and expected state computed on Dart) catch
  divergence.

The client trusts the server as the source of truth: the snapshot is a cache,
not the source. Replay is a diagnostic path, not a routine one: if the
snapshot checksum or schema version does not match, the client falls back to
the last confirmed snapshot and replays the tail; in the normal mode it does
not replay.

## Multi-artel operation

- An artel is isolated: a separate database or schema on the server, a separate
  local file/DB on the client; `artel_id` is in the event envelope.
- Settings are per-artel and per-user.
- Media is in a shared bucket with the `artel/<id>/<hash>` prefix.
- A participant or device may belong to several artels; switching is a client
  concern; isolation is enforced on the server.

## Infrastructure

The server runs on the Synology `noch-server` (LAN `192.168.88.239`), reachable
as `polyx.home-ass.space`; Cloudflare proxying is off for this name (DNS only),
so TLS and port 443 are on the Synology side. Components: PostgreSQL, MinIO,
the Go service — written in **go/den** (a stylistic spelling of Go; the slash
reads as an italic l), Container Manager (Docker) or systemd, a reverse proxy
with a Let's Encrypt certificate for `polyx.home-ass.space`, and a health check.
PostgreSQL and MinIO are not exposed; only 443 is public. Backups: `pg_dump` on
a schedule plus a mirror of the MinIO directory; a restore check is done once.

## API and limits

The contract and schema are in [`SYNC_API.md`](SYNC_API.md). Key limits:
`POST /events` ≤1000 events or 10 MB; `GET /events` limit default 500, max
5000; media ≤200 MB; `PUT/GET /media/<sha256>`. Endpoints: `POST /auth/register`,
`POST /auth/recover`, `POST /events`, `GET /events?since&limit`,
`GET /snapshots/latest`, `PUT/GET /media/<hash>`, `GET /health`, `GET /meta`.
Errors: `bad_signature`, `malformed`, `unauthorized`, `too_large`,
`unsupported_version`; HTTP 400/401/413/415/500; body
`{"error":{"code","message"}}`. Client model: pull snapshot → cursor
`covered_to_seq` → tail; push pending → `global_seq` → mark; local unsent
events applied optimistically; after `global_seq` — order reconciliation.

## Requirements on the owner side

The server is set up by us; the requirements are: the Synology with Container
Manager (or a VM), SSH for debugging (optional), the DNS name
`polyx.home-ass.space` (A record, DNS only), port 443 forwarded, disk space
for the database and media, and a backup schedule. The first registered device
becomes the keeper; the recovery key is shown once in the app for the user to
store.

## Open decisions

- `N` (the snapshot threshold; default 0);
- the exact shape of the `dispute` body and whether `reason` is mandatory
  (optional now);
- one keeper or several (one now); how a new keeper is assigned if the first
  is lost beyond manual server access;
- whether the archivist moves to month blocks now or later (start with all
  rows);
- contract and schema: [`SYNC_API.md`](SYNC_API.md) — to be rewritten to the
  decisions above.