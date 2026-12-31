package aud

import (
	"bytes"
	"context"
	"encoding/csv"
	"encoding/json"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/pkg"
)

// Service provides read-only audit log queries and audited PII access.
type Service struct {
	pool         *pgxpool.Pool
	repo         *Repository
	mediaSignKey []byte
}

// SetMediaSigningKey configures the HMAC key used to sign KTP/SIM proxy URLs on PII access.
func (s *Service) SetMediaSigningKey(key []byte) {
	s.mediaSignKey = key
}

// NewService creates a new aud Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{pool: pool, repo: repo}
}

// ListAuditLogs returns read-only paginated audit logs for the active tenant.
func (s *Service) ListAuditLogs(ctx context.Context, filter ListAuditLogsFilter) ([]AuditLog, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	if filter.Page <= 0 {
		filter.Page = 1
	}
	if filter.Limit <= 0 {
		filter.Limit = 20
	} else if filter.Limit > 200 {
		filter.Limit = 200
	}

	var (
		items []AuditLog
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListAuditLogs(ctx, tx, meta.TenantID, filter)
		if err != nil {
			return err
		}
		items = rows
		total = count
		return nil
	})
	if err != nil {
		return nil, pkg.ApiMeta{}, err
	}
	return items, pkg.ApiMeta{Page: filter.Page, Limit: filter.Limit, Total: total}, nil
}

// AccessBookingPII returns external driver PII for a booking and writes a mandatory PII_VIEWED audit log.
func (s *Service) AccessBookingPII(ctx context.Context, bookingID uuid.UUID, reason string) (*BookingPIIRecord, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mengakses data PII")
	}

	var rec *BookingPIIRecord
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		pii, err := s.repo.GetBookingPII(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if pii == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}
		if pii.DriverMode != "EXTERNAL_DRIVER" {
			return pkg.NewAppError(http.StatusBadRequest, "NOT_EXTERNAL_DRIVER", "Data PII KTP/SIM hanya berlaku untuk booking EXTERNAL_DRIVER")
		}
		if pii.PIIExpiresAt != nil && time.Now().UTC().After(pii.PIIExpiresAt.UTC()) {
			return pkg.NewAppError(http.StatusGone, "PII_EXPIRED", "Masa retensi data PII KTP/SIM telah berakhir")
		}

		if reason == "" {
			reason = "Akses dokumen KTP/SIM EXTERNAL_DRIVER"
		}
		entry := NewEntryFromContext(
			ctx,
			"aud",
			"PII_VIEWED",
			"bkg_bookings",
			bookingID.String(),
			nil,
			map[string]any{
				"booking_code": pii.BookingCode,
				"ktp_url":      pii.ExternalDriverKTPURL,
				"sim_url":      pii.ExternalDriverSIMURL,
			},
			reason,
		)
		if err := WriteLog(ctx, tx, entry); err != nil {
			return err
		}

		rec = pii
		return nil
	})
	if err != nil {
		return nil, err
	}
	if rec != nil && len(s.mediaSignKey) > 0 {
		if rec.ExternalDriverKTPURL != nil && strings.TrimSpace(*rec.ExternalDriverKTPURL) != "" {
			signed := pkg.SignMediaProxyURL(s.mediaSignKey, *rec.ExternalDriverKTPURL, 30*time.Minute)
			rec.ExternalDriverKTPURL = &signed
		}
		if rec.ExternalDriverSIMURL != nil && strings.TrimSpace(*rec.ExternalDriverSIMURL) != "" {
			signed := pkg.SignMediaProxyURL(s.mediaSignKey, *rec.ExternalDriverSIMURL, 30*time.Minute)
			rec.ExternalDriverSIMURL = &signed
		}
	}
	return rec, nil
}

// AuditEntry represents a single append-only record in aud_audit_logs.
type AuditEntry struct {
	TenantID   uuid.UUID
	ActorType  string
	ActorID    *uuid.UUID
	ActorRole  string
	Module     string
	Action     string
	EntityType string
	EntityID   string
	BeforeData any
	AfterData  any
	Reason     string
	IPAddress  string
	UserAgent  string
	Platform   string
	DeviceID   string
}

// NewEntryFromContext constructs an AuditEntry populated with request metadata from ctx.
func NewEntryFromContext(
	ctx context.Context,
	module, action, entityType, entityID string,
	before, after any,
	reason string,
) AuditEntry {
	meta, _ := middleware.GetRequestMeta(ctx)
	return AuditEntry{
		TenantID:   meta.TenantID,
		ActorType:  "USER",
		ActorID:    meta.UserID,
		ActorRole:  meta.UserRole,
		Module:     module,
		Action:     action,
		EntityType: entityType,
		EntityID:   entityID,
		BeforeData: before,
		AfterData:  after,
		Reason:     reason,
		IPAddress:  meta.IPAddress,
		UserAgent:  meta.UserAgent,
		Platform:   meta.Platform,
		DeviceID:   meta.DeviceID,
	}
}

// WriteLog performs an append-only INSERT into aud_audit_logs.
// aud_audit_logs is protected by trg_aud_audit_logs_immutable and must never be updated or deleted.
func WriteLog(ctx context.Context, tx pgx.Tx, entry AuditEntry) error {
	actorType := strings.ToUpper(strings.TrimSpace(entry.ActorType))
	if actorType == "" {
		actorType = "USER"
	}

	beforeJSON, err := marshalOptionalJSON(entry.BeforeData)
	if err != nil {
		return fmt.Errorf("marshal audit before_data: %w", err)
	}
	afterJSON, err := marshalOptionalJSON(entry.AfterData)
	if err != nil {
		return fmt.Errorf("marshal audit after_data: %w", err)
	}

	const query = `
		INSERT INTO aud_audit_logs (
			tenant_id,
			actor_type,
			actor_id,
			actor_role,
			module,
			action,
			entity_type,
			entity_id,
			before_data,
			after_data,
			reason,
			ip_address,
			user_agent,
			platform,
			device_id
		) VALUES (
			$1,
			$2::public.audit_actor_type,
			$3,
			NULLIF($4, ''),
			$5,
			$6,
			$7,
			NULLIF($8, ''),
			$9::jsonb,
			$10::jsonb,
			NULLIF($11, ''),
			NULLIF($12, '')::inet,
			NULLIF($13, ''),
			NULLIF($14, ''),
			NULLIF($15, '')
		)
	`

	_, err = tx.Exec(
		ctx,
		query,
		entry.TenantID,
		actorType,
		entry.ActorID,
		strings.TrimSpace(entry.ActorRole),
		entry.Module,
		entry.Action,
		entry.EntityType,
		strings.TrimSpace(entry.EntityID),
		beforeJSON,
		afterJSON,
		strings.TrimSpace(entry.Reason),
		strings.TrimSpace(entry.IPAddress),
		entry.UserAgent,
		strings.TrimSpace(entry.Platform),
		strings.TrimSpace(entry.DeviceID),
	)
	if err != nil {
		return fmt.Errorf("insert aud_audit_logs: %w", err)
	}

	return nil
}

func marshalOptionalJSON(v any) ([]byte, error) {
	if v == nil {
		return nil, nil
	}
	return json.Marshal(pkg.RedactSecrets(v))
}

// ExportAuditLogsCSV queries matching audit logs, writes an AUDIT_LOGS_EXPORTED log entry, and returns CSV bytes.
func (s *Service) ExportAuditLogsCSV(ctx context.Context, filter ListAuditLogsFilter) ([]byte, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header Authorization atau X-User-ID wajib diisi untuk export audit log")
	}

	filter.Page = 1
	filter.Limit = 5000

	var csvBytes []byte
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, total, err := s.repo.ListAuditLogs(ctx, tx, meta.TenantID, filter)
		if err != nil {
			return err
		}

		var buf bytes.Buffer
		w := csv.NewWriter(&buf)
		_ = w.Write([]string{
			"id", "created_at", "actor_type", "actor_id", "actor_role",
			"module", "action", "entity_type", "entity_id", "reason",
			"platform", "ip_address", "before_data", "after_data",
		})
		for _, r := range rows {
			actorID := ""
			if r.ActorID != nil {
				actorID = r.ActorID.String()
			}
			actorRole := derefStr(r.ActorRole)
			entityID := derefStr(r.EntityID)
			reason := derefStr(r.Reason)
			platform := derefStr(r.Platform)
			ipAddr := derefStr(r.IPAddress)
			_ = w.Write([]string{
				strconv.FormatInt(r.ID, 10),
				r.CreatedAt.UTC().Format(time.RFC3339),
				r.ActorType,
				actorID,
				actorRole,
				r.Module,
				r.Action,
				r.EntityType,
				entityID,
				reason,
				platform,
				ipAddr,
				string(r.BeforeData),
				string(r.AfterData),
			})
		}
		w.Flush()
		if err := w.Error(); err != nil {
			return err
		}
		csvBytes = buf.Bytes()

		return WriteLog(ctx, tx, NewEntryFromContext(
			ctx,
			"aud",
			"AUDIT_LOGS_EXPORTED",
			"aud_audit_logs",
			meta.TenantID.String(),
			nil,
			map[string]any{
				"module":        filter.Module,
				"action":        filter.Action,
				"exported_rows": len(rows),
				"total_matched": total,
			},
			"Export CSV audit log",
		))
	})
	if err != nil {
		return nil, err
	}
	return csvBytes, nil
}

func derefStr(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}
