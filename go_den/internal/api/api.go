// Package api implements the HTTP endpoints of the synchronization server
// according to the contract (v1).
package api

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"polyx/internal/db"
	"polyx/internal/eventlog"
	"polyx/internal/media"
)

// Limits from the contract.
const (
	MaxEventsPerPost = 512
	MaxPostBytes     = 1 << 20 // 1 MB
	DefaultGetLimit  = 256
	MaxGetLimit      = 1024
	MaxMediaBytes    = media.MaxObjectBytes
)

// Server bundles the dependencies of the HTTP layer.
type Server struct {
	db     *db.DB
	pool   *pgxpool.Pool
	events *eventlog.Log
	media  *media.Store
	artel  string
	now    func() time.Time
}

// New builds the API server.
func New(database *db.DB, events *eventlog.Log, store *media.Store, artelID string) *Server {
	return &Server{
		db:     database,
		pool:   database.Pool(),
		events: events,
		media:  store,
		artel:  artelID,
		now:    time.Now,
	}
}

// Handler returns the mux with all routes registered.
func (s *Server) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", s.handleHealth)
	mux.HandleFunc("POST /auth/register", s.handleRegister)
	mux.HandleFunc("POST /auth/recover", s.handleRecover)
	mux.HandleFunc("POST /events", s.handlePostEvents)
	mux.HandleFunc("GET /events", s.handleGetEvents)
	mux.HandleFunc("GET /snapshots/latest", s.handleLatestSnapshot)
	mux.HandleFunc("GET /meta", s.handleMeta)
	mux.HandleFunc("PUT /media/{hash}", s.handlePutMedia)
	mux.HandleFunc("GET /media/{hash}", s.handleGetMedia)
	return mux
}

// writeJSON writes a JSON body with the given status.
func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

// writeError writes the contract error body {"error":{"code","message"}}.
func writeError(w http.ResponseWriter, status int, code, message string) {
	writeJSON(w, status, map[string]any{
		"error": map[string]string{"code": code, "message": message},
	})
}

// decodeJSON reads a JSON body limited to maxBytes.
func decodeJSON(r *http.Request, maxBytes int64, dst any) error {
	r.Body = http.MaxBytesReader(nil, r.Body, maxBytes)
	dec := json.NewDecoder(r.Body)
	dec.DisallowUnknownFields()
	if err := dec.Decode(dst); err != nil {
		return err
	}
	if dec.More() {
		return errors.New("trailing data after JSON object")
	}
	return nil
}

// bearerToken extracts the token from the Authorization header.
func bearerToken(r *http.Request) string {
	h := r.Header.Get("Authorization")
	if !strings.HasPrefix(h, "Bearer ") {
		return ""
	}
	return strings.TrimSpace(strings.TrimPrefix(h, "Bearer "))
}

// tokenHash is the stored form of a device token: hex SHA-256 of the token.
func tokenHash(token string) string {
	sum := sha256.Sum256([]byte(token))
	return hex.EncodeToString(sum[:])
}

// randomToken returns a URL-safe random token (32 bytes, base64url no pad).
func randomToken() (string, error) {
	b := make([]byte, 32)
	if _, err := rand.Read(b); err != nil {
		return "", err
	}
	return base64.RawURLEncoding.EncodeToString(b), nil
}

// readLimited reads the body up to maxBytes; returns error if larger.
func readLimited(r *http.Request, maxBytes int64) ([]byte, error) {
	limited := io.LimitReader(r.Body, maxBytes+1)
	b, err := io.ReadAll(limited)
	if err != nil {
		return nil, err
	}
	if int64(len(b)) > maxBytes {
		return nil, fmt.Errorf("body exceeds %d bytes", maxBytes)
	}
	return b, nil
}