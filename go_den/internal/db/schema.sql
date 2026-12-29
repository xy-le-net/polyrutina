-- Schema of one artel database (contract v1).
-- Apply on an empty database; pre-release compatibility is dropped, so
-- there are no migration steps.

-- Server lineage of this artel database: one row holds the server
-- origin_key and the transactional seq counter for server-authored events
-- (disputes, resolutions).
create table if not exists server_origin (
  id          smallint primary key default 1 check (id = 1),
  origin_key  text not null,
  next_seq    bigint not null default 1,
  created_at  bigint not null
);

-- Participants; user_id 0 is the keeper. Roles and grants are derived from
-- the journal (set_roles/set_grants events), not stored here.
create table if not exists users (
  user_id     bigint primary key,
  created_at  bigint not null,
  last_seen   bigint
);

-- Devices; the public key is registered at /auth/register.
create table if not exists devices (
  device_id   text primary key,
  public_key  bytea not null,
  token_hash  text,
  created_at  bigint not null,
  last_seen   bigint
);

-- Many-to-many device <-> user: a device may act for several users.
create table if not exists device_users (
  device_id   text not null references devices(device_id),
  user_id     bigint not null references users(user_id),
  added_at    bigint not null,
  primary key (device_id, user_id)
);

-- Recovery keys: belong to a user; only the hash is stored.
create table if not exists recovery_keys (
  hash        text primary key,
  user_id     bigint not null references users(user_id),
  validity    boolean not null default true,
  last_use    bigint,
  created_at  bigint not null
);

-- Server signing keys (Ed25519); /meta returns the public keys; dispute
-- events carry server_key_id.
create table if not exists server_keys (
  key_id      text primary key,
  public_key  bytea not null,
  created_at  bigint not null,
  retired_at  bigint
);

-- Append-only event log; global_seq is the server order.
create table if not exists events (
  global_seq    bigserial primary key,
  origin_key    text not null,
  origin_seq    bigint not null,
  type          int not null,
  flags         int not null default 0,
  time          bigint not null,
  body          text not null,
  device_id     text references devices(device_id),
  user_id       bigint references users(user_id),
  version       int not null,
  signature     bytea not null,
  server_key_id text references server_keys(key_id),
  disputable    boolean not null default false,
  received_at   bigint not null
);

-- A row is applied if and only if disputable = false; muted rows may repeat
-- the (origin_key, origin_seq) pair as conflict history.
create unique index if not exists events_applied_key
  on events (origin_key, origin_seq)
  where disputable = false;

create index if not exists events_received_idx on events (received_at);
create index if not exists events_type_idx on events (type, global_seq);
create index if not exists events_user_idx on events (user_id, global_seq);

-- Snapshots: full projections per month; covered_to_seq is the last event
-- applied. One row per artel-month (month is the primary key).
create table if not exists snapshots (
  month          text primary key,
  covered_to_seq bigint not null,
  schema_version int not null,
  checksum       text not null,
  payload        jsonb not null,
  created_at     bigint not null
);

-- Evolution: month blocks of raw events (archivist cold storage); not
-- populated initially.
create table if not exists event_blocks (
  month      text primary key,
  from_seq   bigint not null,
  to_seq     bigint not null,
  blob       bytea not null,
  created_at bigint not null
);