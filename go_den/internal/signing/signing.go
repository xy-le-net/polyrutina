// Package signing implements the envelope signature string v1 and Ed25519
// helpers shared with the Dart side by test vectors.
package signing

import (
	"crypto/ed25519"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/hex"
	"encoding/pem"
	"errors"
	"fmt"
	"os"
	"strconv"
	"strings"
)

// Envelope holds the fields covered by the signature. global_seq and
// signature are deliberately absent: they are not part of the signed string.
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

// StringV1 builds the canonical signature string v1 for e.
func StringV1(e Envelope) string {
	var b strings.Builder
	b.WriteString("v1\n")
	writeField(&b, e.OriginKey)
	b.WriteString(strconv.FormatInt(e.OriginSeq, 10))
	b.WriteByte('\n')
	b.WriteString(strconv.Itoa(e.Type))
	b.WriteByte('\n')
	b.WriteString(strconv.Itoa(e.Flags))
	b.WriteByte('\n')
	b.WriteString(strconv.FormatInt(e.Time, 10))
	b.WriteByte('\n')
	writeField(&b, e.DeviceID)
	b.WriteString(strconv.FormatInt(e.UserID, 10))
	b.WriteByte('\n')
	writeField(&b, e.ArtelID)
	b.WriteString(strconv.Itoa(e.Version))
	b.WriteByte('\n')
	b.WriteString(sha256Hex(e.Body))
	b.WriteByte('\n')
	return strings.TrimSuffix(b.String(), "\n")
}

func writeField(b *strings.Builder, value string) {
	b.WriteString(strconv.Itoa(len([]byte(value))))
	b.WriteByte(':')
	b.WriteString(value)
	b.WriteByte('\n')
}

func sha256Hex(body string) string {
	sum := sha256.Sum256([]byte(body))
	return hex.EncodeToString(sum[:])
}

// Sign signs the envelope string v1 with the Ed25519 private key and returns
// a base64url string without padding.
func Sign(e Envelope, priv ed25519.PrivateKey) string {
	sig := ed25519.Sign(priv, []byte(StringV1(e)))
	return base64.RawURLEncoding.EncodeToString(sig)
}

// Verify checks a base64url (no padding) Ed25519 signature against the public key.
func Verify(pub ed25519.PublicKey, e Envelope, signature string) error {
	raw, err := base64.RawURLEncoding.DecodeString(signature)
	if err != nil {
		return fmt.Errorf("signing: decode signature: %w", err)
	}
	if len(raw) != ed25519.SignatureSize {
		return errors.New("signing: wrong signature length")
	}
	if !ed25519.Verify(pub, []byte(StringV1(e)), raw) {
		return errors.New("signing: signature verification failed")
	}
	return nil
}

// ParsePublicKey parses a base64url (no padding) Ed25519 public key.
func ParsePublicKey(s string) (ed25519.PublicKey, error) {
	raw, err := base64.RawURLEncoding.DecodeString(s)
	if err != nil {
		return nil, fmt.Errorf("signing: decode public key: %w", err)
	}
	if len(raw) != ed25519.PublicKeySize {
		return nil, errors.New("signing: wrong public key length")
	}
	return ed25519.PublicKey(raw), nil
}

// GenerateKey creates a new Ed25519 key pair.
func GenerateKey() (ed25519.PublicKey, ed25519.PrivateKey, error) {
	return ed25519.GenerateKey(rand.Reader)
}

// LoadOrCreateKey loads the Ed25519 private key from a PEM file, or creates
// a new one and writes it there (PKCS#8, mode 0600).
func LoadOrCreateKey(path string) (ed25519.PublicKey, ed25519.PrivateKey, error) {
	raw, err := os.ReadFile(path)
	if err == nil {
		block, _ := pem.Decode(raw)
		if block == nil {
			return nil, nil, fmt.Errorf("signing: no PEM block in %s", path)
		}
		key, err := x509.ParsePKCS8PrivateKey(block.Bytes)
		if err != nil {
			return nil, nil, fmt.Errorf("signing: parse private key: %w", err)
		}
		priv, ok := key.(ed25519.PrivateKey)
		if !ok {
			return nil, nil, errors.New("signing: not an Ed25519 private key")
		}
		return priv.Public().(ed25519.PublicKey), priv, nil
	}
	if !os.IsNotExist(err) {
		return nil, nil, fmt.Errorf("signing: read key: %w", err)
	}
	pub, priv, err := GenerateKey()
	if err != nil {
		return nil, nil, err
	}
	der, err := x509.MarshalPKCS8PrivateKey(priv)
	if err != nil {
		return nil, nil, fmt.Errorf("signing: marshal key: %w", err)
	}
	pemBytes := pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: der})
	if err := os.WriteFile(path, pemBytes, 0o600); err != nil {
		return nil, nil, fmt.Errorf("signing: write key: %w", err)
	}
	return pub, priv, nil
}