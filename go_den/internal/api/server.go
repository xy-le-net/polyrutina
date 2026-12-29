package api

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"polyx/internal/eventlog"
	"polyx/internal/media"
)

const (
	MaxPostBytes     = 1 << 20
	MaxEventsPerPost = 512
	DefaultGetLimit  = 256
	MaxGetLimit      = 1024
	MaxMediaBytes    = 64 << 20
)

type Server struct {
	pool   *pgxpool.Pool
	events *eventlog.Log
	media  *media.Store
	artel  string
}

func New(pool *pgxpool.Pool, events *eventlog.Log, mediaStore *media.Store, artel string) *Server {
	return &Server{pool: pool, events: events, media: mediaStore, artel: artel}
}

func (s *Server) now() time.Time { return time.Now() }

func (s *Server) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", s.handleHealth)
	mux.HandleFunc("GET /meta", s.handleMeta)
	mux.HandleFunc("POST /auth/register", s.handleRegister)
	mux.HandleFunc("POST /auth/recover", s.handleRecover)
	mux.HandleFunc("POST /events", s.requireAuth(s.handlePostEvents))
	mux.HandleFunc("GET /events", s.requireAuth(s.handleGetEvents))
	mux.HandleFunc("GET /snapshots/latest", s.requireAuth(s.handleLatestSnapshot))
	mux.HandleFunc("PUT /media/{hash}", s.requireAuth(s.handlePutMedia))
	mux.HandleFunc("GET /media/{hash}", s.requireAuth(s.handleGetMedia))
	return mux
}

func (s *Server) requireAuth(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		tok := bearerToken(r)
		if tok == "" {
			writeError(w, http.StatusUnauthorized, "unauthorized", "missing bearer token")
			return
		}
		if _, err := s.authenticate(r.Context(), tok); err != nil {
			writeError(w, http.StatusUnauthorized, "unauthorized", "invalid token")
			return
		}
		next(w, r)
	}
}

func bearerToken(r *http.Request) string {
	h := r.Header.Get("Authorization")
	if !strings.HasPrefix(h, "Bearer ") {
		return ""
	}
	return strings.TrimSpace(strings.TrimPrefix(h, "Bearer "))
}

func tokenHash(token string) string {
	sum := sha256.Sum256([]byte(token))
	return hex.EncodeToString(sum[:])
}

func randomToken() (string, error) {
	b := make([]byte, 32)
	if _, err := rand.Read(b); err != nil {
		return "", err
	}
	return base64.RawURLEncoding.EncodeToString(b), nil
}

func readLimited(r *http.Request, max int64) ([]byte, error) {
	b, err := io.ReadAll(io.LimitReader(r.Body, max+1))
	if err != nil {
		return nil, err
	}
	if int64(len(b)) > max {
		return nil, errors.New("request body too large")
	}
	return b, nil
}

func decodeJSON(r *http.Request, max int64, v any) error {
	b, err := readLimited(r, max)
	if err != nil {
		return err
	}
	if len(b) == 0 {
		return errors.New("empty body")
	}
	return json.Unmarshal(b, v)
}

type apiError struct {
	Code    string `json:"code"`
	Message string `json:"message"`
}

type apiErrorBody struct {
	Error apiError `json:"error"`
}

func writeError(w http.ResponseWriter, status int, code, message string) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(apiErrorBody{Error: apiError{Code: code, Message: message}})
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}