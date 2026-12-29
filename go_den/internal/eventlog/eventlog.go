// Package eventlog accepts incoming events for one artel: it verifies the
// envelope signature, deduplicates by (origin_key, origin_seq), mutes and
// disputes conflicts, and assigns the server global_seq.
package eventlog

import (
	"context"
	"crypto/ed25519"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"

	"polyx/internal/db"
	"polyx/internal/signing"
)

// Incoming is one event envelope as received from a client.
type Incoming struct {
	OriginKey string `json:"origin_key"`
	OriginSeq int64  `json:"origin_seq"`
	Type      int    `json:"type"`
	Flags     int    `json:"flags"`
	Time      int64  `json:"time"`
	Body      string `json:"body"`
	DeviceID  string `json:"device_id"`
	UserID    int64  `json:"user_id"`
	ArtelID   string `json:"artel_id"`
	Version   int    `json:"version"`
	Signature string `json:"signature"`
}

// Outcome is the per-event result reported to the client.
type Outcome struct {
	Kind      OutcomeKind
	GlobalSeq int64
	Reason    string
}

type OutcomeKind int

const (
	Accepted OutcomeKind = iota
	Duplicate
	Rejected
	Disputed
)

// KeyLookup resolves a device's public key. Returning an error means the
// device is unknown or its key is unusable, which rejects the event.
type KeyLookup interface {
	PublicKey(ctx context.Context, deviceID string) (ed25519.PublicKey, error)
}

// ServerSigner signs server-authored events (disputes).
type ServerSigner interface {
	KeyID() string
	Sign(e signing.Envelope) string
}

// Log is the event log service.
type Log struct {
	db     *db.DB
	keys   KeyLookup
	signer ServerSigner
	artel  string
}

func New(database *db.DB, keys KeyLookup, signer ServerSigner, artelID string) *Log {
	return &Log{db: database, keys: keys, signer: signer, artel: artelID}
}

// Post accepts a batch of events and returns one outcome per input, in order.
func (l *Log) Post(ctx context.Context, events []Incoming) ([]Outcome, error) {
	out := make([]Outcome, len(events))
	for i, ev := range events {
		oc, err := l.postOne(ctx, ev)
		if err != nil {
			return out, err
		}
		out[i] = oc
	}
	return out, nil
}

func (l *Log) postOne(ctx context.Context, ev Incoming) (Outcome, error) {
	if ev.ArtelID != l.artel {
		return Outcome{Kind: Rejected, Reason: "artel_mismatch"}, nil
	}
	if ev.Version != 1 {
		return Outcome{Kind: Rejected, Reason: "unsupported_version"}, nil
	}
	env := toEnvelope(ev)

	pub, err := l.keys.PublicKey(ctx, ev.DeviceID)
	if err != nil {
		return Outcome{Kind: Rejected, Reason: "unauthorized"}, nil
	}
	if err := signing.Verify(pub, env, ev.Signature); err != nil {
		return Outcome{Kind: Rejected, Reason: "bad_signature"}, nil
	}

	sigRaw, err := base64.RawURLEncoding.DecodeString(ev.Signature)
	if err != nil {
		return Outcome{Kind: Rejected, Reason: "bad_signature"}, nil
	}

	tx, err := l.db.Pool().Begin(ctx)
	if err != nil {
		return Outcome{}, fmt.Errorf("eventlog: begin: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()

	var existingSeq int64
	var existingBody, existingSig string
	err = tx.QueryRow(ctx,
		`select global_seq, body, encode(signature, 'hex')
		   from events
		  where origin_key = $1 and origin_seq = $2 and disputable = false`,
		ev.OriginKey, ev.OriginSeq,
	).Scan(&existingSeq, &existingBody, &existingSig)
	switch {
	case err == nil:
		if sameContent(existingBody, existingSig, ev.Body, ev.Signature) {
			return Outcome{Kind: Duplicate, GlobalSeq: existingSeq}, tx.Commit(ctx)
		}
		return l.dispute(ctx, tx, ev, sigRaw, existingSeq)

	case errors.Is(err, pgx.ErrNoRows):
		var gseq int64
		err = tx.QueryRow(ctx,
			`insert into events
			   (origin_key, origin_seq, type, flags, time, body,
			    device_id, user_id, version, signature, disputable, received_at)
			 values ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10, false, $11)
			 returning global_seq`,
			ev.OriginKey, ev.OriginSeq, ev.Type, ev.Flags, ev.Time, ev.Body,
			ev.DeviceID, ev.UserID, ev.Version, sigRaw, time.Now().Unix(),
		).Scan(&gseq)
		if err != nil {
			return Outcome{}, fmt.Errorf("eventlog: insert: %w", err)
		}
		if err := tx.Commit(ctx); err != nil {
			return Outcome{}, fmt.Errorf("eventlog: commit: %w", err)
		}
		return Outcome{Kind: Accepted, GlobalSeq: gseq}, nil

	default:
		return Outcome{}, fmt.Errorf("eventlog: lookup: %w", err)
	}
}

func (l *Log) dispute(ctx context.Context, tx pgx.Tx, ev Incoming, sigRaw []byte, effectiveSeq int64) (Outcome, error) {
	var mutedSeq int64
	err := tx.QueryRow(ctx,
		`insert into events
		   (origin_key, origin_seq, type, flags, time, body,
		    device_id, user_id, version, signature, disputable, received_at)
		 values ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10, true, $11)
		 returning global_seq`,
		ev.OriginKey, ev.OriginSeq, ev.Type, ev.Flags, ev.Time, ev.Body,
		ev.DeviceID, ev.UserID, ev.Version, sigRaw, time.Now().Unix(),
	).Scan(&mutedSeq)
	if err != nil {
		return Outcome{}, fmt.Errorf("eventlog: insert muted: %w", err)
	}

	disputeBody := fmt.Sprintf(
		`{"action":"disputable","target":{"origin_key":%q,"origin_seq":%d,"global_id":%d},`+
			`"conflict":{"origin_key":%q,"origin_seq":%d,"global_id":%d}}`,
		ev.OriginKey, ev.OriginSeq, effectiveSeq,
		ev.OriginKey, ev.OriginSeq, mutedSeq,
	)
	if err := l.writeServerEvent(ctx, tx, 8, 0, disputeBody); err != nil {
		return Outcome{}, err
	}
	if err := tx.Commit(ctx); err != nil {
		return Outcome{}, fmt.Errorf("eventlog: commit dispute: %w", err)
	}
	return Outcome{Kind: Disputed, GlobalSeq: mutedSeq, Reason: "conflict"}, nil
}

func (l *Log) writeServerEvent(ctx context.Context, tx pgx.Tx, typ, flags int, body string) error {
	originKey, err := l.db.EnsureServerOrigin(ctx, nil)
	if err != nil {
		return fmt.Errorf("eventlog: server origin: %w", err)
	}
	seq, err := l.db.NextServerSeq(ctx, tx, originKey)
	if err != nil {
		return err
	}
	env := signing.Envelope{
		OriginKey: originKey,
		OriginSeq: seq,
		Type:      typ,
		Flags:     flags,
		Time:      time.Now().Unix(),
		DeviceID:  "",
		UserID:    0,
		ArtelID:   l.artel,
		Version:   1,
		Body:      body,
	}
	sig := l.signer.Sign(env)
	sigRaw, err := base64.RawURLEncoding.DecodeString(sig)
	if err != nil {
		return fmt.Errorf("eventlog: server signature decode: %w", err)
	}
	keyID := l.signer.KeyID()
	_, err = tx.Exec(ctx,
		`insert into events
		   (origin_key, origin_seq, type, flags, time, body,
		    device_id, user_id, version, signature, server_key_id,
		    disputable, received_at)
		 values ($1,$2,$3,$4,$5,$6, null, null, $7, $8, $9, false, $10)`,
		env.OriginKey, env.OriginSeq, env.Type, env.Flags, env.Time, env.Body,
		env.Version, sigRaw, keyID, time.Now().Unix(),
	)
	if err != nil {
		return fmt.Errorf("eventlog: insert server event: %w", err)
	}
	return nil
}

func sameContent(bodyA, sigHexA, bodyB, sigB64 string) bool {
	ha := sha256.Sum256([]byte(bodyA))
	hb := sha256.Sum256([]byte(bodyB))
	if ha != hb {
		return false
	}
	raw, err := base64.RawURLEncoding.DecodeString(sigB64)
	if err != nil {
		return false
	}
	return sigHexA == hex.EncodeToString(raw)
}

func toEnvelope(ev Incoming) signing.Envelope {
	return signing.Envelope{
		OriginKey: ev.OriginKey,
		OriginSeq: ev.OriginSeq,
		Type:      ev.Type,
		Flags:     ev.Flags,
		Time:      ev.Time,
		DeviceID:  ev.DeviceID,
		UserID:    ev.UserID,
		ArtelID:   ev.ArtelID,
		Version:   ev.Version,
		Body:      ev.Body,
	}
}