package api

import (
	"context"
	"errors"
	"net/http"

	"polyx/internal/signing"
)

type registerRequest struct {
	DeviceID  string `json:"device_id"`
	PublicKey string `json:"public_key"`
}

type registerResponse struct {
	UserID      int64  `json:"user_id"`
	Token       string `json:"token"`
	RecoveryKey string `json:"recovery_key,omitempty"`
}

type recoverRequest struct {
	RecoveryKey string `json:"recovery_key"`
	DeviceID    string `json:"device_id"`
	PublicKey   string `json:"public_key"`
}

type recoverResponse struct {
	UserID int64  `json:"user_id"`
	Token  string `json:"token"`
}

// handleRegister creates a user (no token) or adds a device to the token's
// user (with a valid token).
func (s *Server) handleRegister(w http.ResponseWriter, r *http.Request) {
	var req registerRequest
	if err := decodeJSON(r, 1<<16, &req); err != nil {
		writeError(w, http.StatusBadRequest, "malformed", err.Error())
		return
	}
	if req.DeviceID == "" {
		writeError(w, http.StatusBadRequest, "malformed", "device_id is required")
		return
	}
	pub, err := signing.ParsePublicKey(req.PublicKey)
	if err != nil {
		writeError(w, http.StatusBadRequest, "malformed", err.Error())
		return
	}
	token, err := randomToken()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal", "token generation failed")
		return
	}
	th := tokenHash(token)

	ctx := r.Context()
	tokenIn := bearerToken(r)
	if tokenIn == "" {
		// Create a new user; the first registered device becomes the keeper.
		userID, recoveryKey, err := s.createUserWithDevice(ctx, req.DeviceID, pub, th)
		if err != nil {
			writeError(w, http.StatusConflict, "malformed", err.Error())
			return
		}
		writeJSON(w, http.StatusOK, registerResponse{
			UserID:      userID,
			Token:       token,
			RecoveryKey: recoveryKey,
		})
		return
	}
	// Add the device to the token's user.
	userID, err := s.authenticate(ctx, tokenIn)
	if err != nil {
		writeError(w, http.StatusUnauthorized, "unauthorized", "invalid token")
		return
	}
	if err := s.attachDevice(ctx, userID, req.DeviceID, pub, th); err != nil {
		writeError(w, http.StatusConflict, "malformed", err.Error())
		return
	}
	writeJSON(w, http.StatusOK, registerResponse{UserID: userID, Token: token})
}

func (s *Server) createUserWithDevice(ctx context.Context, deviceID string, pub []byte, tokenHashHex string) (int64, string, error) {
	recovery, err := randomToken()
	if err != nil {
		return 0, "", err
	}
	recHash := tokenHash(recovery)

	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return 0, "", err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	// The first user is the keeper (user_id 0); later users take the next id.
	var userID int64
	err = tx.QueryRow(ctx,
		`insert into users (user_id, created_at)
		 values (coalesce((select max(user_id) + 1 from users), 0), $1)
		 returning user_id`,
		s.now().Unix(),
	).Scan(&userID)
	if err != nil {
		return 0, "", err
	}

	// The device must not already be registered to someone else.
	if _, err := tx.Exec(ctx,
		`insert into devices (device_id, public_key, token_hash, created_at)
		 values ($1, $2, $3, $4)`,
		deviceID, pub, tokenHashHex, s.now().Unix(),
	); err != nil {
		return 0, "", errors.New("device already registered")
	}
	if _, err := tx.Exec(ctx,
		`insert into device_users (device_id, user_id, added_at) values ($1,$2,$3)`,
		deviceID, userID, s.now().Unix(),
	); err != nil {
		return 0, "", err
	}
	if _, err := tx.Exec(ctx,
		`insert into recovery_keys (hash, user_id, created_at) values ($1,$2,$3)`,
		recHash, userID, s.now().Unix(),
	); err != nil {
		return 0, "", err
	}
	if err := tx.Commit(ctx); err != nil {
		return 0, "", err
	}
	return userID, recovery, nil
}

func (s *Server) attachDevice(ctx context.Context, userID int64, deviceID string, pub []byte, tokenHashHex string) error {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	_, err = tx.Exec(ctx,
		`insert into devices (device_id, public_key, token_hash, created_at)
		 values ($1, $2, $3, $4)
		 on conflict (device_id) do update
		   set public_key = excluded.public_key,
		       token_hash = excluded.token_hash`,
		deviceID, pub, tokenHashHex, s.now().Unix(),
	)
	if err != nil {
		return err
	}
	if _, err := tx.Exec(ctx,
		`insert into device_users (device_id, user_id, added_at) values ($1,$2,$3)
		 on conflict do nothing`,
		deviceID, userID, s.now().Unix(),
	); err != nil {
		return err
	}
	return tx.Commit(ctx)
}

// handleRecover issues a new token for the user owning the recovery key and
// registers or updates the device public key.
func (s *Server) handleRecover(w http.ResponseWriter, r *http.Request) {
	var req recoverRequest
	if err := decodeJSON(r, 1<<16, &req); err != nil {
		writeError(w, http.StatusBadRequest, "malformed", err.Error())
		return
	}
	if req.RecoveryKey == "" || req.DeviceID == "" {
		writeError(w, http.StatusBadRequest, "malformed", "recovery_key and device_id are required")
		return
	}
	pub, err := signing.ParsePublicKey(req.PublicKey)
	if err != nil {
		writeError(w, http.StatusBadRequest, "malformed", err.Error())
		return
	}
	token, err := randomToken()
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal", "token generation failed")
		return
	}
	th := tokenHash(token)

	ctx := r.Context()
	hash := tokenHash(req.RecoveryKey)
	var userID int64
	err = s.pool.QueryRow(ctx,
		`select user_id from recovery_keys where hash = $1 and validity = true`,
		hash,
	).Scan(&userID)
	if err != nil {
		writeError(w, http.StatusUnauthorized, "unauthorized", "invalid recovery key")
		return
	}
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		writeError(w, http.StatusInternalServerError, "internal", "transaction failed")
		return
	}
	defer func() { _ = tx.Rollback(ctx) }()
	if _, err := tx.Exec(ctx,
		`update recovery_keys set last_use = $1 where hash = $2`,
		s.now().Unix(), hash,
	); err != nil {
		writeError(w, http.StatusInternalServerError, "internal", "recovery update failed")
		return
	}
	if _, err := tx.Exec(ctx,
		`insert into devices (device_id, public_key, token_hash, created_at)
		 values ($1, $2, $3, $4)
		 on conflict (device_id) do update
		   set public_key = excluded.public_key,
		       token_hash = excluded.token_hash`,
		req.DeviceID, pub, th, s.now().Unix(),
	); err != nil {
		writeError(w, http.StatusConflict, "malformed", err.Error())
		return
	}
	if _, err := tx.Exec(ctx,
		`insert into device_users (device_id, user_id, added_at) values ($1,$2,$3)
		 on conflict do nothing`,
		req.DeviceID, userID, s.now().Unix(),
	); err != nil {
		writeError(w, http.StatusInternalServerError, "internal", err.Error())
		return
	}
	if err := tx.Commit(ctx); err != nil {
		writeError(w, http.StatusInternalServerError, "internal", "commit failed")
		return
	}
	writeJSON(w, http.StatusOK, recoverResponse{UserID: userID, Token: token})
}

// authenticate resolves a bearer token to a user id, refreshing last_seen.
func (s *Server) authenticate(ctx context.Context, token string) (int64, error) {
	th := tokenHash(token)
	var deviceID string
	if err := s.pool.QueryRow(ctx,
		`select device_id from devices where token_hash = $1`, th,
	).Scan(&deviceID); err != nil {
		return 0, err
	}
	var userID int64
	if err := s.pool.QueryRow(ctx,
		`select user_id from device_users where device_id = $1 order by user_id limit 1`, deviceID,
	).Scan(&userID); err != nil {
		return 0, err
	}
	_, _ = s.pool.Exec(ctx, `update devices set last_seen = $1 where device_id = $2`, s.now().Unix(), deviceID)
	_, _ = s.pool.Exec(ctx, `update users set last_seen = $1 where user_id = $2`, s.now().Unix(), userID)
	return userID, nil
}
