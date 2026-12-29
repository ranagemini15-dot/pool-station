package sopflow

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/pkg"
)

// TripFlightChecklistItem represents a single verified Pre-Flight / Post-Flight checklist item.
type TripFlightChecklistItem struct {
	Code    string `json:"code"`
	Label   string `json:"label"`
	Checked bool   `json:"checked"`
	Group   string `json:"group"` // DOCUMENT | VEHICLE
}

// TripFlightPhoto represents a signed inspection photo with slot metadata.
type TripFlightPhoto struct {
	Slot     string `json:"slot"` // FRONT | LEFT | BACK | RIGHT | ODOMETER_FUEL | OTHER
	Label    string `json:"label"`
	URL      string `json:"url"`
	ObjectID string `json:"object_id,omitempty"`
}

// TripFlightPhase represents either Pre-Flight (before departure) or Post-Flight (after arrival).
type TripFlightPhase struct {
	CompletedAt       *time.Time                `json:"completed_at,omitempty"`
	OdometerKM        *int                      `json:"odometer_km,omitempty"`
	FuelLevelPct      *int                      `json:"fuel_level_pct,omitempty"`
	EtollBalance      *float64                  `json:"etoll_balance,omitempty"`
	Notes             string                    `json:"notes,omitempty"`
	ReadyConfirmed    bool                      `json:"ready_confirmed"`
	DocumentChecklist []TripFlightChecklistItem `json:"document_checklist"`
	VehicleChecklist  []TripFlightChecklistItem `json:"vehicle_checklist"`
	Photos            []TripFlightPhoto         `json:"photos"`
	PhotoCount        int                       `json:"photo_count"`
	DamagePins        []DamagePin               `json:"damage_pins"`
}

// TripFlightExpense represents an expense receipt attached to the trip.
type TripFlightExpense struct {
	ID                uuid.UUID `json:"id"`
	ExpenseCategory   string    `json:"expense_category"`
	Amount            float64   `json:"amount"`
	Liters            *float64  `json:"liters,omitempty"`
	FuelTypeCode      string    `json:"fuel_type_code,omitempty"`
	UnitPricePerLiter *float64  `json:"unit_price_per_liter,omitempty"`
	IsFullTank        bool      `json:"is_full_tank"`
	MerchantName      string    `json:"merchant_name,omitempty"`
	Description       string    `json:"description,omitempty"`
	ReceiptImageURL   string    `json:"receipt_image_url"`
	BilledTo          string    `json:"billed_to"`
	Status            string    `json:"status"`
	ExpenseDate       time.Time `json:"expense_date"`
}

// TripFlightLinkedIssue represents an ops_issues maintenance ticket linked to the trip's vehicle.
type TripFlightLinkedIssue struct {
	ID              uuid.UUID `json:"id"`
	IssueNumber     string    `json:"issue_number"`
	Title           string    `json:"title"`
	Category        string    `json:"category"`
	Priority        string    `json:"priority"`
	Status          string    `json:"status"`
	IsUnsafeToDrive bool      `json:"is_unsafe_to_drive"`
	CreatedAt       time.Time `json:"created_at"`
}

// TripFlightReportItem is the summary row returned by GET /api/v1/reports/trips.
type TripFlightReportItem struct {
	TaskKind                 string     `json:"task_kind"` // POOL_BOOKING | DRIVER_ASSIGNMENT
	TaskID                   uuid.UUID  `json:"task_id"`
	TaskCode                 string     `json:"task_code"`
	Status                   string     `json:"status"`
	DriverID                 uuid.UUID  `json:"driver_id"`
	DriverName               string     `json:"driver_name"`
	DriverEmployeeID         string     `json:"driver_employee_id"`
	RequesterName            string     `json:"requester_name"`
	RequesterDepartment      string     `json:"requester_department,omitempty"`
	VehicleID                *uuid.UUID `json:"vehicle_id,omitempty"`
	VehicleLabel             string     `json:"vehicle_label"`
	PlateNumber              string     `json:"plate_number,omitempty"`
	Destination              string     `json:"destination"`
	GatePassQR               string     `json:"gate_pass_qr,omitempty"`
	ScheduledStart           time.Time  `json:"scheduled_start"`
	ScheduledEnd             time.Time  `json:"scheduled_end"`
	DriverAckAt              *time.Time `json:"driver_ack_at,omitempty"`
	TaskStartedAt            *time.Time `json:"task_started_at,omitempty"`
	GateCheckoutAt           *time.Time `json:"gate_checkout_at,omitempty"`
	GateReturnedAt           *time.Time `json:"gate_returned_at,omitempty"`
	TaskCompletedAt          *time.Time `json:"task_completed_at,omitempty"`
	EffectiveStartAt         *time.Time `json:"effective_start_at,omitempty"`
	EffectiveEndAt           *time.Time `json:"effective_end_at,omitempty"`
	IsLiveRunning            bool       `json:"is_live_running"`
	IsOverdue                bool       `json:"is_overdue"`
	DurationMinutes          int        `json:"duration_minutes"`
	DurationBasis            string     `json:"duration_basis"` // GATE_TO_GATE | START_TO_FINISH | LIVE_RUNNING | SCHEDULE_FALLBACK
	StartOdometerKM          *int       `json:"start_odometer_km,omitempty"`
	EndOdometerKM            *int       `json:"end_odometer_km,omitempty"`
	DistanceKM               *int       `json:"distance_km,omitempty"`
	DeltaKM                  *int       `json:"delta_km,omitempty"`
	StartFuelPct             *int       `json:"start_fuel_pct,omitempty"`
	EndFuelPct               *int       `json:"end_fuel_pct,omitempty"`
	TotalFuelLiters          float64    `json:"total_fuel_liters"`
	KMPerLiter               *float64   `json:"km_per_liter,omitempty"`
	CostPerKM                *float64   `json:"cost_per_km,omitempty"`
	FuelAnomalyFlags         []string   `json:"fuel_anomaly_flags"`
	PrePhotoCount            int        `json:"pre_photo_count"`
	PostPhotoCount           int        `json:"post_photo_count"`
	ExpenseCount             int        `json:"expense_count"`
	ExpenseTotal             float64    `json:"expense_total"`
	NeedsAttention           bool       `json:"needs_attention"`
	AttentionLevel           string     `json:"attention_level"` // CLEAR | WATCH | ACTION_REQUIRED
	AttentionKeywords        []string   `json:"attention_keywords"`
	AttentionSummary         string     `json:"attention_summary,omitempty"`
	FailedChecklist          []string   `json:"failed_checklist_items"`
	StartNotes               string     `json:"start_notes,omitempty"`
	EndNotes                 string     `json:"end_notes,omitempty"`
	DriverClearanceStatus    string     `json:"driver_clearance_status,omitempty"` // GO | GO_WITH_DEFECT | NO_GO
	PreflightDurationSec     *int       `json:"preflight_duration_sec,omitempty"`
	PreflightDeclaration     bool       `json:"preflight_declaration"`
	PreflightDeclaredAt      *time.Time `json:"preflight_declared_at,omitempty"`
	PencilWhippingSuspected  bool       `json:"pencil_whipping_suspected"`
	AcknowledgedOpenIssueIDs []string   `json:"acknowledged_open_issue_ids"`
	LastDeviceBatteryPct     *int       `json:"last_device_battery_pct,omitempty"`
	LastDeviceIsCharging     *bool      `json:"last_device_is_charging,omitempty"`
	BatteryLossDetected      bool       `json:"battery_loss_detected"`
	MovingDurationSec        int        `json:"moving_duration_sec"`
	StandbyDurationSec       int        `json:"standby_duration_sec"`
	TelemetryCoveragePct     *float64   `json:"telemetry_coverage_pct,omitempty"`
	GPSOfflineIncidentsCount int        `json:"gps_offline_incidents_count"`
	ClosedByFallbackUserID   *uuid.UUID `json:"closed_by_fallback_user_id,omitempty"`
	ClosedByFallbackName     string     `json:"closed_by_fallback_name,omitempty"`
	FallbackCloseReason      string     `json:"fallback_close_reason,omitempty"`
	WorkHours24h             float64    `json:"work_hours_24h"`
	RestHoursSinceLast       *float64   `json:"rest_hours_since_last,omitempty"`
	FatigueWarning           bool       `json:"fatigue_warning"`
	FatigueReason            string     `json:"fatigue_reason,omitempty"`
	IsException              bool       `json:"is_exception"`
	SortTime                 time.Time  `json:"sort_time"`
}

// TripFlightReportSummary aggregates KPIs for GET /api/v1/reports/trips.
type TripFlightReportSummary struct {
	TotalTrips           int     `json:"total_trips"`
	ActiveLiveTrips      int     `json:"active_live_trips"`
	CompletedTrips       int     `json:"completed_trips"`
	AttentionTrips       int     `json:"attention_trips"`
	ExceptionTrips       int     `json:"exception_trips"`
	NoGoTrips            int     `json:"no_go_trips"`
	BatteryLossTrips     int     `json:"battery_loss_trips"`
	TotalDistanceKM      int     `json:"total_distance_km"`
	TotalDurationMinutes int     `json:"total_duration_minutes"`
	TotalExpenses        float64 `json:"total_expenses"`
}

// TripFlightDossier is the full aviation Pre-Flight & Post-Flight dossier returned by GET /api/v1/reports/trips/{kind}/{id}.
type TripFlightDossier struct {
	TripFlightReportItem
	ServerNow          time.Time                `json:"server_now"`
	GateCheckoutByName string                   `json:"gate_checkout_by_name,omitempty"`
	GateReturnedByName string                   `json:"gate_returned_by_name,omitempty"`
	KeysReturnedAt     *time.Time               `json:"keys_returned_at,omitempty"`
	PreFlight          TripFlightPhase          `json:"pre_flight"`
	PostFlight         TripFlightPhase          `json:"post_flight"`
	Expenses           []TripFlightExpense      `json:"expenses"`
	LinkedIssues            []TripFlightLinkedIssue  `json:"linked_issues"`
	ImpactedBookings        []ImpactedBookingSummary `json:"impacted_bookings"`
	ActiveWarranties        []VehicleWarrantyInfo    `json:"active_warranties"`
	FuelEfficiencyAnalytics *FuelEfficiencyAnalytics `json:"fuel_efficiency_analytics,omitempty"`
}

var defaultChecklistLabels = map[string]string{
	"DOC_STNK":             "STNK asli & pajak kendaraan aktif",
	"DOC_SIM":              "SIM asli & kondisi fisik fit mengemudi",
	"DOC_KEYS_CARDS":       "Kunci, perlengkapan & E-Toll / BBM siap",
	"DOC_SURAT_JALAN":      "Surat Jalan / dokumen tugas sudah dicek",
	"DOC_PICKUP_CONFIRMED": "Titik jemput, tujuan & pejabat dikonfirmasi",
	"VEH_TIRES":            "Ban & tekanan angin dalam kondisi baik",
	"VEH_BRAKES":           "Rem & kemudi berfungsi normal",
	"VEH_LIGHTS":           "Lampu utama, rem & sein menyala baik",
	"VEH_WIPERS":           "Wiper, spion & klakson berfungsi normal",
	"VEH_EMERGENCY_KIT":    "AC, ban serep & dongkrak tersedia",
}

var maintenanceActionKeywords = []string{
	"rem", "kampas", "oli", "kasar", "getar", "bunyi", "bocor", "ban",
	"baret", "penyok", "pecah", "retak", "lampu", "mati", "ac", "panas",
	"overheat", "aki", "mogok", "kopling", "stir", "spion", "wiper",
	"kaca", "rusak", "ganti", "servis", "service", "asap", "bau",
}

var maintenanceWatchKeywords = []string{
	"kendala", "masalah", "cek", "kurang", "tipis", "aus", "lemah", "seret", "bunyi-bunyi",
}

var nonAlnumRegex = regexp.MustCompile(`[^a-z0-9\s-]+`)

func computeServerTripDuration(
	schedStart, schedEnd time.Time,
	gateOut, taskStarted, gateRet, taskDone *time.Time,
	isActive bool,
	now time.Time,
) (effStart *time.Time, effEnd *time.Time, minutes int, basis string, isLive bool) {
	if gateOut != nil {
		t := *gateOut
		effStart = &t
	} else if taskStarted != nil {
		t := *taskStarted
		effStart = &t
	}

	if isActive {
		if effStart == nil {
			s := schedStart
			effStart = &s
		}
		e := now
		effEnd = &e
		isLive = true
		basis = "LIVE_RUNNING"
		d := int(now.Sub(*effStart).Minutes())
		if d < 0 {
			d = 0
		}
		return effStart, effEnd, d, basis, true
	}

	if gateRet != nil {
		t := *gateRet
		effEnd = &t
	} else if taskDone != nil {
		t := *taskDone
		effEnd = &t
	}

	if gateOut != nil && gateRet != nil && gateRet.After(*gateOut) {
		return effStart, effEnd, int(gateRet.Sub(*gateOut).Minutes()), "GATE_TO_GATE", false
	}
	if effStart != nil && effEnd != nil && effEnd.After(*effStart) {
		return effStart, effEnd, int(effEnd.Sub(*effStart).Minutes()), "START_TO_FINISH", false
	}
	s := schedStart
	e := schedEnd
	d := int(e.Sub(s).Minutes())
	if d < 0 {
		d = 0
	}
	if effStart == nil {
		effStart = &s
	}
	if effEnd == nil {
		effEnd = &e
	}
	return effStart, effEnd, d, "SCHEDULE_FALLBACK", false
}

func isNegatedKeywordMatch(text string, matchStart int) bool {
	prefix := text[:matchStart]
	negations := []string{"tidak ada ", "tanpa ", "ga ada ", "gak ada ", "nggak ada ", "bebas ", "bukan "}
	for _, neg := range negations {
		if strings.HasSuffix(prefix, neg) {
			return true
		}
	}
	return false
}

func detectMaintenanceAttention(startNotes, endNotes string, failedItems []string) (needs bool, level string, matched []string, summary string) {
	seen := make(map[string]bool)
	actionHit := false
	watchHit := len(failedItems) > 0

	combined := strings.ToLower(strings.TrimSpace(startNotes + " . " + endNotes))
	normalized := " " + nonAlnumRegex.ReplaceAllString(combined, " ") + " "

	checkWordList := func(words []string, isAction bool) {
		for _, kw := range words {
			needle := " " + kw + " "
			offset := 0
			for {
				idx := strings.Index(normalized[offset:], needle)
				if idx < 0 {
					break
				}
				absIdx := offset + idx + 1
				if !isNegatedKeywordMatch(normalized, absIdx) {
					if !seen[kw] {
						seen[kw] = true
						matched = append(matched, kw)
					}
					if isAction {
						actionHit = true
					} else {
						watchHit = true
					}
					break
				}
				offset = absIdx + len(kw)
			}
		}
	}

	checkWordList(maintenanceActionKeywords, true)
	checkWordList(maintenanceWatchKeywords, false)

	if len(failedItems) > 0 {
		actionHit = true
	}

	if actionHit {
		level = "ACTION_REQUIRED"
		needs = true
	} else if watchHit {
		level = "WATCH"
		needs = true
	} else {
		level = "CLEAR"
		needs = false
	}
	if matched == nil {
		matched = []string{}
	}

	parts := make([]string, 0, 2)
	if len(failedItems) > 0 {
		parts = append(parts, fmt.Sprintf("%d item ceklist gagal/tidak normal", len(failedItems)))
	}
	if len(matched) > 0 {
		parts = append(parts, "Terdeteksi catatan: "+strings.Join(matched, ", "))
	}
	summary = strings.Join(parts, " · ")
	return needs, level, matched, summary
}

func parsePhotoSlotAndLabel(rawURL string, idx int) (slot string, label string) {
	upper := strings.ToUpper(rawURL)
	switch {
	case strings.Contains(upper, "ODOMETER_FUEL") || strings.Contains(upper, "ODOMETER") || strings.Contains(upper, "BBM"):
		return "ODOMETER_FUEL", "Odometer & BBM Bar"
	case strings.Contains(upper, "_FRONT_") || strings.Contains(upper, "BODY_FRONT") || strings.Contains(upper, "PRE_1_") || strings.Contains(upper, "POST_1_"):
		return "FRONT", "Depan + Plat Nomor"
	case strings.Contains(upper, "_LEFT_") || strings.Contains(upper, "BODY_LEFT") || strings.Contains(upper, "PRE_2_") || strings.Contains(upper, "POST_2_"):
		return "LEFT", "Samping Kiri"
	case strings.Contains(upper, "_BACK_") || strings.Contains(upper, "BODY_BACK") || strings.Contains(upper, "PRE_3_") || strings.Contains(upper, "POST_3_"):
		return "BACK", "Belakang + Plat Nomor"
	case strings.Contains(upper, "_RIGHT_") || strings.Contains(upper, "BODY_RIGHT") || strings.Contains(upper, "PRE_4_") || strings.Contains(upper, "POST_4_"):
		return "RIGHT", "Samping Kanan"
	case strings.Contains(upper, "PRE_5_") || strings.Contains(upper, "POST_5_"):
		return "ODOMETER_FUEL", "Odometer & BBM Bar"
	default:
		return "OTHER", fmt.Sprintf("Foto #%d", idx+1)
	}
}

func (h *Handler) buildSignedTripPhotos(rawJSON []byte) []TripFlightPhoto {
	urls := make([]string, 0)
	if len(rawJSON) > 0 {
		_ = json.Unmarshal(rawJSON, &urls)
	}
	out := make([]TripFlightPhoto, 0, len(urls))
	for i, raw := range urls {
		trimmed := strings.TrimSpace(raw)
		if trimmed == "" {
			continue
		}
		slot, label := parsePhotoSlotAndLabel(trimmed, i)
		signed := h.signMediaURL(trimmed, 2*time.Hour)
		out = append(out, TripFlightPhoto{
			Slot:     slot,
			Label:    label,
			URL:      signed,
			ObjectID: strings.TrimPrefix(strings.SplitN(trimmed, "?", 2)[0], receiptURLPrefix),
		})
	}
	return out
}

func splitChecklistJSON(rawJSON []byte, templateLabels map[string]string) (docs []TripFlightChecklistItem, veh []TripFlightChecklistItem, notes string, ready bool, failed []string) {
	docs = make([]TripFlightChecklistItem, 0)
	veh = make([]TripFlightChecklistItem, 0)
	failed = make([]string, 0)
	if len(rawJSON) == 0 {
		return docs, veh, "", false, failed
	}

	rawMap := make(map[string]any)
	if err := json.Unmarshal(rawJSON, &rawMap); err != nil {
		return docs, veh, "", false, failed
	}

	if n, ok := rawMap["_notes"].(string); ok {
		notes = strings.TrimSpace(n)
	}
	if r, ok := rawMap["_ready_confirmed"].(bool); ok {
		ready = r
	}

	docSub := make(map[string]bool)
	if m, ok := rawMap["_documents"].(map[string]any); ok {
		for k, v := range m {
			if b, isBool := v.(bool); isBool {
				docSub[strings.ToUpper(strings.TrimSpace(k))] = b
			}
		}
	}

	keys := make([]string, 0, len(rawMap))
	for k := range rawMap {
		keys = append(keys, k)
	}
	sort.Strings(keys)

	seenDocs := make(map[string]bool)
	for _, k := range keys {
		if strings.HasPrefix(k, "_") {
			continue
		}
		checked, isBool := rawMap[k].(bool)
		if !isBool {
			continue
		}
		upper := strings.ToUpper(strings.TrimSpace(k))
		label := lookupChecklistLabel(upper, templateLabels)
		if strings.HasPrefix(upper, "DOC_") {
			seenDocs[upper] = true
			docs = append(docs, TripFlightChecklistItem{Code: upper, Label: label, Checked: checked, Group: "DOCUMENT"})
		} else {
			veh = append(veh, TripFlightChecklistItem{Code: upper, Label: label, Checked: checked, Group: "VEHICLE"})
		}
		if !checked {
			failed = append(failed, label)
		}
	}
	for k, checked := range docSub {
		key := k
		if !strings.HasPrefix(key, "DOC_") {
			key = "DOC_" + key
		}
		if seenDocs[key] {
			continue
		}
		label := lookupChecklistLabel(key, templateLabels)
		docs = append(docs, TripFlightChecklistItem{Code: key, Label: label, Checked: checked, Group: "DOCUMENT"})
		if !checked {
			failed = append(failed, label)
		}
	}
	return docs, veh, notes, ready, failed
}

func lookupChecklistLabel(upperCode string, templateLabels map[string]string) string {
	if l, ok := defaultChecklistLabels[upperCode]; ok {
		return l
	}
	if templateLabels != nil {
		if l, ok := templateLabels[upperCode]; ok && strings.TrimSpace(l) != "" {
			return l
		}
	}
	return strings.ReplaceAll(strings.TrimPrefix(strings.TrimPrefix(upperCode, "DOC_"), "VEH_"), "_", " ")
}

func loadInspectionTemplateLabelMap(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) map[string]string {
	out := make(map[string]string)
	rows, err := tx.Query(ctx, `SELECT UPPER(item_code), item_label FROM ops_inspection_templates WHERE tenant_id = $1`, tenantID)
	if err != nil {
		return out
	}
	defer rows.Close()
	for rows.Next() {
		var code, label string
		if e := rows.Scan(&code, &label); e == nil {
			out[code] = label
		}
	}
	return out
}

func countJSONArray(raw []byte) int {
	if len(raw) == 0 {
		return 0
	}
	var arr []any
	if err := json.Unmarshal(raw, &arr); err != nil {
		return 0
	}
	return len(arr)
}

func parseStringSliceJSON(raw string) []string {
	out := []string{}
	if strings.TrimSpace(raw) == "" {
		return out
	}
	_ = json.Unmarshal([]byte(raw), &out)
	if out == nil {
		return []string{}
	}
	return out
}

func finalizeTripMetrics(it *TripFlightReportItem, fuelLiters float64, expenseDates []time.Time, lastPointAt *time.Time, now time.Time) {
	it.TotalFuelLiters = fuelLiters
	it.PencilWhippingSuspected = it.PreflightDurationSec != nil && *it.PreflightDurationSec > 0 && *it.PreflightDurationSec < 20
	if it.AcknowledgedOpenIssueIDs == nil {
		it.AcknowledgedOpenIssueIDs = []string{}
	}
	refTime := now
	if !it.IsLiveRunning && it.EffectiveEndAt != nil {
		refTime = *it.EffectiveEndAt
	}
	it.BatteryLossDetected = pkg.EvaluateBatteryLoss(it.BatteryLossDetected, it.LastDeviceBatteryPct, it.LastDeviceIsCharging, lastPointAt, refTime)
	it.IsOverdue = it.IsLiveRunning && now.After(it.ScheduledEnd.Add(30*time.Minute))

	an := pkg.EvaluateFuelAnomalies(pkg.FuelAnomalyInput{
		StartOdometerKM:  it.StartOdometerKM,
		EndOdometerKM:    it.EndOdometerKM,
		TotalFuelLiters:  fuelLiters,
		TotalExpenseIDR:  it.ExpenseTotal,
		EffectiveStartAt: it.EffectiveStartAt,
		EffectiveEndAt:   it.EffectiveEndAt,
		ExpenseDates:     expenseDates,
		HasOdoOverride:   false,
	})
	it.DeltaKM = an.DeltaKM
	it.KMPerLiter = an.KMPerLiter
	it.CostPerKM = an.CostPerKM
	it.FuelAnomalyFlags = an.AnomalyFlags

	it.IsException = pkg.IsTripException(pkg.TripExceptionInput{
		DriverClearanceStatus:   it.DriverClearanceStatus,
		NeedsAttention:          it.NeedsAttention,
		PencilWhippingSuspected: it.PencilWhippingSuspected,
		BatteryLossDetected:     it.BatteryLossDetected,
		GPSOfflineIncidents:     it.GPSOfflineIncidentsCount,
		FuelAnomalyCount:        len(it.FuelAnomalyFlags),
		IsOverdue:               it.IsOverdue,
		FatigueWarning:          it.FatigueWarning,
		FallbackCloseReason:     it.FallbackCloseReason,
	})
}

// ListTripFlightReports handles GET /api/v1/reports/trips.
func (h *Handler) ListTripFlightReports(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, _ := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas pengguna wajib diisi.")
		return
	}

	upperRole := strings.ToUpper(strings.TrimSpace(role))
	isPrivileged := upperRole == "ADMIN_GA" || upperRole == "SUPER_ADMIN" || upperRole == "APPROVER" || upperRole == "SECURITY"

	kindFilter := strings.ToUpper(strings.TrimSpace(r.URL.Query().Get("kind")))
	statusFilter := strings.ToUpper(strings.TrimSpace(r.URL.Query().Get("status")))
	melFilter := strings.ToUpper(strings.TrimSpace(r.URL.Query().Get("mel_status")))
	exceptionsOnly := strings.EqualFold(strings.TrimSpace(r.URL.Query().Get("exceptions_only")), "true")
	search := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("search")))

	limit := 100
	if raw := strings.TrimSpace(r.URL.Query().Get("limit")); raw != "" {
		if n, e := strconv.Atoi(raw); e == nil && n > 0 {
			if n > 200 {
				n = 200
			}
			limit = n
		}
	}

	var filterDriverID *uuid.UUID
	if rawDrv := strings.TrimSpace(r.URL.Query().Get("driver_id")); rawDrv != "" {
		if parsed, e := uuid.Parse(rawDrv); e == nil && isPrivileged {
			filterDriverID = &parsed
		}
	}

	now := time.Now().UTC()
	items := make([]TripFlightReportItem, 0)

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		tmplLabels := loadInspectionTemplateLabelMap(ctx, tx, tenantID)
		fatigueMap := computeDriverFatigueMap(ctx, tx, tenantID, now)

		type expAgg struct {
			cnt    int
			sum    float64
			liters float64
			dates  []time.Time
		}
		expByBooking := make(map[uuid.UUID]expAgg)
		expByAssignment := make(map[uuid.UUID]expAgg)
		eRows, eErr := tx.Query(ctx, `
			SELECT booking_id, driver_assignment_id, amount, COALESCE(liters, 0), expense_category, expense_date
			FROM ops_driver_expense_reports
			WHERE tenant_id = $1
		`, tenantID)
		if eErr == nil {
			for eRows.Next() {
				var bID, aID uuid.NullUUID
				var amt, lit float64
				var cat string
				var eDate time.Time
				if sErr := eRows.Scan(&bID, &aID, &amt, &lit, &cat, &eDate); sErr == nil {
					addLit := 0.0
					if strings.EqualFold(cat, "FUEL") && lit > 0 {
						addLit = lit
					}
					if bID.Valid {
						prev := expByBooking[bID.UUID]
						prev.cnt++
						prev.sum += amt
						prev.liters += addLit
						prev.dates = append(prev.dates, eDate)
						expByBooking[bID.UUID] = prev
					}
					if aID.Valid {
						prev := expByAssignment[aID.UUID]
						prev.cnt++
						prev.sum += amt
						prev.liters += addLit
						prev.dates = append(prev.dates, eDate)
						expByAssignment[aID.UUID] = prev
					}
				}
			}
			eRows.Close()
		}

		// 1. Pool Bookings
		if kindFilter == "" || kindFilter == "ALL" || kindFilter == "POOL_BOOKING" {
			poolWhere := `b.tenant_id = $1 AND b.status::text IN ('APPROVED', 'CHECKED_OUT', 'COMPLETED', 'CHECKED_IN')`
			poolArgs := []any{tenantID}
			if !isPrivileged {
				poolWhere += ` AND (d.user_id = $2 OR b.requester_id = $2)`
				poolArgs = append(poolArgs, *actorID)
			} else if filterDriverID != nil {
				poolWhere += ` AND d.id = $2`
				poolArgs = append(poolArgs, *filterDriverID)
			}
			poolQuery := `
				SELECT
					b.id, b.booking_code, b.status::text,
					COALESCE(d.id, '00000000-0000-0000-0000-000000000000'::uuid),
					COALESCE(du.full_name, u.full_name),
					COALESCE(du.employee_id, u.employee_id),
					u.full_name, COALESCE(u.department, ''),
					v.id, TRIM(v.plate_number || ' — ' || v.brand || ' ' || v.model), v.plate_number,
					b.destination, COALESCE(b.gate_pass_qr, ''),
					b.start_time, b.end_time,
					ack.confirmed_at,
					w.pre_checkout_completed_at, w.gate_checkout_at, w.gate_returned_at,
					COALESCE(w.keys_returned_at, w.post_checkin_completed_at),
					w.pre_checkout_odometer_km, w.post_checkin_odometer_km,
					w.pre_checkout_fuel_pct, w.post_checkin_fuel_pct,
					COALESCE(w.pre_checkout_checklist_json, '{}'::jsonb)::text,
					COALESCE(w.pre_checkout_photo_urls, '[]'::jsonb)::text,
					COALESCE(w.post_checkin_photo_urls, '[]'::jsonb)::text,
					COALESCE(w.post_checkin_notes, ''),
					COALESCE(w.driver_clearance_status, ''),
					w.preflight_duration_sec,
					COALESCE(w.preflight_declaration, FALSE),
					w.preflight_declared_at,
					COALESCE(w.acknowledged_open_issue_ids, '[]'::jsonb)::text,
					w.last_device_battery_pct,
					w.last_device_is_charging,
					COALESCE(w.battery_loss_detected, FALSE),
					COALESCE(w.moving_duration_sec, 0),
					COALESCE(w.standby_duration_sec, 0),
					w.telemetry_coverage_pct::double precision,
					w.last_telemetry_point_at,
					COALESCE(w.gps_offline_incidents_count, 0),
					w.closed_by_fallback_user_id,
					COALESCE(fb.full_name, ''),
					COALESCE(w.fallback_close_reason, ''),
					b.updated_at
				FROM bkg_bookings b
				JOIN emp_user u ON u.id = b.requester_id AND u.tenant_id = b.tenant_id
				JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
				LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
				LEFT JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = b.tenant_id
				LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
				LEFT JOIN emp_user fb ON fb.id = w.closed_by_fallback_user_id AND fb.tenant_id = b.tenant_id
				LEFT JOIN ops_driver_acknowledgements ack
					ON ack.tenant_id = b.tenant_id
				   AND ack.task_kind = 'POOL_BOOKING'
				   AND ack.task_id = b.id
				   AND ack.driver_user_id = d.user_id
				WHERE ` + poolWhere + `
				ORDER BY COALESCE(w.gate_checkout_at, w.pre_checkout_completed_at, b.updated_at) DESC
				LIMIT ` + strconv.Itoa(limit)

			rows, qErr := tx.Query(ctx, poolQuery, poolArgs...)
			if qErr != nil {
				return qErr
			}
			for rows.Next() {
				var it TripFlightReportItem
				var drvID, vehID uuid.UUID
				var ackAt, preAt, gateOut, gateRet, doneAt, preDeclAt, lastPtAt sql.NullTime
				var preOdo, postOdo, preFuel, postFuel, preDur, lastBat sql.NullInt32
				var lastChg sql.NullBool
				var telCov sql.NullFloat64
				var fbUserID uuid.NullUUID
				var preChkStr, prePhotoStr, postPhotoStr, postNotes, ackIssuesStr string
				var updAt time.Time
				it.TaskKind = "POOL_BOOKING"
				if sErr := rows.Scan(
					&it.TaskID, &it.TaskCode, &it.Status,
					&drvID, &it.DriverName, &it.DriverEmployeeID,
					&it.RequesterName, &it.RequesterDepartment,
					&vehID, &it.VehicleLabel, &it.PlateNumber,
					&it.Destination, &it.GatePassQR,
					&it.ScheduledStart, &it.ScheduledEnd,
					&ackAt, &preAt, &gateOut, &gateRet, &doneAt,
					&preOdo, &postOdo, &preFuel, &postFuel,
					&preChkStr, &prePhotoStr, &postPhotoStr, &postNotes,
					&it.DriverClearanceStatus,
					&preDur, &it.PreflightDeclaration, &preDeclAt, &ackIssuesStr,
					&lastBat, &lastChg, &it.BatteryLossDetected,
					&it.MovingDurationSec, &it.StandbyDurationSec, &telCov, &lastPtAt,
					&it.GPSOfflineIncidentsCount,
					&fbUserID, &it.ClosedByFallbackName, &it.FallbackCloseReason,
					&updAt,
				); sErr != nil {
					rows.Close()
					return sErr
				}
				it.DriverID = drvID
				it.VehicleID = &vehID
				if ackAt.Valid {
					t := ackAt.Time
					it.DriverAckAt = &t
				}
				if preAt.Valid {
					t := preAt.Time
					it.TaskStartedAt = &t
				}
				if gateOut.Valid {
					t := gateOut.Time
					it.GateCheckoutAt = &t
				}
				if gateRet.Valid {
					t := gateRet.Time
					it.GateReturnedAt = &t
				}
				if doneAt.Valid {
					t := doneAt.Time
					it.TaskCompletedAt = &t
				}
				if preDeclAt.Valid {
					t := preDeclAt.Time
					it.PreflightDeclaredAt = &t
				}
				if preOdo.Valid {
					v := int(preOdo.Int32)
					it.StartOdometerKM = &v
				}
				if postOdo.Valid {
					v := int(postOdo.Int32)
					it.EndOdometerKM = &v
				}
				if preOdo.Valid && postOdo.Valid && postOdo.Int32 >= preOdo.Int32 {
					d := int(postOdo.Int32 - preOdo.Int32)
					it.DistanceKM = &d
				}
				if preFuel.Valid {
					v := int(preFuel.Int32)
					it.StartFuelPct = &v
				}
				if postFuel.Valid {
					v := int(postFuel.Int32)
					it.EndFuelPct = &v
				}
				if preDur.Valid {
					v := int(preDur.Int32)
					it.PreflightDurationSec = &v
				}
				if lastBat.Valid {
					v := int(lastBat.Int32)
					it.LastDeviceBatteryPct = &v
				}
				if lastChg.Valid {
					b := lastChg.Bool
					it.LastDeviceIsCharging = &b
				}
				if telCov.Valid {
					f := telCov.Float64
					it.TelemetryCoveragePct = &f
				}
				if fbUserID.Valid {
					id := fbUserID.UUID
					it.ClosedByFallbackUserID = &id
				}
				var lp *time.Time
				if lastPtAt.Valid {
					t := lastPtAt.Time
					lp = &t
				}

				_, _, startNotes, _, failedItems := splitChecklistJSON([]byte(preChkStr), tmplLabels)
				it.StartNotes = startNotes
				it.EndNotes = strings.TrimSpace(postNotes)
				it.FailedChecklist = failedItems
				it.AcknowledgedOpenIssueIDs = parseStringSliceJSON(ackIssuesStr)
				it.PrePhotoCount = countJSONArray([]byte(prePhotoStr))
				it.PostPhotoCount = countJSONArray([]byte(postPhotoStr))

				isActive := it.Status == "CHECKED_OUT" || (it.Status == "APPROVED" && it.TaskStartedAt != nil)
				it.EffectiveStartAt, it.EffectiveEndAt, it.DurationMinutes, it.DurationBasis, it.IsLiveRunning = computeServerTripDuration(
					it.ScheduledStart, it.ScheduledEnd,
					it.GateCheckoutAt, it.TaskStartedAt, it.GateReturnedAt, it.TaskCompletedAt,
					isActive, now,
				)
				it.NeedsAttention, it.AttentionLevel, it.AttentionKeywords, it.AttentionSummary = detectMaintenanceAttention(it.StartNotes, it.EndNotes, failedItems)
				if f, ok := fatigueMap[it.DriverID]; ok {
					it.WorkHours24h = f.WorkHours24h
					it.RestHoursSinceLast = f.RestHoursSinceLast
					it.FatigueWarning = f.FatigueWarning
					it.FatigueReason = f.FatigueReason
				}
				var lit float64
				var expDates []time.Time
				if agg, ok := expByBooking[it.TaskID]; ok {
					it.ExpenseCount = agg.cnt
					it.ExpenseTotal = agg.sum
					lit = agg.liters
					expDates = agg.dates
				}
				finalizeTripMetrics(&it, lit, expDates, lp, now)
				if it.EffectiveStartAt != nil {
					it.SortTime = *it.EffectiveStartAt
				} else {
					it.SortTime = updAt
				}
				items = append(items, it)
			}
			rows.Close()
			if err := rows.Err(); err != nil {
				return err
			}
		}

		// 2. Non-Pool Driver Assignments
		if kindFilter == "" || kindFilter == "ALL" || kindFilter == "DRIVER_ASSIGNMENT" {
			asgWhere := `da.tenant_id = $1 AND da.status IN ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED')`
			asgArgs := []any{tenantID}
			if !isPrivileged {
				asgWhere += ` AND (d.user_id = $2 OR da.requester_id = $2)`
				asgArgs = append(asgArgs, *actorID)
			} else if filterDriverID != nil {
				asgWhere += ` AND d.id = $2`
				asgArgs = append(asgArgs, *filterDriverID)
			}
			asgQuery := `
				SELECT
					da.id, da.assignment_code, da.status,
					d.id, du.full_name, du.employee_id,
					ru.full_name, COALESCE(ru.department, ''),
					da.vehicle_note, da.destination, COALESCE(da.gate_pass_qr, ''),
					da.start_time, da.end_time,
					ack.confirmed_at,
					da.actual_started_at, da.gate_checkout_at, da.gate_returned_at, da.actual_completed_at,
					da.start_odometer_km, da.end_odometer_km,
					da.start_fuel_pct, da.end_fuel_pct,
					COALESCE(da.start_checklist_json, '{}'::jsonb)::text,
					COALESCE(da.start_photo_urls, '[]'::jsonb)::text,
					COALESCE(da.end_photo_urls, '[]'::jsonb)::text,
					COALESCE(da.start_notes, ''),
					COALESCE(da.end_notes, ''),
					COALESCE(da.driver_clearance_status, ''),
					da.preflight_duration_sec,
					COALESCE(da.preflight_declaration, FALSE),
					da.preflight_declared_at,
					COALESCE(da.acknowledged_open_issue_ids, '[]'::jsonb)::text,
					da.last_device_battery_pct,
					da.last_device_is_charging,
					COALESCE(da.battery_loss_detected, FALSE),
					COALESCE(da.moving_duration_sec, 0),
					COALESCE(da.standby_duration_sec, 0),
					da.telemetry_coverage_pct::double precision,
					da.last_telemetry_point_at,
					da.closed_by_fallback_user_id,
					COALESCE(fb.full_name, ''),
					COALESCE(da.fallback_close_reason, ''),
					da.updated_at
				FROM bkg_driver_assignments da
				JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
				JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = da.tenant_id
				JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = da.tenant_id
				LEFT JOIN emp_user fb ON fb.id = da.closed_by_fallback_user_id AND fb.tenant_id = da.tenant_id
				LEFT JOIN ops_driver_acknowledgements ack
					ON ack.tenant_id = da.tenant_id
				   AND ack.task_kind = 'DRIVER_ASSIGNMENT'
				   AND ack.task_id = da.id
				   AND ack.driver_user_id = d.user_id
				WHERE ` + asgWhere + `
				ORDER BY COALESCE(da.actual_started_at, da.gate_checkout_at, da.updated_at) DESC
				LIMIT ` + strconv.Itoa(limit)

			rows, qErr := tx.Query(ctx, asgQuery, asgArgs...)
			if qErr != nil {
				return qErr
			}
			for rows.Next() {
				var it TripFlightReportItem
				var ackAt, startedAt, gateOut, gateRet, doneAt, preDeclAt, lastPtAt sql.NullTime
				var preOdo, postOdo, preFuel, postFuel, preDur, lastBat sql.NullInt32
				var lastChg sql.NullBool
				var telCov sql.NullFloat64
				var fbUserID uuid.NullUUID
				var preChkStr, prePhotoStr, postPhotoStr, startNotes, endNotes, ackIssuesStr string
				var updAt time.Time
				it.TaskKind = "DRIVER_ASSIGNMENT"
				if sErr := rows.Scan(
					&it.TaskID, &it.TaskCode, &it.Status,
					&it.DriverID, &it.DriverName, &it.DriverEmployeeID,
					&it.RequesterName, &it.RequesterDepartment,
					&it.VehicleLabel, &it.Destination, &it.GatePassQR,
					&it.ScheduledStart, &it.ScheduledEnd,
					&ackAt, &startedAt, &gateOut, &gateRet, &doneAt,
					&preOdo, &postOdo, &preFuel, &postFuel,
					&preChkStr, &prePhotoStr, &postPhotoStr,
					&startNotes, &endNotes,
					&it.DriverClearanceStatus,
					&preDur, &it.PreflightDeclaration, &preDeclAt, &ackIssuesStr,
					&lastBat, &lastChg, &it.BatteryLossDetected,
					&it.MovingDurationSec, &it.StandbyDurationSec, &telCov, &lastPtAt,
					&fbUserID, &it.ClosedByFallbackName, &it.FallbackCloseReason,
					&updAt,
				); sErr != nil {
					rows.Close()
					return sErr
				}
				if ackAt.Valid {
					t := ackAt.Time
					it.DriverAckAt = &t
				}
				if startedAt.Valid {
					t := startedAt.Time
					it.TaskStartedAt = &t
				}
				if gateOut.Valid {
					t := gateOut.Time
					it.GateCheckoutAt = &t
				}
				if gateRet.Valid {
					t := gateRet.Time
					it.GateReturnedAt = &t
				}
				if doneAt.Valid {
					t := doneAt.Time
					it.TaskCompletedAt = &t
				}
				if preDeclAt.Valid {
					t := preDeclAt.Time
					it.PreflightDeclaredAt = &t
				}
				if preOdo.Valid {
					v := int(preOdo.Int32)
					it.StartOdometerKM = &v
				}
				if postOdo.Valid {
					v := int(postOdo.Int32)
					it.EndOdometerKM = &v
				}
				if preOdo.Valid && postOdo.Valid && postOdo.Int32 >= preOdo.Int32 {
					d := int(postOdo.Int32 - preOdo.Int32)
					it.DistanceKM = &d
				}
				if preFuel.Valid {
					v := int(preFuel.Int32)
					it.StartFuelPct = &v
				}
				if postFuel.Valid {
					v := int(postFuel.Int32)
					it.EndFuelPct = &v
				}
				if preDur.Valid {
					v := int(preDur.Int32)
					it.PreflightDurationSec = &v
				}
				if lastBat.Valid {
					v := int(lastBat.Int32)
					it.LastDeviceBatteryPct = &v
				}
				if lastChg.Valid {
					b := lastChg.Bool
					it.LastDeviceIsCharging = &b
				}
				if telCov.Valid {
					f := telCov.Float64
					it.TelemetryCoveragePct = &f
				}
				if fbUserID.Valid {
					id := fbUserID.UUID
					it.ClosedByFallbackUserID = &id
				}
				var lp *time.Time
				if lastPtAt.Valid {
					t := lastPtAt.Time
					lp = &t
				}

				_, _, chkNotes, _, failedItems := splitChecklistJSON([]byte(preChkStr), tmplLabels)
				if strings.TrimSpace(startNotes) == "" {
					startNotes = chkNotes
				}
				it.StartNotes = strings.TrimSpace(startNotes)
				it.EndNotes = strings.TrimSpace(endNotes)
				it.FailedChecklist = failedItems
				it.AcknowledgedOpenIssueIDs = parseStringSliceJSON(ackIssuesStr)
				it.PrePhotoCount = countJSONArray([]byte(prePhotoStr))
				it.PostPhotoCount = countJSONArray([]byte(postPhotoStr))

				isActive := it.Status == "IN_PROGRESS"
				it.EffectiveStartAt, it.EffectiveEndAt, it.DurationMinutes, it.DurationBasis, it.IsLiveRunning = computeServerTripDuration(
					it.ScheduledStart, it.ScheduledEnd,
					it.GateCheckoutAt, it.TaskStartedAt, it.GateReturnedAt, it.TaskCompletedAt,
					isActive, now,
				)
				it.NeedsAttention, it.AttentionLevel, it.AttentionKeywords, it.AttentionSummary = detectMaintenanceAttention(it.StartNotes, it.EndNotes, failedItems)
				if f, ok := fatigueMap[it.DriverID]; ok {
					it.WorkHours24h = f.WorkHours24h
					it.RestHoursSinceLast = f.RestHoursSinceLast
					it.FatigueWarning = f.FatigueWarning
					it.FatigueReason = f.FatigueReason
				}
				var lit float64
				var expDates []time.Time
				if agg, ok := expByAssignment[it.TaskID]; ok {
					it.ExpenseCount = agg.cnt
					it.ExpenseTotal = agg.sum
					lit = agg.liters
					expDates = agg.dates
				}
				finalizeTripMetrics(&it, lit, expDates, lp, now)
				if it.EffectiveStartAt != nil {
					it.SortTime = *it.EffectiveStartAt
				} else {
					it.SortTime = updAt
				}
				items = append(items, it)
			}
			rows.Close()
			if err := rows.Err(); err != nil {
				return err
			}
		}
		return nil
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "TRIP_REPORTS_FAILED", err.Error())
		return
	}

	filtered := make([]TripFlightReportItem, 0, len(items))
	summary := TripFlightReportSummary{}
	for _, it := range items {
		isDone := it.Status == "COMPLETED" || it.Status == "CHECKED_IN"
		summary.TotalTrips++
		if it.IsLiveRunning {
			summary.ActiveLiveTrips++
		}
		if isDone {
			summary.CompletedTrips++
		}
		if it.NeedsAttention {
			summary.AttentionTrips++
		}
		if it.IsException {
			summary.ExceptionTrips++
		}
		if it.DriverClearanceStatus == "NO_GO" {
			summary.NoGoTrips++
		}
		if it.BatteryLossDetected {
			summary.BatteryLossTrips++
		}
		if it.DistanceKM != nil {
			summary.TotalDistanceKM += *it.DistanceKM
		}
		summary.TotalDurationMinutes += it.DurationMinutes
		summary.TotalExpenses += it.ExpenseTotal

		if exceptionsOnly && !it.IsException {
			continue
		}
		if melFilter != "" && melFilter != "ALL" && it.DriverClearanceStatus != melFilter {
			continue
		}
		switch statusFilter {
		case "ATTENTION":
			if !it.NeedsAttention && !it.IsException {
				continue
			}
		case "ACTIVE":
			if !it.IsLiveRunning {
				continue
			}
		case "COMPLETED":
			if !isDone {
				continue
			}
		}
		if search != "" {
			hay := strings.ToLower(strings.Join([]string{
				it.TaskCode, it.DriverName, it.RequesterName,
				it.VehicleLabel, it.PlateNumber, it.Destination,
				it.StartNotes, it.EndNotes, it.DriverClearanceStatus,
			}, " "))
			if !strings.Contains(hay, search) {
				continue
			}
		}
		filtered = append(filtered, it)
	}

	sort.Slice(filtered, func(i, j int) bool {
		if filtered[i].IsLiveRunning != filtered[j].IsLiveRunning {
			return filtered[i].IsLiveRunning
		}
		if exceptionsOnly && filtered[i].DriverClearanceStatus == "NO_GO" && filtered[j].DriverClearanceStatus != "NO_GO" {
			return true
		}
		return filtered[i].SortTime.After(filtered[j].SortTime)
	})
	if len(filtered) > limit {
		filtered = filtered[:limit]
	}

	writeOK(w, http.StatusOK, "Laporan perjalanan Pre/Post-Flight berhasil dimuat.", map[string]any{
		"server_now": now,
		"summary":    summary,
		"items":      filtered,
	})
}

// GetTripFlightDossier handles GET /api/v1/reports/trips/{kind}/{id}.
func (h *Handler) GetTripFlightDossier(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, _ := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas pengguna wajib diisi.")
		return
	}
	taskKind, ok := normalizeTaskKindParam(chi.URLParam(r, "kind"))
	if !ok {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_KIND", "kind harus 'pool' atau 'assignment'.")
		return
	}
	taskID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_ID", "UUID perjalanan tidak valid.")
		return
	}

	upperRole := strings.ToUpper(strings.TrimSpace(role))
	isPrivileged := upperRole == "ADMIN_GA" || upperRole == "SUPER_ADMIN" || upperRole == "APPROVER" || upperRole == "SECURITY"

	now := time.Now().UTC()
	var dossier TripFlightDossier

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		tmplLabels := loadInspectionTemplateLabelMap(ctx, tx, tenantID)
		fatigueMap := computeDriverFatigueMap(ctx, tx, tenantID, now)

		dossier.ServerNow = now
		dossier.TaskKind = taskKind
		dossier.TaskID = taskID
		dossier.Expenses = make([]TripFlightExpense, 0)
		dossier.LinkedIssues = make([]TripFlightLinkedIssue, 0)
		dossier.ImpactedBookings = make([]ImpactedBookingSummary, 0)
		dossier.ActiveWarranties = make([]VehicleWarrantyInfo, 0)

		var (
			fuelLiters   float64
			expenseDates []time.Time
			lastPointAt  *time.Time
		)

		if taskKind == "POOL_BOOKING" {
			var (
				drvID, vehID, reqUserID                                   uuid.UUID
				drvUserID, fbUserID                                       uuid.NullUUID
				ackAt, preAt, gateOut, gateRet, postAt, keysRet           sql.NullTime
				preDeclAt, lastPtAt                                       sql.NullTime
				preOdo, postOdo, preFuel, postFuel, preDur, lastBat       sql.NullInt32
				preEtoll, postEtoll, telCov                               sql.NullFloat64
				lastChg                                                   sql.NullBool
				preChkStr, prePhotoStr, postPhotoStr, postNotes           string
				ackIssuesStr, prePinsStr, postPinsStr                     string
				gateOutBy, gateRetBy                                      string
				updAt                                                     time.Time
			)
			qErr := tx.QueryRow(ctx, `
				SELECT
					b.booking_code, b.status::text,
					COALESCE(d.id, '00000000-0000-0000-0000-000000000000'::uuid), d.user_id,
					COALESCE(du.full_name, u.full_name), COALESCE(du.employee_id, u.employee_id),
					b.requester_id, u.full_name, COALESCE(u.department, ''),
					v.id, TRIM(v.plate_number || ' — ' || v.brand || ' ' || v.model), v.plate_number,
					b.destination, COALESCE(b.gate_pass_qr, ''),
					b.start_time, b.end_time,
					ack.confirmed_at,
					w.pre_checkout_completed_at, w.gate_checkout_at, COALESCE(gc.full_name, ''),
					w.gate_returned_at, COALESCE(gr.full_name, ''),
					w.post_checkin_completed_at, w.keys_returned_at,
					w.pre_checkout_odometer_km, w.pre_checkout_fuel_pct, w.pre_checkout_etoll_balance,
					w.post_checkin_odometer_km, w.post_checkin_fuel_pct, w.post_checkin_etoll_balance,
					COALESCE(w.pre_checkout_checklist_json, '{}'::jsonb)::text,
					COALESCE(w.pre_checkout_photo_urls, '[]'::jsonb)::text,
					COALESCE(w.post_checkin_photo_urls, '[]'::jsonb)::text,
					COALESCE(w.post_checkin_notes, ''),
					COALESCE(w.driver_clearance_status, ''),
					w.preflight_duration_sec,
					COALESCE(w.preflight_declaration, FALSE),
					w.preflight_declared_at,
					COALESCE(w.acknowledged_open_issue_ids, '[]'::jsonb)::text,
					COALESCE(w.preflight_damage_pins, '[]'::jsonb)::text,
					COALESCE(w.postflight_damage_pins, '[]'::jsonb)::text,
					w.last_device_battery_pct,
					w.last_device_is_charging,
					COALESCE(w.battery_loss_detected, FALSE),
					COALESCE(w.moving_duration_sec, 0),
					COALESCE(w.standby_duration_sec, 0),
					w.telemetry_coverage_pct::double precision,
					w.last_telemetry_point_at,
					COALESCE(w.gps_offline_incidents_count, 0),
					w.closed_by_fallback_user_id,
					COALESCE(fb.full_name, ''),
					COALESCE(w.fallback_close_reason, ''),
					b.updated_at
				FROM bkg_bookings b
				JOIN emp_user u ON u.id = b.requester_id AND u.tenant_id = b.tenant_id
				JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
				LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
				LEFT JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = b.tenant_id
				LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
				LEFT JOIN emp_user gc ON gc.id = w.gate_checkout_by AND gc.tenant_id = b.tenant_id
				LEFT JOIN emp_user gr ON gr.id = w.gate_returned_by AND gr.tenant_id = b.tenant_id
				LEFT JOIN emp_user fb ON fb.id = w.closed_by_fallback_user_id AND fb.tenant_id = b.tenant_id
				LEFT JOIN ops_driver_acknowledgements ack
					ON ack.tenant_id = b.tenant_id
				   AND ack.task_kind = 'POOL_BOOKING'
				   AND ack.task_id = b.id
				   AND ack.driver_user_id = d.user_id
				WHERE b.tenant_id = $1 AND b.id = $2
			`, tenantID, taskID).Scan(
				&dossier.TaskCode, &dossier.Status,
				&drvID, &drvUserID, &dossier.DriverName, &dossier.DriverEmployeeID,
				&reqUserID, &dossier.RequesterName, &dossier.RequesterDepartment,
				&vehID, &dossier.VehicleLabel, &dossier.PlateNumber,
				&dossier.Destination, &dossier.GatePassQR,
				&dossier.ScheduledStart, &dossier.ScheduledEnd,
				&ackAt,
				&preAt, &gateOut, &gateOutBy,
				&gateRet, &gateRetBy,
				&postAt, &keysRet,
				&preOdo, &preFuel, &preEtoll,
				&postOdo, &postFuel, &postEtoll,
				&preChkStr, &prePhotoStr, &postPhotoStr, &postNotes,
				&dossier.DriverClearanceStatus,
				&preDur, &dossier.PreflightDeclaration, &preDeclAt, &ackIssuesStr,
				&prePinsStr, &postPinsStr,
				&lastBat, &lastChg, &dossier.BatteryLossDetected,
				&dossier.MovingDurationSec, &dossier.StandbyDurationSec, &telCov, &lastPtAt,
				&dossier.GPSOfflineIncidentsCount,
				&fbUserID, &dossier.ClosedByFallbackName, &dossier.FallbackCloseReason,
				&updAt,
			)
			if qErr != nil {
				if errors.Is(qErr, pgx.ErrNoRows) {
					return errors.New("NOT_FOUND:Laporan perjalanan pool tidak ditemukan.")
				}
				return qErr
			}
			if !isPrivileged && reqUserID != *actorID && (!drvUserID.Valid || drvUserID.UUID != *actorID) {
				return errors.New("FORBIDDEN:Anda tidak memiliki akses ke laporan perjalanan ini.")
			}

			dossier.DriverID = drvID
			dossier.VehicleID = &vehID
			dossier.GateCheckoutByName = gateOutBy
			dossier.GateReturnedByName = gateRetBy
			if ackAt.Valid {
				t := ackAt.Time
				dossier.DriverAckAt = &t
			}
			if preAt.Valid {
				t := preAt.Time
				dossier.TaskStartedAt = &t
				dossier.PreFlight.CompletedAt = &t
			}
			if gateOut.Valid {
				t := gateOut.Time
				dossier.GateCheckoutAt = &t
			}
			if gateRet.Valid {
				t := gateRet.Time
				dossier.GateReturnedAt = &t
			}
			if postAt.Valid {
				t := postAt.Time
				dossier.PostFlight.CompletedAt = &t
			}
			if keysRet.Valid {
				t := keysRet.Time
				dossier.KeysReturnedAt = &t
				dossier.TaskCompletedAt = &t
			} else if postAt.Valid {
				t := postAt.Time
				dossier.TaskCompletedAt = &t
			}
			if preDeclAt.Valid {
				t := preDeclAt.Time
				dossier.PreflightDeclaredAt = &t
			}
			if preOdo.Valid {
				v := int(preOdo.Int32)
				dossier.StartOdometerKM = &v
				dossier.PreFlight.OdometerKM = &v
			}
			if preFuel.Valid {
				v := int(preFuel.Int32)
				dossier.StartFuelPct = &v
				dossier.PreFlight.FuelLevelPct = &v
			}
			if preEtoll.Valid {
				v := preEtoll.Float64
				dossier.PreFlight.EtollBalance = &v
			}
			if postOdo.Valid {
				v := int(postOdo.Int32)
				dossier.EndOdometerKM = &v
				dossier.PostFlight.OdometerKM = &v
			}
			if postFuel.Valid {
				v := int(postFuel.Int32)
				dossier.EndFuelPct = &v
				dossier.PostFlight.FuelLevelPct = &v
			}
			if postEtoll.Valid {
				v := postEtoll.Float64
				dossier.PostFlight.EtollBalance = &v
			}
			if preOdo.Valid && postOdo.Valid && postOdo.Int32 >= preOdo.Int32 {
				d := int(postOdo.Int32 - preOdo.Int32)
				dossier.DistanceKM = &d
			}
			if preDur.Valid {
				v := int(preDur.Int32)
				dossier.PreflightDurationSec = &v
			}
			if lastBat.Valid {
				v := int(lastBat.Int32)
				dossier.LastDeviceBatteryPct = &v
			}
			if lastChg.Valid {
				b := lastChg.Bool
				dossier.LastDeviceIsCharging = &b
			}
			if telCov.Valid {
				f := telCov.Float64
				dossier.TelemetryCoveragePct = &f
			}
			if fbUserID.Valid {
				id := fbUserID.UUID
				dossier.ClosedByFallbackUserID = &id
			}
			if lastPtAt.Valid {
				t := lastPtAt.Time
				lastPointAt = &t
			}

			docs, veh, startNotes, ready, failedItems := splitChecklistJSON([]byte(preChkStr), tmplLabels)
			dossier.PreFlight.DocumentChecklist = docs
			dossier.PreFlight.VehicleChecklist = veh
			dossier.PreFlight.Notes = startNotes
			dossier.PreFlight.ReadyConfirmed = ready
			dossier.PreFlight.Photos = h.buildSignedTripPhotos([]byte(prePhotoStr))
			dossier.PreFlight.PhotoCount = len(dossier.PreFlight.Photos)
			dossier.PreFlight.DamagePins = h.parseAndSignDamagePins([]byte(prePinsStr), false)

			dossier.PostFlight.DocumentChecklist = []TripFlightChecklistItem{}
			dossier.PostFlight.VehicleChecklist = []TripFlightChecklistItem{}
			dossier.PostFlight.Notes = strings.TrimSpace(postNotes)
			dossier.PostFlight.ReadyConfirmed = postAt.Valid
			dossier.PostFlight.Photos = h.buildSignedTripPhotos([]byte(postPhotoStr))
			dossier.PostFlight.PhotoCount = len(dossier.PostFlight.Photos)
			dossier.PostFlight.DamagePins = h.parseAndSignDamagePins([]byte(postPinsStr), false)

			dossier.AcknowledgedOpenIssueIDs = parseStringSliceJSON(ackIssuesStr)
			dossier.StartNotes = startNotes
			dossier.EndNotes = strings.TrimSpace(postNotes)
			dossier.PrePhotoCount = dossier.PreFlight.PhotoCount
			dossier.PostPhotoCount = dossier.PostFlight.PhotoCount
			dossier.FailedChecklist = failedItems

			isActive := dossier.Status == "CHECKED_OUT" || (dossier.Status == "APPROVED" && dossier.TaskStartedAt != nil)
			dossier.EffectiveStartAt, dossier.EffectiveEndAt, dossier.DurationMinutes, dossier.DurationBasis, dossier.IsLiveRunning = computeServerTripDuration(
				dossier.ScheduledStart, dossier.ScheduledEnd,
				dossier.GateCheckoutAt, dossier.TaskStartedAt, dossier.GateReturnedAt, dossier.TaskCompletedAt,
				isActive, now,
			)
			dossier.NeedsAttention, dossier.AttentionLevel, dossier.AttentionKeywords, dossier.AttentionSummary = detectMaintenanceAttention(dossier.StartNotes, dossier.EndNotes, failedItems)
			dossier.SortTime = updAt

			eRows, eErr := tx.Query(ctx, `
				SELECT id, expense_category, amount, liters,
				       COALESCE(fuel_type_code, ''), unit_price_per_liter::double precision, COALESCE(is_full_tank, FALSE),
				       COALESCE(merchant_name, ''),
				       COALESCE(description, ''), receipt_image_url, billed_to, status, expense_date
				FROM ops_driver_expense_reports
				WHERE tenant_id = $1 AND booking_id = $2
				ORDER BY expense_date DESC, created_at DESC
			`, tenantID, taskID)
			if eErr == nil {
				for eRows.Next() {
					var ex TripFlightExpense
					var lit sql.NullFloat64
					var uPrice sql.NullFloat64
					if sErr := eRows.Scan(
						&ex.ID, &ex.ExpenseCategory, &ex.Amount, &lit,
						&ex.FuelTypeCode, &uPrice, &ex.IsFullTank,
						&ex.MerchantName,
						&ex.Description, &ex.ReceiptImageURL, &ex.BilledTo, &ex.Status, &ex.ExpenseDate,
					); sErr == nil {
						if lit.Valid {
							v := lit.Float64
							ex.Liters = &v
							if strings.EqualFold(ex.ExpenseCategory, "FUEL") && v > 0 {
								fuelLiters += v
							}
						}
						if uPrice.Valid && uPrice.Float64 > 0 {
							up := uPrice.Float64
							ex.UnitPricePerLiter = &up
						}
						expenseDates = append(expenseDates, ex.ExpenseDate)
						ex.ReceiptImageURL = h.signMediaURL(ex.ReceiptImageURL, 2*time.Hour)
						dossier.Expenses = append(dossier.Expenses, ex)
						dossier.ExpenseTotal += ex.Amount
					}
				}
				eRows.Close()
			}
			dossier.ExpenseCount = len(dossier.Expenses)

			// Hitung FuelEfficiencyAnalytics terintegrasi (Cash-Out, Tank-Adjusted, Full-to-Full, PostGIS GPS vs Odo)
			var tankCap, baseKML sql.NullFloat64
			var defFuel sql.NullString
			_ = tx.QueryRow(ctx, `
				SELECT tank_capacity_liters::double precision, baseline_km_per_liter::double precision, default_fuel_type_code
				FROM flt_vehicles WHERE tenant_id = $1 AND id = $2
			`, tenantID, vehID).Scan(&tankCap, &baseKML, &defFuel)
			var tankCapPtr, baseKMLPtr *float64
			if tankCap.Valid && tankCap.Float64 > 0 {
				v := tankCap.Float64
				tankCapPtr = &v
			}
			if baseKML.Valid && baseKML.Float64 > 0 {
				v := baseKML.Float64
				baseKMLPtr = &v
			}
			var fallbackUnitPrice float64
			if defFuel.Valid && strings.TrimSpace(defFuel.String) != "" {
				_ = tx.QueryRow(ctx, `
					SELECT COALESCE((metadata->>'price_per_liter')::double precision, 0)
					FROM sys_reference_items
					WHERE tenant_id = $1 AND category = 'FUEL_TYPE' AND code = $2 AND is_active = TRUE
					LIMIT 1
				`, tenantID, strings.ToUpper(strings.TrimSpace(defFuel.String))).Scan(&fallbackUnitPrice)
			}
			gpsDistKM, gpsCount := loadTripGPSDistanceKM(ctx, tx, tenantID, &taskID, &vehID, dossier.EffectiveStartAt, dossier.EffectiveEndAt)
			samples := make([]FuelExpenseSample, 0, len(dossier.Expenses))
			hasFull := false
			for _, ex := range dossier.Expenses {
				samples = append(samples, FuelExpenseSample{
					Category:          ex.ExpenseCategory,
					Amount:            ex.Amount,
					Liters:            ex.Liters,
					UnitPricePerLiter: ex.UnitPricePerLiter,
					IsFullTank:        ex.IsFullTank,
					ExpenseDate:       ex.ExpenseDate,
				})
				if ex.IsFullTank && strings.EqualFold(ex.ExpenseCategory, "FUEL") {
					hasFull = true
				}
			}
			var prevFullOdo *int
			var fullLitersSince, fullCostSince float64
			if hasFull {
				var prevOdoVal sql.NullInt32
				var prevFullAt sql.NullTime
				_ = tx.QueryRow(ctx, `
					SELECT COALESCE(w.post_odometer_km, w.pre_odometer_km), e.created_at
					FROM ops_trip_expenses e
					LEFT JOIN bkg_sop_workflows w ON w.tenant_id = e.tenant_id AND w.booking_id = e.booking_id
					WHERE e.tenant_id = $1 AND e.vehicle_id = $2
					  AND e.booking_id <> $3 AND e.is_full_tank = TRUE
					  AND e.expense_type = 'FUEL'::public.expense_type
					ORDER BY e.created_at DESC
					LIMIT 1
				`, tenantID, vehID, taskID).Scan(&prevOdoVal, &prevFullAt)
				if prevOdoVal.Valid {
					v := int(prevOdoVal.Int32)
					prevFullOdo = &v
				}
				if prevFullAt.Valid {
					_ = tx.QueryRow(ctx, `
						SELECT COALESCE(SUM(liters), 0)::double precision, COALESCE(SUM(amount), 0)::double precision
						FROM ops_trip_expenses
						WHERE tenant_id = $1 AND vehicle_id = $2
						  AND expense_type = 'FUEL'::public.expense_type
						  AND created_at > $3
					`, tenantID, vehID, prevFullAt.Time).Scan(&fullLitersSince, &fullCostSince)
				}
			}
			analytics := ComputeTripFuelAnalytics(TripFuelAnalyticsInput{
				StartOdometerKM:      dossier.StartOdometerKM,
				EndOdometerKM:        dossier.EndOdometerKM,
				GPSDistanceKM:        gpsDistKM,
				GPSPointCount:        gpsCount,
				TankCapacityLiters:   tankCapPtr,
				BaselineKMPerLiter:   baseKMLPtr,
				StartFuelPct:         dossier.StartFuelPct,
				EndFuelPct:           dossier.EndFuelPct,
				FallbackUnitPriceIDR: fallbackUnitPrice,
				WindowStart:          dossier.GateCheckoutAt,
				WindowEnd:            dossier.GateReturnedAt,
				Expenses:             samples,
				HasFullTankInTrip:    hasFull,
				PrevFullTankOdoKM:    prevFullOdo,
				FullTankLitersSince:  fullLitersSince,
				FullTankCostSinceIDR: fullCostSince,
			})
			dossier.FuelEfficiencyAnalytics = &analytics
			for _, f := range analytics.AnomalyFlags {
				dossier.FuelAnomalyFlags = appendUniqueFlag(dossier.FuelAnomalyFlags, f)
			}

			iRows, iErr := tx.Query(ctx, `
				SELECT id, issue_number, title, category, priority, status, COALESCE(is_unsafe_to_drive, FALSE), created_at
				FROM ops_issues
				WHERE tenant_id = $1 AND vehicle_id = $2 AND (booking_id = $3 OR created_at >= $4)
				ORDER BY created_at DESC
				LIMIT 10
			`, tenantID, vehID, taskID, dossier.ScheduledStart.Add(-24*time.Hour))
			if iErr == nil {
				for iRows.Next() {
					var is TripFlightLinkedIssue
					if sErr := iRows.Scan(&is.ID, &is.IssueNumber, &is.Title, &is.Category, &is.Priority, &is.Status, &is.IsUnsafeToDrive, &is.CreatedAt); sErr == nil {
						dossier.LinkedIssues = append(dossier.LinkedIssues, is)
					}
				}
				iRows.Close()
			}

			dossier.ActiveWarranties = h.loadActiveWarrantiesForVehicle(ctx, tx, tenantID, vehID)
			if dossier.DriverClearanceStatus == "NO_GO" || len(dossier.LinkedIssues) > 0 {
				dossier.ImpactedBookings = loadImpactedBookings48h(ctx, tx, tenantID, vehID, taskID)
			}
		} else {
			var (
				drvUserID, reqUserID                         uuid.UUID
				fbUserID                                     uuid.NullUUID
				ackAt, startedAt, gateOut, gateRet, doneAt   sql.NullTime
				preDeclAt, lastPtAt                          sql.NullTime
				preOdo, postOdo, preFuel, postFuel, preDur   sql.NullInt32
				lastBat                                      sql.NullInt32
				lastChg                                      sql.NullBool
				telCov                                       sql.NullFloat64
				preChkStr, prePhotoStr, postPhotoStr         string
				ackIssuesStr, prePinsStr, postPinsStr        string
				startNotes, endNotes, gateOutBy, gateRetBy   string
				startReady, endReady                         bool
				updAt                                        time.Time
			)
			qErr := tx.QueryRow(ctx, `
				SELECT
					da.assignment_code, da.status,
					d.id, d.user_id, du.full_name, du.employee_id,
					da.requester_id, ru.full_name, COALESCE(ru.department, ''),
					da.vehicle_note, da.destination, COALESCE(da.gate_pass_qr, ''),
					da.start_time, da.end_time,
					ack.confirmed_at,
					da.actual_started_at, da.gate_checkout_at, COALESCE(gc.full_name, ''),
					da.gate_returned_at, COALESCE(gr.full_name, ''),
					da.actual_completed_at,
					da.start_odometer_km, da.start_fuel_pct,
					da.end_odometer_km, da.end_fuel_pct,
					COALESCE(da.start_checklist_json, '{}'::jsonb)::text,
					COALESCE(da.start_photo_urls, '[]'::jsonb)::text,
					COALESCE(da.end_photo_urls, '[]'::jsonb)::text,
					COALESCE(da.start_notes, ''), COALESCE(da.end_notes, ''),
					COALESCE(da.start_ready_confirmed, FALSE), COALESCE(da.end_ready_confirmed, FALSE),
					COALESCE(da.driver_clearance_status, ''),
					da.preflight_duration_sec,
					COALESCE(da.preflight_declaration, FALSE),
					da.preflight_declared_at,
					COALESCE(da.acknowledged_open_issue_ids, '[]'::jsonb)::text,
					COALESCE(da.preflight_damage_pins, '[]'::jsonb)::text,
					COALESCE(da.postflight_damage_pins, '[]'::jsonb)::text,
					da.last_device_battery_pct,
					da.last_device_is_charging,
					COALESCE(da.battery_loss_detected, FALSE),
					COALESCE(da.moving_duration_sec, 0),
					COALESCE(da.standby_duration_sec, 0),
					da.telemetry_coverage_pct::double precision,
					da.last_telemetry_point_at,
					da.closed_by_fallback_user_id,
					COALESCE(fb.full_name, ''),
					COALESCE(da.fallback_close_reason, ''),
					da.updated_at
				FROM bkg_driver_assignments da
				JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
				JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = da.tenant_id
				JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = da.tenant_id
				LEFT JOIN emp_user gc ON gc.id = da.gate_checkout_by AND gc.tenant_id = da.tenant_id
				LEFT JOIN emp_user gr ON gr.id = da.gate_returned_by AND gr.tenant_id = da.tenant_id
				LEFT JOIN emp_user fb ON fb.id = da.closed_by_fallback_user_id AND fb.tenant_id = da.tenant_id
				LEFT JOIN ops_driver_acknowledgements ack
					ON ack.tenant_id = da.tenant_id
				   AND ack.task_kind = 'DRIVER_ASSIGNMENT'
				   AND ack.task_id = da.id
				   AND ack.driver_user_id = d.user_id
				WHERE da.tenant_id = $1 AND da.id = $2
			`, tenantID, taskID).Scan(
				&dossier.TaskCode, &dossier.Status,
				&dossier.DriverID, &drvUserID, &dossier.DriverName, &dossier.DriverEmployeeID,
				&reqUserID, &dossier.RequesterName, &dossier.RequesterDepartment,
				&dossier.VehicleLabel, &dossier.Destination, &dossier.GatePassQR,
				&dossier.ScheduledStart, &dossier.ScheduledEnd,
				&ackAt,
				&startedAt, &gateOut, &gateOutBy,
				&gateRet, &gateRetBy,
				&doneAt,
				&preOdo, &preFuel,
				&postOdo, &postFuel,
				&preChkStr, &prePhotoStr, &postPhotoStr,
				&startNotes, &endNotes,
				&startReady, &endReady,
				&dossier.DriverClearanceStatus,
				&preDur, &dossier.PreflightDeclaration, &preDeclAt, &ackIssuesStr,
				&prePinsStr, &postPinsStr,
				&lastBat, &lastChg, &dossier.BatteryLossDetected,
				&dossier.MovingDurationSec, &dossier.StandbyDurationSec, &telCov, &lastPtAt,
				&fbUserID, &dossier.ClosedByFallbackName, &dossier.FallbackCloseReason,
				&updAt,
			)
			if qErr != nil {
				if errors.Is(qErr, pgx.ErrNoRows) {
					return errors.New("NOT_FOUND:Laporan penugasan supir tidak ditemukan.")
				}
				return qErr
			}
			if !isPrivileged && reqUserID != *actorID && drvUserID != *actorID {
				return errors.New("FORBIDDEN:Anda tidak memiliki akses ke laporan penugasan ini.")
			}

			if prePhotoStr == "[]" || postPhotoStr == "[]" {
				aRows, aErr := tx.Query(ctx, `
					SELECT created_at, COALESCE(after_data->'inspection'::text, '')
					FROM aud_audit_logs
					WHERE tenant_id = $1
					  AND action = 'DRIVER_ASSIGNMENT_STATUS_UPDATED'
					  AND entity_type = 'bkg_driver_assignments'
					  AND entity_id = $2
					  AND after_data ? 'inspection'
					ORDER BY created_at DESC
					LIMIT 10
				`, tenantID, taskID.String())
				if aErr == nil {
					for aRows.Next() {
						var cAt time.Time
						var inspRaw string
						if sErr := aRows.Scan(&cAt, &inspRaw); sErr != nil || inspRaw == "" {
							continue
						}
						var insp map[string]any
						if json.Unmarshal([]byte(inspRaw), &insp) != nil {
							continue
						}
						phase, _ := insp["phase"].(string)
						if strings.EqualFold(phase, "START") && prePhotoStr == "[]" {
							if b, err := json.Marshal(insp["photo_urls"]); err == nil && string(b) != "null" {
								prePhotoStr = string(b)
							}
							if preChkStr == "{}" {
								if b, err := json.Marshal(insp["document_checklist"]); err == nil && string(b) != "null" {
									preChkStr = string(b)
								}
							}
							if !startedAt.Valid {
								startedAt = sql.NullTime{Time: cAt, Valid: true}
							}
							if startNotes == "" {
								startNotes, _ = insp["notes"].(string)
							}
						} else if strings.EqualFold(phase, "END") && postPhotoStr == "[]" {
							if b, err := json.Marshal(insp["photo_urls"]); err == nil && string(b) != "null" {
								postPhotoStr = string(b)
							}
							if !doneAt.Valid {
								doneAt = sql.NullTime{Time: cAt, Valid: true}
							}
							if endNotes == "" {
								endNotes, _ = insp["notes"].(string)
							}
						}
					}
					aRows.Close()
				}
			}

			dossier.GateCheckoutByName = gateOutBy
			dossier.GateReturnedByName = gateRetBy
			if ackAt.Valid {
				t := ackAt.Time
				dossier.DriverAckAt = &t
			}
			if startedAt.Valid {
				t := startedAt.Time
				dossier.TaskStartedAt = &t
				dossier.PreFlight.CompletedAt = &t
			}
			if gateOut.Valid {
				t := gateOut.Time
				dossier.GateCheckoutAt = &t
			}
			if gateRet.Valid {
				t := gateRet.Time
				dossier.GateReturnedAt = &t
			}
			if doneAt.Valid {
				t := doneAt.Time
				dossier.TaskCompletedAt = &t
				dossier.PostFlight.CompletedAt = &t
			}
			if preDeclAt.Valid {
				t := preDeclAt.Time
				dossier.PreflightDeclaredAt = &t
			}
			if preOdo.Valid {
				v := int(preOdo.Int32)
				dossier.StartOdometerKM = &v
				dossier.PreFlight.OdometerKM = &v
			}
			if preFuel.Valid {
				v := int(preFuel.Int32)
				dossier.StartFuelPct = &v
				dossier.PreFlight.FuelLevelPct = &v
			}
			if postOdo.Valid {
				v := int(postOdo.Int32)
				dossier.EndOdometerKM = &v
				dossier.PostFlight.OdometerKM = &v
			}
			if postFuel.Valid {
				v := int(postFuel.Int32)
				dossier.EndFuelPct = &v
				dossier.PostFlight.FuelLevelPct = &v
			}
			if preOdo.Valid && postOdo.Valid && postOdo.Int32 >= preOdo.Int32 {
				d := int(postOdo.Int32 - preOdo.Int32)
				dossier.DistanceKM = &d
			}
			if preDur.Valid {
				v := int(preDur.Int32)
				dossier.PreflightDurationSec = &v
			}
			if lastBat.Valid {
				v := int(lastBat.Int32)
				dossier.LastDeviceBatteryPct = &v
			}
			if lastChg.Valid {
				b := lastChg.Bool
				dossier.LastDeviceIsCharging = &b
			}
			if telCov.Valid {
				f := telCov.Float64
				dossier.TelemetryCoveragePct = &f
			}
			if fbUserID.Valid {
				id := fbUserID.UUID
				dossier.ClosedByFallbackUserID = &id
			}
			if lastPtAt.Valid {
				t := lastPtAt.Time
				lastPointAt = &t
			}

			docs, veh, chkNotes, chkReady, failedItems := splitChecklistJSON([]byte(preChkStr), tmplLabels)
			if strings.TrimSpace(startNotes) == "" {
				startNotes = chkNotes
			}
			dossier.PreFlight.DocumentChecklist = docs
			dossier.PreFlight.VehicleChecklist = veh
			dossier.PreFlight.Notes = strings.TrimSpace(startNotes)
			dossier.PreFlight.ReadyConfirmed = startReady || chkReady
			dossier.PreFlight.Photos = h.buildSignedTripPhotos([]byte(prePhotoStr))
			dossier.PreFlight.PhotoCount = len(dossier.PreFlight.Photos)
			dossier.PreFlight.DamagePins = h.parseAndSignDamagePins([]byte(prePinsStr), false)

			dossier.PostFlight.DocumentChecklist = []TripFlightChecklistItem{}
			dossier.PostFlight.VehicleChecklist = []TripFlightChecklistItem{}
			dossier.PostFlight.Notes = strings.TrimSpace(endNotes)
			dossier.PostFlight.ReadyConfirmed = endReady
			dossier.PostFlight.Photos = h.buildSignedTripPhotos([]byte(postPhotoStr))
			dossier.PostFlight.PhotoCount = len(dossier.PostFlight.Photos)
			dossier.PostFlight.DamagePins = h.parseAndSignDamagePins([]byte(postPinsStr), false)

			dossier.AcknowledgedOpenIssueIDs = parseStringSliceJSON(ackIssuesStr)
			dossier.StartNotes = strings.TrimSpace(startNotes)
			dossier.EndNotes = strings.TrimSpace(endNotes)
			dossier.PrePhotoCount = dossier.PreFlight.PhotoCount
			dossier.PostPhotoCount = dossier.PostFlight.PhotoCount
			dossier.FailedChecklist = failedItems

			isActive := dossier.Status == "IN_PROGRESS"
			dossier.EffectiveStartAt, dossier.EffectiveEndAt, dossier.DurationMinutes, dossier.DurationBasis, dossier.IsLiveRunning = computeServerTripDuration(
				dossier.ScheduledStart, dossier.ScheduledEnd,
				dossier.GateCheckoutAt, dossier.TaskStartedAt, dossier.GateReturnedAt, dossier.TaskCompletedAt,
				isActive, now,
			)
			dossier.NeedsAttention, dossier.AttentionLevel, dossier.AttentionKeywords, dossier.AttentionSummary = detectMaintenanceAttention(dossier.StartNotes, dossier.EndNotes, failedItems)
			dossier.SortTime = updAt

			eRows, eErr := tx.Query(ctx, `
				SELECT id, expense_category, amount, liters,
				       COALESCE(fuel_type_code, ''), unit_price_per_liter::double precision, COALESCE(is_full_tank, FALSE),
				       COALESCE(merchant_name, ''),
				       COALESCE(description, ''), receipt_image_url, billed_to, status, expense_date
				FROM ops_driver_expense_reports
				WHERE tenant_id = $1 AND driver_assignment_id = $2
				ORDER BY expense_date DESC, created_at DESC
			`, tenantID, taskID)
			if eErr == nil {
				for eRows.Next() {
					var ex TripFlightExpense
					var lit sql.NullFloat64
					var uPrice sql.NullFloat64
					if sErr := eRows.Scan(
						&ex.ID, &ex.ExpenseCategory, &ex.Amount, &lit,
						&ex.FuelTypeCode, &uPrice, &ex.IsFullTank,
						&ex.MerchantName,
						&ex.Description, &ex.ReceiptImageURL, &ex.BilledTo, &ex.Status, &ex.ExpenseDate,
					); sErr == nil {
						if lit.Valid {
							v := lit.Float64
							ex.Liters = &v
							if strings.EqualFold(ex.ExpenseCategory, "FUEL") && v > 0 {
								fuelLiters += v
							}
						}
						if uPrice.Valid && uPrice.Float64 > 0 {
							up := uPrice.Float64
							ex.UnitPricePerLiter = &up
						}
						expenseDates = append(expenseDates, ex.ExpenseDate)
						ex.ReceiptImageURL = h.signMediaURL(ex.ReceiptImageURL, 2*time.Hour)
						dossier.Expenses = append(dossier.Expenses, ex)
						dossier.ExpenseTotal += ex.Amount
					}
				}
				eRows.Close()
			}
			dossier.ExpenseCount = len(dossier.Expenses)

			samples := make([]FuelExpenseSample, 0, len(dossier.Expenses))
			for _, ex := range dossier.Expenses {
				samples = append(samples, FuelExpenseSample{
					Category:          ex.ExpenseCategory,
					Amount:            ex.Amount,
					Liters:            ex.Liters,
					UnitPricePerLiter: ex.UnitPricePerLiter,
					IsFullTank:        ex.IsFullTank,
					ExpenseDate:       ex.ExpenseDate,
				})
			}
			analytics := ComputeTripFuelAnalytics(TripFuelAnalyticsInput{
				StartOdometerKM: dossier.StartOdometerKM,
				EndOdometerKM:   dossier.EndOdometerKM,
				StartFuelPct:    dossier.StartFuelPct,
				EndFuelPct:      dossier.EndFuelPct,
				WindowStart:     dossier.GateCheckoutAt,
				WindowEnd:       dossier.GateReturnedAt,
				Expenses:        samples,
			})
			dossier.FuelEfficiencyAnalytics = &analytics
			for _, f := range analytics.AnomalyFlags {
				dossier.FuelAnomalyFlags = appendUniqueFlag(dossier.FuelAnomalyFlags, f)
			}
		}

		if f, ok := fatigueMap[dossier.DriverID]; ok {
			dossier.WorkHours24h = f.WorkHours24h
			dossier.RestHoursSinceLast = f.RestHoursSinceLast
			dossier.FatigueWarning = f.FatigueWarning
			dossier.FatigueReason = f.FatigueReason
		}
		finalizeTripMetrics(&dossier.TripFlightReportItem, fuelLiters, expenseDates, lastPointAt, now)
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "TRIP_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "FORBIDDEN:"):
			writeErr(w, http.StatusForbidden, "FORBIDDEN", strings.TrimPrefix(msg, "FORBIDDEN:"))
		default:
			writeErr(w, http.StatusInternalServerError, "TRIP_DOSSIER_FAILED", msg)
		}
		return
	}

	writeOK(w, http.StatusOK, "Detail laporan Pre/Post-Flight berhasil dimuat.", dossier)
}
