// Package config loads the sync server settings from the environment.
package config

import (
	"fmt"
	"os"
)

// Config holds the service configuration. Every field has an environment
// variable (POLYX_*) and a default suitable for a local run on 127.0.0.1.
type Config struct {
	// Addr is the listen address, e.g. "127.0.0.1:8080".
	Addr string
	// ArtelID is the artel database identifier carried in envelopes and
	// checked against this database's artel.
	ArtelID string
	// PostgresDSN is the PostgreSQL connection string for the artel DB.
	PostgresDSN string
	// MinIO endpoint and credentials.
	MinIOEndpoint  string
	MinIOAccessKey string
	MinIOSecretKey string
	MinIOBucket    string
	MinIOUseSSL    bool
	// Server key: path to the Ed25519 private key file and its key id.
	ServerKeyPath string
	ServerKeyID   string
}

// Load reads the configuration from the environment, applying defaults.
func Load() (Config, error) {
	c := Config{
		Addr:           env("POLYX_ADDR", "127.0.0.1:8080"),
		ArtelID:        env("POLYX_ARTEL_ID", "polyx"),
		PostgresDSN:    env("POLYX_PG_DSN", "postgres://xyle@127.0.0.1:5432/polyx?sslmode=disable"),
		MinIOEndpoint:  env("POLYX_MINIO_ENDPOINT", "127.0.0.1:9000"),
		MinIOAccessKey: env("POLYX_MINIO_ACCESS_KEY", "minioadmin"),
		MinIOSecretKey: env("POLYX_MINIO_SECRET_KEY", "minioadmin"),
		MinIOBucket:    env("POLYX_MINIO_BUCKET", "media"),
		MinIOUseSSL:    envBool("POLYX_MINIO_USE_SSL", false),
		ServerKeyPath:  env("POLYX_SERVER_KEY_PATH", "go_den/server_key.pem"),
		ServerKeyID:    env("POLYX_SERVER_KEY_ID", "k1"),
	}
	if c.PostgresDSN == "" {
		return Config{}, fmt.Errorf("config: POLYX_PG_DSN is required")
	}
	if c.ServerKeyPath == "" {
		return Config{}, fmt.Errorf("config: POLYX_SERVER_KEY_PATH is required")
	}
	return c, nil
}

func env(key, def string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return def
}

func envBool(key string, def bool) bool {
	v := os.Getenv(key)
	if v == "" {
		return def
	}
	switch v {
	case "1", "true", "TRUE", "yes", "on":
		return true
	default:
		return false
	}
}
