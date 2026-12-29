// Package db owns the PostgreSQL connection of one artel database: the
// pgxpool, the schema application, and the server origin sequence.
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

// DB wraps the artel database pool.
type DB struct {
	pool *pgxpool.Pool
}

// Open connects to the artel database, verifies the connection, and applies
// the schema (idempotent: all statements use IF NOT EXISTS).
func Open(ctx context.Context, dsn string) (*DB, error) {
	cfg, err := pgxpool.ParseConfig(dsn)
	if err != nil {
		return nil, fmt.Errorf("db: parse dsn: %w", err)
	}
	// A sane pool default: the server is a single process serving one artel.
	cfg.MaxConns = 10
	cfg.MinConns = 1
	cfg.MaxConnLifetime = 30 * time.Minute
	cfg.MaxConnIdleTime = 5 * time.Minute

	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return nil, fmt.Errorf("db: connect: %w", err)
	}
	if err := pool.Ping(ctx); err != nil {
		pool.Close()
		return nil, fmt.Errorf("db: ping: %w", err)
	}
	d := &DB{pool: pool}
	if err := d.applySchema(ctx); err != nil {
		pool.Close()
		return nil, err
	}
	return d, nil
}

// Close releases the pool.
func (d *DB) Close() {
	if d != nil && d.pool != nil {
		d.pool.Close()
	}
}

// Pool exposes the underlying pool for repositories.
func (d *DB) Pool() *pgxpool.Pool { return d.pool }

func (d *DB) applySchema(ctx context.Context) error {
	if _, err := d.pool.Exec(ctx, schemaSQL); err != nil {
		return fmt.Errorf("db: apply schema: %w", err)
	}
	return nil
}

// EnsureServerOrigin reads the artel's server origin, creating it on first
// start with a fresh random origin_key and next_seq = 1.
func (d *DB) EnsureServerOrigin(ctx context.Context, newOriginKey func() (string, error)) (string, error) {
	var originKey string
	err := d.pool.QueryRow(ctx,
		`select origin_key from server_origin where id = 1`,
	).Scan(&originKey)
	if err == nil {
		return originKey, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return "", fmt.Errorf("db: read server origin: %w", err)
	}
	if newOriginKey == nil {
		return "", errors.New("db: server origin missing and no generator given")
	}
	key, err := newOriginKey()
	if err != nil {
		return "", fmt.Errorf("db: generate server origin: %w", err)
	}
	_, err = d.pool.Exec(ctx,
		`insert into server_origin (id, origin_key, next_seq, created_at)
		 values (1, $1, 1, $2)
		 on conflict (id) do nothing`,
		key, time.Now().Unix(),
	)
	if err != nil {
		return "", fmt.Errorf("db: insert server origin: %w", err)
	}
	// Re-read: a concurrent first start may have won the insert.
	if err := d.pool.QueryRow(ctx,
		`select origin_key from server_origin where id = 1`,
	).Scan(&originKey); err != nil {
		return "", fmt.Errorf("db: read server origin after insert: %w", err)
	}
	return originKey, nil
}

// NextServerSeq allocates the next server seq inside tx. The allocation is a
// single UPDATE ... RETURNING in the caller's transaction, so it is atomic
// with whatever event row is inserted next. Sequence values are never reused;
// the counter resumes above max(seq) if the journal was rebuilt.
func (d *DB) NextServerSeq(ctx context.Context, tx pgx.Tx, originKey string) (int64, error) {
	var seq int64
	err := tx.QueryRow(ctx,
		`update server_origin
		 set next_seq = greatest(next_seq + 1, coalesce(
		       (select max(origin_seq) + 1 from events where origin_key = $1), 1
		     ) + 1)
		 where id = 1
		 returning next_seq - 1`,
		originKey,
	).Scan(&seq)
	if err != nil {
		return 0, fmt.Errorf("db: allocate server seq: %w", err)
	}
	return seq, nil
}