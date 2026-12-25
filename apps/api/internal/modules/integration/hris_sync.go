package integration

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

var wibSyncZone = time.FixedZone("WIB", 7*3600)

type hrisEnvelope struct {
	Success bool            `json:"success"`
	Data    json.RawMessage `json:"data"`
	Meta    *hrisMeta       `json:"meta,omitempty"`
	Error   *struct {
		Code    string `json:"code"`
		Message string `json:"message"`
	} `json:"error,omitempty"`
}

type hrisMeta struct {
	Count              int    `json:"count"`
	Limit              int    `json:"limit"`
	Offset             int    `json:"offset"`
	HasMore            bool   `json:"has_more"`
	From               string `json:"from"`
	To                 string `json:"to"`
	LeaveFilterActive  bool   `json:"leave_filter_active"`
	PermitFilterActive bool   `json:"permit_filter_active"`
}

type hrisItemsWrapper struct {
	Items []map[string]any `json:"items"`
}

type hrisHierarchyItem struct {
	EmpID                int64   `json:"emp_id"`
	EmployeeID           string  `json:"employee_id"`
	MissingHierarchy     bool    `json:"missing_hierarchy"`
	SupervisorEmpID      *int64  `json:"supervisor_emp_id"`
	SupervisorEmployeeID *string `json:"supervisor_employee_id"`
}

type hrisDriverItem struct {
	EmpID       int64  `json:"emp_id"`
	EmployeeID  string `json:"employee_id"`
	FullName    string `json:"full_name"`
	IsAvailable bool   `json:"is_available"`
}

type hrisAttendanceItem struct {
	SourceType        string  `json:"source_type"`
	HRISRefID         string  `json:"hris_ref_id"`
	EmpID             int64   `json:"emp_id"`
	WorkDate          string  `json:"work_date"`
	EndDate           string  `json:"end_date"`
	RawStatusCode     *string `json:"raw_status_code"`
	RawStatusDesc     *string `json:"raw_status_desc"`
	ShiftCode         *string `json:"shift_code"`
	ShiftIsHolidayRaw *string `json:"shift_is_holiday_raw"`
	IsPublicHoliday   bool    `json:"is_public_holiday"`
	TimeIn            *string `json:"time_in"`
	TimeOut           *string `json:"time_out"`
	ApprovalStatus    *string `json:"approval_status"`
	Notes             *string `json:"notes"`
}

type hrisPulledBundle struct {
	Employees          []map[string]any
	Hierarchy          []hrisHierarchyItem
	Drivers            []hrisDriverItem
	Attendance         []hrisAttendanceItem
	AttendanceFrom     string
	AttendanceTo       string
	LeaveFilterActive  bool
	PermitFilterActive bool
	Warnings           []string
}

func (s *Service) syncHRISFromBridge(
	ctx context.Context,
	tenantID uuid.UUID,
	connectorID uuid.UUID,
	c *Connector,
	authMap map[string]any,
	req SyncRequest,
) (*Connector, error) {
	if c.AuthType == "API_KEY" {
		if rawHdr, _ := authMap["header_name"].(string); strings.TrimSpace(rawHdr) != "" && !isValidHTTPHeaderName(strings.TrimSpace(rawHdr)) {
			return nil, pkg.NewAppError(
				http.StatusBadRequest,
				"INVALID_HEADER_NAME",
				fmt.Sprintf("Header Name tersimpan tidak valid (%q). Klik Edit pada konektor, ubah Header Name menjadi X-API-Key, lalu simpan sebelum Sync Now.", rawHdr),
			)
		}
	}

	bundle, err := s.pullHRISBridgeBundle(ctx, c, authMap, req)
	if err != nil {
		// Catat status FAILED pada konektor agar terlihat di riwayat UI.
		failSummary := map[string]any{
			"mode":    "HRIS_BRIDGE_PULL",
			"error":   err.Error(),
			"created": 0,
			"updated": 0,
			"failed":  1,
			"total":   0,
		}
		_ = pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
			_, _ = s.repo.UpdateConnectorSyncResult(ctx, tx, tenantID, connectorID, "FAILED", failSummary)
			_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_SYNC_FAILED", "sys_integration_connectors", connectorID.String(), nil, failSummary, err.Error()))
			return nil
		})
		return nil, pkg.NewAppError(http.StatusBadGateway, "HRIS_PULL_FAILED", err.Error())
	}

	mapping := map[string]string{}
	if len(c.FieldMapping) > 0 {
		_ = json.Unmarshal(c.FieldMapping, &mapping)
	}

	var updatedConn *Connector
	err = pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		if _, err := s.repo.GetConnectorByID(ctx, tx, tenantID, connectorID, true); err != nil {
			return err
		}

		warnings := append([]string{}, bundle.Warnings...)
		errSamples := make([]string, 0, 10)
		addErr := func(msg string) {
			if len(errSamples) < 10 {
				errSamples = append(errSamples, msg)
			}
		}

		// 1. Upsert Employees (emp_user)
		empCreated, empUpdated, empFailed := 0, 0, 0
		empNoToUUID := make(map[string]uuid.UUID, len(bundle.Employees))
		hrisEmpIDToEmpNo := make(map[int64]string, len(bundle.Employees))

		for _, rec := range bundle.Employees {
			empNo := pickStringWithFallbacks(rec, mapping, "employee_id", "employee_id", "emp_id")
			fullName := pickStringWithFallbacks(rec, mapping, "full_name", "emp_fname", "full_name")
			email := pickStringWithFallbacks(rec, mapping, "email", "email")
			phone := pickStringWithFallbacks(rec, mapping, "phone", "phone")
			dept := pickStringWithFallbacks(rec, mapping, "department", "emp_departemen", "emp_divisi", "emp_direktorat", "entity_name")
			jobTitle := pickStringWithFallbacks(rec, mapping, "job_title", "job_title")
			status := strings.ToUpper(pickStringWithFallbacks(rec, mapping, "status", "normalized_status"))

			hrisEmpID := extractInt64(rec["emp_id"])
			fallbackEmail := ""
			if hrisEmpID > 0 {
				fallbackEmail = fmt.Sprintf("emp-%d@hris.local", hrisEmpID)
				if empNo != "" {
					hrisEmpIDToEmpNo[hrisEmpID] = empNo
				}
			}

			if empNo == "" || fullName == "" {
				empFailed++
				addErr(fmt.Sprintf("employee skip: employee_id/full_name kosong (emp_id=%d)", hrisEmpID))
				continue
			}

			sp, spErr := tx.Begin(ctx)
			if spErr != nil {
				return spErr
			}
			uid, isNew, uErr := s.repo.UpsertSyncedEmployeeFull(ctx, sp, tenantID, empNo, fullName, email, phone, dept, jobTitle, status, fallbackEmail)
			if uErr != nil {
				_ = sp.Rollback(ctx)
				empFailed++
				addErr(fmt.Sprintf("emp %s: %v", empNo, uErr))
				continue
			}
			if isBoolTrue(rec["is_approver_candidate"]) || isBoolTrue(rec["is_director"]) {
				_, _ = s.repo.PromoteUserRoleIfDefault(ctx, sp, tenantID, uid, "APPROVER")
			}
			if cErr := sp.Commit(ctx); cErr != nil {
				empFailed++
				addErr(fmt.Sprintf("emp %s commit: %v", empNo, cErr))
				continue
			}
			empNoToUUID[empNo] = uid
			if isNew {
				empCreated++
			} else {
				empUpdated++
			}
		}

		// Muat seluruh peta employee_id -> UUID tenant agar relasi atasan/supir eksisting ikut tersambung.
		if allMap, mapErr := s.repo.GetEmployeeIDMap(ctx, tx, tenantID); mapErr == nil {
			for k, v := range allMap {
				empNoToUUID[k] = v
			}
		}

		// 2. Sync Approval Hierarchy (emp_user.supervisor_id)
		hierUpdated, hierSkipped, hierFailed := 0, 0, 0
		for _, h := range bundle.Hierarchy {
			empNo := strings.TrimSpace(h.EmployeeID)
			supNo := ""
			if h.SupervisorEmployeeID != nil {
				supNo = strings.TrimSpace(*h.SupervisorEmployeeID)
			}
			if empNo == "" || supNo == "" {
				hierSkipped++
				continue
			}
			userUUID, okUser := empNoToUUID[empNo]
			supUUID, okSup := empNoToUUID[supNo]
			if !okUser || !okSup || userUUID == supUUID {
				hierSkipped++
				continue
			}
			sp, spErr := tx.Begin(ctx)
			if spErr != nil {
				return spErr
			}
			changed, uErr := s.repo.UpdateEmployeeSupervisor(ctx, sp, tenantID, userUUID, supUUID)
			if uErr != nil {
				_ = sp.Rollback(ctx)
				hierFailed++
				addErr(fmt.Sprintf("hierarchy %s: %v", empNo, uErr))
				continue
			}
			_, _ = s.repo.PromoteUserRoleIfDefault(ctx, sp, tenantID, supUUID, "APPROVER")
			if cErr := sp.Commit(ctx); cErr != nil {
				hierFailed++
				continue
			}
			if changed {
				hierUpdated++
			}
		}

		// 3. Sync Drivers (emp_driver -- tanpa menimpa sim_type manual)
		drvCreated, drvUpdated, drvSkipped, drvFailed := 0, 0, 0, 0
		hrisEmpIDToDriverUUID := make(map[int64]uuid.UUID, len(bundle.Drivers))
		for _, d := range bundle.Drivers {
			empNo := strings.TrimSpace(d.EmployeeID)
			if d.EmpID > 0 && empNo != "" {
				hrisEmpIDToEmpNo[d.EmpID] = empNo
			}
			userUUID, okUser := empNoToUUID[empNo]
			if !okUser {
				drvSkipped++
				addErr(fmt.Sprintf("driver %s (emp_id=%d): belum ada di emp_user", empNo, d.EmpID))
				continue
			}
			sp, spErr := tx.Begin(ctx)
			if spErr != nil {
				return spErr
			}
			drvUUID, isNew, dErr := s.repo.UpsertSyncedDriver(ctx, sp, tenantID, userUUID, d.IsAvailable)
			if dErr != nil {
				_ = sp.Rollback(ctx)
				drvFailed++
				addErr(fmt.Sprintf("driver %s: %v", empNo, dErr))
				continue
			}
			_, _ = s.repo.PromoteUserRoleIfDefault(ctx, sp, tenantID, userUUID, "DRIVER")
			if err := s.repo.EnsureDriverUserScope(ctx, sp, tenantID, userUUID); err != nil {
				_ = sp.Rollback(ctx)
				drvFailed++
				addErr(fmt.Sprintf("driver scope %s: %v", empNo, err))
				continue
			}
			if cErr := sp.Commit(ctx); cErr != nil {
				drvFailed++
				continue
			}
			if d.EmpID > 0 {
				hrisEmpIDToDriverUUID[d.EmpID] = drvUUID
			}
			if isNew {
				drvCreated++
			} else {
				drvUpdated++
			}
		}

		// Pastikan seluruh user aktif ber-role DRIVER (termasuk yang diberi akses manual via /settings/users)
		// ikut terpetakan ke hrisEmpIDToDriverUUID agar jadwal HRIS mereka tersinkronisasi penuh.
		empNoToDriverUUID := make(map[string]uuid.UUID)
		if dRows, qErr := tx.Query(ctx, `
			SELECT u.employee_id, d.id
			FROM emp_driver d
			JOIN emp_user u ON u.id = d.user_id AND u.tenant_id = d.tenant_id
			WHERE d.tenant_id = $1
			  AND u.status = 'ACTIVE'::public.employee_status
			  AND (
				u.role = 'DRIVER'::public.user_role
				OR EXISTS (
					SELECT 1 FROM sys_user_scopes sc
					WHERE sc.tenant_id = u.tenant_id
					  AND sc.user_id = u.id
					  AND UPPER(sc.role_code) = 'DRIVER'
					  AND sc.is_active = TRUE
				)
			  )
		`, tenantID); qErr == nil {
			for dRows.Next() {
				var empCode string
				var dID uuid.UUID
				if err := dRows.Scan(&empCode, &dID); err == nil {
					empNoToDriverUUID[strings.TrimSpace(empCode)] = dID
				}
			}
			dRows.Close()
		}
		for empID, empNo := range hrisEmpIDToEmpNo {
			if _, exists := hrisEmpIDToDriverUUID[empID]; !exists {
				if dID, ok := empNoToDriverUUID[empNo]; ok {
					hrisEmpIDToDriverUUID[empID] = dID
				}
			}
		}

		// 4. Sync Driver Attendance / Shifts / Leave / Permit (emp_driver_schedules)
		attCreated, attUpdated, attSkipped, attFailed := 0, 0, 0, 0
		skippedUnfilteredLeave := 0
		skippedUnfilteredPermit := 0

		for _, item := range bundle.Attendance {
			if item.SourceType == "LEAVE_REQ" && !bundle.LeaveFilterActive && !req.IncludeUnfilteredRequests {
				skippedUnfilteredLeave++
				attSkipped++
				continue
			}
			if item.SourceType == "PERMIT_REQ" && !bundle.PermitFilterActive && !req.IncludeUnfilteredRequests {
				skippedUnfilteredPermit++
				attSkipped++
				continue
			}
			driverUUID, okDrv := hrisEmpIDToDriverUUID[item.EmpID]
			if !okDrv {
				attSkipped++
				continue
			}
			schedType, startAt, endAt, okWin := classifyAttendanceWindow(item)
			if !okWin || strings.TrimSpace(item.HRISRefID) == "" {
				attSkipped++
				continue
			}
			noteParts := make([]string, 0, 3)
			if item.RawStatusDesc != nil && strings.TrimSpace(*item.RawStatusDesc) != "" {
				noteParts = append(noteParts, strings.TrimSpace(*item.RawStatusDesc))
			} else if item.RawStatusCode != nil && strings.TrimSpace(*item.RawStatusCode) != "" {
				noteParts = append(noteParts, strings.TrimSpace(*item.RawStatusCode))
			}
			if item.Notes != nil && strings.TrimSpace(*item.Notes) != "" {
				noteParts = append(noteParts, strings.TrimSpace(*item.Notes))
			}
			notes := strings.Join(noteParts, " - ")

			sp, spErr := tx.Begin(ctx)
			if spErr != nil {
				return spErr
			}
			isNew, aErr := s.repo.UpsertSyncedDriverSchedule(ctx, sp, tenantID, driverUUID, schedType, startAt, endAt, item.HRISRefID, notes)
			if aErr != nil {
				_ = sp.Rollback(ctx)
				attFailed++
				addErr(fmt.Sprintf("attendance %s: %v", item.HRISRefID, aErr))
				continue
			}
			if cErr := sp.Commit(ctx); cErr != nil {
				attFailed++
				continue
			}
			if isNew {
				attCreated++
			} else {
				attUpdated++
			}
		}

		if skippedUnfilteredLeave > 0 {
			warnings = append(warnings, fmt.Sprintf("%d pengajuan cuti (LEAVE_REQ) dilewati karena LEAVE_APPROVED_CODES belum diisi di services/hris-bridge/.env", skippedUnfilteredLeave))
		}
		if skippedUnfilteredPermit > 0 {
			warnings = append(warnings, fmt.Sprintf("%d pengajuan izin (PERMIT_REQ) dilewati karena PERMIT_APPROVED_CODES belum diisi di services/hris-bridge/.env", skippedUnfilteredPermit))
		}

		totalCreated := empCreated + drvCreated + attCreated
		totalUpdated := empUpdated + hierUpdated + drvUpdated + attUpdated
		totalFailed := empFailed + hierFailed + drvFailed + attFailed
		totalFetched := len(bundle.Employees) + len(bundle.Drivers) + len(bundle.Attendance)

		syncStatus := "SUCCESS"
		if totalFailed > 0 && (totalCreated > 0 || totalUpdated > 0) {
			syncStatus = "PARTIAL"
		} else if totalFailed > 0 {
			syncStatus = "FAILED"
		}

		summary := map[string]any{
			"mode":    "HRIS_BRIDGE_PULL",
			"created": totalCreated,
			"updated": totalUpdated,
			"failed":  totalFailed,
			"total":   totalFetched,
			"employees": map[string]any{
				"fetched": len(bundle.Employees),
				"created": empCreated,
				"updated": empUpdated,
				"failed":  empFailed,
			},
			"hierarchy": map[string]any{
				"fetched": len(bundle.Hierarchy),
				"updated": hierUpdated,
				"skipped": hierSkipped,
				"failed":  hierFailed,
			},
			"drivers": map[string]any{
				"fetched": len(bundle.Drivers),
				"created": drvCreated,
				"updated": drvUpdated,
				"skipped": drvSkipped,
				"failed":  drvFailed,
			},
			"attendance": map[string]any{
				"fetched":              len(bundle.Attendance),
				"created":              attCreated,
				"updated":              attUpdated,
				"skipped":              attSkipped,
				"failed":               attFailed,
				"from":                 bundle.AttendanceFrom,
				"to":                   bundle.AttendanceTo,
				"leave_filter_active":  bundle.LeaveFilterActive,
				"permit_filter_active": bundle.PermitFilterActive,
			},
			"warnings": warnings,
			"errors":   errSamples,
		}

		after, err := s.repo.UpdateConnectorSyncResult(ctx, tx, tenantID, connectorID, syncStatus, summary)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_SYNC_EXECUTED", "sys_integration_connectors", connectorID.String(), nil, summary, syncStatus)); err != nil {
			return err
		}
		updatedConn = after
		return nil
	})
	if err != nil {
		return nil, err
	}
	s.hydrateConnectorSafeMeta(updatedConn)
	return updatedConn, nil
}

func (s *Service) pullHRISBridgeBundle(
	ctx context.Context,
	c *Connector,
	authMap map[string]any,
	req SyncRequest,
) (*hrisPulledBundle, error) {
	base := normalizeHRISBridgeRoot(c.BaseURL)
	ep := map[string]string{}
	if len(c.EndpointsJSON) > 0 {
		var rawMap map[string]any
		if json.Unmarshal(c.EndpointsJSON, &rawMap) == nil {
			for k, v := range rawMap {
				if sv, ok := v.(string); ok && strings.TrimSpace(sv) != "" {
					ep[k] = strings.TrimSpace(sv)
				}
			}
		}
	}

	empPath := firstNonEmpty(ep["employees"], "/employees")
	hierPath := firstNonEmpty(ep["hierarchy"], "/approvals/hierarchy")
	drvPath := firstNonEmpty(ep["drivers"], "/drivers")
	attPath := firstNonEmpty(ep["attendance"], "/drivers/attendance")

	nowWIB := time.Now().In(wibSyncZone)
	attFrom := strings.TrimSpace(req.AttendanceFrom)
	attTo := strings.TrimSpace(req.AttendanceTo)
	if attFrom == "" {
		attFrom = nowWIB.AddDate(0, 0, -7).Format("2006-01-02")
	}
	if attTo == "" {
		attTo = nowWIB.AddDate(0, 0, 14).Format("2006-01-02")
	}

	client := &http.Client{Timeout: 20 * time.Second}
	bundle := &hrisPulledBundle{
		AttendanceFrom: attFrom,
		AttendanceTo:   attTo,
		Warnings:       make([]string, 0),
	}

	// 1. Pull Employees (paginasi otomatis limit=500)
	const pageSize = 500
	const maxPages = 20
	for page := 0; page < maxPages; page++ {
		offset := page * pageSize
		u := appendQueryParams(joinConnectorURL(base, empPath), map[string]string{
			"limit":  fmt.Sprintf("%d", pageSize),
			"offset": fmt.Sprintf("%d", offset),
		})
		env, err := fetchHRISEnvelope(ctx, client, u, c.AuthType, authMap)
		if err != nil {
			return nil, fmt.Errorf("gagal menarik data karyawan dari %s: %w", u, err)
		}
		var wrap hrisItemsWrapper
		if err := json.Unmarshal(env.Data, &wrap); err != nil {
			return nil, fmt.Errorf("format data karyawan tidak sesuai: %w", err)
		}
		bundle.Employees = append(bundle.Employees, wrap.Items...)
		if env.Meta == nil || !env.Meta.HasMore || len(wrap.Items) == 0 {
			break
		}
	}

	// 2. Pull Approval Hierarchy
	hierURL := joinConnectorURL(base, hierPath)
	if env, err := fetchHRISEnvelope(ctx, client, hierURL, c.AuthType, authMap); err != nil {
		bundle.Warnings = append(bundle.Warnings, fmt.Sprintf("Hierarki approval tidak ditarik (%s): %v", hierURL, err))
	} else {
		var wrap struct {
			Items []hrisHierarchyItem `json:"items"`
		}
		if err := json.Unmarshal(env.Data, &wrap); err == nil {
			bundle.Hierarchy = wrap.Items
		}
	}

	// 3. Pull Drivers
	drvURL := joinConnectorURL(base, drvPath)
	if env, err := fetchHRISEnvelope(ctx, client, drvURL, c.AuthType, authMap); err != nil {
		bundle.Warnings = append(bundle.Warnings, fmt.Sprintf("Master supir tidak ditarik (%s): %v", drvURL, err))
	} else {
		var wrap struct {
			Items []hrisDriverItem `json:"items"`
		}
		if err := json.Unmarshal(env.Data, &wrap); err == nil {
			bundle.Drivers = wrap.Items
		}
	}

	// 4. Pull Driver Attendance & Schedules
	attURL := appendQueryParams(joinConnectorURL(base, attPath), map[string]string{
		"from": attFrom,
		"to":   attTo,
	})
	if env, err := fetchHRISEnvelope(ctx, client, attURL, c.AuthType, authMap); err != nil {
		bundle.Warnings = append(bundle.Warnings, fmt.Sprintf("Jadwal/kehadiran supir tidak ditarik (%s): %v", attURL, err))
	} else {
		var wrap struct {
			Items []hrisAttendanceItem `json:"items"`
		}
		if err := json.Unmarshal(env.Data, &wrap); err == nil {
			bundle.Attendance = wrap.Items
		}
		if env.Meta != nil {
			bundle.LeaveFilterActive = env.Meta.LeaveFilterActive
			bundle.PermitFilterActive = env.Meta.PermitFilterActive
		}
	}

	return bundle, nil
}

func fetchHRISEnvelope(ctx context.Context, client *http.Client, targetURL, authType string, authMap map[string]any) (*hrisEnvelope, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, targetURL, nil)
	if err != nil {
		return nil, err
	}
	req.Header.Set("Accept", "application/json")
	if authMap != nil {
		applyAuthHeaders(req, authType, authMap)
	}
	resp, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, 16<<20))
	if err != nil {
		return nil, err
	}
	var env hrisEnvelope
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		if json.Unmarshal(body, &env) == nil && env.Error != nil && env.Error.Message != "" {
			return nil, fmt.Errorf("HTTP %d (%s): %s", resp.StatusCode, env.Error.Code, env.Error.Message)
		}
		preview := strings.TrimSpace(string(body))
		if len(preview) > 200 {
			preview = preview[:200] + "..."
		}
		return nil, fmt.Errorf("HTTP %d: %s", resp.StatusCode, preview)
	}
	if err := json.Unmarshal(body, &env); err != nil {
		return nil, fmt.Errorf("respons bukan JSON valid: %w", err)
	}
	if !env.Success {
		if env.Error != nil && env.Error.Message != "" {
			return nil, fmt.Errorf("%s: %s", env.Error.Code, env.Error.Message)
		}
		return nil, fmt.Errorf("endpoint mengembalikan success=false")
	}
	return &env, nil
}

func normalizeHRISBridgeRoot(baseURL string) string {
	b := strings.TrimRight(strings.TrimSpace(baseURL), "/")
	lower := strings.ToLower(b)
	for _, suffix := range []string{"/health", "/employees", "/drivers", "/drivers/attendance", "/approvals/hierarchy"} {
		if strings.HasSuffix(lower, suffix) {
			return strings.TrimRight(b[:len(b)-len(suffix)], "/")
		}
	}
	return b
}

func appendQueryParams(rawURL string, params map[string]string) string {
	u, err := url.Parse(rawURL)
	if err != nil {
		return rawURL
	}
	q := u.Query()
	for k, v := range params {
		if strings.TrimSpace(v) != "" && q.Get(k) == "" {
			q.Set(k, v)
		}
	}
	u.RawQuery = q.Encode()
	return u.String()
}

func classifyAttendanceWindow(item hrisAttendanceItem) (string, time.Time, time.Time, bool) {
	workDay, okStart := parseYMDWIB(item.WorkDate)
	if !okStart {
		return "", time.Time{}, time.Time{}, false
	}
	endDay, okEnd := parseYMDWIB(item.EndDate)
	if !okEnd || endDay.Before(workDay) {
		endDay = workDay
	}

	fullDayStart := workDay
	fullDayEnd := endDay.AddDate(0, 0, 1)

	parsedIn, hasIn := parseRFC3339Ptr(item.TimeIn)
	parsedOut, hasOut := parseRFC3339Ptr(item.TimeOut)

	statusBlob := strings.ToLower(strings.TrimSpace(ptrStr(item.RawStatusCode) + " " + ptrStr(item.RawStatusDesc)))

	switch strings.ToUpper(strings.TrimSpace(item.SourceType)) {
	case "SHIFT_PLAN":
		if item.IsPublicHoliday || isTruthyFlag(ptrStr(item.ShiftIsHolidayRaw)) || strings.Contains(statusBlob, "libur") || strings.Contains(statusBlob, "off") {
			return "OFF", fullDayStart, fullDayEnd, true
		}
		if hasIn && hasOut && parsedOut.After(parsedIn) {
			return "SHIFT", parsedIn, parsedOut, true
		}
		return "SHIFT", workDay.Add(8 * time.Hour), workDay.Add(17 * time.Hour), true

	case "ATTENDANCE":
		if strings.Contains(statusBlob, "sakit") || strings.Contains(statusBlob, "sick") {
			return "SICK", fullDayStart, fullDayEnd, true
		}
		if strings.Contains(statusBlob, "cuti") || strings.Contains(statusBlob, "leave") {
			return "LEAVE", fullDayStart, fullDayEnd, true
		}
		if strings.Contains(statusBlob, "ijin") || strings.Contains(statusBlob, "izin") || strings.Contains(statusBlob, "permit") {
			return "PERMIT", fullDayStart, fullDayEnd, true
		}
		if strings.Contains(statusBlob, "libur") || strings.Contains(statusBlob, "off") || strings.Contains(statusBlob, "alpha") || strings.Contains(statusBlob, "mangkir") {
			return "OFF", fullDayStart, fullDayEnd, true
		}
		if hasIn && hasOut && parsedOut.After(parsedIn) {
			return "SHIFT", parsedIn, parsedOut, true
		}
		if hasIn {
			fallbackOut := parsedIn.Add(9 * time.Hour)
			return "SHIFT", parsedIn, fallbackOut, true
		}
		return "", time.Time{}, time.Time{}, false

	case "LEAVE_REQ":
		sType := "LEAVE"
		if strings.Contains(statusBlob, "sakit") || strings.Contains(statusBlob, "sick") {
			sType = "SICK"
		}
		if hasIn && hasOut && parsedOut.After(parsedIn) {
			return sType, parsedIn, parsedOut, true
		}
		return sType, fullDayStart, fullDayEnd, true

	case "PERMIT_REQ":
		if hasIn && hasOut && parsedOut.After(parsedIn) {
			return "PERMIT", parsedIn, parsedOut, true
		}
		return "PERMIT", fullDayStart, fullDayEnd, true

	case "WFH_REQ":
		return "SHIFT", workDay.Add(8 * time.Hour), endDay.Add(17 * time.Hour), true

	default:
		return "", time.Time{}, time.Time{}, false
	}
}

func parseYMDWIB(raw string) (time.Time, bool) {
	raw = strings.TrimSpace(raw)
	if len(raw) >= 10 {
		raw = raw[:10]
	}
	t, err := time.ParseInLocation("2006-01-02", raw, wibSyncZone)
	if err != nil {
		return time.Time{}, false
	}
	return t, true
}

func parseRFC3339Ptr(p *string) (time.Time, bool) {
	if p == nil || strings.TrimSpace(*p) == "" {
		return time.Time{}, false
	}
	t, err := time.Parse(time.RFC3339, strings.TrimSpace(*p))
	if err != nil {
		return time.Time{}, false
	}
	return t, true
}

func isTruthyFlag(raw string) bool {
	switch strings.ToUpper(strings.TrimSpace(raw)) {
	case "Y", "YES", "1", "TRUE", "T":
		return true
	default:
		return false
	}
}

func ptrStr(p *string) string {
	if p == nil {
		return ""
	}
	return strings.TrimSpace(*p)
}

func firstNonEmpty(vals ...string) string {
	for _, v := range vals {
		if strings.TrimSpace(v) != "" {
			return strings.TrimSpace(v)
		}
	}
	return ""
}

func extractInt64(v any) int64 {
	switch n := v.(type) {
	case float64:
		return int64(n)
	case int64:
		return n
	case int:
		return int64(n)
	case json.Number:
		if parsed, err := n.Int64(); err == nil {
			return parsed
		}
	}
	return 0
}

func pickStringWithFallbacks(row map[string]any, mapping map[string]string, target string, fallbacks ...string) string {
	if mapped, ok := mapping[target]; ok && strings.TrimSpace(mapped) != "" {
		if val := lookupDotPath(row, mapped); val != nil {
			if s := strings.TrimSpace(fmt.Sprint(val)); s != "" && s != "<nil>" {
				return s
			}
		}
	}
	for _, fb := range fallbacks {
		if val := lookupDotPath(row, fb); val != nil {
			if s := strings.TrimSpace(fmt.Sprint(val)); s != "" && s != "<nil>" {
				return s
			}
		}
	}
	return ""
}

func isBoolTrue(v any) bool {
	b, ok := v.(bool)
	return ok && b
}