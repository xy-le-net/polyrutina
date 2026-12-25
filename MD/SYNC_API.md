# Server synchronization API and schema (contract v1)

Status: contract v1, aligned with the decisions taken in [`SYNC.md`](SYNC.md).
Changes go through the inbox. The service is written in go/den under
`go_den/` (a stylistic spelling of Go; the slash reads as an italic l).

## Conventions

- HTTP/JSON over TLS (`https://polyx.home-ass.space`); PostgreSQL + MinIO on
  the server side.
- Each artel is a separate database (or schema) on the server; `artel_id` is
  in the envelope and matches the database. Each artel database has its own
  server `origin_key` and its own transactional `seq` counter for
  server-authored events.
- Auth: `Authorization: Bearer <token>` on every endpoint except `register`
  and `recover`; the token is bound to a device; the device public key is
  registered at `register`. Token per artel.
- Timestamps are Unix seconds. `user_id` is an integer, `0` = keeper.
  `global_seq` is a bigserial. `origin_seq` is an integer.
- `disputable` is the single switch that decides whether a row is applied: a
  projection applies a row if and only if `disputable = false`. Rows are never
  rewritten; the flag changes only through a `resolve_dispute` record.

## Journal types

`JournalType`: trace 0, routine 1, timer 2, actor 3, bort 4, field 5,
template 6, import 7, dispute 8. `field` (was `fieldNode`) and `import` (was
`importResolution`) are renamed; `import` covers import and conflict
resolution; `dispute` is new (server sync conflicts).

## Event envelope

```json
{
  "origin_key": "…",
  "origin_seq": 123,
  "type": 1,
  "flags": 0,
  "time": 1700000000,
  "body": "{\"action\":\"set_repeat\",\"routine\":34,\"seconds\":86400,\"until\":null}",
  "device_id": "…",
  "user_id": 0,
  "artel_id": "…",
  "version": 1,
  "signature": "base64url(Ed25519)"
}
```

- `body` is a JSON **string** equal byte-for-byte to the local journal `body`
  (no re-serialization, no canonicalization). The server stores it as text.
- `signature` is Ed25519 over the fixed string v1 (below), base64url without
  padding.
- `global_seq` is assigned by the server on acceptance and returned; it is not
  part of the signed string.
- Server-authored events (`disputable`, `resolve_dispute`) are ordinary
  journal events: they carry the artel database's server `origin_key` and a
  server `seq` allocated in the same transaction, with `device_id` and
  `user_id` empty, signed with the server key, and `server_key_id` set.

### Signature string v1

Fields in this fixed order, separated by `\n`:

```
v1
<bytes>:<origin_key>
<origin_seq>
<type>
<flags>
<time>
<bytes>:<device_id>
<user_id>
<bytes>:<artel_id>
<version>
<sha256(body) hex>
```

- variable fields (`origin_key`, `device_id`, `artel_id`) are prefixed with
  their UTF-8 byte length and a colon; numbers are decimal; the last part is
  the hex SHA-256 of the `body` string bytes.
- `global_seq` and `signature` are not signed.
- server-authored events use the same string with `device_id` and `user_id`
  empty, signed with the server key; `server_key_id` is not part of the
  string.
- the exact serialization is fixed in code and covered by test vectors shared
  between Dart and Go.

## Conflict rule and dispute

- **Conflict:** an incoming event whose `(origin_key, origin_seq)` already
  exists among applied rows (`disputable = false`) with a different
  `sha256(body)` or a different `signature`. An identical event is a
  `duplicate` (no new row; returns the existing `global_seq`). Domain
  divergences (wrong role, someone else's target) are not server conflicts:
  they are muted and disputed at the projection level.
- **Incoming conflict:** stored with a `global_seq` and `disputable = true`;
  not applied. The source rows are not rewritten.
- **Dispute event:** the server writes a `dispute` event (type 8, `action:
  disputable`) signed with the server key:

```json
{
  "action": "disputable",
  "target":   {"origin_key": "…", "origin_seq": 123, "global_id": 4711},
  "conflict": {"origin_key": "…", "origin_seq": 123, "global_id": 4712},
  "reason": "same origin_key/seq, different hash"
}
```

  `target` is the effective (applied) event; `conflict` is the incoming muted
  event; `global_id` is `global_seq`. `reason` is optional.
- **Resolution:** the keeper, or a user with the `dispute_all` grant, writes a
  `dispute` event with `JournalFlag.correction` and `action:
  resolve_dispute`:

```json
{"action": "resolve_dispute", "resolution": "keep_existing", "target": {"origin_key": "…", "origin_seq": 123, "global_id": 4711}, "conflict": {"origin_key": "…", "origin_seq": 123, "global_id": 4712}, "reason": "…"}
```

  outcomes: `keep_existing`, `apply_new`, `merge`, `dead_letter`.
  `choose_conflict` is not introduced.
  - `keep_existing` — the effective event stands; the dispute is closed.
  - `apply_new` — in one transaction the `disputable` flag is cleared on the
    conflicting row and set on the previously effective row; the previously
    effective row stays in `events` untouched otherwise.
  - `merge` — the effective row's body is replaced in projection state by
    `merged_body`, carried in the resolution record; the conflicting row
    stays `disputable = true` and receives the `applied` mark in the same
    record. The row body in `events` is not rewritten.
  - `dead_letter` — the dispute stays visible and open for later review.
  - a later resolution of the same pair overrides an earlier one: a
    `dead_letter` may be revised to `keep_existing` or `apply_new`.
- **Merge body:** the author of the resolution (keeper or `dispute_all`)
  computes `merged_body` and writes it in the signed resolution event; the
  server verifies the signature and assigns `global_seq` but does not
  recompute the body; projections apply the ready body and do not recompute
  it. The original row in `events` is never rewritten; the effective body
  lives in projection state through the applied correction record. Limits
  apply (`POST /events` ≤ 1 MB); media never goes into the body.
- **Merge rules by field kind:** flags — bitwise `OR`, excluding
  `disputable`, `correction`, `nightscribe`; links (`field_parents`,
  `parents`, `children`) — union of sets; media — union deduplicated by
  `sha256`; checklists — matched by item identifier (text is a fallback key
  only for old records without an identifier); for a matched identifier with
  a different text the correction rule applies (`<<corrected>>` on the old
  text, `<<correction>>` on the new), both kept, `done` taken from the later
  event by `(time, seq)`; new items appended in event order; deletions follow
  the common `(time, seq)` order and are not privileged; names — the later
  value, an empty name does not overwrite a non-empty one; schedule and
  repeat fields — the later event by `(time, seq)`, an absent field does not
  overwrite unless explicitly `null`; timer blocks — later state by
  `(time, seq)`, `timeEdited` by union; geo — union by coordinate pair within
  tolerance; slot and trace kind — the later event, and the losing kind's
  body is kept as a separate trace of the same slot with `<<corrected>>` and
  a link to the original; unknown fields are carried from the later body
  unchanged.
- **Text marks:** `<<correction>>` and `<<corrected>>` are stable tokens in
  the body; the display label is localized from the dictionary.
- **Applied mark:** in a `merge` resolution the body carries
  `applied: {"by": user_id, "at": time, "method": "merge", "resolution":
  global_seq}`; `by` is the resolution author, `at` the event time, `method`
  the outcome, `resolution` the `global_seq` of the resolution record. The
  projection keeps the mark in state; the `events` row is not rewritten.
- **Server origin:** the artel database owns a server `origin_key` and a
  transactional `seq` counter; uniqueness of `(origin_key, origin_seq)` holds
  for server events too.
- **Uniqueness:** `UNIQUE (origin_key, origin_seq) WHERE disputable = false`;
  muted rows may repeat the pair; deduplication and conflict detection are
  done against the applied row; several muted rows per pair are allowed as
  conflict history. The `apply_new` swap changes both flags in one
  transaction so the partial index never sees two applied rows with one pair.

## Roles and grants

- The role belongs to the user. `roles` is a container of named sets; each
  set carries `grants` (atomic rights plus grouped sets), e.g.:

```json
{"roles": [{"name": "journeyman", "grants": ["routine.edit", "work"]}]}
```

- Role/grants changes are signed `actor` events: `set_roles`, `set_grants`;
  the keeper writes them; the projection applies them over time and keeps the
  roles by cursor. Roles and grants are derived from the journal and held in
  the operational layer; the journal is the source of truth. A scheduled
  re-read happens at compaction (midnight by default, and by `N` new rows)
  and on cursor or snapshot mismatch. `users.roles` is removed from the
  schema.
- Functional grant sets (master, storekeeper, inspector, technician) are
  grouped sets for assignment convenience and are distinct from the artel
  roles (`keeper`, `master`, `journeyman`, `apprentice`), which are a measure
  of participation and trust.
- The keeper (`user_id = 0`) is one; the keeper may delegate grants; if the
  keeper is lost, the assignment is manual through server access. The recovery
  key belongs to any user (not only the keeper); it is for regaining access,
  not for signing events. The `dispute_all` grant allows resolving disputes
  (levels of disputes are to be introduced later).
- The server rejects by signature, not by role. An unauthorized action (wrong
  role or target) is muted and disputed at the projection level (do mute &
  dispute).

## Server key

- Ed25519; one key pair for the service. `GET /meta` returns the public keys
  with their `key_id`; `dispute` events carry `server_key_id`; rotation adds a
  new key and marks the old one `retired_at`.
- The server rejects by signature, not by role.

## Endpoints

### POST /auth/register

Request: `{"device_id": "…", "public_key": "base64url(Ed25519)"}`.
Without a token: creates a user; the first registered device becomes the
keeper (`user_id = 0`); response: `{"user_id": 0, "token": "…",
"recovery_key": "…"}`. With a token: adds the device to the token's user.
The recovery key belongs to any user and is returned once; the server stores
its hash only.

### POST /auth/recover

Request: `{"recovery_key": "…", "device_id": "…", "public_key": "…"}`.
Response: `{"user_id": 0, "token": "…"}`. Issues a new token for the user and
registers (or updates) the device's public key. The recovery key hash is
stored; the plaintext is never stored.

### POST /events

Request: `{"events": [<envelope>, …]}`; ≤512 events or 1 MB per request,
whichever comes first.

Response:

```json
{
  "accepted":   [{"origin_key": "…", "origin_seq": 123, "global_seq": 4711}],
  "duplicates": [{"origin_key": "…", "origin_seq": 122, "global_seq": 4700}],
  "rejected":   [{"origin_key": "…", "origin_seq": 124, "reason": "bad_signature"}],
  "disputed":   [{"origin_key": "…", "origin_seq": 125, "reason": "conflict", "global_seq": 4712}]
}
```

- Deduplication: `(origin_key, origin_seq)` unique among applied rows; a
  repeat is a `duplicate` with its existing `global_seq`, no new row.
- Signature check: a bad signature is `rejected` (`bad_signature`), not
  stored.
- Conflict: the incoming event is muted and disputed (`disputed`, stored with
  `global_seq` and `disputable = true`, not applied); the server writes the
  `dispute` event.
- Accepted events receive `global_seq`; the client marks the local rows
  synchronized and stores `global_seq`.

### GET /events?since=<global_seq>&limit=<N>

Response: `{"events": [<stored event: envelope + global_seq + disputable>],
"next": <global_seq>}`.
Events after `since` in `global_seq` order, up to `limit` (default 256, max
1024); `next` is the cursor for the following request. `disputable` is a
boolean on the stored event (true for a muted conflict).

### GET /snapshots/latest

Response: `{"month": "2026-12", "covered_to_seq": 4711, "schema_version": 1,
"checksum": "sha256:…", "payload": {…}}`.
The latest snapshot for the artel; the client applies it and pulls the tail
from `covered_to_seq + 1`. If the checksum or schema version does not match,
the client falls back to the previous snapshot (or full replay) and reports
it. Snapshot frequency: midnight UTC plus an event-count threshold `N`
(default 0, off); per-artel.

### GET /meta

Response: `{"keys": [{"key_id": "…", "public_key": "base64url(Ed25519)"}]}` —
the server's public keys (for verifying `dispute` events).

### PUT /media/<sha256> and GET /media/<sha256>

`PUT` uploads the binary body (≤64 MB); `GET` returns it. The object is
addressed by its SHA-256 hash; the MinIO key is `artel/<id>/<sha256>`. No
extension in the key. Full deduplication within the artel: one object per
hash; `kind`, original name, and slot are metadata in the event. No separate
media signature: the hash is in the signed event.

### GET /health

Returns `ok` (200) when the service and its dependencies respond.

## Schema (one database/schema per artel)

```sql
-- users: one row per participant; user_id 0 is the keeper; roles are derived
-- from the journal and are not stored here
users(
  user_id      bigint primary key,
  created_at   bigint not null,
  last_seen    bigint
);

-- devices: one row per device; the public key is registered at /auth/register
devices(
  device_id    text primary key,
  public_key   bytea not null,
  token_hash   text,                       -- token per device (per artel)
  created_at   bigint not null,
  last_seen    bigint
);

-- many-to-many device <-> user (a device may act for several users)
device_users(
  device_id    text not null references devices(device_id),
  user_id      bigint not null references users(user_id),
  added_at     bigint not null,
  primary key (device_id, user_id)
);

-- recovery keys: belongs to any user; the hash is stored, the plaintext is not
recovery_keys(
  hash         text primary key,
  user_id      bigint not null references users(user_id),
  validity     boolean not null default true,
  last_use     bigint,
  created_at   bigint not null
);

-- server keys: Ed25519; /meta returns them; dispute events carry server_key_id
server_keys(
  key_id       text primary key,
  public_key   bytea not null,
  created_at   bigint not null,
  retired_at   bigint
);

-- append-only event log; global_seq is the server order
events(
  global_seq    bigserial primary key,
  origin_key    text not null,
  origin_seq    bigint not null,
  type          int not null,
  flags         int not null default 0,
  time          bigint not null,
  body          text not null,             -- the JSON string as received; no canonicalization
  device_id     text references devices(device_id),  -- null for server-authored events
  user_id       bigint references users(user_id),    -- null for server-authored events
  version       int not null,
  signature     bytea not null,            -- Ed25519; device key or server key
  server_key_id text references server_keys(key_id), -- set for server-authored events
  disputable    boolean not null default false,      -- true for a muted incoming conflict
  received_at   bigint not null
);
create unique index events_applied_key on events (origin_key, origin_seq)
  where disputable = false;
create index events_received_idx on events (received_at);
create index events_type_idx on events (type, global_seq);
create index events_user_idx on events (user_id, global_seq);

-- snapshots: full projections per month; covered_to_seq is the last event applied
snapshots(
  month         text not null,             -- 'YYYY-MM'
  covered_to_seq bigint not null,
  schema_version int not null,
  checksum      text not null,
  payload       jsonb not null,
  created_at    bigint not null,
  primary key (month)
);

-- evolution: month blocks of raw events (archivist cold storage); not an initial requirement
event_blocks(
  month         text primary key,
  from_seq      bigint not null,
  to_seq        bigint not null,
  blob          bytea not null,
  created_at    bigint not null
);
```

- The events table starts with all rows; `event_blocks` is an evolution.
- `disputable = true` marks the muted incoming conflict; the `dispute` event
  (type 8) references `target` and `conflict`. The dispute state is derived
  from the events and is not a separate table.
- A server-authored event has `device_id`/`user_id` null and `server_key_id`
  set; its signature is verified against `server_keys`.
- Roles and grants are derived from the journal's `set_roles`/`set_grants`
  events; `users.roles` is removed.

## Errors and limits

- errors: `bad_signature`, `malformed`, `unauthorized`, `too_large`,
  `unsupported_version`; HTTP 400/401/413/415/500; body
  `{"error":{"code","message"}}`.
- limits: `POST /events` ≤512 events or 1 MB, whichever comes first;
  `GET /events` limit default 256, max 1024; media ≤64 MB; server request
  timeout is short.

## Client model

- pull: snapshot → cursor `covered_to_seq` → tail; then new events by cursor.
- push: pending → `global_seq` → mark; local unsent events applied
  optimistically; after `global_seq` — order reconciliation.
- the client trusts the server as the source of truth; the snapshot is a cache,
  not the source. Replay is a diagnostic path: if the checksum or schema
  version does not match, fall back to the previous snapshot or full replay.
- `dispute` events are applied by the projection (showing the dispute and the
  counters); `resolve_dispute` with `keep_existing`, `apply_new`, `merge`, or
  `dead_letter` closes or marks it; `disputable` is the single switch of
  application; DLO shows the muted row and after closure, with separate
  counters for unresolved and closed.
- media: full deduplication; locally and in archives `media/<sha256>.<ext>`;
  on the server `artel/<id>/<sha256>`; `kind`, name, and slot are metadata.

## Open questions

- merge rules for fields beyond the listed ones;
- dispute levels and the `dispute_all` grant in the grants model;
- whether `merge` on the server is ever needed beyond the correction-event
  path (the contract assumes the correction-event path).
