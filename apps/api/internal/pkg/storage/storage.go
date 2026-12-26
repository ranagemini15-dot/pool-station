package storage

import (
	"context"
	"errors"
	"io"
	"strings"
	"time"
)

// ErrNotFound is returned when an object does not exist in the storage backend.
var ErrNotFound = errors.New("storage object not found")

// Object represents a retrieved binary object stream and metadata.
type Object struct {
	Body          io.ReadCloser
	ContentType   string
	ContentLength int64
	ETag          string
}

// ObjectStorage defines a provider-agnostic interface for binary media storage.
// Implementations support local disk, MinIO, RustFS, GCS (S3 Interop), AWS S3, and Cloudflare R2.
type ObjectStorage interface {
	Driver() string   // "s3" or "local"
	Provider() string // "LOCAL", "MINIO", "RUSTFS", "GCS_S3", "AWS_S3", "CLOUDFLARE_R2", "S3_CUSTOM"
	Bucket() string
	Endpoint() string
	Put(ctx context.Context, key string, data []byte, contentType string) error
	Get(ctx context.Context, key string) (*Object, error)
	Delete(ctx context.Context, key string) error
	HealthCheck(ctx context.Context) error
	PresignGetURL(key string, expires time.Duration) (string, error)
}

// CleanObjectKey normalizes and rejects path traversal attempts.
func CleanObjectKey(raw string) (string, bool) {
	cleaned := strings.TrimPrefix(strings.TrimSpace(raw), "/")
	if cleaned == "" || strings.Contains(cleaned, "..") || strings.Contains(cleaned, `\`) || strings.ContainsRune(cleaned, 0) {
		return "", false
	}
	return cleaned, true
}
