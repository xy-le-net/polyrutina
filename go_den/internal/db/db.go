// Package db opens the artel PostgreSQL database and applies the schema.
package db

import (
	"context"
	_ "embed"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

//go:embed schema.sql
var schemaSQL string

// DB is a thin wrapper over a pgx connection pool.
type DB struct {
	pool *pgxpool.Pool
}

// Open connects to PostgreSQL at dsn, pings it, and applies the schema
// (idempotently).
func Open(ctx context.Context, dsn string) (*DB, error) {
	cfg, err := pgxpool.ParseConfig(dsn)
	if err != nil {
		return nil, fmt.Errorf("db: parse dsn: %w", err)
	}
	cfg.MaxConns = 10
	cfg.MinConns = 1
	cfg.HealthCheckPeriod = 30 * time.Second

	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return nil, fmt.Errorf("db: connect: %w", err)
	}
	if err := pool.Ping(ctx); err != nil {
		pool.Close()
		return nil, fmt.Errorf("db: ping: %w", err)
	}
	if _, err := pool.Exec(ctx, schemaSQL); err != nil {
		pool.Close()
		return nil, fmt.Errorf("db: apply schema: %w", err)
	}
	return &DB{pool: pool}, nil
}

// Pool returns the underlying connection pool.
func (d *DB) Pool() *pgxpool.Pool { return d.pool }

// Close closes the pool.
func (d *DB) Close() {
	if d != nil && d.pool != nil {
		d.pool.Close()
	}
}

// Health reports whether the database responds.
func (d *DB) Health(ctx context.Context) error { return d.pool.Ping(ctx) }

// EnsureServerOrigin returns the artel database's own server origin key.
// When no origin exists yet, gen is called to create one; with a nil gen
// a missing origin is an error.
func (d *DB) EnsureServerOrigin(ctx context.Context, gen func() (string, error)) (string, error) {
	var key string
	err := d.pool.QueryRow(ctx, `select origin_key from server_origin limit 1`).Scan(&key)
	if err == nil {
		return key, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return "", fmt.Errorf("db: server origin: %w", err)
	}
	if gen == nil {
		return "", errors.New("db: server origin is not initialized")
	}
	key, err = gen()
	if err != nil {
		return "", err
	}
	if _, err := d.pool.Exec(ctx,
		`insert into server_origin (origin_key, next_seq) values ($1, 0)`, key); err != nil {
		return "", fmt.Errorf("db: insert server origin: %w", err)
	}
	return key, nil
}

// NextServerSeq allocates the next server seq for originKey inside tx.
func (d *DB) NextServerSeq(ctx context.Context, tx pgx.Tx, originKey string) (int64, error) {
	var seq int64
	err := tx.QueryRow(ctx,
		`update server_origin set next_seq = next_seq + 1
		  where origin_key = $1 returning next_seq`, originKey).Scan(&seq)
	if err != nil {
		return 0, fmt.Errorf("db: next server seq: %w", err)
	}
	return seq, nil
}