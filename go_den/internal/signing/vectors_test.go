package signing

import (
	"crypto/ed25519"
	"crypto/sha256"
	"encoding/hex"
	"strings"
	"testing"
)

// fixedSeed is a deterministic 32-byte seed used to derive the test key.
// The same seed and envelopes are reproduced on the Dart side so both
// implementations can be compared byte-for-byte.
var fixedSeed = mustHex("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f")

func mustHex(s string) []byte {
	b, err := hex.DecodeString(s)
	if err != nil {
		panic(err)
	}
	return b
}

func sha256Hex(s string) string {
	sum := sha256.Sum256([]byte(s))
	return hex.EncodeToString(sum[:])
}

// userEnvelope is a regular device-authored event.
var userEnvelope = Envelope{
	OriginKey: "11111111-2222-3333-4444-555555555555",
	OriginSeq: 123,
	Type:      1,
	Flags:     0,
	Time:      1700000000,
	DeviceID:  "device-abc",
	UserID:    0,
	ArtelID:   "artel-1",
	Version:   1,
	Body:      `{"action":"set_repeat","routine":34,"seconds":86400,"until":null}`,
}

// serverEnvelope is a server-authored event: empty device_id, user_id 0.
var serverEnvelope = Envelope{
	OriginKey: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee",
	OriginSeq: 7,
	Type:      8,
	Flags:     128,
	Time:      1700000100,
	DeviceID:  "",
	UserID:    0,
	ArtelID:   "artel-1",
	Version:   1,
	Body:      `{"action":"disputable","target":{"origin_key":"x","origin_seq":1,"global_id":2}}`,
}

// expectedUserString builds the exact v1 signature string for userEnvelope,
// computing sha256(body) rather than freezing it: the test checks field
// order, length prefixes, and number format.
func expectedUserString() string {
	return "v1\n" +
		"36:11111111-2222-3333-4444-555555555555\n" +
		"123\n" +
		"1\n" +
		"0\n" +
		"1700000000\n" +
		"10:device-abc\n" +
		"0\n" +
		"7:artel-1\n" +
		"1\n" +
		sha256Hex(userEnvelope.Body)
}

// expectedServerString builds the exact v1 signature string for
// serverEnvelope: empty device_id is length-prefixed "0:", user_id is 0.
func expectedServerString() string {
	return "v1\n" +
		"36:aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee\n" +
		"7\n" +
		"8\n" +
		"128\n" +
		"1700000100\n" +
		"0:\n" +
		"0\n" +
		"7:artel-1\n" +
		"1\n" +
		sha256Hex(serverEnvelope.Body)
}

func TestSignatureStringUser(t *testing.T) {
	got := SignatureString(userEnvelope)
	want := expectedUserString()
	if got != want {
		t.Fatalf("user signature string mismatch:\ngot:\n%s\nwant:\n%s", got, want)
	}
}

func TestSignatureStringServer(t *testing.T) {
	got := SignatureString(serverEnvelope)
	want := expectedServerString()
	if got != want {
		t.Fatalf("server signature string mismatch:\ngot:\n%s\nwant:\n%s", got, want)
	}
}

// The signature string must not contain global_seq or signature; guard the
// field list against accidental additions.
func TestSignatureStringFieldCount(t *testing.T) {
	got := SignatureString(userEnvelope)
	lines := strings.Split(got, "\n")
	// v1, origin_key, origin_seq, type, flags, time, device_id, user_id,
	// artel_id, version, sha256 -> 11 lines.
	if len(lines) != 11 {
		t.Fatalf("signature string has %d lines, want 11:\n%s", len(lines), got)
	}
}

func TestSignVerifyRoundTrip(t *testing.T) {
	priv := ed25519.NewKeyFromSeed(fixedSeed)
	pub := priv.Public().(ed25519.PublicKey)

	sig := Sign(priv, userEnvelope)
	if err := Verify(pub, userEnvelope, sig); err != nil {
		t.Fatalf("verify user envelope: %v", err)
	}
	// A tampered body must fail verification.
	tampered := userEnvelope
	tampered.Body = userEnvelope.Body + " "
	if err := Verify(pub, tampered, sig); err == nil {
		t.Fatal("tampered body verified")
	}
	// A tampered signature must fail.
	if err := Verify(pub, userEnvelope, sig+"x"); err == nil {
		t.Fatal("tampered signature verified")
	}
}

func TestSignVerifyServer(t *testing.T) {
	priv := ed25519.NewKeyFromSeed(fixedSeed)
	pub := priv.Public().(ed25519.PublicKey)

	sig := Sign(priv, serverEnvelope)
	if err := Verify(pub, serverEnvelope, sig); err != nil {
		t.Fatalf("verify server envelope: %v", err)
	}
}

func TestPublicKeyRoundTrip(t *testing.T) {
	priv := ed25519.NewKeyFromSeed(fixedSeed)
	pub := priv.Public().(ed25519.PublicKey)
	s := PublicKeyBase64(pub)
	got, err := ParsePublicKey(s)
	if err != nil {
		t.Fatalf("parse public key: %v", err)
	}
	if !got.Equal(pub) {
		t.Fatal("public key round-trip mismatch")
	}
}