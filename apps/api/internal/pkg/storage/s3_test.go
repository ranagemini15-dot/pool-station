package storage

import (
	"bytes"
	"context"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"sync"
	"testing"
	"time"
)

func TestS3StorePathStyleCRUDAndPresign(t *testing.T) {
	var (
		mu      sync.Mutex
		objects = make(map[string][]byte)
		types   = make(map[string]string)
	)

	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		auth := r.Header.Get("Authorization")
		if !strings.HasPrefix(auth, "AWS4-HMAC-SHA256 Credential=testkey/") {
			t.Errorf("unexpected Authorization header: %q", auth)
			http.Error(w, "forbidden", http.StatusForbidden)
			return
		}
		if r.Header.Get("x-amz-date") == "" || r.Header.Get("x-amz-content-sha256") == "" {
			t.Errorf("missing required x-amz headers")
			http.Error(w, "bad request", http.StatusBadRequest)
			return
		}

		mu.Lock()
		defer mu.Unlock()

		switch r.Method {
		case http.MethodHead:
			if r.URL.Path == "/pool-station-media" {
				w.WriteHeader(http.StatusOK)
				return
			}
			http.NotFound(w, r)
		case http.MethodPut:
			body, err := io.ReadAll(r.Body)
			if err != nil {
				http.Error(w, err.Error(), http.StatusInternalServerError)
				return
			}
			objects[r.URL.Path] = body
			types[r.URL.Path] = r.Header.Get("Content-Type")
			w.WriteHeader(http.StatusOK)
		case http.MethodGet:
			data, ok := objects[r.URL.Path]
			if !ok {
				http.NotFound(w, r)
				return
			}
			w.Header().Set("Content-Type", types[r.URL.Path])
			w.WriteHeader(http.StatusOK)
			_, _ = w.Write(data)
		case http.MethodDelete:
			delete(objects, r.URL.Path)
			w.WriteHeader(http.StatusNoContent)
		default:
			http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		}
	}))
	defer srv.Close()

	store, err := NewS3Store(S3Config{
		Provider:     "MINIO",
		Endpoint:     srv.URL,
		Bucket:       "pool-station-media",
		Region:       "us-east-1",
		AccessKey:    "testkey",
		SecretKey:    "testsecret",
		UsePathStyle: true,
	})
	if err != nil {
		t.Fatalf("NewS3Store failed: %v", err)
	}

	ctx := context.Background()
	if err := store.HealthCheck(ctx); err != nil {
		t.Fatalf("HealthCheck failed: %v", err)
	}

	payload := []byte("fake-jpeg-bytes")
	key := "11111111-1111-1111-1111-111111111111/receipts/202612/test-img.jpg"
	if err := store.Put(ctx, key, payload, "image/jpeg"); err != nil {
		t.Fatalf("Put failed: %v", err)
	}

	obj, err := store.Get(ctx, key)
	if err != nil {
		t.Fatalf("Get failed: %v", err)
	}
	got, _ := io.ReadAll(obj.Body)
	_ = obj.Body.Close()
	if !bytes.Equal(got, payload) {
		t.Fatalf("body mismatch: got %q, want %q", got, payload)
	}
	if obj.ContentType != "image/jpeg" {
		t.Fatalf("content type mismatch: got %q", obj.ContentType)
	}

	presigned, err := store.PresignGetURL(key, 15*time.Minute)
	if err != nil {
		t.Fatalf("PresignGetURL failed: %v", err)
	}
	u, err := url.Parse(presigned)
	if err != nil {
		t.Fatalf("parse presigned url: %v", err)
	}
	for _, param := range []string{"X-Amz-Algorithm", "X-Amz-Credential", "X-Amz-Date", "X-Amz-Expires", "X-Amz-SignedHeaders", "X-Amz-Signature"} {
		if u.Query().Get(param) == "" {
			t.Errorf("missing query param %s in %s", param, presigned)
		}
	}
	if !strings.HasPrefix(u.Path, "/pool-station-media/") {
		t.Errorf("unexpected presigned path: %s", u.Path)
	}

	if err := store.Delete(ctx, key); err != nil {
		t.Fatalf("Delete failed: %v", err)
	}
	if _, err := store.Get(ctx, key); !errors.Is(err, ErrNotFound) {
		t.Fatalf("expected ErrNotFound after delete, got %v", err)
	}
}

func TestS3StoreVirtualHostedPresign(t *testing.T) {
	store, err := NewS3Store(S3Config{
		Provider:     "AWS_S3",
		Endpoint:     "https://s3.ap-southeast-1.amazonaws.com",
		Bucket:       "my-fleet-bucket",
		Region:       "ap-southeast-1",
		AccessKey:    "AKIAEXAMPLE",
		SecretKey:    "SECRETEXAMPLE",
		UsePathStyle: false,
	})
	if err != nil {
		t.Fatalf("NewS3Store virtual-hosted failed: %v", err)
	}
	presigned, err := store.PresignGetURL("tenant/receipts/a.jpg", 10*time.Minute)
	if err != nil {
		t.Fatalf("PresignGetURL failed: %v", err)
	}
	u, err := url.Parse(presigned)
	if err != nil {
		t.Fatalf("parse url failed: %v", err)
	}
	if u.Host != "my-fleet-bucket.s3.ap-southeast-1.amazonaws.com" {
		t.Fatalf("expected virtual-hosted bucket subdomain, got %s", u.Host)
	}
	if u.Path != "/tenant/receipts/a.jpg" {
		t.Fatalf("unexpected path: %s", u.Path)
	}
}

func TestLocalStoreCRUDAndTraversalProtection(t *testing.T) {
	dir := t.TempDir()
	store, err := NewLocalStore(dir)
	if err != nil {
		t.Fatalf("NewLocalStore failed: %v", err)
	}
	ctx := context.Background()
	if err := store.HealthCheck(ctx); err != nil {
		t.Fatalf("HealthCheck failed: %v", err)
	}

	key := "tenant/receipts/202612/file.jpg"
	data := []byte("local-image-content")
	if err := store.Put(ctx, key, data, "image/jpeg"); err != nil {
		t.Fatalf("Put failed: %v", err)
	}
	obj, err := store.Get(ctx, key)
	if err != nil {
		t.Fatalf("Get failed: %v", err)
	}
	got, _ := io.ReadAll(obj.Body)
	_ = obj.Body.Close()
	if !bytes.Equal(got, data) {
		t.Fatalf("body mismatch: %q vs %q", got, data)
	}
	if err := store.Delete(ctx, key); err != nil {
		t.Fatalf("Delete failed: %v", err)
	}
	if _, err := store.Get(ctx, key); !errors.Is(err, ErrNotFound) {
		t.Fatalf("expected ErrNotFound, got %v", err)
	}

	if err := store.Put(ctx, "../escape.txt", []byte("nope"), "text/plain"); err == nil {
		t.Fatalf("expected traversal error")
	}
	if _, err := store.Get(ctx, `..\..\escape.txt`); err == nil {
		t.Fatalf("expected backslash traversal error")
	}
}
