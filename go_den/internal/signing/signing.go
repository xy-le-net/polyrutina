// Package signing implements the v1 envelope signature string and Ed25519
// sign/verify for the synchronization server.
package signing

import (
	"crypto/ed25519"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"strconv"
	"strings"
)

// Envelope carries the signed fields of one event. `body` is the JSON string
// byte-for-byte as received; no canonicalization is applied.
type Envelope struct {
	OriginKey string
	OriginSeq int64
	Type      int
	Flags     int
	Time      int64
	DeviceID  string
	UserID    int64
	ArtelID   string
	Version   int
	Body      string
}

// SignatureString builds the fixed v1 string:
//
//	v1
//	<bytes>:<origin_key>
//	<origin_seq>
//	<type>
//	<flags>
//	<time>
//	<bytes>:<device_id>
//	<user_id>
//	<bytes>:<artel_id>
//	<version>
//	<sha256(body) hex>
//
// Variable fields are length-prefixed by their UTF-8 byte length; numbers
// are decimal. Server-authored events use empty device_id and user_id 0? no —
// see the contract: device_id and user_id are empty for server events.
func SignatureString(e Envelope) string {
	sum := sha256.Sum256([]byte(e.Body))
	var b strings.Builder
	b.WriteString("v1\n")
	writeLenPrefixed(&b, e.OriginKey)
	b.WriteByte('\n')
	b.WriteString(strconv.FormatInt(e.OriginSeq, 10))
	b.WriteByte('\n')
	b.WriteString(strconv.Itoa(e.Type))
	b.WriteByte('\n')
	b.WriteString(strconv.Itoa(e.Flags))
	b.WriteByte('\n')
	b.WriteString(strconv.FormatInt(e.Time, 10))
	b.WriteByte('\n')
	writeLenPrefixed(&b, e.DeviceID)
	b.WriteByte('\n')
	// user_id is always decimal, including 0 for server-authored events
	// and for the keeper; the server event is distinguished by the empty
	// device_id and by server_key_id, not by an empty user_id here.
	b.WriteString(strconv.FormatInt(e.UserID, 10))
	b.WriteByte('\n')
	writeLenPrefixed(&b, e.ArtelID)
	b.WriteByte('\n')
	b.WriteString(strconv.Itoa(e.Version))
	b.WriteByte('\n')
	b.WriteString(hex.EncodeToString(sum[:]))
	return b.String()
}

// writeLenPrefixed writes "<byte-length>:<value>".
func writeLenPrefixed(b *strings.Builder, value string) {
	b.WriteString(strconv.Itoa(len([]byte(value))))
	b.WriteByte(':')
	b.WriteString(value)
}

// Sign returns base64url (no padding) of the Ed25519 signature over the
// signature string of e.
func Sign(priv ed25519.PrivateKey, e Envelope) string {
	sig := ed25519.Sign(priv, []byte(SignatureString(e)))
	return base64.RawURLEncoding.EncodeToString(sig)
}

// Verify checks a base64url signature over the signature string of e.
func Verify(pub ed25519.PublicKey, e Envelope, signature string) error {
	raw, err := base64.RawURLEncoding.DecodeString(signature)
	if err != nil {
		return fmt.Errorf("signature is not base64url: %w", err)
	}
	if len(raw) != ed25519.SignatureSize {
		return fmt.Errorf("signature length %d, want %d", len(raw), ed25519.SignatureSize)
	}
	if !ed25519.Verify(pub, []byte(SignatureString(e)), raw) {
		return errors.New("bad signature")
	}
	return nil
}

// PublicKeyBase64 encodes an Ed25519 public key as base64url without padding.
func PublicKeyBase64(pub ed25519.PublicKey) string {
	return base64.RawURLEncoding.EncodeToString(pub)
}

// ParsePublicKey decodes a base64url Ed25519 public key.
func ParsePublicKey(s string) (ed25519.PublicKey, error) {
	raw, err := base64.RawURLEncoding.DecodeString(s)
	if err != nil {
		return nil, fmt.Errorf("public key is not base64url: %w", err)
	}
	if len(raw) != ed25519.PublicKeySize {
		return nil, fmt.Errorf("public key length %d, want %d", len(raw), ed25519.PublicKeySize)
	}
	return ed25519.PublicKey(raw), nil
}