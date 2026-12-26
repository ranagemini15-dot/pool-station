package middleware

import (
	"bytes"
	"context"
	"errors"
	"log"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/pkg"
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

var (
	defaultIdempotencyStore = &idempotencyStore{
		entries: make(map[string]idempotencyRecord),
		ttl:     24 * time.Hour,
	}
	idempotencyPoolMu sync.RWMutex
	idempotencyPool   *pgxpool.Pool
	keyLockMu         sync.Mutex
	keyLocks          = make(map[string]*sync.Mutex)
)

// SetIdempotencyPool enables persistent PostgreSQL-backed idempotency storage (sys_idempotency_keys).
func SetIdempotencyPool(pool *pgxpool.Pool) {
	idempotencyPoolMu.Lock()
	idempotencyPool = pool
	idempotencyPoolMu.Unlock()
}

func getIdempotencyPool() *pgxpool.Pool {
	idempotencyPoolMu.RLock()
	p := idempotencyPool
	idempotencyPoolMu.RUnlock()
	return p
}

func lockIdempotencyKey(cacheKey string) func() {
	keyLockMu.Lock()
	l, ok := keyLocks[cacheKey]
	if !ok {
		l = &sync.Mutex{}
		keyLocks[cacheKey] = l
	}
	keyLockMu.Unlock()
	l.Lock()
	return func() {
		l.Unlock()
		keyLockMu.Lock()
		if len(keyLocks) > 4096 {
			delete(keyLocks, cacheKey)
		}
		keyLockMu.Unlock()
	}
}

// StartIdempotencyCleanup periodically removes expired rows from sys_idempotency_keys per active tenant (RLS-safe).
func StartIdempotencyCleanup(ctx context.Context, pool *pgxpool.Pool) {
	if pool == nil {
		return
	}
	ticker := time.NewTicker(1 * time.Hour)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			runIdempotencyCleanup(ctx, pool)
		}
	}
}

func runIdempotencyCleanup(ctx context.Context, pool *pgxpool.Pool) {
	cctx, cancel := context.WithTimeout(ctx, 20*time.Second)
	defer cancel()

	rows, err := pool.Query(cctx, `SELECT id FROM sys_tenants WHERE is_active = TRUE`)
	if err != nil {
		return
	}
	var tenantIDs []uuid.UUID
	for rows.Next() {
		var tid uuid.UUID
		if sErr := rows.Scan(&tid); sErr == nil {
			tenantIDs = append(tenantIDs, tid)
		}
	}
	rows.Close()

	for _, tid := range tenantIDs {
		_ = pkg.WithTenantTx(cctx, pool, tid, func(tx pgx.Tx) error {
			_, err := tx.Exec(cctx, `DELETE FROM sys_idempotency_keys WHERE tenant_id = $1 AND expires_at <= NOW()`, tid)
			return err
		})
	}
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

func loadIdempotencyPG(ctx context.Context, pool *pgxpool.Pool, tenantID uuid.UUID, method, path, key string) (idempotencyRecord, bool) {
	var rec idempotencyRecord
	err := pkg.WithTenantTx(ctx, pool, tenantID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT status_code, content_type, response_body, expires_at
			FROM sys_idempotency_keys
			WHERE tenant_id = $1 AND method = $2 AND path = $3 AND idempotency_key = $4
			  AND expires_at > NOW()
		`, tenantID, method, path, key).Scan(&rec.status, &rec.contentType, &rec.body, &rec.expiresAt)
	})
	if err != nil {
		if !errors.Is(err, pgx.ErrNoRows) {
			log.Printf("INFO: idempotency pg read fallback: %v", err)
		}
		return idempotencyRecord{}, false
	}
	return rec, true
}

func saveIdempotencyPG(ctx context.Context, pool *pgxpool.Pool, tenantID uuid.UUID, method, path, key string, rec idempotencyRecord) {
	ct := rec.contentType
	if ct == "" {
		ct = "application/json; charset=utf-8"
	}
	_ = pkg.WithTenantTx(ctx, pool, tenantID, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `
			INSERT INTO sys_idempotency_keys (
				tenant_id, method, path, idempotency_key,
				status_code, content_type, response_body, expires_at
			) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
			ON CONFLICT (tenant_id, method, path, idempotency_key) DO NOTHING
		`, tenantID, method, path, key, rec.status, ct, rec.body, rec.expiresAt)
		return err
	})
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

func writeReplayed(w http.ResponseWriter, rec idempotencyRecord) {
	if rec.contentType != "" {
		w.Header().Set("Content-Type", rec.contentType)
	} else {
		w.Header().Set("Content-Type", "application/json; charset=utf-8")
	}
	w.Header().Set("X-Idempotency-Replayed", "true")
	w.WriteHeader(rec.status)
	_, _ = w.Write(rec.body)
}

// Idempotency replays cached JSON responses for duplicate POST requests carrying the same Idempotency-Key.
// Uses PostgreSQL sys_idempotency_keys when configured, with in-memory fallback.
func Idempotency(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		key := strings.TrimSpace(r.Header.Get("Idempotency-Key"))
		if key == "" || r.Method != http.MethodPost {
			next.ServeHTTP(w, r)
			return
		}
		if len(key) > 160 {
			key = key[:160]
		}

		var tenantID uuid.UUID
		tenantScope := "public"
		if meta, ok := GetRequestMeta(r.Context()); ok && meta.TenantID != uuid.Nil {
			tenantID = meta.TenantID
			tenantScope = meta.TenantID.String()
		}
		cacheKey := tenantScope + "|" + r.Method + "|" + r.URL.Path + "|" + key

		unlock := lockIdempotencyKey(cacheKey)
		defer unlock()

		if rec, found := defaultIdempotencyStore.get(cacheKey); found {
			writeReplayed(w, rec)
			return
		}
		pool := getIdempotencyPool()
		if pool != nil && tenantID != uuid.Nil {
			if rec, found := loadIdempotencyPG(r.Context(), pool, tenantID, r.Method, r.URL.Path, key); found {
				defaultIdempotencyStore.set(cacheKey, rec)
				writeReplayed(w, rec)
				return
			}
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
			rec := idempotencyRecord{
				status:      cw.status,
				contentType: cw.Header().Get("Content-Type"),
				body:        append([]byte(nil), cw.buf.Bytes()...),
				expiresAt:   time.Now().UTC().Add(defaultIdempotencyStore.ttl),
			}
			defaultIdempotencyStore.set(cacheKey, rec)
			if pool != nil && tenantID != uuid.Nil {
				saveIdempotencyPG(r.Context(), pool, tenantID, r.Method, r.URL.Path, key, rec)
			}
		}
	})
}
