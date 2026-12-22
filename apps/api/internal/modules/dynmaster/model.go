package dynmaster

import (
	"encoding/json"
	"time"

	"github.com/google/uuid"
)

// ReferenceItem represents a row in sys_reference_items.
type ReferenceItem struct {
	ID          uuid.UUID       `json:"id"`
	TenantID    uuid.UUID       `json:"tenant_id"`
	Category    string          `json:"category"`
	Code        string          `json:"code"`
	Label       string          `json:"label"`
	Description *string         `json:"description,omitempty"`
	SortOrder   int             `json:"sort_order"`
	IsSystem    bool            `json:"is_system"`
	IsActive    bool            `json:"is_active"`
	Metadata    json.RawMessage `json:"metadata"`
	CreatedAt   time.Time       `json:"created_at"`
	UpdatedAt   time.Time       `json:"updated_at"`
}

// CreateReferenceItemRequest is the payload for POST /api/v1/references.
type CreateReferenceItemRequest struct {
	Category    string          `json:"category"`
	Code        string          `json:"code"`
	Label       string          `json:"label"`
	Description *string         `json:"description,omitempty"`
	SortOrder   int             `json:"sort_order"`
	IsActive    *bool           `json:"is_active,omitempty"`
	Metadata    json.RawMessage `json:"metadata,omitempty"`
}

// UpdateReferenceItemRequest is the payload for PATCH /api/v1/references/{id}.
type UpdateReferenceItemRequest struct {
	Label       *string         `json:"label,omitempty"`
	Description *string         `json:"description,omitempty"`
	SortOrder   *int            `json:"sort_order,omitempty"`
	IsActive    *bool           `json:"is_active,omitempty"`
	Metadata    json.RawMessage `json:"metadata,omitempty"`
}

// CustomFieldDef represents a row in sys_custom_field_defs.
type CustomFieldDef struct {
	ID             uuid.UUID       `json:"id"`
	TenantID       uuid.UUID       `json:"tenant_id"`
	EntityType     string          `json:"entity_type"`
	FieldKey       string          `json:"field_key"`
	Label          string          `json:"label"`
	DataType       string          `json:"data_type"`
	OptionsJSON    []string        `json:"options_json"`
	ValidationJSON json.RawMessage `json:"validation_json"`
	IsRequired     bool            `json:"is_required"`
	ShowInTable    bool            `json:"show_in_table"`
	ShowInMobile   bool            `json:"show_in_mobile"`
	SortOrder      int             `json:"sort_order"`
	IsActive       bool            `json:"is_active"`
	CreatedAt      time.Time       `json:"created_at"`
	UpdatedAt      time.Time       `json:"updated_at"`
}

// CreateCustomFieldDefRequest is the payload for POST /api/v1/custom-fields/definitions.
type CreateCustomFieldDefRequest struct {
	EntityType     string          `json:"entity_type"`
	FieldKey       string          `json:"field_key"`
	Label          string          `json:"label"`
	DataType       string          `json:"data_type"`
	OptionsJSON    []string        `json:"options_json,omitempty"`
	ValidationJSON json.RawMessage `json:"validation_json,omitempty"`
	IsRequired     bool            `json:"is_required"`
	ShowInTable    bool            `json:"show_in_table"`
	ShowInMobile   *bool           `json:"show_in_mobile,omitempty"`
	SortOrder      int             `json:"sort_order"`
	IsActive       *bool           `json:"is_active,omitempty"`
}

// UpdateCustomFieldDefRequest is the payload for PATCH /api/v1/custom-fields/definitions/{id}.
type UpdateCustomFieldDefRequest struct {
	Label          *string         `json:"label,omitempty"`
	OptionsJSON    []string        `json:"options_json,omitempty"`
	ValidationJSON json.RawMessage `json:"validation_json,omitempty"`
	IsRequired     *bool           `json:"is_required,omitempty"`
	ShowInTable    *bool           `json:"show_in_table,omitempty"`
	ShowInMobile   *bool           `json:"show_in_mobile,omitempty"`
	SortOrder      *int            `json:"sort_order,omitempty"`
	IsActive       *bool           `json:"is_active,omitempty"`
}

// CustomFieldValue represents a row in sys_custom_field_values.
type CustomFieldValue struct {
	ID         uuid.UUID      `json:"id"`
	TenantID   uuid.UUID      `json:"tenant_id"`
	EntityType string         `json:"entity_type"`
	EntityID   uuid.UUID      `json:"entity_id"`
	ValuesJSON map[string]any `json:"values_json"`
	UpdatedBy  *uuid.UUID     `json:"updated_by,omitempty"`
	UpdatedAt  time.Time      `json:"updated_at"`
}

// UpsertCustomFieldValuesRequest is the payload for PUT /api/v1/custom-fields/values/{entity_type}/{entity_id}.
type UpsertCustomFieldValuesRequest struct {
	ValuesJSON map[string]any `json:"values_json"`
}
