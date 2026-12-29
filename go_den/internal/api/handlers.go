package api

import (
	"context"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"

	"polyx/internal/eventlog"
	"polyx/internal/media"
)

type postEventsRequest struct {
	Events []eventlog.Incoming `json:"events"`
}

type eventRef struct {
	OriginKey string `json:"origin_key"`
	OriginSeq int64  `json:"origin_seq"`
	GlobalSeq int64  `json:"global_seq"`
	Reason    string `json:"reason,omitempty"`
}

type postEventsResponse struct {
	Accepted   []eventRef `json:"accepted"`
	Duplicates []eventRef `json:"duplicates"`
	Rejected   []eventRef `json:"rejected"`
	Disputed   []eventRef `json:"disputed"`
}

func (s *Server) handlePostEvents(w http.ResponseWriter, r *http.Request) {
	if r.ContentLength > MaxPostBytes {
		writeError(w, http.StatusRequestEntityTooLarge, "too_large", "request body exceeds 1 MB")
		return
	}
	body, err := readLimited(r, MaxPostBytes)
	if err != nil {
		writeError(w, http.StatusRequestEntityTooLarge, "too_large", err.Error())
		return
	}
	var req postEventsRequest
	if err := json.Unmarshal(body, &req); err != nil {
		writeError(w, http.StatusBadRequest, "malformed", err.Error())
		return
	}
	if len(req.Events) == 0 {
		writeError(w, http.StatusBadRequest, "malformed", "events is empty")
		return
	}
	if len(req.Events) > MaxEventsPerPost {
		writeError(w, http.StatusBadRequest, "too_large", "more than 512 events")
		return
	}
	outcomes, err := s.events.Post(r.Context(), req.Events)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal", err.Error())
		return
	}
	resp := postEventsResponse{
		Accepted:   []eventRef{},
		Duplicates: []eventRef{},
		Rejected:   []eventRef{},
		Disputed:   []eventRef{},
	}
	for i, oc := range outcomes {
		ev := req.Events[i]
		ref := eventRef{OriginKey: ev.OriginKey, OriginSeq: ev.OriginSeq, GlobalSeq: oc.GlobalSeq, Reason: oc.Reason}
		switch oc.Kind {
		case eventlog.Accepted:
			resp.Accepted = append(resp.Accepted, ref)
		case eventlog.Duplicate:
			resp.Duplicates = append(resp.Duplicates, ref)
		case eventlog.Rejected:
			resp.Rejected = append(resp.Rejected, ref)
		case eventlog.Disputed:
			resp.Disputed = append(resp.Disputed, ref)
		}
	}
	writeJSON(w, http.StatusOK, resp)
}

type storedEvent struct {
	OriginKey  string `json:"origin_key"`
	OriginSeq  int64  `json:"origin_seq"`
	Type       int    `json:"type"`
	Flags      int    `json:"flags"`
	Time       int64  `json:"time"`
	Body       string `json:"body"`
	DeviceID   string `json:"device_id"`
	UserID     int64  `json:"user_id"`
	ArtelID    string `json:"artel_id"`
	Version    int    `json:"version"`
	Signature  string `json:"signature"`
	GlobalSeq  int64  `json:"global_seq"`
	Disputable bool   `json:"disputable"`
}

type getEventsResponse struct {
	Events []storedEvent `json:"events"`
	Next   int64         `json:"next"`
}

func (s *Server) handleGetEvents(w http.ResponseWriter, r *http.Request) {
	since, _ := strconv.ParseInt(r.URL.Query().Get("since"), 10, 64)
	limit := DefaultGetLimit
	if v := r.URL.Query().Get("limit"); v != "" {
		if n, err := strconv.Atoi(v); err == nil && n > 0 {
			limit = n
		}
	}
	if limit > MaxGetLimit {
		limit = MaxGetLimit
	}
	rows, err := s.pool.Query(r.Context(),
		`select global_seq, origin_key, origin_seq, type, flags, time, body,
		        coalesce(device_id,''), coalesce(user_id,0), version,
		        encode(signature,'hex'), disputable
		   from events
		  where global_seq > $1
		  order by global_seq asc
		  limit $2`,
		since, limit,
	)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal", err.Error())
		return
	}
	defer rows.Close()
	resp := getEventsResponse{Events: []storedEvent{}, Next: since}
	for rows.Next() {
		var ev storedEvent
		var sigHex string
		if err := rows.Scan(&ev.GlobalSeq, &ev.OriginKey, &ev.OriginSeq, &ev.Type, &ev.Flags,
			&ev.Time, &ev.Body, &ev.DeviceID, &ev.UserID, &ev.Version, &sigHex, &ev.Disputable); err != nil {
			writeError(w, http.StatusInternalServerError, "internal", err.Error())
			return
		}
		ev.Signature = sigHex
		ev.ArtelID = s.artel
		resp.Events = append(resp.Events, ev)
		resp.Next = ev.GlobalSeq
	}
	writeJSON(w, http.StatusOK, resp)
}

func (s *Server) handleLatestSnapshot(w http.ResponseWriter, r *http.Request) {
	var month, checksum string
	var covered int64
	var schemaVersion int
	var payload []byte
	err := s.pool.QueryRow(r.Context(),
		`select month, covered_to_seq, schema_version, checksum, payload
		   from snapshots order by month desc limit 1`,
	).Scan(&month, &covered, &schemaVersion, &checksum, &payload)
	if err != nil {
		writeError(w, http.StatusNotFound, "malformed", "no snapshot available")
		return
	}
	var payloadAny any
	_ = json.Unmarshal(payload, &payloadAny)
	writeJSON(w, http.StatusOK, map[string]any{
		"month":          month,
		"covered_to_seq": covered,
		"schema_version": schemaVersion,
		"checksum":       checksum,
		"payload":        payloadAny,
	})
}

func (s *Server) handleMeta(w http.ResponseWriter, r *http.Request) {
	rows, err := s.pool.Query(r.Context(),
		`select key_id, public_key from server_keys where retired_at is null order by key_id`,
	)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal", err.Error())
		return
	}
	defer rows.Close()
	type keyOut struct {
		KeyID     string `json:"key_id"`
		PublicKey string `json:"public_key"`
	}
	keys := []keyOut{}
	for rows.Next() {
		var id string
		var raw []byte
		if err := rows.Scan(&id, &raw); err != nil {
			continue
		}
		keys = append(keys, keyOut{
			KeyID:     id,
			PublicKey: base64.RawURLEncoding.EncodeToString(raw),
		})
	}
	writeJSON(w, http.StatusOK, map[string]any{"keys": keys})
}

func (s *Server) handlePutMedia(w http.ResponseWriter, r *http.Request) {
	hash := strings.ToLower(r.PathValue("hash"))
	if !media.ValidHash(hash) {
		writeError(w, http.StatusBadRequest, "malformed", "invalid sha256 hash")
		return
	}
	if r.ContentLength > MaxMediaBytes {
		writeError(w, http.StatusRequestEntityTooLarge, "too_large", "media exceeds 64 MB")
		return
	}
	body, err := readLimited(r, MaxMediaBytes)
	if err != nil {
		writeError(w, http.StatusRequestEntityTooLarge, "too_large", err.Error())
		return
	}
	sum := sha256.Sum256(body)
	if hex.EncodeToString(sum[:]) != hash {
		writeError(w, http.StatusBadRequest, "malformed", "content hash does not match the path")
		return
	}
	if err := s.media.Put(r.Context(), hash, strings.NewReader(string(body)), int64(len(body))); err != nil {
		writeError(w, http.StatusInternalServerError, "internal", err.Error())
		return
	}
	w.WriteHeader(http.StatusOK)
}

func (s *Server) handleGetMedia(w http.ResponseWriter, r *http.Request) {
	hash := strings.ToLower(r.PathValue("hash"))
	if !media.ValidHash(hash) {
		writeError(w, http.StatusBadRequest, "malformed", "invalid sha256 hash")
		return
	}
	rc, err := s.media.Get(r.Context(), hash)
	if err != nil {
		writeError(w, http.StatusNotFound, "malformed", "media not found")
		return
	}
	defer rc.Close()
	w.Header().Set("Content-Type", "application/octet-stream")
	_, _ = io.Copy(w, rc)
}

func (s *Server) handleHealth(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()
	if err := s.pool.Ping(ctx); err != nil {
		writeError(w, http.StatusServiceUnavailable, "unavailable", err.Error())
		return
	}
	if err := s.media.Health(ctx); err != nil {
		writeError(w, http.StatusServiceUnavailable, "unavailable", err.Error())
		return
	}
	w.Header().Set("Content-Type", "text/plain; charset=utf-8")
	w.WriteHeader(http.StatusOK)
	_, _ = w.Write([]byte("ok"))
}