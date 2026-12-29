-- Schema for the sync server: one database (or schema) per artel.
-- Contract v1: no users.roles (roles are derived from the journal);
-- events.body is the JSON string as received (no canonicalization);
-- uniqueness of (origin_key, origin_seq) applies to applied rows only.

-- users: one row per participant; user_id 0 is the keeper. Roles are
-- derived from journal events (set_roles/set_grants), not stored here.
CREATE TABLE IF NOT EXISTS users (
    user_id    BIGINT PRIMARY KEY,
    created_at BIGINT NOT NULL,
    last_seen  BIGINT
);

-- devices: one row per device; the public key is registered at /auth/register.
CREATE TABLE IF NOT EXISTS devices (
    device_id  TEXT PRIMARY KEY,
    public_key BYTEA NOT NULL,
    token_hash TEXT,
    created_at BIGINT NOT NULL,
    last_seen  BIGINT
);

-- many-to-many device <-> user (a device may act for several users).
CREATE TABLE IF NOT EXISTS device_users (
    device_id TEXT NOT NULL REFERENCES devices(device_id),
    user_id   BIGINT NOT NULL REFERENCES users(user_id),
    added_at  BIGINT NOT NULL,
    PRIMARY KEY (device_id, user_id)
);

-- recovery keys: belongs to any user; the hash is stored, never the plaintext.
CREATE TABLE IF NOT EXISTS recovery_keys (
    hash       TEXT PRIMARY KEY,
    user_id    BIGINT NOT NULL REFERENCES users(user_id),
    validity   BOOLEAN NOT NULL DEFAULT TRUE,
    last_use   BIGINT,
    created_at BIGINT NOT NULL
);

-- server keys: Ed25519; /meta returns them; dispute events carry server_key_id.
CREATE TABLE IF NOT EXISTS server_keys (
    key_id     TEXT PRIMARY KEY,
    public_key BYTEA NOT NULL,
    created_at BIGINT NOT NULL,
    retired_at BIGINT
);

-- append-only event log; global_seq is the server order.
-- device_id/user_id are null for server-authored events (server_key_id set).
CREATE TABLE IF NOT EXISTS events (
    global_seq    BIGSERIAL PRIMARY KEY,
    origin_key    TEXT NOT NULL,
    origin_seq    BIGINT NOT NULL,
    type          INT NOT NULL,
    flags         INT NOT NULL DEFAULT 0,
    time          BIGINT NOT NULL,
    body          TEXT NOT NULL,
    device_id     TEXT REFERENCES devices(device_id),
    user_id       BIGINT REFERENCES users(user_id),
    version       INT NOT NULL,
    signature     BYTEA NOT NULL,
    server_key_id TEXT REFERENCES server_keys(key_id),
    disputable    BOOLEAN NOT NULL DEFAULT FALSE,
    received_at   BIGINT NOT NULL
);

-- Uniqueness of (origin_key, origin_seq) holds for applied rows only;
-- muted rows may repeat the pair as conflict history.
CREATE UNIQUE INDEX IF NOT EXISTS events_applied_key
    ON events (origin_key, origin_seq) WHERE disputable = FALSE;

CREATE INDEX IF NOT EXISTS events_received_idx ON events (received_at);
CREATE INDEX IF NOT EXISTS events_type_idx ON events (type, global_seq);
CREATE INDEX IF NOT EXISTS events_user_idx ON events (user_id, global_seq);

-- snapshots: full projections per month; covered_to_seq is the last event applied.
CREATE TABLE IF NOT EXISTS snapshots (
    month          TEXT NOT NULL,
    covered_to_seq BIGINT NOT NULL,
    schema_version INT NOT NULL,
    checksum       TEXT NOT NULL,
    payload        JSONB NOT NULL,
    created_at     BIGINT NOT NULL,
    PRIMARY KEY (month)
);

-- evolution: month blocks of raw events (archivist cold storage);
-- not an initial requirement.
CREATE TABLE IF NOT EXISTS event_blocks (
    month      TEXT PRIMARY KEY,
    from_seq   BIGINT NOT NULL,
    to_seq     BIGINT NOT NULL,
    blob       BYTEA NOT NULL,
    created_at BIGINT NOT NULL
);

-- server origin: the artel database's own origin key and transactional seq
-- counter for server-authored events (disputes).
CREATE TABLE IF NOT EXISTS server_origin (
    origin_key TEXT PRIMARY KEY,
    next_seq   BIGINT NOT NULL DEFAULT 0
);