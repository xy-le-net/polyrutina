// Package config loads the server configuration from the environment.
package config

import (
	"errors"
	"os"
)

// Config is the runtime configuration of the synchronization server.
type Config struct {
	// Addr is the listen address, e.g. "127.0.0.1:8080".
	Addr string

	// PGDSN is the PostgreSQL connection string for the artel database.
	PGDSN string

	// MinioEndpoint, MinioAccessKey, MinioSecretKey, MinioBucket describe
	// the object storage holding media under artel/<id>/<sha256>.
	MinioEndpoint  string
	MinioAccessKey string
	MinioSecretKey string
	MinioBucket    string

	// ArtelID is the artel identifier; each artel lives in its own database
	// and media prefix.
	ArtelID string

	// ServerKeyPath is the PEM file of the Ed25519 server key; it is created
	// on first start when missing.
	ServerKeyPath string

	// ServerKeyID names the active server key for dispute events and /meta.
	ServerKeyID string
}

// Load reads the configuration from the environment and validates the
// mandatory fields.
func Load() (Config, error) {
	cfg := Config{
		Addr:           envOr("POLYX_ADDR", "127.0.0.1:8080"),
		PGDSN:          os.Getenv("POLYX_PG_DSN"),
		MinioEndpoint:  os.Getenv("POLYX_MINIO_ENDPOINT"),
		MinioAccessKey: os.Getenv("POLYX_MINIO_ACCESS_KEY"),
		MinioSecretKey: os.Getenv("POLYX_MINIO_SECRET_KEY"),
		MinioBucket:    envOr("POLYX_MINIO_BUCKET", "media"),
		ArtelID:        os.Getenv("POLYX_ARTEL_ID"),
		ServerKeyPath:  envOr("POLYX_SERVER_KEY_PATH", "server.key"),
		ServerKeyID:    envOr("POLYX_SERVER_KEY_ID", "k1"),
	}
	if cfg.PGDSN == "" {
		return cfg, errors.New("POLYX_PG_DSN is required")
	}
	if cfg.MinioEndpoint == "" {
		return cfg, errors.New("POLYX_MINIO_ENDPOINT is required")
	}
	if cfg.MinioAccessKey == "" || cfg.MinioSecretKey == "" {
		return cfg, errors.New("POLYX_MINIO_ACCESS_KEY and POLYX_MINIO_SECRET_KEY are required")
	}
	if cfg.ArtelID == "" {
		return cfg, errors.New("POLYX_ARTEL_ID is required")
	}
	return cfg, nil
}

// envOr returns the environment value or the default when unset/empty.
func envOr(name, def string) string {
	if v := os.Getenv(name); v != "" {
		return v
	}
	return def
}