package emp

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// Service implements employee queries, driver availability checks, and HRIS webhooks.
type Service struct {
	pool          *pgxpool.Pool
	repo          *Repository
	webhookSecret string
}

// NewService creates a new emp Service.
func NewService(pool *pgxpool.Pool, repo *Repository, webhookSecret string) *Service {
	return &Service{
		pool:          pool,
		repo:          repo,
		webhookSecret: webhookSecret,
	}
}

// VerifyHRISSignature validates X-HRIS-Signature header ("sha256=<hex>") via HMAC-SHA256.
func (s *Service) VerifyHRISSignature(rawBody []byte, signatureHeader string) bool {
	if s.webhookSecret == "" {
		return false
	}
	sig := strings.TrimSpace(signatureHeader)
	if !strings.HasPrefix(strings.ToLower(sig), "sha256=") {
		return false
	}
	providedHex := strings.TrimSpace(sig[7:])
	provided, err := hex.DecodeString(providedHex)
	if err != nil {
		return false
	}

	mac := hmac.New(sha256.New, []byte(s.webhookSecret))
	mac.Write(rawBody)
	expected := mac.Sum(nil)

	return hmac.Equal(provided, expected)
}

// ListEmployees returns paginated employees cached from HRIS for the active tenant.
func (s *Service) ListEmployees(ctx context.Context, filter ListEmployeesFilter) ([]Employee, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	if filter.Status != "" {
		filter.Status = strings.ToUpper(strings.TrimSpace(filter.Status))
		switch filter.Status {
		case "ACTIVE", "RESIGNED", "INACTIVE", "SUSPENDED":
		default:
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "Filter status karyawan tidak valid")
		}
	}
	if filter.Role != "" {
		filter.Role = strings.ToUpper(strings.TrimSpace(filter.Role))
		switch filter.Role {
		case "SUPER_ADMIN", "ADMIN_GA", "APPROVER", "SECURITY", "DRIVER", "USER":
		default:
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_ROLE", "Filter role karyawan tidak valid")
		}
	}
	filter.Department = strings.TrimSpace(filter.Department)
	filter.Search = strings.TrimSpace(filter.Search)

	if filter.Page <= 0 {
		filter.Page = 1
	}
	if filter.Limit <= 0 {
		filter.Limit = 20
	} else if filter.Limit > 1000 {
		filter.Limit = 1000
	}

	if middleware.IsDriverOnly(meta) || middleware.IsUserOnly(meta) {
		if meta.UserID == nil {
			return []Employee{}, pkg.ApiMeta{Page: filter.Page, Limit: filter.Limit, Total: 0}, nil
		}
		filter.OnlyUserID = meta.UserID
	}

	var (
		items []Employee
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListEmployees(ctx, tx, meta.TenantID, filter)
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

// ListDrivers returns all active internal drivers registered for the active tenant.
func (s *Service) ListDrivers(ctx context.Context) ([]AvailableDriver, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var driverUserID *uuid.UUID
	if middleware.IsDriverOnly(meta) {
		if meta.UserID == nil {
			return []AvailableDriver{}, nil
		}
		driverUserID = meta.UserID
	}

	var drivers []AvailableDriver
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		items, err := s.repo.ListDrivers(ctx, tx, meta.TenantID, driverUserID)
		if err != nil {
			return err
		}
		drivers = items
		return nil
	})
	if err != nil {
		return nil, err
	}
	return drivers, nil
}

// ListAvailableDrivers returns internal drivers available in [start, end] (ignoring regular SHIFT).
func (s *Service) ListAvailableDrivers(ctx context.Context, start, end time.Time) ([]AvailableDriver, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if !end.After(start) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "end_time harus lebih besar dari start_time")
	}

	var driverUserID *uuid.UUID
	if middleware.IsDriverOnly(meta) {
		if meta.UserID == nil {
			return []AvailableDriver{}, nil
		}
		driverUserID = meta.UserID
	}

	var drivers []AvailableDriver
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		bufferMinutes, err := s.repo.GetBufferMinutes(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		blockedEnd := end.Add(time.Duration(bufferMinutes) * time.Minute)
		items, err := s.repo.ListAvailableDrivers(ctx, tx, meta.TenantID, start, end, blockedEnd, driverUserID)
		if err != nil {
			return err
		}
		drivers = items
		return nil
	})
	if err != nil {
		return nil, err
	}
	return drivers, nil
}

// SyncEmployeeFromWebhook handles employee upsert and auto-offboarding from HRIS.
func (s *Service) SyncEmployeeFromWebhook(ctx context.Context, payload HrisEmployeeWebhookPayload, ip, userAgent string) (*HrisEmployeeWebhookResult, error) {
	payload.EventID = strings.TrimSpace(payload.EventID)
	payload.TenantCode = strings.TrimSpace(payload.TenantCode)
	payload.EmployeeID = strings.TrimSpace(payload.EmployeeID)
	payload.Status = strings.ToUpper(strings.TrimSpace(payload.Status))

	if payload.EventID == "" || payload.TenantCode == "" || payload.EmployeeID == "" || payload.Status == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "event_id, tenant_code, employee_id, dan status wajib diisi")
	}
	switch payload.Status {
	case "ACTIVE", "RESIGNED", "INACTIVE", "SUSPENDED":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "status karyawan harus ACTIVE, RESIGNED, INACTIVE, atau SUSPENDED")
	}

	tenantID, err := s.repo.ResolveTenantIDByCode(ctx, s.pool, payload.TenantCode)
	if err != nil {
		return nil, err
	}
	if tenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant dengan kode tersebut tidak ditemukan atau tidak aktif")
	}

	var result *HrisEmployeeWebhookResult
	err = pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		existing, err := s.repo.GetEmployeeByCode(ctx, tx, tenantID, payload.EmployeeID)
		if err != nil {
			return err
		}

		var saved *Employee
		if existing != nil {
			saved, err = s.repo.UpdateEmployeeFromHRIS(ctx, tx, existing.ID, payload)
		} else {
			if payload.FullName == nil || strings.TrimSpace(*payload.FullName) == "" || payload.Email == nil || strings.TrimSpace(*payload.Email) == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "full_name dan email wajib diisi untuk karyawan baru")
			}
			saved, err = s.repo.InsertEmployeeFromHRIS(ctx, tx, tenantID, payload)
		}
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "EMPLOYEE_DUPLICATE", "Email atau employee_id sudah terdaftar", err)
			}
			return err
		}

		var cancelledCount int64
		var driverDisabled bool
		if payload.Status != "ACTIVE" {
			cancelledCount, driverDisabled, err = s.repo.AutoOffboardEmployee(ctx, tx, tenantID, saved.ID)
			if err != nil {
				return err
			}
		} else if strings.EqualFold(saved.Role, "DRIVER") {
			if err := s.repo.EnsureDriverProfile(ctx, tx, tenantID, saved.ID); err != nil {
				return err
			}
		}

		var before any
		if existing != nil {
			before = existing
		}
		if err := aud.WriteLog(ctx, tx, aud.AuditEntry{
			TenantID:   tenantID,
			ActorType:  "HRIS_WEBHOOK",
			ActorRole:  "SYSTEM",
			Module:     "emp",
			Action:     "HRIS_EMPLOYEE_SYNCED",
			EntityType: "emp_user",
			EntityID:   saved.ID.String(),
			BeforeData: before,
			AfterData: map[string]any{
				"employee":                 saved,
				"cancelled_bookings_count": cancelledCount,
				"driver_disabled":          driverDisabled,
			},
			Reason:    payload.EventID,
			IPAddress: ip,
			UserAgent: userAgent,
			Platform:  "API",
		}); err != nil {
			return err
		}

		result = &HrisEmployeeWebhookResult{
			Employee:               saved,
			CancelledBookingsCount: cancelledCount,
			DriverDisabled:         driverDisabled,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}

// SyncDriverSchedulesFromWebhook upserts SHIFT/LEAVE/SICK/PERMIT/OFF rows from HRIS.
func (s *Service) SyncDriverSchedulesFromWebhook(ctx context.Context, payload HrisDriverScheduleWebhookPayload, ip, userAgent string) ([]DriverSchedule, error) {
	payload.EventID = strings.TrimSpace(payload.EventID)
	payload.TenantCode = strings.TrimSpace(payload.TenantCode)
	payload.EmployeeID = strings.TrimSpace(payload.EmployeeID)

	if payload.EventID == "" || payload.TenantCode == "" || payload.EmployeeID == "" || len(payload.Schedules) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "event_id, tenant_code, employee_id, dan minimal 1 schedules wajib diisi")
	}

	for i := range payload.Schedules {
		item := &payload.Schedules[i]
		item.HRISRefID = strings.TrimSpace(item.HRISRefID)
		item.ScheduleType = strings.ToUpper(strings.TrimSpace(item.ScheduleType))
		if item.HRISRefID == "" {
			return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "hris_ref_id wajib diisi pada setiap jadwal")
		}
		switch item.ScheduleType {
		case "SHIFT", "LEAVE", "SICK", "PERMIT", "OFF":
		default:
			return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_SCHEDULE_TYPE", "schedule_type harus SHIFT, LEAVE, SICK, PERMIT, atau OFF")
		}
		if item.StartTime.IsZero() || item.EndTime.IsZero() || !item.EndTime.After(item.StartTime) {
			return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "end_time harus lebih besar dari start_time pada setiap jadwal")
		}
	}

	tenantID, err := s.repo.ResolveTenantIDByCode(ctx, s.pool, payload.TenantCode)
	if err != nil {
		return nil, err
	}
	if tenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant dengan kode tersebut tidak ditemukan atau tidak aktif")
	}

	var saved []DriverSchedule
	err = pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		driverID, found, err := s.repo.FindDriverIDByEmployeeCode(ctx, tx, tenantID, payload.EmployeeID)
		if err != nil {
			return err
		}
		if !found {
			return pkg.NewAppError(http.StatusNotFound, "DRIVER_NOT_FOUND", "Supir dengan employee_id tersebut tidak ditemukan")
		}

		synced := make([]DriverSchedule, 0, len(payload.Schedules))
		for _, item := range payload.Schedules {
			ds, err := s.repo.UpsertDriverSchedule(ctx, tx, tenantID, driverID, item)
			if err != nil {
				return err
			}
			synced = append(synced, ds)
		}

		if err := aud.WriteLog(ctx, tx, aud.AuditEntry{
			TenantID:   tenantID,
			ActorType:  "HRIS_WEBHOOK",
			ActorRole:  "SYSTEM",
			Module:     "emp",
			Action:     "HRIS_DRIVER_SCHEDULES_SYNCED",
			EntityType: "emp_driver",
			EntityID:   driverID.String(),
			AfterData:  synced,
			Reason:     payload.EventID,
			IPAddress:  ip,
			UserAgent:  userAgent,
			Platform:   "API",
		}); err != nil {
			return err
		}

		saved = synced
		return nil
	})
	if err != nil {
		return nil, err
	}
	return saved, nil
}

// ListDriverSchedules returns paginated driver schedules for the active tenant.
func (s *Service) ListDriverSchedules(ctx context.Context, filter ListDriverSchedulesFilter) ([]DriverScheduleView, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if filter.ScheduleType != "" {
		filter.ScheduleType = strings.ToUpper(strings.TrimSpace(filter.ScheduleType))
		switch filter.ScheduleType {
		case "SHIFT", "LEAVE", "SICK", "PERMIT", "OFF":
		default:
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_SCHEDULE_TYPE", "schedule_type harus SHIFT, LEAVE, SICK, PERMIT, atau OFF")
		}
	}
	if filter.Page <= 0 {
		filter.Page = 1
	}
	if filter.Limit <= 0 {
		filter.Limit = 50
	} else if filter.Limit > 200 {
		filter.Limit = 200
	}
	if middleware.IsDriverOnly(meta) {
		if meta.UserID == nil {
			return []DriverScheduleView{}, pkg.ApiMeta{Page: filter.Page, Limit: filter.Limit, Total: 0}, nil
		}
		filter.DriverUserID = meta.UserID
		filter.DriverID = nil
	}

	var (
		items []DriverScheduleView
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListDriverSchedules(ctx, tx, meta.TenantID, filter)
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
