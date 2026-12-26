package storage

import (
	"context"
	"errors"
	"log"
	"strings"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/pkg"
)

const resolverCacheTTL = 60 * time.Second

// ResolvedStorage represents the active storage driver for a specific tenant.
type ResolvedStorage struct {
	Store             ObjectStorage
	FallbackLocalRead bool
	PresignTTL        time.Duration
}

type cachedEntry struct {
	resolved  ResolvedStorage
	expiresAt time.Time
}

// Resolver dynamically loads per-tenant object storage configuration from sys_storage_settings,
// enabling hot-swapping between MinIO, RustFS, GCS, AWS S3, Cloudflare R2, and Local disk without restarts.
type Resolver struct {
	pool              *pgxpool.Pool
	encKey            []byte
	defaultStore      ObjectStorage
	localFallback     *LocalStore
	defaultPresignTTL time.Duration

	mu    sync.RWMutex
	cache map[uuid.UUID]cachedEntry
}

// NewResolver constructs a dynamic tenant-aware storage Resolver.
func NewResolver(
	pool *pgxpool.Pool,
	encKey []byte,
	defaultStore ObjectStorage,
	localFallback *LocalStore,
	defaultPresignTTL time.Duration,
) *Resolver {
	if defaultPresignTTL < time.Minute {
		defaultPresignTTL = 15 * time.Minute
	}
	if defaultStore == nil && localFallback != nil {
		defaultStore = localFallback
	}
	return &Resolver{
		pool:              pool,
		encKey:            encKey,
		defaultStore:      defaultStore,
		localFallback:     localFallback,
		defaultPresignTTL: defaultPresignTTL,
		cache:             make(map[uuid.UUID]cachedEntry),
	}
}

// LocalStore returns the local disk store used for fallback reads of pre-migration files.
func (r *Resolver) LocalStore() *LocalStore {
	return r.localFallback
}

// DefaultStore returns the process-level fallback storage configured via environment variables.
func (r *Resolver) DefaultStore() ObjectStorage {
	return r.defaultStore
}

// Invalidate drops cached storage configuration for tenantID so updates take effect immediately.
func (r *Resolver) Invalidate(tenantID uuid.UUID) {
	r.mu.Lock()
	delete(r.cache, tenantID)
	r.mu.Unlock()
}

// ForTenant returns the active ObjectStorage configuration for tenantID.
func (r *Resolver) ForTenant(ctx context.Context, tenantID uuid.UUID) ResolvedStorage {
	fallback := ResolvedStorage{
		Store:             r.defaultStore,
		FallbackLocalRead: true,
		PresignTTL:        r.defaultPresignTTL,
	}
	if tenantID == uuid.Nil || r.pool == nil {
		return fallback
	}

	now := time.Now().UTC()
	r.mu.RLock()
	entry, ok := r.cache[tenantID]
	r.mu.RUnlock()
	if ok && now.Before(entry.expiresAt) {
		return entry.resolved
	}

	resolved := r.loadFromDB(ctx, tenantID, fallback)
	r.mu.Lock()
	r.cache[tenantID] = cachedEntry{
		resolved:  resolved,
		expiresAt: now.Add(resolverCacheTTL),
	}
	r.mu.Unlock()
	return resolved
}

func (r *Resolver) loadFromDB(ctx context.Context, tenantID uuid.UUID, fallback ResolvedStorage) ResolvedStorage {
	var (
		provider          string
		endpoint          string
		bucket            string
		region            string
		accessKeyEnc      string
		secretKeyEnc      string
		usePathStyle      bool
		publicBaseURL     string
		presignTTLMinutes int
		fallbackLocalRead bool
		isActive          bool
	)

	err := pkg.WithTenantTx(ctx, r.pool, tenantID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT provider, endpoint, bucket, region,
			       access_key_enc, secret_key_enc,
			       use_path_style, public_base_url,
			       presign_ttl_minutes, fallback_local_read, is_active
			FROM sys_storage_settings
			WHERE tenant_id = $1
		`, tenantID).Scan(
			&provider, &endpoint, &bucket, &region,
			&accessKeyEnc, &secretKeyEnc,
			&usePathStyle, &publicBaseURL,
			&presignTTLMinutes, &fallbackLocalRead, &isActive,
		)
	})
	if err != nil {
		if !errors.Is(err, pgx.ErrNoRows) {
			log.Printf("INFO: storage resolver fallback ke default (%s) untuk tenant %s: %v", r.defaultStore.Provider(), tenantID, err)
		}
		return fallback
	}

	ttl := time.Duration(presignTTLMinutes) * time.Minute
	if ttl < time.Minute {
		ttl = r.defaultPresignTTL
	}

	upperProvider := strings.ToUpper(strings.TrimSpace(provider))
	if !isActive || upperProvider == "" || upperProvider == "LOCAL" {
		if r.localFallback != nil {
			return ResolvedStorage{
				Store:             r.localFallback,
				FallbackLocalRead: fallbackLocalRead,
				PresignTTL:        ttl,
			}
		}
		return fallback
	}

	if strings.TrimSpace(accessKeyEnc) == "" || strings.TrimSpace(secretKeyEnc) == "" {
		log.Printf("WARNING: kredensial S3 tenant %s belum lengkap; fallback ke %s", tenantID, r.defaultStore.Provider())
		return fallback
	}

	accessKey, decErr1 := pkg.DecryptAESGCM(r.encKey, accessKeyEnc)
	secretKey, decErr2 := pkg.DecryptAESGCM(r.encKey, secretKeyEnc)
	if decErr1 != nil || decErr2 != nil {
		log.Printf("WARNING: gagal mendekripsi kredensial S3 tenant %s; fallback ke %s", tenantID, r.defaultStore.Provider())
		return fallback
	}

	s3Store, s3Err := NewS3Store(S3Config{
		Provider:      upperProvider,
		Endpoint:      endpoint,
		Bucket:        bucket,
		Region:        region,
		AccessKey:     accessKey,
		SecretKey:     secretKey,
		UsePathStyle:  usePathStyle,
		PublicBaseURL: publicBaseURL,
	})
	if s3Err != nil {
		log.Printf("WARNING: konfigurasi S3 tenant %s tidak valid (%v); fallback ke %s", tenantID, s3Err, r.defaultStore.Provider())
		return fallback
	}

	return ResolvedStorage{
		Store:             s3Store,
		FallbackLocalRead: fallbackLocalRead,
		PresignTTL:        ttl,
	}
}
