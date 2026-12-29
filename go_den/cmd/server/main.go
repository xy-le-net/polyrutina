// Command server runs the Polyrutina sync service (go/den).
package main

import (
	"context"
	"crypto/ed25519"
	"errors"
	"log"
	"net/http"
	"os/signal"
	"syscall"
	"time"

	"polyx/internal/api"
	"polyx/internal/config"
	"polyx/internal/db"
	"polyx/internal/eventlog"
	"polyx/internal/media"
	"polyx/internal/signing"
)

type deviceKeys struct{ db *db.DB }

func (k deviceKeys) PublicKey(ctx context.Context, deviceID string) (ed25519.PublicKey, error) {
	var raw []byte
	err := k.db.Pool().QueryRow(ctx,
		`select public_key from devices where device_id = $1`, deviceID).Scan(&raw)
	if err != nil {
		return nil, err
	}
	if len(raw) != ed25519.PublicKeySize {
		return nil, errors.New("bad public key length")
	}
	return ed25519.PublicKey(raw), nil
}

type serverSigner struct {
	keyID string
	priv  ed25519.PrivateKey
}

func (s serverSigner) KeyID() string                        { return s.keyID }
func (s serverSigner) Sign(e signing.Envelope) string       { return signing.Sign(e, s.priv) }

func main() {
	cfg, err := config.Load()
	if err != nil {
		log.Fatalf("config: %v", err)
	}

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	database, err := db.Open(ctx, cfg.PostgresDSN)
	if err != nil {
		log.Fatalf("db: %v", err)
	}
	defer database.Close()

	pub, priv, err := signing.LoadOrCreateKey(cfg.ServerKeyPath)
	if err != nil {
		log.Fatalf("server key: %v", err)
	}
	if err := registerServerKey(ctx, database, cfg.ServerKeyID, pub); err != nil {
		log.Printf("server key registration: %v", err)
	}
	if _, err := database.EnsureServerOrigin(ctx, func() (string, error) {
		return "server-" + cfg.ArtelID, nil
	}); err != nil {
		log.Fatalf("server origin: %v", err)
	}

	mediaStore, err := media.New(cfg.MinIOEndpoint, cfg.MinIOAccessKey, cfg.MinIOSecretKey, cfg.MinIOBucket, cfg.ArtelID)
	if err != nil {
		log.Fatalf("media: %v", err)
	}

	events := eventlog.New(database, deviceKeys{database}, serverSigner{keyID: cfg.ServerKeyID, priv: priv}, cfg.ArtelID)
	srv := api.New(database.Pool(), events, mediaStore, cfg.ArtelID)

	httpServer := &http.Server{
		Addr:              cfg.Addr,
		Handler:           srv.Handler(),
		ReadHeaderTimeout: 10 * time.Second,
		ReadTimeout:       30 * time.Second,
		WriteTimeout:      60 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	go func() {
		log.Printf("polyx sync server listening on %s (artel %s)", cfg.Addr, cfg.ArtelID)
		if err := httpServer.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Fatalf("http: %v", err)
		}
	}()

	<-ctx.Done()
	log.Printf("shutting down...")
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := httpServer.Shutdown(shutdownCtx); err != nil {
		log.Printf("shutdown: %v", err)
	}
}

func registerServerKey(ctx context.Context, database *db.DB, keyID string, pub ed25519.PublicKey) error {
	var exists bool
	if err := database.Pool().QueryRow(ctx,
		`select exists(select 1 from server_keys where key_id = $1)`, keyID).Scan(&exists); err != nil {
		return err
	}
	if exists {
		return nil
	}
	_, err := database.Pool().Exec(ctx,
		`insert into server_keys (key_id, public_key, created_at) values ($1, $2, $3)`,
		keyID, []byte(pub), time.Now().Unix())
	return err
}