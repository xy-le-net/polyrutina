// Command server is the go/den synchronization server entry point.
package main

import (
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"crypto/x509"
	"encoding/pem"
	"errors"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5"

	"polyx/internal/api"
	"polyx/internal/config"
	"polyx/internal/db"
	"polyx/internal/eventlog"
	"polyx/internal/media"
	"polyx/internal/signing"
)

func main() {
	if err := run(); err != nil {
		log.Fatalf("server: %v", err)
	}
}

func run() error {
	cfg, err := config.Load()
	if err != nil {
		return err
	}
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	database, err := db.Open(ctx, cfg.PGDSN)
	if err != nil {
		return err
	}
	defer database.Close()

	// The artel's server origin must exist before any dispute is written.
	if _, err := database.EnsureServerOrigin(ctx, newUUID); err != nil {
		return fmt.Errorf("server origin: %w", err)
	}

	// Server signing key: loaded or generated on first start; registered in
	// server_keys so GET /meta can serve it.
	priv, err := loadOrCreateServerKey(cfg.ServerKeyPath)
	if err != nil {
		return fmt.Errorf("server key: %w", err)
	}
	pub := priv.Public().(ed25519.PublicKey)
	if err := registerServerKey(ctx, database, cfg.ServerKeyID, pub); err != nil {
		return fmt.Errorf("register server key: %w", err)
	}

	store, err := media.New(cfg.MinioEndpoint, cfg.MinioAccessKey, cfg.MinioSecretKey, cfg.MinioBucket, cfg.ArtelID)
	if err != nil {
		return err
	}

	keys := &deviceKeyLookup{db: database}
	signer := &serverSigner{keyID: cfg.ServerKeyID, priv: priv, artel: cfg.ArtelID}
	evlog := eventlog.New(database, keys, signer, cfg.ArtelID)
	srv := api.New(database, evlog, store, cfg.ArtelID)	

	httpSrv := &http.Server{
		Addr:              cfg.Addr,
		Handler:           srv.Handler(),
		ReadHeaderTimeout: 5 * time.Second,
	}

	go func() {
		<-ctx.Done()
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		_ = httpSrv.Shutdown(shutdownCtx)
	}()

	log.Printf("server: listening on %s (artel %s)", cfg.Addr, cfg.ArtelID)
	if err := httpSrv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}

// deviceKeyLookup resolves a device's public key from the devices table.
type deviceKeyLookup struct{ db *db.DB }

func (l *deviceKeyLookup) PublicKey(ctx context.Context, deviceID string) (ed25519.PublicKey, error) {
	var raw []byte
	err := l.db.Pool().QueryRow(ctx,
		`select public_key from devices where device_id = $1`, deviceID,
	).Scan(&raw)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, errors.New("unknown device")
		}
		return nil, err
	}
	if len(raw) != ed25519.PublicKeySize {
		return nil, errors.New("stored device key has wrong size")
	}
	return ed25519.PublicKey(raw), nil
}

// serverSigner signs server-authored events with the server key.
type serverSigner struct {
	keyID string
	priv  ed25519.PrivateKey
	artel string
}

func (s *serverSigner) KeyID() string { return s.keyID }
func (s *serverSigner) Sign(e signing.Envelope) string {
	return signing.Sign(s.priv, e)
}

// loadOrCreateServerKey reads a PKCS#8 PEM Ed25519 key or generates one.
func loadOrCreateServerKey(path string) (ed25519.PrivateKey, error) {
	data, err := os.ReadFile(path)
	if err == nil {
		block, _ := pem.Decode(data)
		if block == nil || block.Type != "PRIVATE KEY" {
			return nil, errors.New("server key file is not a PEM private key")
		}
		key, err := x509.ParsePKCS8PrivateKey(block.Bytes)
		if err != nil {
			return nil, err
		}
		priv, ok := key.(ed25519.PrivateKey)
		if !ok {
			return nil, errors.New("server key is not Ed25519")
		}
		return priv, nil
	}
	if !os.IsNotExist(err) {
		return nil, err
	}
	_, priv, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		return nil, err
	}
	der, err := x509.MarshalPKCS8PrivateKey(priv)
	if err != nil {
		return nil, err
	}
	out := pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: der})
	if err := os.WriteFile(path, out, 0o600); err != nil {
		return nil, err
	}
	return priv, nil
}

// registerServerKey stores the public key under key_id if not yet present.
func registerServerKey(ctx context.Context, database *db.DB, keyID string, pub ed25519.PublicKey) error {
	_, err := database.Pool().Exec(ctx,
		`insert into server_keys (key_id, public_key, created_at)
		 values ($1, $2, $3)
		 on conflict (key_id) do nothing`,
		keyID, []byte(pub), time.Now().Unix(),
	)
	return err
}

// newUUID returns a random RFC 4122 v4 UUID string.
func newUUID() (string, error) {
	var b [16]byte
	if _, err := rand.Read(b[:]); err != nil {
		return "", err
	}
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	return fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16]), nil
}