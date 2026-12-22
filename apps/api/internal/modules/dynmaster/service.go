package dynmaster

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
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

// Service implements Dynamic Reference Items and Custom Fields (with type & required validation).
type Service struct {
	pool *pgxpool.Pool
	repo *Repository
}

// NewService creates a new dynmaster Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{pool: pool, repo: repo}
}

func (s *Service) ListReferences(ctx context.Context, category string, isActive *bool) ([]ReferenceItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []ReferenceItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListReferences(ctx, tx, meta.TenantID, strings.ToUpper(strings.TrimSpace(category)), isActive)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) CreateReference(ctx context.Context, req CreateReferenceItemRequest) (*ReferenceItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.Category = strings.ToUpper(strings.TrimSpace(req.Category))
	req.Code = strings.ToUpper(strings.TrimSpace(req.Code))
	req.Label = strings.TrimSpace(req.Label)
	if req.Category == "" || req.Code == "" || req.Label == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "category, code, dan label wajib diisi")
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}
	metaJSON := req.Metadata
	if len(metaJSON) == 0 {
		metaJSON = json.RawMessage(`{}`)
	}

	var created *ReferenceItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		item, err := s.repo.CreateReference(ctx, tx, meta.TenantID, req, isActive, metaJSON)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "REFERENCE_EXISTS", "Kombinasi category dan code sudah terdaftar", err)
			}
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "dynmaster", "REFERENCE_ITEM_CREATED", "sys_reference_items", item.ID.String(), nil, item, "")); err != nil {
			return err
		}
		created = item
		return nil
	})
	return created, err
}

func (s *Service) UpdateReference(ctx context.Context, id uuid.UUID, req UpdateReferenceItemRequest) (*ReferenceItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var updated *ReferenceItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetReferenceByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "REFERENCE_NOT_FOUND", "Item referensi tidak ditemukan")
		}
		next := *before
		if req.Label != nil {
			l := strings.TrimSpace(*req.Label)
			if l == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "label tidak boleh kosong")
			}
			next.Label = l
		}
		if req.Description != nil {
			next.Description = req.Description
		}
		if req.SortOrder != nil {
			next.SortOrder = *req.SortOrder
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		if len(req.Metadata) > 0 {
			next.Metadata = req.Metadata
		}
		after, err := s.repo.UpdateReference(ctx, tx, next)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "dynmaster", "REFERENCE_ITEM_UPDATED", "sys_reference_items", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteReference(ctx context.Context, id uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetReferenceByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "REFERENCE_NOT_FOUND", "Item referensi tidak ditemukan")
		}
		if before.IsSystem {
			return pkg.NewAppError(http.StatusConflict, "SYSTEM_REFERENCE_PROTECTED", "Item referensi sistem tidak dapat dihapus; silakan nonaktifkan via PATCH is_active=false")
		}
		if err := s.repo.DeleteReference(ctx, tx, meta.TenantID, id); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "dynmaster", "REFERENCE_ITEM_DELETED", "sys_reference_items", id.String(), before, nil, ""))
	})
}

func (s *Service) ListCustomFieldDefs(ctx context.Context, entityType string, isActive *bool) ([]CustomFieldDef, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	et := strings.ToUpper(strings.TrimSpace(entityType))
	if et != "" && !isValidEntityType(et) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ENTITY_TYPE", "entity_type custom field tidak valid")
	}
	var out []CustomFieldDef
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListCustomFieldDefs(ctx, tx, meta.TenantID, et, isActive)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) CreateCustomFieldDef(ctx context.Context, req CreateCustomFieldDefRequest) (*CustomFieldDef, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.EntityType = strings.ToUpper(strings.TrimSpace(req.EntityType))
	req.DataType = strings.ToUpper(strings.TrimSpace(req.DataType))
	req.FieldKey = strings.ToLower(strings.TrimSpace(req.FieldKey))
	req.Label = strings.TrimSpace(req.Label)
	if !isValidEntityType(req.EntityType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ENTITY_TYPE", "entity_type custom field tidak valid")
	}
	if !isValidDataType(req.DataType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DATA_TYPE", "data_type harus TEXT, NUMBER, DATE, SELECT, MULTI_SELECT, atau BOOLEAN")
	}
	if req.FieldKey == "" || req.Label == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "field_key dan label wajib diisi")
	}
	if (req.DataType == "SELECT" || req.DataType == "MULTI_SELECT") && len(req.OptionsJSON) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "OPTIONS_REQUIRED", "options_json wajib diisi untuk tipe SELECT atau MULTI_SELECT")
	}
	opts := req.OptionsJSON
	if opts == nil {
		opts = []string{}
	}
	optsBytes, _ := json.Marshal(opts)
	valJSON := req.ValidationJSON
	if len(valJSON) == 0 {
		valJSON = json.RawMessage(`{}`)
	}
	showMobile := true
	if req.ShowInMobile != nil {
		showMobile = *req.ShowInMobile
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	var created *CustomFieldDef
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		d, err := s.repo.CreateCustomFieldDef(ctx, tx, meta.TenantID, req, showMobile, isActive, optsBytes, valJSON)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "FIELD_KEY_EXISTS", "field_key sudah terdaftar pada entity_type tersebut", err)
			}
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "dynmaster", "CUSTOM_FIELD_DEF_CREATED", "sys_custom_field_defs", d.ID.String(), nil, d, "")); err != nil {
			return err
		}
		created = d
		return nil
	})
	return created, err
}

func (s *Service) UpdateCustomFieldDef(ctx context.Context, id uuid.UUID, req UpdateCustomFieldDefRequest) (*CustomFieldDef, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var updated *CustomFieldDef
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetCustomFieldDefByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "CUSTOM_FIELD_DEF_NOT_FOUND", "Definisi custom field tidak ditemukan")
		}
		next := *before
		if req.Label != nil {
			l := strings.TrimSpace(*req.Label)
			if l == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "label tidak boleh kosong")
			}
			next.Label = l
		}
		if req.OptionsJSON != nil {
			next.OptionsJSON = req.OptionsJSON
		}
		if len(req.ValidationJSON) > 0 {
			next.ValidationJSON = req.ValidationJSON
		}
		if req.IsRequired != nil {
			next.IsRequired = *req.IsRequired
		}
		if req.ShowInTable != nil {
			next.ShowInTable = *req.ShowInTable
		}
		if req.ShowInMobile != nil {
			next.ShowInMobile = *req.ShowInMobile
		}
		if req.SortOrder != nil {
			next.SortOrder = *req.SortOrder
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		after, err := s.repo.UpdateCustomFieldDef(ctx, tx, next)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "dynmaster", "CUSTOM_FIELD_DEF_UPDATED", "sys_custom_field_defs", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteCustomFieldDef(ctx context.Context, id uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetCustomFieldDefByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "CUSTOM_FIELD_DEF_NOT_FOUND", "Definisi custom field tidak ditemukan")
		}
		if err := s.repo.DeleteCustomFieldDef(ctx, tx, meta.TenantID, id); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "dynmaster", "CUSTOM_FIELD_DEF_DELETED", "sys_custom_field_defs", id.String(), before, nil, ""))
	})
}

func (s *Service) GetCustomFieldValues(ctx context.Context, entityType string, entityID uuid.UUID) (*CustomFieldValue, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	et := strings.ToUpper(strings.TrimSpace(entityType))
	if !isValidEntityType(et) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ENTITY_TYPE", "entity_type custom field tidak valid")
	}
	var out *CustomFieldValue
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		v, err := s.repo.GetCustomFieldValue(ctx, tx, meta.TenantID, et, entityID)
		if err != nil {
			return err
		}
		if v == nil {
			v = &CustomFieldValue{
				TenantID:   meta.TenantID,
				EntityType: et,
				EntityID:   entityID,
				ValuesJSON: map[string]any{},
			}
		}
		out = v
		return nil
	})
	return out, err
}

func (s *Service) UpsertCustomFieldValues(ctx context.Context, entityType string, entityID uuid.UUID, values map[string]any) (*CustomFieldValue, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	et := strings.ToUpper(strings.TrimSpace(entityType))
	if !isValidEntityType(et) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ENTITY_TYPE", "entity_type custom field tidak valid")
	}
	if values == nil {
		values = map[string]any{}
	}

	var saved *CustomFieldValue
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		activeOnly := true
		defs, err := s.repo.ListCustomFieldDefs(ctx, tx, meta.TenantID, et, &activeOnly)
		if err != nil {
			return err
		}
		if err := validateCustomFieldValues(defs, values); err != nil {
			return err
		}

		before, err := s.repo.GetCustomFieldValue(ctx, tx, meta.TenantID, et, entityID)
		if err != nil {
			return err
		}
		after, err := s.repo.UpsertCustomFieldValue(ctx, tx, meta.TenantID, et, entityID, values, meta.UserID)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "dynmaster", "CUSTOM_FIELD_VALUES_UPDATED", "sys_custom_field_values", entityID.String(), before, after, et)); err != nil {
			return err
		}
		saved = after
		return nil
	})
	return saved, err
}

func validateCustomFieldValues(defs []CustomFieldDef, values map[string]any) error {
	for _, d := range defs {
		val, exists := values[d.FieldKey]
		isEmpty := !exists || val == nil
		if s, ok := val.(string); ok && strings.TrimSpace(s) == "" {
			isEmpty = true
		}
		if arr, ok := val.([]any); ok && len(arr) == 0 {
			isEmpty = true
		}

		if d.IsRequired && isEmpty {
			return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_REQUIRED", fmt.Sprintf("Field kustom '%s' (%s) wajib diisi", d.Label, d.FieldKey))
		}
		if isEmpty {
			continue
		}

		switch d.DataType {
		case "TEXT":
			if _, ok := val.(string); !ok {
				return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_TYPE_ERROR", fmt.Sprintf("Field '%s' harus berupa teks (string)", d.FieldKey))
			}
		case "NUMBER":
			if _, ok := val.(float64); !ok {
				return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_TYPE_ERROR", fmt.Sprintf("Field '%s' harus berupa angka (number)", d.FieldKey))
			}
		case "BOOLEAN":
			if _, ok := val.(bool); !ok {
				return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_TYPE_ERROR", fmt.Sprintf("Field '%s' harus berupa boolean", d.FieldKey))
			}
		case "DATE":
			str, ok := val.(string)
			if !ok {
				return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_TYPE_ERROR", fmt.Sprintf("Field '%s' harus berformat tanggal YYYY-MM-DD", d.FieldKey))
			}
			if _, err := time.Parse("2006-01-02", strings.TrimSpace(str)); err != nil {
				return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_TYPE_ERROR", fmt.Sprintf("Field '%s' harus berformat tanggal YYYY-MM-DD", d.FieldKey))
			}
		case "SELECT":
			str, ok := val.(string)
			if !ok || !containsString(d.OptionsJSON, str) {
				return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_INVALID_OPTION", fmt.Sprintf("Nilai field '%s' tidak ada pada opsi yang diizinkan", d.FieldKey))
			}
		case "MULTI_SELECT":
			arr, ok := val.([]any)
			if !ok {
				return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_TYPE_ERROR", fmt.Sprintf("Field '%s' harus berupa array string", d.FieldKey))
			}
			for _, elem := range arr {
				s, ok := elem.(string)
				if !ok || !containsString(d.OptionsJSON, s) {
					return pkg.NewAppError(http.StatusBadRequest, "CUSTOM_FIELD_INVALID_OPTION", fmt.Sprintf("Salah satu nilai pada field '%s' tidak ada pada opsi yang diizinkan", d.FieldKey))
				}
			}
		}
	}
	return nil
}

func containsString(list []string, target string) bool {
	for _, s := range list {
		if s == target {
			return true
		}
	}
	return false
}

func isValidEntityType(s string) bool {
	switch s {
	case "VEHICLE", "EMPLOYEE", "BOOKING", "WORK_ORDER", "VENDOR", "INCIDENT", "ISSUE", "EQUIPMENT":
		return true
	default:
		return false
	}
}

func isValidDataType(s string) bool {
	switch s {
	case "TEXT", "NUMBER", "DATE", "SELECT", "MULTI_SELECT", "BOOLEAN":
		return true
	default:
		return false
	}
}
