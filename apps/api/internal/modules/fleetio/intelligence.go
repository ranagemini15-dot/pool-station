package fleetio

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"math"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// ============================================================================
// 1. WORKFLOW AUTOMATION ENGINE (sys_workflow_rules)
// ============================================================================

type WorkflowCondition struct {
	Field    string `json:"field"`
	Operator string `json:"operator"` // eq | neq | gt | gte | lt | lte | contains
	Value    any    `json:"value"`
}

type WorkflowAction struct {
	Type   string         `json:"type"` // EMIT_WEBHOOK | WRITE_AUDIT_ALERT | LOCK_VEHICLE_MAINTENANCE
	Config map[string]any `json:"config,omitempty"`
}

type WorkflowRule struct {
	ID              uuid.UUID           `json:"id"`
	TenantID        uuid.UUID           `json:"tenant_id"`
	Name            string              `json:"name"`
	Description     *string             `json:"description,omitempty"`
	TriggerEvent    string              `json:"trigger_event"`
	Conditions      []WorkflowCondition `json:"conditions_json"`
	Actions         []WorkflowAction    `json:"actions_json"`
	Priority        int                 `json:"priority"`
	IsActive        bool                `json:"is_active"`
	LastTriggeredAt *time.Time          `json:"last_triggered_at,omitempty"`
	TriggerCount    int                 `json:"trigger_count"`
	CreatedBy       *uuid.UUID          `json:"created_by,omitempty"`
	CreatedAt       time.Time           `json:"created_at"`
	UpdatedAt       time.Time           `json:"updated_at"`
}

type CreateWorkflowRuleRequest struct {
	Name         string              `json:"name"`
	Description  *string             `json:"description,omitempty"`
	TriggerEvent string              `json:"trigger_event"`
	Conditions   []WorkflowCondition `json:"conditions_json"`
	Actions      []WorkflowAction    `json:"actions_json"`
	Priority     int                 `json:"priority"`
	IsActive     *bool               `json:"is_active,omitempty"`
}

type UpdateWorkflowRuleRequest struct {
	Name         *string             `json:"name,omitempty"`
	Description  *string             `json:"description,omitempty"`
	TriggerEvent *string             `json:"trigger_event,omitempty"`
	Conditions   []WorkflowCondition `json:"conditions_json,omitempty"`
	Actions      []WorkflowAction    `json:"actions_json,omitempty"`
	Priority     *int                `json:"priority,omitempty"`
	IsActive     *bool               `json:"is_active,omitempty"`
}

type TestWorkflowRequest struct {
	SamplePayload map[string]any `json:"sample_payload"`
}

type TestWorkflowResult struct {
	RuleID              uuid.UUID        `json:"rule_id"`
	RuleName            string           `json:"rule_name"`
	Matched             bool             `json:"matched"`
	EvaluatedConditions []map[string]any `json:"evaluated_conditions"`
	PlannedActions      []WorkflowAction `json:"planned_actions"`
}

func scanWorkflowRule(row pgx.Row) (*WorkflowRule, error) {
	var (
		r       WorkflowRule
		rawCond []byte
		rawAct  []byte
	)
	if err := row.Scan(
		&r.ID, &r.TenantID, &r.Name, &r.Description, &r.TriggerEvent,
		&rawCond, &rawAct, &r.Priority, &r.IsActive,
		&r.LastTriggeredAt, &r.TriggerCount, &r.CreatedBy,
		&r.CreatedAt, &r.UpdatedAt,
	); err != nil {
		return nil, err
	}
	r.Conditions = make([]WorkflowCondition, 0)
	if len(rawCond) > 0 {
		_ = json.Unmarshal(rawCond, &r.Conditions)
	}
	r.Actions = make([]WorkflowAction, 0)
	if len(rawAct) > 0 {
		_ = json.Unmarshal(rawAct, &r.Actions)
	}
	return &r, nil
}

const workflowCols = `
id, tenant_id, name, description, trigger_event,
conditions_json, actions_json, priority, is_active,
last_triggered_at, trigger_count, created_by, created_at, updated_at`

func (s *Service) ListWorkflowRules(ctx context.Context) ([]WorkflowRule, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	out := make([]WorkflowRule, 0)
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, qErr := tx.Query(ctx, `SELECT `+workflowCols+` FROM sys_workflow_rules WHERE tenant_id = $1 ORDER BY priority ASC, created_at DESC`, meta.TenantID)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()
		for rows.Next() {
			r, sErr := scanWorkflowRule(rows)
			if sErr != nil {
				return sErr
			}
			out = append(out, *r)
		}
		return rows.Err()
	})
	return out, err
}

func (s *Service) CreateWorkflowRule(ctx context.Context, req CreateWorkflowRuleRequest) (*WorkflowRule, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	req.Name = strings.TrimSpace(req.Name)
	req.TriggerEvent = strings.TrimSpace(req.TriggerEvent)
	if req.Name == "" || req.TriggerEvent == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name dan trigger_event wajib diisi")
	}
	if req.Priority <= 0 {
		req.Priority = 100
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}
	if req.Conditions == nil {
		req.Conditions = []WorkflowCondition{}
	}
	if req.Actions == nil {
		req.Actions = []WorkflowAction{}
	}
	condBytes, _ := json.Marshal(req.Conditions)
	actBytes, _ := json.Marshal(req.Actions)

	var out *WorkflowRule
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		r, qErr := scanWorkflowRule(tx.QueryRow(ctx, `
INSERT INTO sys_workflow_rules (
    tenant_id, name, description, trigger_event, conditions_json, actions_json, priority, is_active, created_by
) VALUES ($1,$2,$3,$4,$5::jsonb,$6::jsonb,$7,$8,$9)
RETURNING `+workflowCols,
			meta.TenantID, req.Name, req.Description, req.TriggerEvent,
			string(condBytes), string(actBytes), req.Priority, isActive, meta.UserID,
		))
		if qErr != nil {
			return qErr
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "sys", "WORKFLOW_RULE_CREATED", "sys_workflow_rules", r.ID.String(), nil, r, req.Name))
		out = r
		return nil
	})
	return out, err
}

func (s *Service) UpdateWorkflowRule(ctx context.Context, id uuid.UUID, req UpdateWorkflowRuleRequest) (*WorkflowRule, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out *WorkflowRule
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		cur, qErr := scanWorkflowRule(tx.QueryRow(ctx, `SELECT `+workflowCols+` FROM sys_workflow_rules WHERE tenant_id = $1 AND id = $2 FOR UPDATE`, meta.TenantID, id))
		if qErr != nil {
			if errors.Is(qErr, pgx.ErrNoRows) {
				return pkg.NewAppError(http.StatusNotFound, "RULE_NOT_FOUND", "Aturan otomasi tidak ditemukan")
			}
			return qErr
		}
		if req.Name != nil && strings.TrimSpace(*req.Name) != "" {
			cur.Name = strings.TrimSpace(*req.Name)
		}
		if req.Description != nil {
			cur.Description = req.Description
		}
		if req.TriggerEvent != nil && strings.TrimSpace(*req.TriggerEvent) != "" {
			cur.TriggerEvent = strings.TrimSpace(*req.TriggerEvent)
		}
		if req.Conditions != nil {
			cur.Conditions = req.Conditions
		}
		if req.Actions != nil {
			cur.Actions = req.Actions
		}
		if req.Priority != nil && *req.Priority > 0 {
			cur.Priority = *req.Priority
		}
		if req.IsActive != nil {
			cur.IsActive = *req.IsActive
		}
		condBytes, _ := json.Marshal(cur.Conditions)
		actBytes, _ := json.Marshal(cur.Actions)

		updated, uErr := scanWorkflowRule(tx.QueryRow(ctx, `
UPDATE sys_workflow_rules
SET name = $3, description = $4, trigger_event = $5,
    conditions_json = $6::jsonb, actions_json = $7::jsonb,
    priority = $8, is_active = $9, updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING `+workflowCols,
			meta.TenantID, id, cur.Name, cur.Description, cur.TriggerEvent,
			string(condBytes), string(actBytes), cur.Priority, cur.IsActive,
		))
		if uErr != nil {
			return uErr
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "sys", "WORKFLOW_RULE_UPDATED", "sys_workflow_rules", id.String(), nil, updated, updated.Name))
		out = updated
		return nil
	})
	return out, err
}

func (s *Service) DeleteWorkflowRule(ctx context.Context, id uuid.UUID) error {
	meta, err := requireTenant(ctx)
	if err != nil {
		return err
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		tag, qErr := tx.Exec(ctx, `DELETE FROM sys_workflow_rules WHERE tenant_id = $1 AND id = $2`, meta.TenantID, id)
		if qErr != nil {
			return qErr
		}
		if tag.RowsAffected() == 0 {
			return pkg.NewAppError(http.StatusNotFound, "RULE_NOT_FOUND", "Aturan otomasi tidak ditemukan")
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "sys", "WORKFLOW_RULE_DELETED", "sys_workflow_rules", id.String(), nil, nil, "Hapus workflow rule"))
		return nil
	})
}

func (s *Service) TestWorkflowRule(ctx context.Context, id uuid.UUID, req TestWorkflowRequest) (*TestWorkflowResult, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out *TestWorkflowResult
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		r, qErr := scanWorkflowRule(tx.QueryRow(ctx, `SELECT `+workflowCols+` FROM sys_workflow_rules WHERE tenant_id = $1 AND id = $2`, meta.TenantID, id))
		if qErr != nil {
			if errors.Is(qErr, pgx.ErrNoRows) {
				return pkg.NewAppError(http.StatusNotFound, "RULE_NOT_FOUND", "Aturan otomasi tidak ditemukan")
			}
			return qErr
		}
		matched, details := evaluateConditions(r.Conditions, req.SamplePayload)
		planned := []WorkflowAction{}
		if matched {
			planned = r.Actions
		}
		out = &TestWorkflowResult{
			RuleID:              r.ID,
			RuleName:            r.Name,
			Matched:             matched,
			EvaluatedConditions: details,
			PlannedActions:      planned,
		}
		return nil
	})
	return out, err
}

// EvaluateWorkflowsForEvent matches active sys_workflow_rules for tenantID + eventName and runs configured actions.
func (s *Service) EvaluateWorkflowsForEvent(ctx context.Context, tenantID uuid.UUID, eventName string, payload map[string]any) {
	if strings.HasPrefix(eventName, "workflow.") {
		return
	}
	type pendingWebhook struct {
		event string
		body  map[string]any
	}
	webhooks := make([]pendingWebhook, 0)

	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		rows, qErr := tx.Query(ctx, `
SELECT `+workflowCols+`
FROM sys_workflow_rules
WHERE tenant_id = $1
  AND is_active = TRUE
  AND (trigger_event = $2 OR trigger_event = '*')
ORDER BY priority ASC
`, tenantID, eventName)
		if qErr != nil {
			return qErr
		}
		rules := make([]WorkflowRule, 0)
		for rows.Next() {
			r, sErr := scanWorkflowRule(rows)
			if sErr == nil {
				rules = append(rules, *r)
			}
		}
		rows.Close()

		for _, rule := range rules {
			matched, _ := evaluateConditions(rule.Conditions, payload)
			if !matched {
				continue
			}
			_, _ = tx.Exec(ctx, `
UPDATE sys_workflow_rules
SET trigger_count = trigger_count + 1, last_triggered_at = NOW(), updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, rule.ID)

			_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
				TenantID:   tenantID,
				ActorType:  "SYSTEM",
				ActorRole:  "WORKFLOW",
				Module:     "sys",
				Action:     "WORKFLOW_RULE_TRIGGERED",
				EntityType: "sys_workflow_rules",
				EntityID:   rule.ID.String(),
				AfterData:  map[string]any{"rule_name": rule.Name, "event": eventName, "payload": payload},
				Reason:     "Otomasi terpicu oleh event " + eventName,
				Platform:   "API",
			})

			for _, act := range rule.Actions {
				switch strings.ToUpper(strings.TrimSpace(act.Type)) {
				case "WRITE_AUDIT_ALERT":
					msg := fmt.Sprintf("Alert Workflow [%s]: event %s", rule.Name, eventName)
					if m, ok := act.Config["message"].(string); ok && strings.TrimSpace(m) != "" {
						msg = m
					}
					_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
						TenantID:   tenantID,
						ActorType:  "SYSTEM",
						ActorRole:  "WORKFLOW",
						Module:     "sys",
						Action:     "WORKFLOW_ALERT",
						EntityType: "sys_workflow_rules",
						EntityID:   rule.ID.String(),
						AfterData:  map[string]any{"message": msg, "event": eventName, "payload": payload},
						Reason:     msg,
						Platform:   "API",
					})
				case "LOCK_VEHICLE_MAINTENANCE":
					if rawVID, ok := payload["vehicle_id"]; ok {
						if vid, pErr := uuid.Parse(fmt.Sprint(rawVID)); pErr == nil && vid != uuid.Nil {
							_, _ = tx.Exec(ctx, `
UPDATE flt_vehicles
SET status = 'MAINTENANCE'::public.vehicle_status, updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, vid)
						}
					}
				case "EMIT_WEBHOOK":
					evName := "workflow." + strings.ToLower(strings.ReplaceAll(strings.TrimSpace(eventName), " ", "_"))
					if custom, ok := act.Config["event_name"].(string); ok && strings.TrimSpace(custom) != "" {
						evName = strings.TrimSpace(custom)
						if !strings.HasPrefix(evName, "workflow.") {
							evName = "workflow." + evName
						}
					}
					webhooks = append(webhooks, pendingWebhook{
						event: evName,
						body: map[string]any{
							"rule_id":       rule.ID,
							"rule_name":     rule.Name,
							"source_event":  eventName,
							"event_payload": payload,
						},
					})
				}
			}
		}
		return nil
	})
	if err != nil {
		log.Printf("[workflow] eval error tenant=%s event=%s: %v", tenantID, eventName, err)
		return
	}

	if s.dispatcher != nil && len(webhooks) > 0 {
		for _, wh := range webhooks {
			go func(w pendingWebhook) {
				wctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
				defer cancel()
				s.dispatcher.DispatchEvent(wctx, tenantID, w.event, w.body)
			}(wh)
		}
	}
}

func evaluateConditions(conds []WorkflowCondition, payload map[string]any) (bool, []map[string]any) {
	if len(conds) == 0 {
		return true, []map[string]any{}
	}
	details := make([]map[string]any, 0, len(conds))
	allPass := true
	for _, c := range conds {
		actual, exists := payload[c.Field]
		op := strings.ToLower(strings.TrimSpace(c.Operator))
		pass := false
		if exists {
			pass = compareValues(actual, op, c.Value)
		}
		if !pass {
			allPass = false
		}
		details = append(details, map[string]any{
			"field":    c.Field,
			"operator": op,
			"expected": c.Value,
			"actual":   actual,
			"passed":   pass,
		})
	}
	return allPass, details
}

func compareValues(actual any, op string, expected any) bool {
	aNum, aOk := toFloat(actual)
	eNum, eOk := toFloat(expected)
	if aOk && eOk {
		switch op {
		case "eq", "==":
			return aNum == eNum
		case "neq", "!=":
			return aNum != eNum
		case "gt", ">":
			return aNum > eNum
		case "gte", ">=":
			return aNum >= eNum
		case "lt", "<":
			return aNum < eNum
		case "lte", "<=":
			return aNum <= eNum
		}
	}
	aStr := strings.ToLower(strings.TrimSpace(fmt.Sprint(actual)))
	eStr := strings.ToLower(strings.TrimSpace(fmt.Sprint(expected)))
	switch op {
	case "eq", "==":
		return aStr == eStr
	case "neq", "!=":
		return aStr != eStr
	case "contains":
		return strings.Contains(aStr, eStr)
	}
	return false
}

func toFloat(v any) (float64, bool) {
	switch n := v.(type) {
	case float64:
		return n, true
	case float32:
		return float64(n), true
	case int:
		return float64(n), true
	case int64:
		return float64(n), true
	case string:
		p, err := strconv.ParseFloat(strings.TrimSpace(n), 64)
		return p, err == nil
	default:
		return 0, false
	}
}

// ============================================================================
// 2. SMART UPLOADS AI/OCR EXTRACTION (ops_smart_uploads)
// ============================================================================

type SmartUpload struct {
	ID               uuid.UUID      `json:"id"`
	TenantID         uuid.UUID      `json:"tenant_id"`
	DocType          string         `json:"doc_type"`
	FileURL          string         `json:"file_url"`
	FileName         string         `json:"file_name"`
	MimeType         *string        `json:"mime_type,omitempty"`
	Status           string         `json:"status"`
	ExtractedJSON    map[string]any `json:"extracted_json"`
	ConfidenceScore  *float64       `json:"confidence_score,omitempty"`
	ErrorMessage     *string        `json:"error_message,omitempty"`
	LinkedEntityType *string        `json:"linked_entity_type,omitempty"`
	LinkedEntityID   *uuid.UUID     `json:"linked_entity_id,omitempty"`
	UploadedBy       uuid.UUID      `json:"uploaded_by"`
	VerifiedBy       *uuid.UUID     `json:"verified_by,omitempty"`
	VerifiedAt       *time.Time     `json:"verified_at,omitempty"`
	CreatedAt        time.Time      `json:"created_at"`
	UpdatedAt        time.Time      `json:"updated_at"`
}

type CreateSmartUploadRequest struct {
	DocType          string         `json:"doc_type"`
	FileURL          string         `json:"file_url"`
	FileName         string         `json:"file_name"`
	MimeType         *string        `json:"mime_type,omitempty"`
	RawOCRText       string         `json:"raw_ocr_text,omitempty"`
	ExtractedJSON    map[string]any `json:"extracted_json,omitempty"`
	LinkedEntityType *string        `json:"linked_entity_type,omitempty"`
	LinkedEntityID   *uuid.UUID     `json:"linked_entity_id,omitempty"`
}

type VerifySmartUploadRequest struct {
	Status           string         `json:"status"` // VERIFIED | APPLIED | FAILED
	ExtractedJSON    map[string]any `json:"extracted_json,omitempty"`
	LinkedEntityType *string        `json:"linked_entity_type,omitempty"`
	LinkedEntityID   *uuid.UUID     `json:"linked_entity_id,omitempty"`
}

var (
	rePlate  = regexp.MustCompile(`\b([A-Z]{1,2}\s?\d{1,4}\s?[A-Z]{1,3})\b`)
	reRupiah = regexp.MustCompile(`(?i)(?:rp\.?\s*)(\d{1,3}(?:[.,]\d{3})*(?:[.,]\d{2})?|\d{4,})`)
	reLiters = regexp.MustCompile(`(?i)(\d+(?:[.,]\d+)?)\s*(?:liter|ltr|\bl\b)`)
	reDateID = regexp.MustCompile(`\b(\d{4}-\d{2}-\d{2}|\d{2}/\d{2}/\d{4})\b`)
	reInvRef = regexp.MustCompile(`(?i)(?:inv|no\.?|nota|stnk|kir)[\s:#\-]*([A-Z0-9\-\/]{4,24})`)
)

func extractDocumentFields(docType, fileName, rawText string) (map[string]any, float64) {
	src := strings.TrimSpace(rawText)
	if src == "" {
		return map[string]any{"doc_type": docType, "source_file": fileName}, 0
	}
	out := map[string]any{
		"doc_type":    docType,
		"source_file": fileName,
	}
	hits := 0
	if m := rePlate.FindStringSubmatch(strings.ToUpper(src)); len(m) > 1 {
		out["plate_number"] = strings.Join(strings.Fields(m[1]), " ")
		hits++
	}
	if m := reRupiah.FindStringSubmatch(src); len(m) > 1 {
		clean := strings.ReplaceAll(strings.ReplaceAll(m[1], ".", ""), ",", ".")
		if val, err := strconv.ParseFloat(clean, 64); err == nil {
			out["amount_idr"] = val
			hits++
		}
	}
	if m := reLiters.FindStringSubmatch(src); len(m) > 1 {
		clean := strings.ReplaceAll(m[1], ",", ".")
		if val, err := strconv.ParseFloat(clean, 64); err == nil {
			out["liters"] = val
			hits++
		}
	}
	if m := reDateID.FindStringSubmatch(src); len(m) > 1 {
		out["document_date"] = m[1]
		hits++
	}
	if m := reInvRef.FindStringSubmatch(src); len(m) > 1 {
		out["reference_no"] = strings.TrimSpace(m[1])
		hits++
	}
	if hits == 0 {
		return out, 45.0
	}
	conf := math.Min(96.0, 58.0+float64(hits)*9.5)
	return out, math.Round(conf*10) / 10
}

func scanSmartUpload(row pgx.Row) (*SmartUpload, error) {
	var (
		u      SmartUpload
		rawExt []byte
	)
	if err := row.Scan(
		&u.ID, &u.TenantID, &u.DocType, &u.FileURL, &u.FileName, &u.MimeType,
		&u.Status, &rawExt, &u.ConfidenceScore, &u.ErrorMessage,
		&u.LinkedEntityType, &u.LinkedEntityID, &u.UploadedBy,
		&u.VerifiedBy, &u.VerifiedAt, &u.CreatedAt, &u.UpdatedAt,
	); err != nil {
		return nil, err
	}
	u.ExtractedJSON = map[string]any{}
	if len(rawExt) > 0 {
		_ = json.Unmarshal(rawExt, &u.ExtractedJSON)
	}
	return &u, nil
}

const smartUploadCols = `
id, tenant_id, doc_type, file_url, file_name, mime_type,
status, extracted_json, confidence_score::double precision, error_message,
linked_entity_type, linked_entity_id, uploaded_by,
verified_by, verified_at, created_at, updated_at`

func (s *Service) ListSmartUploads(ctx context.Context, status, docType string) ([]SmartUpload, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	conds := []string{"tenant_id = $1"}
	args := []any{meta.TenantID}
	idx := 2
	if st := strings.ToUpper(strings.TrimSpace(status)); st != "" {
		conds = append(conds, fmt.Sprintf("status = $%d", idx))
		args = append(args, st)
		idx++
	}
	if dt := strings.ToUpper(strings.TrimSpace(docType)); dt != "" {
		conds = append(conds, fmt.Sprintf("doc_type = $%d", idx))
		args = append(args, dt)
	}
	q := fmt.Sprintf(`SELECT %s FROM ops_smart_uploads WHERE %s ORDER BY created_at DESC LIMIT 100`, smartUploadCols, strings.Join(conds, " AND "))

	out := make([]SmartUpload, 0)
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, qErr := tx.Query(ctx, q, args...)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()
		for rows.Next() {
			u, sErr := scanSmartUpload(rows)
			if sErr != nil {
				return sErr
			}
			u.FileURL = pkg.SignMediaProxyURL(s.mediaSignKey, u.FileURL, 2*time.Hour)
			out = append(out, *u)
		}
		return rows.Err()
	})
	return out, err
}

func (s *Service) CreateSmartUpload(ctx context.Context, req CreateSmartUploadRequest) (*SmartUpload, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi pengguna wajib")
	}
	req.DocType = strings.ToUpper(strings.TrimSpace(req.DocType))
	req.FileName = strings.TrimSpace(req.FileName)
	req.FileURL = strings.TrimSpace(req.FileURL)
	if req.DocType == "" || req.FileName == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "doc_type dan file_name wajib diisi")
	}
	if req.FileURL == "" {
		req.FileURL = "upload://smart/" + req.FileName
	}

	extracted, conf := extractDocumentFields(req.DocType, req.FileName, req.RawOCRText)
	if len(req.ExtractedJSON) > 0 {
		for k, v := range req.ExtractedJSON {
			extracted[k] = v
		}
		if conf < 80 {
			conf = 85
		}
	}
	status := "UPLOADED"
	var confPtr *float64
	if conf > 0 {
		status = "EXTRACTED"
		confPtr = &conf
	}
	extBytes, _ := json.Marshal(extracted)

	var out *SmartUpload
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		u, qErr := scanSmartUpload(tx.QueryRow(ctx, `
INSERT INTO ops_smart_uploads (
    tenant_id, doc_type, file_url, file_name, mime_type,
    status, extracted_json, confidence_score,
    linked_entity_type, linked_entity_id, uploaded_by
) VALUES ($1,$2,$3,$4,$5,$6,$7::jsonb,$8,$9,$10,$11)
RETURNING `+smartUploadCols,
			meta.TenantID, req.DocType, pkg.StripMediaSignature(req.FileURL), req.FileName, req.MimeType,
			status, string(extBytes), confPtr,
			req.LinkedEntityType, req.LinkedEntityID, *meta.UserID,
		))
		if qErr != nil {
			return qErr
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "SMART_UPLOAD_CREATED", "ops_smart_uploads", u.ID.String(), nil, u, req.FileName))
		out = u
		return nil
	})
	return out, err
}

func (s *Service) VerifySmartUpload(ctx context.Context, id uuid.UUID, req VerifySmartUploadRequest) (*SmartUpload, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	st := strings.ToUpper(strings.TrimSpace(req.Status))
	if st == "" {
		st = "VERIFIED"
	}
	switch st {
	case "VERIFIED", "APPLIED", "FAILED":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "status harus VERIFIED, APPLIED, atau FAILED")
	}

	var extBytes []byte
	if req.ExtractedJSON != nil {
		extBytes, _ = json.Marshal(req.ExtractedJSON)
	}

	var out *SmartUpload
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		u, qErr := scanSmartUpload(tx.QueryRow(ctx, `
UPDATE ops_smart_uploads
SET status             = $3,
    extracted_json     = COALESCE($4::jsonb, extracted_json),
    linked_entity_type = COALESCE($5, linked_entity_type),
    linked_entity_id   = COALESCE($6, linked_entity_id),
    verified_by        = $7,
    verified_at        = NOW(),
    updated_at         = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING `+smartUploadCols,
			meta.TenantID, id, st, nilIfEmptyBytes(extBytes), req.LinkedEntityType, req.LinkedEntityID, meta.UserID,
		))
		if qErr != nil {
			if errors.Is(qErr, pgx.ErrNoRows) {
				return pkg.NewAppError(http.StatusNotFound, "UPLOAD_NOT_FOUND", "Dokumen Smart Upload tidak ditemukan")
			}
			return qErr
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "SMART_UPLOAD_VERIFIED", "ops_smart_uploads", u.ID.String(), nil, u, st))
		out = u
		return nil
	})
	return out, err
}

func nilIfEmptyBytes(b []byte) any {
	if len(b) == 0 {
		return nil
	}
	return string(b)
}

// ============================================================================
// 3. CARPOOL / RIDE-SHARING MATCHING (Smartrak PoolCar)
// ============================================================================

type CarpoolMatchSuggestion struct {
	BookingAID        uuid.UUID `json:"booking_a_id"`
	BookingACode      string    `json:"booking_a_code"`
	RequesterA        string    `json:"requester_a"`
	BookingBID        uuid.UUID `json:"booking_b_id"`
	BookingBCode      string    `json:"booking_b_code"`
	RequesterB        string    `json:"requester_b"`
	PickupPoolName    string    `json:"pickup_pool_name"`
	DestinationA      string    `json:"destination_a"`
	DestinationB      string    `json:"destination_b"`
	StartTimeA        time.Time `json:"start_time_a"`
	StartTimeB        time.Time `json:"start_time_b"`
	CombinedPax       int       `json:"combined_passengers"`
	AvailableCapacity int       `json:"available_capacity"`
	MatchScore        int       `json:"match_score"`
	Reason            string    `json:"reason"`
}

func tokenizeDestination(s string) map[string]bool {
	stop := map[string]bool{"ke": true, "di": true, "dan": true, "pt": true, "jl": true, "jalan": true, "kantor": true, "cabang": true}
	out := map[string]bool{}
	for _, tok := range strings.Fields(strings.ToLower(regexp.MustCompile(`[^a-zA-Z0-9\s]`).ReplaceAllString(s, " "))) {
		if len(tok) >= 3 && !stop[tok] {
			out[tok] = true
		}
	}
	return out
}

func (s *Service) GetCarpoolMatches(ctx context.Context) ([]CarpoolMatchSuggestion, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}

	type upcomingBkg struct {
		id         uuid.UUID
		code       string
		requester  string
		poolID     *uuid.UUID
		poolName   string
		dest       string
		start      time.Time
		pax        int
		seatCap    int
	}
	list := make([]upcomingBkg, 0)
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, qErr := tx.Query(ctx, `
SELECT b.id, b.booking_code, COALESCE(u.full_name, '-'),
       b.pickup_pool_id, COALESCE(p.name, '-'), b.destination,
       b.start_time, b.passenger_count, v.seat_capacity
FROM bkg_bookings b
JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
LEFT JOIN emp_user u ON u.id = b.requester_id AND u.tenant_id = b.tenant_id
LEFT JOIN sys_pools p ON p.id = b.pickup_pool_id AND p.tenant_id = b.tenant_id
WHERE b.tenant_id = $1
  AND b.status IN ('PENDING_APPROVAL', 'APPROVED')
  AND b.trip_purpose::text = 'OPERASIONAL'
  AND b.start_time >= NOW() - INTERVAL '2 hours'
ORDER BY b.start_time ASC
LIMIT 100
`, meta.TenantID)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()
		for rows.Next() {
			var b upcomingBkg
			if rows.Scan(&b.id, &b.code, &b.requester, &b.poolID, &b.poolName, &b.dest, &b.start, &b.pax, &b.seatCap) == nil {
				list = append(list, b)
			}
		}
		return rows.Err()
	})
	if err != nil {
		return nil, err
	}

	matches := make([]CarpoolMatchSuggestion, 0)
	for i := 0; i < len(list); i++ {
		for j := i + 1; j < len(list); j++ {
			a, b := list[i], list[j]
			if a.poolID != nil && b.poolID != nil && *a.poolID != *b.poolID {
				continue
			}
			diffMin := math.Abs(a.start.Sub(b.start).Minutes())
			if diffMin > 90 {
				continue
			}
			capMax := a.seatCap
			if b.seatCap > capMax {
				capMax = b.seatCap
			}
			if a.pax+b.pax > capMax {
				continue
			}
			tokA, tokB := tokenizeDestination(a.dest), tokenizeDestination(b.dest)
			shared := 0
			for t := range tokA {
				if tokB[t] {
					shared++
				}
			}
			if shared == 0 {
				continue
			}
			score := int(math.Min(99, 55+float64(shared)*15+(90-diffMin)/3))
			matches = append(matches, CarpoolMatchSuggestion{
				BookingAID:        a.id,
				BookingACode:      a.code,
				RequesterA:        a.requester,
				BookingBID:        b.id,
				BookingBCode:      b.code,
				RequesterB:        b.requester,
				PickupPoolName:    a.poolName,
				DestinationA:      a.dest,
				DestinationB:      b.dest,
				StartTimeA:        a.start,
				StartTimeB:        b.start,
				CombinedPax:       a.pax + b.pax,
				AvailableCapacity: capMax,
				MatchScore:        score,
				Reason:            fmt.Sprintf("Selisih %d mnt dari pool sama dengan %d kata kunci tujuan cocok.", int(diffMin), shared),
			})
		}
	}
	return matches, nil
}

// ============================================================================
// 4. DRIVER COMPLIANCE & SAFETY SCORE (Samsara Benchmark)
// ============================================================================

type DriverSafetyScore struct {
	DriverID         uuid.UUID `json:"driver_id"`
	UserID           uuid.UUID `json:"user_id"`
	FullName         string    `json:"full_name"`
	EmployeeID       string    `json:"employee_id"`
	CompletedTrips90 int       `json:"completed_trips_90d"`
	GPSViolations90  int       `json:"gps_violations_90d"`
	KeyOverdue90     int       `json:"key_overdue_90d"`
	Incidents90      int       `json:"incidents_90d"`
	Fines90          int       `json:"fines_90d"`
	Score            int       `json:"score"`
	Tier             string    `json:"tier"` // EXCELLENT | GOOD | NEEDS_COACHING
}

func (s *Service) GetDriverSafetyScores(ctx context.Context) ([]DriverSafetyScore, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}

	userFilter := ""
	queryArgs := []any{meta.TenantID}
	if middleware.IsDriverOnly(meta) {
		if meta.UserID == nil {
			return []DriverSafetyScore{}, nil
		}
		userFilter = " AND d.user_id = $2"
		queryArgs = append(queryArgs, *meta.UserID)
	}

	q := `
SELECT d.id, d.user_id, u.full_name, u.employee_id,
       COALESCE((
           SELECT COUNT(*)::int FROM bkg_bookings b
           WHERE b.tenant_id = d.tenant_id AND b.internal_driver_id = d.id
             AND b.status IN ('CHECKED_IN', 'COMPLETED')
             AND b.end_time >= NOW() - INTERVAL '90 days'
       ), 0) AS trips_90,
       COALESCE((
           SELECT COUNT(*)::int FROM aud_user_compliance_logs c
           WHERE c.tenant_id = d.tenant_id AND c.user_id = d.user_id
             AND c.violation_type IN ('GPS_SIGNAL_LOST_10M', 'GPS_DISABLED_BY_USER')
             AND c.audit_status NOT IN ('AUTO_VERIFIED_BLANK_SPOT')
             AND c.detected_at >= NOW() - INTERVAL '90 days'
       ), 0) AS gps_90,
       COALESCE((
           SELECT COUNT(*)::int FROM aud_user_compliance_logs c
           WHERE c.tenant_id = d.tenant_id AND c.user_id = d.user_id
             AND c.violation_type = 'KEY_RETURN_OVERDUE'
             AND c.audit_status NOT IN ('AUTO_VERIFIED_BLANK_SPOT')
             AND c.detected_at >= NOW() - INTERVAL '90 days'
       ), 0) AS key_90,
       COALESCE((
           SELECT COUNT(*)::int FROM ops_incident_reports i
           JOIN bkg_bookings b ON b.id = i.booking_id AND b.tenant_id = i.tenant_id
           WHERE i.tenant_id = d.tenant_id AND b.internal_driver_id = d.id
             AND i.occurred_at >= NOW() - INTERVAL '90 days'
       ), 0) AS inc_90,
       COALESCE((
           SELECT COUNT(*)::int FROM ops_traffic_fines f
           JOIN bkg_bookings b ON b.id = f.booking_id AND b.tenant_id = f.tenant_id
           WHERE f.tenant_id = d.tenant_id AND b.internal_driver_id = d.id
             AND f.violation_at >= NOW() - INTERVAL '90 days'
       ), 0) AS fine_90
FROM emp_driver d
JOIN emp_user u ON u.id = d.user_id AND u.tenant_id = d.tenant_id
WHERE d.tenant_id = $1 AND u.status = 'ACTIVE'` + userFilter + `
ORDER BY u.full_name ASC
`
	out := make([]DriverSafetyScore, 0)
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, qErr := tx.Query(ctx, q, queryArgs...)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()
		for rows.Next() {
			var ds DriverSafetyScore
			if sErr := rows.Scan(
				&ds.DriverID, &ds.UserID, &ds.FullName, &ds.EmployeeID,
				&ds.CompletedTrips90, &ds.GPSViolations90, &ds.KeyOverdue90,
				&ds.Incidents90, &ds.Fines90,
			); sErr != nil {
				return sErr
			}
			score := 100 - (ds.GPSViolations90*15 + ds.KeyOverdue90*10 + ds.Incidents90*20 + ds.Fines90*15)
			if score < 0 {
				score = 0
			}
			ds.Score = score
			if score >= 90 {
				ds.Tier = "EXCELLENT"
			} else if score >= 75 {
				ds.Tier = "GOOD"
			} else {
				ds.Tier = "NEEDS_COACHING"
			}
			out = append(out, ds)
		}
		return rows.Err()
	})
	return out, err
}
