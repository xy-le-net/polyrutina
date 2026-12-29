// Package media stores and serves media objects in MinIO, addressed by the
// SHA-256 hash of their content under the artel/<id>/<sha256> prefix.
package media

import (
	"context"
	"errors"
	"fmt"
	"io"
	"regexp"
	"time"

	"github.com/minio/minio-go/v7"
	"github.com/minio/minio-go/v7/pkg/credentials"
)

// MaxObjectBytes is the media object limit per the contract (64 MB).
const MaxObjectBytes = 64 << 20

// hashRe validates a lowercase 64-hex SHA-256 key.
var hashRe = regexp.MustCompile(`^[0-9a-f]{64}$`)

// Store is the MinIO-backed media store of one artel.
type Store struct {
	client *minio.Client
	bucket string
	prefix string // artel/<id>/
}

// New builds the store. The bucket is expected to exist.
func New(endpoint, accessKey, secretKey, bucket, artelID string) (*Store, error) {
	client, err := minio.New(endpoint, &minio.Options{
		Creds:  credentials.NewStaticV4(accessKey, secretKey, ""),
		Secure: false, // TLS terminates at the reverse proxy
	})
	if err != nil {
		return nil, fmt.Errorf("media: client: %w", err)
	}
	return &Store{
		client: client,
		bucket: bucket,
		prefix: "artel/" + artelID + "/",
	}, nil
}

// Key returns the object key for a content hash.
func (s *Store) Key(hash string) string { return s.prefix + hash }

// ValidHash reports whether h is a lowercase 64-hex SHA-256 string.
func ValidHash(h string) bool { return hashRe.MatchString(h) }

// Put stores the object. Identical content is stored once: an existing object
// with the same key is left in place (minio overwrite is idempotent anyway,
// but skipping avoids a rewrite). Size is checked against MaxObjectBytes.
func (s *Store) Put(ctx context.Context, hash string, body io.Reader, size int64) error {
	if !ValidHash(hash) {
		return fmt.Errorf("media: invalid hash %q", hash)
	}
	if size < 0 {
		return errors.New("media: size is negative")
	}
	if size > MaxObjectBytes {
		return fmt.Errorf("media: object too large: %d > %d", size, MaxObjectBytes)
	}
	ok, err := s.Exists(ctx, hash)
	if err != nil {
		return err
	}
	if ok {
		return nil
	}
	_, err = s.client.PutObject(ctx, s.bucket, s.Key(hash), body, size, minio.PutObjectOptions{
		ContentType: "application/octet-stream",
	})
	if err != nil {
		return fmt.Errorf("media: put: %w", err)
	}
	return nil
}

// Get returns the object contents.
func (s *Store) Get(ctx context.Context, hash string) (io.ReadCloser, error) {
	if !ValidHash(hash) {
		return nil, fmt.Errorf("media: invalid hash %q", hash)
	}
	obj, err := s.client.GetObject(ctx, s.bucket, s.Key(hash), minio.GetObjectOptions{})
	if err != nil {
		return nil, fmt.Errorf("media: get: %w", err)
	}
	// Stat forces the object to be checked (404 surfaces here, not lazily).
	if _, err := obj.Stat(); err != nil {
		_ = obj.Close()
		return nil, fmt.Errorf("media: get stat: %w", err)
	}
	return obj, nil
}

// Exists reports whether an object with this hash is already stored.
func (s *Store) Exists(ctx context.Context, hash string) (bool, error) {
	if !ValidHash(hash) {
		return false, fmt.Errorf("media: invalid hash %q", hash)
	}
	_, err := s.client.StatObject(ctx, s.bucket, s.Key(hash), minio.StatObjectOptions{})
	if err == nil {
		return true, nil
	}
	code := minio.ToErrorResponse(err).Code
	if code == "NoSuchKey" || code == "NoSuchBucket" || code == "NotFound" {
		return false, nil
	}
	return false, fmt.Errorf("media: stat: %w", err)
}

// Health checks that the bucket is reachable.
func (s *Store) Health(ctx context.Context) error {
	ctx, cancel := context.WithTimeout(ctx, 2*time.Second)
	defer cancel()
	ok, err := s.client.BucketExists(ctx, s.bucket)
	if err != nil {
		return fmt.Errorf("media: bucket check: %w", err)
	}
	if !ok {
		return fmt.Errorf("media: bucket %q does not exist", s.bucket)
	}
	return nil
}