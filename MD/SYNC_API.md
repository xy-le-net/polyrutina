# Server synchronization API and schema (draft)

Status: draft. The whitepaper and requirements are in [`SYNC.md`](SYNC.md);
this document fixes the contract and the database schema, to be discussed
before implementation. Nothing here is final; changes go through the inbox.

## Conventions

- HTTP/JSON over TLS (`https://polyx.home-ass.space`); PostgreSQL + MinIO on
  the server side; the service is written in go/den (a stylistic spelling of
  Go; the slash reads as an italic l).
- Each artel is a separate database (or schema) on the server; `artel_id` is
  carried in the envelope and is implied by the connection/database for a
  given artel.
- Auth: `Authorization: Bearer <token>` on every endpoint except `register`
  and `recover`; the token is bound to a device; the device public key is
  registered at `register`.
- Timestamps are Unix seconds. Ids are opaque strings except `user_id`
  (integer, 0 = keeper) and `global_seq` (bigserial).

## Event envelope

```json
{
  "origin_key": "…",
  "origin_seq": 123,
  "type": 1,
  "flags": 0,
  "time": 1700000000,
  "body": { "action": "set_repeat", "routine": 34, "seconds": 86400, "until": null },
  "device_id": "…",
  "user_id": 0,
  "artel_id": "…",
  "version": 1,
  "signature": "base64(Ed25519)"
}
```

- The signature covers all fields above except `signature` and the
  server-assigned `global_seq`: `origin_key`, `origin_seq`, `type`, `flags`,
  `time`, `body`, `device_id`, `user_id`, `artel_id`, `version`.
- Canonical form for signing: keys sorted ascending, no whitespace, UTF-8;
  `body` is canonicalized the same way; the bytes are the concatenation of
  `key:value` pairs in sorted order (a canonical JSON serialization). The
  exact canonicalization is fixed in code and covered by tests.
- `global_seq` is assigned by the server on acceptance and returned; it is not
  part of the signature.

## Endpoints

### POST /auth/register

Request: `{"device_id": "…", "public_key": "base64(Ed25519 public key)"}`.
Response: `{"user_id": 0, "role": "keeper", "token": "…", "recovery_key": "…"}`.
- The first registered device becomes the keeper (`user_id = 0`, role
  `keeper`); the recovery key is returned once. Subsequent registrations get a
  regular `user_id` and a recovery key (the recovery key belongs to any user).
- The public key is stored with the device; the token is stored hashed.

### POST /auth/recover

Request: `{"recovery_key": "…", "device_id": "…", "public_key": "…"}`.
Response: `{"user_id": 0, "token": "…"}`.
- Issues a new token for the user and registers (or updates) the device's
  public key. The recovery key hash is stored on the server; the plaintext is
  never stored.

### POST /events

Request: `{"events": [<envelope>, …]}`.
Response:

```json
{
  "accepted": [{"origin_key": "…", "origin_seq": 123, "global_seq": 4711}],
  "duplicates": [{"origin_key": "…", "origin_seq": 122, "global_seq": 4700}],
  "rejected": [{"origin_key": "…", "origin_seq": 124, "reason": "bad_signature"}],
  "disputed": [{"origin_key": "…", "origin_seq": 125, "reason": "conflict", "global_seq": 4712}]
}
```

- Deduplication: `(origin_key, origin_seq)` unique; a repeat is returned in
  `duplicates` with its existing `global_seq`, no new row.
- Signature check: a bad signature is `rejected` (`bad_signature`), the event
  is not stored.
- Conflict: when an incoming event conflicts with an existing one, the
  incoming is muted and disputed (`disputed`, stored with `dispute` metadata,
  not applied) and the effective event receives the conflict reference (see
  “Disputable field” below). The source rows are not rewritten.
- Accepted events receive `global_seq`; the client marks the local rows
  synchronized and stores `global_seq`.

### GET /events?since=<global_seq>&limit=<N>

Response: `{"events": [<stored event with global_seq, envelope, dispute>], "next": <global_seq>}`.
- Returns events after `since` in `global_seq` order, up to `limit` (server
  default and cap). `next` is the cursor for the following request.
- `dispute` is null or an object (see below).

### GET /snapshots/latest

Response: `{"month": "2026-12", "covered_to_seq": 4711, "schema_version": 1, "checksum": "sha256:…", "payload": {…}}`.
- The latest snapshot for the artel; the client applies it and pulls the tail
  from `covered_to_seq + 1`. If the snapshot checksum or schema version does
  not match, the client falls back to the previous snapshot (or to full
  replay) and reports it.

### PUT /media/<hash> and GET /media/<hash>

- `PUT` uploads the binary body; `GET` returns it. The object is addressed by
  its SHA-256 hash; the MinIO key is `artel/<id>/<hash>`. No metadata table is
  required on the server (the event carries the hash and kind); a size/mime
  index is optional.

### GET /health

Returns `ok` (200) when the service and its dependencies respond.

## Disputable field (to resolve)

The requirement: a conflicting incoming event is muted and disputed, and the
effective event gets a `disputable` key referencing the incoming conflict
(list of keys).

Note: the signature covers `body`, so the server must not rewrite the body of
an accepted event — the signature would stop matching. Options:

- **envelope field `disputable`** — a non-signed field appended by the server
  to the stored event and delivered alongside: `{"conflicts": [{"origin_key":
  "…", "origin_seq": 123}]}`; the body and signature stay intact. (preferred)
- a separate `dispute` object in the stored row and in the pull response
  (same effect, not in the envelope).

This document prefers the envelope field `disputable` (non-signed, server
appended); the exact shape is open until the UI side confirms what it wants to
show.

## Schema (one database/schema per artel)

```sql
-- users: one row per participant; user_id 0 is the keeper
users(
  user_id      bigint primary key,
  role         text not null,              -- keeper | master | journeyman | apprentice
  token_hash   text,
  recovery_key_hash text,
  created_at   bigint not null,
  last_seen    bigint
);

-- devices: one row per device; the public key is registered at /auth/register
devices(
  device_id    text primary key,
  public_key   bytea not null,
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

-- append-only event log; global_seq is the server order
events(
  global_seq   bigserial primary key,
  origin_key   text not null,
  origin_seq   bigint not null,
  type         int not null,
  flags        int not null default 0,
  time         bigint not null,
  body         jsonb not null,
  device_id    text not null references devices(device_id),
  user_id      bigint not null references users(user_id),
  version      int not null,
  signature    bytea not null,
  dispute      jsonb,                       -- null or {"conflicts": [...]}
  received_at  bigint not null,
  unique (origin_key, origin_seq)
);
create index events_received_idx on events (received_at);
create index events_user_idx on events (user_id, global_seq);
create index events_type_idx on events (type, global_seq);

-- snapshots: full projections per month; covered_to_seq is the last event applied
snapshots(
  month        text not null,               -- 'YYYY-MM'
  covered_to_seq bigint not null,
  schema_version int not null,
  checksum     text not null,
  payload      jsonb not null,
  created_at   bigint not null,
  primary key (month)
);

-- optional evolution: month blocks of raw events (archivist cold storage)
event_blocks(
  month        text primary key,
  from_seq     bigint not null,
  to_seq       bigint not null,
  blob         bytea not null,              -- compressed events
  created_at   bigint not null
);
```

- The events table starts with all rows; `event_blocks` is an evolution, not an
  initial requirement.
- A conflict is stored on the incoming event in `dispute` and reported on the
  effective event via the envelope `disputable` (above).
- `users.role` is for reference; the authoritative role timeline is the
  journal's `set_role` events, applied by the projection.

## Notes and open questions

- canonicalization for signing: exact serialization (sorted keys, no spaces)
  to be fixed in code and tests;
- the shape of `disputable` (list of conflict keys; reason or not);
- the `N` threshold for snapshots (default 0);
- whether the server stores `users.role` at all (the journal is the source) or
  keeps it for reference only;
- one keeper or several; manual assignment of a new keeper through server
  access;
- media metadata table is optional (events carry the hash and kind).
