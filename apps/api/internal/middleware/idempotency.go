package middleware

import (
	"bytes"
	"net/http"
	"strings"
	"sync"
	"time"
)

type idempotencyRecord struct {
	status      int
	contentType string
	body        []byte
	expiresAt   time.Time
}

type idempotencyStore struct {
	mu      sync.RWMutex
	entries map[string]idempotencyRecord
	ttl     time.Duration
}

var defaultIdempotencyStore = &idempotencyStore{
	entries: make(map[string]idempotencyRecord),
	ttl:     24 * time.Hour,
}

func (s *idempotencyStore) get(key string) (idempotencyRecord, bool) {
	s.mu.RLock()
	rec, ok := s.entries[key]
	s.mu.RUnlock()
	if !ok {
		return idempotencyRecord{}, false
	}
	if time.Now().UTC().After(rec.expiresAt) {
		s.mu.Lock()
		delete(s.entries, key)
		s.mu.Unlock()
		return idempotencyRecord{}, false
	}
	return rec, true
}

func (s *idempotencyStore) set(key string, rec idempotencyRecord) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if len(s.entries) > 5000 {
		now := time.Now().UTC()
		for k, v := range s.entries {
			if now.After(v.expiresAt) {
				delete(s.entries, k)
			}
		}
	}
	rec.expiresAt = time.Now().UTC().Add(s.ttl)
	s.entries[key] = rec
}

type captureResponseWriter struct {
	http.ResponseWriter
	status int
	buf    bytes.Buffer
}

func (c *captureResponseWriter) WriteHeader(code int) {
	c.status = code
	c.ResponseWriter.WriteHeader(code)
}

func (c *captureResponseWriter) Write(p []byte) (int, error) {
	c.buf.Write(p)
	return c.ResponseWriter.Write(p)
}

// Idempotency replays cached JSON responses for duplicate POST requests carrying the same Idempotency-Key.
func Idempotency(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		key := strings.TrimSpace(r.Header.Get("Idempotency-Key"))
		if key == "" || r.Method != http.MethodPost {
			next.ServeHTTP(w, r)
			return
		}

		tenantScope := "public"
		if meta, ok := GetRequestMeta(r.Context()); ok {
			tenantScope = meta.TenantID.String()
		}
		cacheKey := tenantScope + "|" + r.Method + "|" + r.URL.Path + "|" + key

		if rec, found := defaultIdempotencyStore.get(cacheKey); found {
			if rec.contentType != "" {
				w.Header().Set("Content-Type", rec.contentType)
			} else {
				w.Header().Set("Content-Type", "application/json; charset=utf-8")
			}
			w.Header().Set("X-Idempotency-Replayed", "true")
			w.WriteHeader(rec.status)
			_, _ = w.Write(rec.body)
			return
		}

		cw := &captureResponseWriter{
			ResponseWriter: w,
			status:         http.StatusOK,
		}
		next.ServeHTTP(cw, r)

		// Cache deterministic outcomes (success, accepted & conflict).
		if cw.status == http.StatusOK ||
			cw.status == http.StatusCreated ||
			cw.status == http.StatusAccepted ||
			cw.status == http.StatusConflict {
			defaultIdempotencyStore.set(cacheKey, idempotencyRecord{
				status:      cw.status,
				contentType: cw.Header().Get("Content-Type"),
				body:        append([]byte(nil), cw.buf.Bytes()...),
			})
		}
	})
}
