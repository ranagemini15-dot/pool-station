package flt

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"sort"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// MaintenanceChecklistItem represents a single check item inside a PM program or medical record.
type MaintenanceChecklistItem struct {
	Code       string `json:"code"`
	Label      string `json:"label"`
	Category   string `json:"category,omitempty"`
	IsRequired bool   `json:"is_required"`
	Checked    *bool  `json:"checked,omitempty"`
	Note       string `json:"note,omitempty"`
}

// MaintenanceProgram represents a row in flt_maintenance_programs with live computed status fields.
type MaintenanceProgram struct {
	ID                      uuid.UUID                  `json:"id"`
	TenantID                uuid.UUID                  `json:"tenant_id"`
	VehicleID               uuid.UUID                  `json:"vehicle_id"`
	PlateNumber             string                     `json:"plate_number,omitempty"`
	VehicleName             string                     `json:"vehicle_name,omitempty"`
	OwnershipType           string                     `json:"ownership_type,omitempty"`
	CurrentOdometerKM       int                        `json:"current_odometer_km,omitempty"`
	ProgramType             string                     `json:"program_type"`
	Title                   string                     `json:"title"`
	CadenceType             string                     `json:"cadence_type"`
	IntervalMonths          *int                       `json:"interval_months,omitempty"`
	IntervalKM              *int                       `json:"interval_km,omitempty"`
	ReminderDaysBefore      int                        `json:"reminder_days_before"`
	ReminderKMBefore        int                        `json:"reminder_km_before"`
	Responsibility          string                     `json:"responsibility"`
	VendorID                *uuid.UUID                 `json:"vendor_id,omitempty"`
	VendorName              *string                    `json:"vendor_name,omitempty"`
	RequiresReplacementUnit bool                       `json:"requires_replacement_unit"`
	ChecklistItems          []MaintenanceChecklistItem `json:"checklist_items"`
	LastDoneDate            *string                    `json:"last_done_date,omitempty"`
	LastDoneKM              *int                       `json:"last_done_km,omitempty"`
	NextDueDate             *string                    `json:"next_due_date,omitempty"`
	NextDueKM               *int                       `json:"next_due_km,omitempty"`
	Status                  string                     `json:"status"`
	ComputedStatus          string                     `json:"computed_status"`
	DaysUntilDue            *int                       `json:"days_until_due,omitempty"`
	KMUntilDue              *int                       `json:"km_until_due,omitempty"`
	VendorTicketRef         *string                    `json:"vendor_ticket_ref,omitempty"`
	Notes                   *string                    `json:"notes,omitempty"`
	IsActive                bool                       `json:"is_active"`
	CreatedAt               time.Time                  `json:"created_at"`
	UpdatedAt               time.Time                  `json:"updated_at"`
}

// VehicleMedicalRecord represents a row in flt_vehicle_medical_records.
type VehicleMedicalRecord struct {
	ID                  uuid.UUID                  `json:"id"`
	TenantID            uuid.UUID                  `json:"tenant_id"`
	VehicleID           uuid.UUID                  `json:"vehicle_id"`
	ProgramID           *uuid.UUID                 `json:"program_id,omitempty"`
	WorkOrderID         *uuid.UUID                 `json:"work_order_id,omitempty"`
	VendorID            *uuid.UUID                 `json:"vendor_id,omitempty"`
	VendorName          *string                    `json:"vendor_name,omitempty"`
	RecordType          string                     `json:"record_type"`
	PerformedDate       string                     `json:"performed_date"`
	OdometerKM          *int                       `json:"odometer_km,omitempty"`
	ProviderName        *string                    `json:"provider_name,omitempty"`
	Responsibility      string                     `json:"responsibility"`
	CoveredByRental     bool                       `json:"covered_by_rental"`
	CostAmount          float64                    `json:"cost_amount"`
	Summary             string                     `json:"summary"`
	Findings            *string                    `json:"findings,omitempty"`
	ChecklistResult     []MaintenanceChecklistItem `json:"checklist_result"`
	NextRecommendedDate *string                    `json:"next_recommended_date,omitempty"`
	NextRecommendedKM   *int                       `json:"next_recommended_km,omitempty"`
	ReplacementPlate    *string                    `json:"replacement_plate,omitempty"`
	PerformedBy         *uuid.UUID                 `json:"performed_by,omitempty"`
	CreatedAt           time.Time                  `json:"created_at"`
}

// VehicleMedicalTimelineItem merges medical records, work orders, issues, incidents, and legal docs chronologically.
type VehicleMedicalTimelineItem struct {
	ID              string                     `json:"id"`
	Source          string                     `json:"source"` // MEDICAL_RECORD | WORK_ORDER | ISSUE | INCIDENT | DOCUMENT
	EventType       string                     `json:"event_type"`
	EventDate       string                     `json:"event_date"`
	Title           string                     `json:"title"`
	Description     string                     `json:"description,omitempty"`
	Status          string                     `json:"status,omitempty"`
	OdometerKM      *int                       `json:"odometer_km,omitempty"`
	ProviderName    string                     `json:"provider_name,omitempty"`
	Responsibility  string                     `json:"responsibility,omitempty"`
	CoveredByRental bool                       `json:"covered_by_rental"`
	CostAmount      float64                    `json:"cost_amount"`
	ReplacementUnit string                     `json:"replacement_unit,omitempty"`
	ChecklistResult []MaintenanceChecklistItem `json:"checklist_result,omitempty"`
}

// VehicleHealthSummary summarizes maintenance readiness, contract status, and cost YTD.
type VehicleHealthSummary struct {
	HealthScore         int     `json:"health_score"`
	OverduePrograms     int     `json:"overdue_programs"`
	DueSoonPrograms     int     `json:"due_soon_programs"`
	CoordinatingCount   int     `json:"coordinating_count"`
	OpenIssues          int     `json:"open_issues"`
	OpenWorkOrders      int     `json:"open_work_orders"`
	TotalCostYTD        float64 `json:"total_cost_ytd"`
	RentalDaysRemaining *int    `json:"rental_days_remaining,omitempty"`
	RentalContractAlert string  `json:"rental_contract_alert,omitempty"` // OK | H60 | H30 | EXPIRED
	KMQuotaUsedPct      *int    `json:"km_quota_used_pct,omitempty"`
}

// VehicleMedicalHistoryResponse is returned by GET /api/v1/vehicles/{id}/medical-history.
type VehicleMedicalHistoryResponse struct {
	Vehicle       Vehicle                      `json:"vehicle"`
	VendorName    *string                      `json:"vendor_name,omitempty"`
	HealthSummary VehicleHealthSummary         `json:"health_summary"`
	Programs      []MaintenanceProgram         `json:"programs"`
	Timeline      []VehicleMedicalTimelineItem `json:"timeline"`
}

// CreateMaintenanceProgramRequest is payload for POST /api/v1/vehicles/{id}/maintenance-programs.
type CreateMaintenanceProgramRequest struct {
	ProgramType             string                     `json:"program_type"`
	Title                   string                     `json:"title"`
	CadenceType             string                     `json:"cadence_type"`
	IntervalMonths          *int                       `json:"interval_months,omitempty"`
	IntervalKM              *int                       `json:"interval_km,omitempty"`
	ReminderDaysBefore      int                        `json:"reminder_days_before"`
	ReminderKMBefore        int                        `json:"reminder_km_before"`
	Responsibility          string                     `json:"responsibility"`
	VendorID                *uuid.UUID                 `json:"vendor_id,omitempty"`
	RequiresReplacementUnit bool                       `json:"requires_replacement_unit"`
	ChecklistItems          []MaintenanceChecklistItem `json:"checklist_items,omitempty"`
	NextDueDate             *string                    `json:"next_due_date,omitempty"`
	NextDueKM               *int                       `json:"next_due_km,omitempty"`
	Notes                   *string                    `json:"notes,omitempty"`
}

// UpdateMaintenanceProgramRequest is payload for PATCH /api/v1/maintenance-programs/{id}.
type UpdateMaintenanceProgramRequest struct {
	Title                   *string                    `json:"title,omitempty"`
	IntervalMonths          *int                       `json:"interval_months,omitempty"`
	IntervalKM              *int                       `json:"interval_km,omitempty"`
	ReminderDaysBefore      *int                       `json:"reminder_days_before,omitempty"`
	ReminderKMBefore        *int                       `json:"reminder_km_before,omitempty"`
	Responsibility          *string                    `json:"responsibility,omitempty"`
	VendorID                *uuid.UUID                 `json:"vendor_id,omitempty"`
	RequiresReplacementUnit *bool                      `json:"requires_replacement_unit,omitempty"`
	ChecklistItems          []MaintenanceChecklistItem `json:"checklist_items,omitempty"`
	NextDueDate             *string                    `json:"next_due_date,omitempty"`
	NextDueKM               *int                       `json:"next_due_km,omitempty"`
	Status                  *string                    `json:"status,omitempty"`
	VendorTicketRef         *string                    `json:"vendor_ticket_ref,omitempty"`
	Notes                   *string                    `json:"notes,omitempty"`
	IsActive                *bool                      `json:"is_active,omitempty"`
}

// CompleteMaintenanceProgramRequest is payload for POST /api/v1/maintenance-programs/{id}/complete.
type CompleteMaintenanceProgramRequest struct {
	PerformedDate        string                     `json:"performed_date"`
	OdometerKM           *int                       `json:"odometer_km,omitempty"`
	ProviderName         string                     `json:"provider_name"`
	CoveredByRental      bool                       `json:"covered_by_rental"`
	CostAmount           float64                    `json:"cost_amount"`
	Summary              string                     `json:"summary"`
	Findings             string                     `json:"findings,omitempty"`
	ChecklistResult      []MaintenanceChecklistItem `json:"checklist_result,omitempty"`
	ReplacementPlate     string                     `json:"replacement_plate,omitempty"`
	NewContractNo        string                     `json:"new_contract_no,omitempty"`
	NewContractEndDate   string                     `json:"new_contract_end_date,omitempty"`
	NextRecommendedDate  string                     `json:"next_recommended_date,omitempty"`
	NextRecommendedKM    *int                       `json:"next_recommended_km,omitempty"`
}

// CreateVehicleMedicalRecordRequest is payload for POST /api/v1/vehicles/{id}/medical-records.
type CreateVehicleMedicalRecordRequest struct {
	RecordType          string                     `json:"record_type"`
	PerformedDate       string                     `json:"performed_date"`
	OdometerKM          *int                       `json:"odometer_km,omitempty"`
	ProviderName        string                     `json:"provider_name"`
	Responsibility      string                     `json:"responsibility"`
	CoveredByRental     bool                       `json:"covered_by_rental"`
	CostAmount          float64                    `json:"cost_amount"`
	Summary             string                     `json:"summary"`
	Findings            string                     `json:"findings,omitempty"`
	ChecklistResult     []MaintenanceChecklistItem `json:"checklist_result,omitempty"`
	NextRecommendedDate string                     `json:"next_recommended_date,omitempty"`
	NextRecommendedKM   *int                       `json:"next_recommended_km,omitempty"`
	ReplacementPlate    string                     `json:"replacement_plate,omitempty"`
}

// ListMaintenanceProgramsFilter holds optional query filters for GET /api/v1/maintenance-programs.
type ListMaintenanceProgramsFilter struct {
	VehicleID      *uuid.UUID
	OwnershipType  string
	Responsibility string
	Status         string
}

func intPtr(v int) *int       { return &v }
func strPtr(v string) *string { return &v }

func computeProgramStatus(p *MaintenanceProgram, now time.Time) {
	today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, time.UTC)
	if p.NextDueDate != nil && strings.TrimSpace(*p.NextDueDate) != "" {
		if due, err := time.Parse("2006-01-02", strings.TrimSpace(*p.NextDueDate)); err == nil {
			days := int(due.Sub(today).Hours() / 24)
			p.DaysUntilDue = &days
		}
	}
	if p.NextDueKM != nil && p.CurrentOdometerKM > 0 {
		diff := *p.NextDueKM - p.CurrentOdometerKM
		p.KMUntilDue = &diff
	}

	// Preserve active workflow statuses explicitly set by GA/vendor coordination.
	if p.Status == "VENDOR_COORDINATING" || p.Status == "IN_SERVICE" || p.Status == "PAUSED" {
		p.ComputedStatus = p.Status
		return
	}

	overdue := (p.DaysUntilDue != nil && *p.DaysUntilDue < 0) || (p.KMUntilDue != nil && *p.KMUntilDue < 0)
	dueSoon := (p.DaysUntilDue != nil && *p.DaysUntilDue <= p.ReminderDaysBefore) ||
		(p.KMUntilDue != nil && *p.KMUntilDue <= p.ReminderKMBefore)
	switch {
	case overdue:
		p.ComputedStatus = "OVERDUE"
	case dueSoon:
		p.ComputedStatus = "DUE_SOON"
	default:
		p.ComputedStatus = "SCHEDULED"
	}
}

func standardProgramsForVehicle(v *Vehicle, now time.Time) []CreateMaintenanceProgramRequest {
	baseOdo := v.CurrentOdometerKM
	nextMonths := func(m int) *string {
		s := now.AddDate(0, m, 0).Format("2006-01-02")
		return &s
	}

	if v.OwnershipType == "RENTED" {
		contractDue := v.ContractEndDate
		if contractDue == nil || strings.TrimSpace(*contractDue) == "" {
			contractDue = nextMonths(6)
		}
		return []CreateMaintenanceProgramRequest{
			{
				ProgramType:             "RENTAL_MAINTENANCE",
				Title:                   "Koordinasi Ganti Oli & Servis Berkala (Vendor Rental)",
				CadenceType:             "HYBRID",
				IntervalMonths:          intPtr(6),
				IntervalKM:              intPtr(10000),
				ReminderDaysBefore:      21,
				ReminderKMBefore:        1500,
				Responsibility:          "RENTAL_VENDOR",
				VendorID:                v.VendorID,
				RequiresReplacementUnit: true,
				NextDueDate:             v.NextServiceDate,
				NextDueKM:               v.NextServiceKM,
				Notes:                   strPtr("Perawatan rutin menjadi tanggung jawab vendor rental; pastikan unit pengganti siap bila menginap di bengkel."),
				ChecklistItems: []MaintenanceChecklistItem{
					{Code: "rnt_sched", Label: "Konfirmasi jadwal bengkel rekanan rental", Category: "Koordinasi", IsRequired: true},
					{Code: "rnt_repl", Label: "Verifikasi ketersediaan unit pengganti sementara", Category: "Koordinasi", IsRequired: true},
					{Code: "rnt_handover", Label: "Serah terima STNK & buku servis ke petugas vendor", Category: "Administrasi", IsRequired: true},
					{Code: "rnt_verify", Label: "Cek hasil ganti oli, filter & kondisi unit pasca-servis", Category: "Kualitas", IsRequired: true},
					{Code: "rnt_bill", Label: "Verifikasi biaya Rp 0 (ditanggung penuh kontrak rental)", Category: "Keuangan", IsRequired: true},
				},
			},
			{
				ProgramType:             "TIRE_REPLACEMENT",
				Title:                   "Pengajuan Rotasi / Penggantian Ban (Vendor Rental)",
				CadenceType:             "HYBRID",
				IntervalMonths:          intPtr(24),
				IntervalKM:              intPtr(40000),
				ReminderDaysBefore:      30,
				ReminderKMBefore:        3000,
				Responsibility:          "RENTAL_VENDOR",
				VendorID:                v.VendorID,
				RequiresReplacementUnit: true,
				NextDueDate:             nextMonths(12),
				NextDueKM:               intPtr(((baseOdo / 40000) + 1) * 40000),
				ChecklistItems: []MaintenanceChecklistItem{
					{Code: "rtire_tread", Label: "Ukur ketebalan alur ban FL/FR/RL/RR + serep (>= 2mm)", Category: "Ban", IsRequired: true},
					{Code: "rtire_photo", Label: "Kirim foto kondisi ban ke PIC vendor rental", Category: "Koordinasi", IsRequired: true},
					{Code: "rtire_exec", Label: "Jadwalkan penggantian ban di bengkel rekanan", Category: "Eksekusi", IsRequired: true},
					{Code: "rtire_bal", Label: "Verifikasi balancing & spooring pasca-ganti", Category: "Kualitas", IsRequired: true},
				},
			},
			{
				ProgramType:             "MONTHLY_INSPECTION",
				Title:                   "Inspeksi Keselamatan & Kuota KM Bulanan (Unit Rental)",
				CadenceType:             "MONTHLY",
				IntervalMonths:          intPtr(1),
				ReminderDaysBefore:      7,
				ReminderKMBefore:        500,
				Responsibility:          "INTERNAL_GA",
				VendorID:                v.VendorID,
				RequiresReplacementUnit: false,
				NextDueDate:             nextMonths(1),
				ChecklistItems: []MaintenanceChecklistItem{
					{Code: "rmon_odo", Label: "Catat odometer aktual vs batas kuota KM kontrak", Category: "Kontrak", IsRequired: true},
					{Code: "rmon_safe", Label: "Cek lampu, sein, rem, wiper & tekanan angin ban", Category: "Keselamatan", IsRequired: true},
					{Code: "rmon_kit", Label: "Cek kelengkapan P3K, segitiga pengaman & APAR", Category: "Keselamatan", IsRequired: true},
					{Code: "rmon_issue", Label: "Laporkan keluhan/baret baru ke PIC vendor rental", Category: "Koordinasi", IsRequired: false},
				},
			},
			{
				ProgramType:             "CONTRACT_RENEWAL",
				Title:                   "Persiapan Evaluasi & Perpanjangan Kontrak Rental",
				CadenceType:             "CONTRACT_END",
				IntervalMonths:          intPtr(12),
				ReminderDaysBefore:      60,
				ReminderKMBefore:        5000,
				Responsibility:          "RENTAL_VENDOR",
				VendorID:                v.VendorID,
				RequiresReplacementUnit: false,
				NextDueDate:             contractDue,
				Notes:                   strPtr("Mulai negosiasi perpanjangan kontrak atau pergantian unit baru minimal H-60 sebelum kontrak berakhir."),
				ChecklistItems: []MaintenanceChecklistItem{
					{Code: "ctr_sla", Label: "Evaluasi performa unit & SLA layanan vendor rental", Category: "Evaluasi", IsRequired: true},
					{Code: "ctr_km", Label: "Review realisasi KM terhadap kuota kontrak", Category: "Evaluasi", IsRequired: true},
					{Code: "ctr_quote", Label: "Bandingkan penawaran tarif perpanjangan / opsi unit baru", Category: "Pengadaan", IsRequired: true},
					{Code: "ctr_po", Label: "Persetujuan manajemen & penerbitan PO perpanjangan", Category: "Administrasi", IsRequired: true},
					{Code: "ctr_sign", Label: "Tanda tangan adendum kontrak & arsip dokumen", Category: "Legal", IsRequired: true},
				},
			},
		}
	}

	nextOilKM := ((baseOdo / 5000) + 1) * 5000
	nextSvcKM := ((baseOdo / 10000) + 1) * 10000
	if v.NextServiceKM != nil && *v.NextServiceKM > 0 {
		nextSvcKM = *v.NextServiceKM
	}
	nextTireKM := ((baseOdo / 40000) + 1) * 40000

	return []CreateMaintenanceProgramRequest{
		{
			ProgramType:        "OIL_CHANGE",
			Title:              "Ganti Oli Mesin & Filter Oli",
			CadenceType:        "HYBRID",
			IntervalMonths:     intPtr(6),
			IntervalKM:         intPtr(5000),
			ReminderDaysBefore: 14,
			ReminderKMBefore:   500,
			Responsibility:     "INTERNAL_GA",
			NextDueDate:        nextMonths(6),
			NextDueKM:          &nextOilKM,
			ChecklistItems: []MaintenanceChecklistItem{
				{Code: "oil_eng", Label: "Ganti oli mesin sesuai spesifikasi pabrikan", Category: "Mesin", IsRequired: true},
				{Code: "oil_flt", Label: "Ganti filter oli & ring drain plug", Category: "Mesin", IsRequired: true},
				{Code: "oil_leak", Label: "Cek kebocoran sekitar carter & tutup klep", Category: "Mesin", IsRequired: true},
				{Code: "oil_rst", Label: "Reset pengingat servis & tempel stiker KM berikutnya", Category: "Administrasi", IsRequired: true},
			},
		},
		{
			ProgramType:        "PERIODIC_SERVICE",
			Title:              "Servis Berkala 10.000 KM",
			CadenceType:        "HYBRID",
			IntervalMonths:     intPtr(6),
			IntervalKM:         intPtr(10000),
			ReminderDaysBefore: 21,
			ReminderKMBefore:   1000,
			Responsibility:     "INTERNAL_GA",
			NextDueDate:        v.NextServiceDate,
			NextDueKM:          &nextSvcKM,
			ChecklistItems: []MaintenanceChecklistItem{
				{Code: "svc_air", Label: "Bersihkan / ganti filter udara mesin", Category: "Mesin", IsRequired: true},
				{Code: "svc_ac", Label: "Bersihkan / ganti filter AC kabin", Category: "AC", IsRequired: true},
				{Code: "svc_plug", Label: "Periksa busi / injektor bahan bakar", Category: "Mesin", IsRequired: true},
				{Code: "svc_brk", Label: "Cek ketebalan kampas rem depan & belakang + minyak rem", Category: "Rem", IsRequired: true},
				{Code: "svc_rad", Label: "Cek level air radiator / coolant & selang", Category: "Pendingin", IsRequired: true},
				{Code: "svc_bat", Label: "Cek kesehatan aki & tegangan alternator", Category: "Kelistrikan", IsRequired: true},
				{Code: "svc_spoor", Label: "Evaluasi spooring ringan & kelurusan kemudi", Category: "Kaki-kaki", IsRequired: false},
			},
		},
		{
			ProgramType:        "TIRE_REPLACEMENT",
			Title:              "Rotasi, Balancing & Ganti Ban",
			CadenceType:        "HYBRID",
			IntervalMonths:     intPtr(24),
			IntervalKM:         intPtr(40000),
			ReminderDaysBefore: 30,
			ReminderKMBefore:   3000,
			Responsibility:     "INTERNAL_GA",
			NextDueDate:        nextMonths(12),
			NextDueKM:          &nextTireKM,
			ChecklistItems: []MaintenanceChecklistItem{
				{Code: "tire_tread", Label: "Ukur ketebalan alur ban FL/FR/RL/RR (min. 2mm)", Category: "Ban", IsRequired: true},
				{Code: "tire_psi", Label: "Sesuaikan tekanan angin 4 ban + ban serep", Category: "Ban", IsRequired: true},
				{Code: "tire_rot", Label: "Rotasi silang ban sesuai pola pabrikan", Category: "Ban", IsRequired: true},
				{Code: "tire_bal", Label: "Spooring & balancing roda", Category: "Kaki-kaki", IsRequired: true},
				{Code: "tire_val", Label: "Cek kondisi pentil, velg & baut roda", Category: "Ban", IsRequired: true},
			},
		},
		{
			ProgramType:        "MONTHLY_INSPECTION",
			Title:              "Ceklis Perawatan Rutin Bulanan",
			CadenceType:        "MONTHLY",
			IntervalMonths:     intPtr(1),
			ReminderDaysBefore: 7,
			ReminderKMBefore:   500,
			Responsibility:     "INTERNAL_GA",
			NextDueDate:        nextMonths(1),
			ChecklistItems: []MaintenanceChecklistItem{
				{Code: "mon_fluid", Label: "Cek level oli mesin, coolant & minyak rem", Category: "Fluida", IsRequired: true},
				{Code: "mon_wiper", Label: "Cek air wiper & kondisi karet wiper", Category: "Visibilitas", IsRequired: true},
				{Code: "mon_light", Label: "Tes seluruh lampu utama, rem, sein & hazard", Category: "Kelistrikan", IsRequired: true},
				{Code: "mon_tire", Label: "Cek tekanan angin & visual ban + serep", Category: "Ban", IsRequired: true},
				{Code: "mon_horn", Label: "Tes klakson, rem tangan & sabuk pengaman", Category: "Keselamatan", IsRequired: true},
				{Code: "mon_kit", Label: "Cek kebersihan kabin, P3K & APAR", Category: "Keselamatan", IsRequired: true},
			},
		},
		{
			ProgramType:        "ANNUAL_SERVICE",
			Title:              "Servis Besar, Uji Emisi & Audit Tahunan",
			CadenceType:        "ANNUAL",
			IntervalMonths:     intPtr(12),
			ReminderDaysBefore: 30,
			ReminderKMBefore:   2000,
			Responsibility:     "INTERNAL_GA",
			NextDueDate:        nextMonths(12),
			ChecklistItems: []MaintenanceChecklistItem{
				{Code: "ann_trans", Label: "Ganti oli transmisi / gardan", Category: "Drivetrain", IsRequired: true},
				{Code: "ann_flush", Label: "Kuras & ganti minyak rem + coolant radiator", Category: "Fluida", IsRequired: true},
				{Code: "ann_emis", Label: "Uji emisi gas buang & arsipkan sertifikat", Category: "Regulasi", IsRequired: true},
				{Code: "ann_susp", Label: "Inspeksi kaki-kaki, tie rod & shockbreaker", Category: "Kaki-kaki", IsRequired: true},
				{Code: "ann_ac", Label: "Cek kompresor AC, evaporator & tekanan freon", Category: "AC", IsRequired: true},
				{Code: "ann_docs", Label: "Audit masa berlaku STNK, KIR & Asuransi", Category: "Legal", IsRequired: true},
			},
		},
	}
}

func mapProgramTypeToRecordType(pt string) string {
	switch pt {
	case "OIL_CHANGE":
		return "OIL_CHANGE"
	case "PERIODIC_SERVICE":
		return "PERIODIC_SERVICE"
	case "TIRE_REPLACEMENT":
		return "TIRE_REPLACEMENT"
	case "MONTHLY_INSPECTION":
		return "MONTHLY_CHECKLIST"
	case "ANNUAL_SERVICE":
		return "ANNUAL_CHECKLIST"
	case "RENTAL_MAINTENANCE":
		return "RENTAL_VENDOR_SERVICE"
	case "CONTRACT_RENEWAL":
		return "CONTRACT_RENEWAL"
	default:
		return "INSPECTION"
	}
}

const maintProgSelectCols = `
	p.id, p.tenant_id, p.vehicle_id, v.plate_number, TRIM(v.brand || ' ' || v.model),
	v.ownership_type::text, v.current_odometer_km,
	p.program_type, p.title, p.cadence_type, p.interval_months, p.interval_km,
	p.reminder_days_before, p.reminder_km_before, p.responsibility, p.vendor_id,
	rv.name, p.requires_replacement_unit, p.checklist_items_json,
	TO_CHAR(p.last_done_date, 'YYYY-MM-DD'), p.last_done_km,
	TO_CHAR(p.next_due_date, 'YYYY-MM-DD'), p.next_due_km,
	p.status, p.vendor_ticket_ref, p.notes, p.is_active, p.created_at, p.updated_at
`

func scanMaintenanceProgram(row pgx.Row) (*MaintenanceProgram, error) {
	var (
		p       MaintenanceProgram
		rawChk  []byte
		vName   sql.NullString
		lastDt  sql.NullString
		nextDt  sql.NullString
		tRef    sql.NullString
		notes   sql.NullString
	)
	if err := row.Scan(
		&p.ID, &p.TenantID, &p.VehicleID, &p.PlateNumber, &p.VehicleName,
		&p.OwnershipType, &p.CurrentOdometerKM,
		&p.ProgramType, &p.Title, &p.CadenceType, &p.IntervalMonths, &p.IntervalKM,
		&p.ReminderDaysBefore, &p.ReminderKMBefore, &p.Responsibility, &p.VendorID,
		&vName, &p.RequiresReplacementUnit, &rawChk,
		&lastDt, &p.LastDoneKM, &nextDt, &p.NextDueKM,
		&p.Status, &tRef, &notes, &p.IsActive, &p.CreatedAt, &p.UpdatedAt,
	); err != nil {
		return nil, err
	}
	if vName.Valid {
		p.VendorName = &vName.String
	}
	if lastDt.Valid {
		p.LastDoneDate = &lastDt.String
	}
	if nextDt.Valid {
		p.NextDueDate = &nextDt.String
	}
	if tRef.Valid {
		p.VendorTicketRef = &tRef.String
	}
	if notes.Valid {
		p.Notes = &notes.String
	}
	p.ChecklistItems = []MaintenanceChecklistItem{}
	if len(rawChk) > 0 {
		_ = json.Unmarshal(rawChk, &p.ChecklistItems)
	}
	computeProgramStatus(&p, time.Now())
	return &p, nil
}

// ============================================================================
// Repository Methods
// ============================================================================

func (r *Repository) ListMaintenancePrograms(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, f ListMaintenanceProgramsFilter) ([]MaintenanceProgram, error) {
	conds := []string{"p.tenant_id = $1", "p.is_active = TRUE"}
	args := []any{tenantID}
	idx := 2
	if f.VehicleID != nil {
		conds = append(conds, fmt.Sprintf("p.vehicle_id = $%d", idx))
		args = append(args, *f.VehicleID)
		idx++
	}
	if f.OwnershipType != "" {
		conds = append(conds, fmt.Sprintf("v.ownership_type = $%d::public.vehicle_ownership", idx))
		args = append(args, strings.ToUpper(f.OwnershipType))
		idx++
	}
	if f.Responsibility != "" {
		conds = append(conds, fmt.Sprintf("p.responsibility = $%d", idx))
		args = append(args, strings.ToUpper(f.Responsibility))
		idx++
	}

	q := fmt.Sprintf(`
		SELECT %s
		FROM flt_maintenance_programs p
		JOIN flt_vehicles v ON v.id = p.vehicle_id AND v.tenant_id = p.tenant_id
		LEFT JOIN flt_rental_vendors rv ON rv.id = p.vendor_id AND rv.tenant_id = p.tenant_id
		WHERE %s
		ORDER BY p.next_due_date ASC NULLS LAST, v.plate_number ASC, p.program_type ASC
	`, maintProgSelectCols, strings.Join(conds, " AND "))

	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]MaintenanceProgram, 0)
	statusFilter := strings.ToUpper(strings.TrimSpace(f.Status))
	for rows.Next() {
		p, err := scanMaintenanceProgram(rows)
		if err != nil {
			return nil, err
		}
		if statusFilter != "" && !strings.EqualFold(p.ComputedStatus, statusFilter) {
			continue
		}
		out = append(out, *p)
	}
	return out, rows.Err()
}

func (r *Repository) GetMaintenanceProgramByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) (*MaintenanceProgram, error) {
	q := fmt.Sprintf(`
		SELECT %s
		FROM flt_maintenance_programs p
		JOIN flt_vehicles v ON v.id = p.vehicle_id AND v.tenant_id = p.tenant_id
		LEFT JOIN flt_rental_vendors rv ON rv.id = p.vendor_id AND rv.tenant_id = p.tenant_id
		WHERE p.tenant_id = $1 AND p.id = $2
	`, maintProgSelectCols)
	p, err := scanMaintenanceProgram(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return p, nil
}

func (r *Repository) UpsertMaintenanceProgram(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, req CreateMaintenanceProgramRequest) (*MaintenanceProgram, bool, error) {
	if req.ChecklistItems == nil {
		req.ChecklistItems = []MaintenanceChecklistItem{}
	}
	chkJSON, _ := json.Marshal(req.ChecklistItems)
	remDays := req.ReminderDaysBefore
	if remDays <= 0 {
		remDays = 14
	}
	remKM := req.ReminderKMBefore
	if remKM <= 0 {
		remKM = 1000
	}
	resp := strings.ToUpper(strings.TrimSpace(req.Responsibility))
	if resp == "" {
		resp = "INTERNAL_GA"
	}

	var existingID uuid.UUID
	err := tx.QueryRow(ctx, `
		SELECT id FROM flt_maintenance_programs
		WHERE tenant_id = $1 AND vehicle_id = $2 AND program_type = $3 AND is_active = TRUE
		LIMIT 1
	`, tenantID, vehicleID, req.ProgramType).Scan(&existingID)
	if err == nil {
		existing, gErr := r.GetMaintenanceProgramByID(ctx, tx, tenantID, existingID)
		return existing, false, gErr
	}

	var newID uuid.UUID
	err = tx.QueryRow(ctx, `
		INSERT INTO flt_maintenance_programs (
			tenant_id, vehicle_id, program_type, title, cadence_type,
			interval_months, interval_km, reminder_days_before, reminder_km_before,
			responsibility, vendor_id, requires_replacement_unit, checklist_items_json,
			next_due_date, next_due_km, status, notes, is_active
		) VALUES (
			$1, $2, $3, $4, $5,
			$6, $7, $8, $9,
			$10, $11, $12, $13::jsonb,
			$14::date, $15, 'SCHEDULED', $16, TRUE
		)
		RETURNING id
	`, tenantID, vehicleID, req.ProgramType, req.Title, req.CadenceType,
		req.IntervalMonths, req.IntervalKM, remDays, remKM,
		resp, req.VendorID, req.RequiresReplacementUnit, string(chkJSON),
		req.NextDueDate, req.NextDueKM, req.Notes,
	).Scan(&newID)
	if err != nil {
		return nil, false, err
	}
	created, err := r.GetMaintenanceProgramByID(ctx, tx, tenantID, newID)
	return created, true, err
}

func (r *Repository) InsertMedicalRecord(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, programID, vendorID, actorID *uuid.UUID, req CreateVehicleMedicalRecordRequest) (*VehicleMedicalRecord, error) {
	if req.ChecklistResult == nil {
		req.ChecklistResult = []MaintenanceChecklistItem{}
	}
	chkJSON, _ := json.Marshal(req.ChecklistResult)
	resp := strings.ToUpper(strings.TrimSpace(req.Responsibility))
	if resp == "" {
		resp = "INTERNAL_GA"
	}
	cost := req.CostAmount
	if req.CoveredByRental {
		cost = 0
	}
	var nextDt *string
	if strings.TrimSpace(req.NextRecommendedDate) != "" {
		s := strings.TrimSpace(req.NextRecommendedDate)
		nextDt = &s
	}

	var rec VehicleMedicalRecord
	var rawOutChk []byte
	var nextDtOut, findingsOut, provOut, replOut sql.NullString
	err := tx.QueryRow(ctx, `
		INSERT INTO flt_vehicle_medical_records (
			tenant_id, vehicle_id, program_id, vendor_id, record_type,
			performed_date, odometer_km, provider_name, responsibility,
			covered_by_rental, cost_amount, summary, findings,
			checklist_result_json, next_recommended_date, next_recommended_km,
			replacement_plate, performed_by
		) VALUES (
			$1, $2, $3, $4, $5,
			$6::date, $7, NULLIF($8, ''), $9,
			$10, $11, $12, NULLIF($13, ''),
			$14::jsonb, $15::date, $16,
			NULLIF($17, ''), $18
		)
		RETURNING id, tenant_id, vehicle_id, program_id, work_order_id, vendor_id,
		          record_type, TO_CHAR(performed_date, 'YYYY-MM-DD'), odometer_km,
		          provider_name, responsibility, covered_by_rental,
		          COALESCE(cost_amount, 0)::double precision, summary, findings,
		          checklist_result_json, TO_CHAR(next_recommended_date, 'YYYY-MM-DD'),
		          next_recommended_km, replacement_plate, performed_by, created_at
	`, tenantID, vehicleID, programID, vendorID, req.RecordType,
		req.PerformedDate, req.OdometerKM, req.ProviderName, resp,
		req.CoveredByRental, cost, req.Summary, req.Findings,
		string(chkJSON), nextDt, req.NextRecommendedKM,
		req.ReplacementPlate, actorID,
	).Scan(
		&rec.ID, &rec.TenantID, &rec.VehicleID, &rec.ProgramID, &rec.WorkOrderID, &rec.VendorID,
		&rec.RecordType, &rec.PerformedDate, &rec.OdometerKM,
		&provOut, &rec.Responsibility, &rec.CoveredByRental,
		&rec.CostAmount, &rec.Summary, &findingsOut,
		&rawOutChk, &nextDtOut,
		&rec.NextRecommendedKM, &replOut, &rec.PerformedBy, &rec.CreatedAt,
	)
	if err != nil {
		return nil, err
	}
	if provOut.Valid {
		rec.ProviderName = &provOut.String
	}
	if findingsOut.Valid {
		rec.Findings = &findingsOut.String
	}
	if nextDtOut.Valid {
		rec.NextRecommendedDate = &nextDtOut.String
	}
	if replOut.Valid {
		rec.ReplacementPlate = &replOut.String
	}
	rec.ChecklistResult = []MaintenanceChecklistItem{}
	if len(rawOutChk) > 0 {
		_ = json.Unmarshal(rawOutChk, &rec.ChecklistResult)
	}
	return &rec, nil
}

// ============================================================================
// Service Methods
// ============================================================================

func (s *Service) ListMaintenancePrograms(ctx context.Context, f ListMaintenanceProgramsFilter) ([]MaintenanceProgram, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []MaintenanceProgram
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListMaintenancePrograms(ctx, tx, meta.TenantID, f)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) CreateMaintenanceProgram(ctx context.Context, vehicleID uuid.UUID, req CreateMaintenanceProgramRequest) (*MaintenanceProgram, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.ProgramType = strings.ToUpper(strings.TrimSpace(req.ProgramType))
	req.CadenceType = strings.ToUpper(strings.TrimSpace(req.CadenceType))
	req.Title = strings.TrimSpace(req.Title)
	if req.ProgramType == "" || req.Title == "" || req.CadenceType == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "program_type, title, dan cadence_type wajib diisi")
	}
	var out *MaintenanceProgram
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		p, _, err := s.repo.UpsertMaintenanceProgram(ctx, tx, meta.TenantID, vehicleID, req)
		if err != nil {
			return err
		}
		out = p
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "MAINTENANCE_PROGRAM_CREATED", "flt_maintenance_programs", p.ID.String(), nil, p, "Tambah jadwal perawatan rutin"))
	})
	return out, err
}

func (s *Service) ApplyStandardMaintenancePrograms(ctx context.Context, vehicleID uuid.UUID) ([]MaintenanceProgram, int, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, 0, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []MaintenanceProgram
	createdCount := 0
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		v, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, vehicleID, false)
		if err != nil {
			return err
		}
		if v == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}
		templates := standardProgramsForVehicle(v, time.Now())
		for _, tpl := range templates {
			_, isNew, err := s.repo.UpsertMaintenanceProgram(ctx, tx, meta.TenantID, vehicleID, tpl)
			if err != nil {
				return err
			}
			if isNew {
				createdCount++
			}
		}
		rows, err := s.repo.ListMaintenancePrograms(ctx, tx, meta.TenantID, ListMaintenanceProgramsFilter{VehicleID: &vehicleID})
		if err != nil {
			return err
		}
		out = rows
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx, "flt", "MAINTENANCE_STANDARD_APPLIED", "flt_vehicles", vehicleID.String(),
			nil, map[string]any{"plate_number": v.PlateNumber, "ownership_type": v.OwnershipType, "created_count": createdCount},
			"Terapkan paket standar jadwal perawatan rutin",
		))
	})
	return out, createdCount, err
}

func (s *Service) UpdateMaintenanceProgram(ctx context.Context, id uuid.UUID, req UpdateMaintenanceProgramRequest) (*MaintenanceProgram, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *MaintenanceProgram
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetMaintenanceProgramByID(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "PROGRAM_NOT_FOUND", "Program perawatan tidak ditemukan")
		}
		next := *before
		if req.Title != nil && strings.TrimSpace(*req.Title) != "" {
			next.Title = strings.TrimSpace(*req.Title)
		}
		if req.IntervalMonths != nil {
			next.IntervalMonths = req.IntervalMonths
		}
		if req.IntervalKM != nil {
			next.IntervalKM = req.IntervalKM
		}
		if req.ReminderDaysBefore != nil {
			next.ReminderDaysBefore = *req.ReminderDaysBefore
		}
		if req.ReminderKMBefore != nil {
			next.ReminderKMBefore = *req.ReminderKMBefore
		}
		if req.Responsibility != nil && strings.TrimSpace(*req.Responsibility) != "" {
			next.Responsibility = strings.ToUpper(strings.TrimSpace(*req.Responsibility))
		}
		if req.VendorID != nil {
			next.VendorID = req.VendorID
		}
		if req.RequiresReplacementUnit != nil {
			next.RequiresReplacementUnit = *req.RequiresReplacementUnit
		}
		if req.ChecklistItems != nil {
			next.ChecklistItems = req.ChecklistItems
		}
		if req.NextDueDate != nil {
			v := strings.TrimSpace(*req.NextDueDate)
			if v == "" {
				next.NextDueDate = nil
			} else {
				next.NextDueDate = &v
			}
		}
		if req.NextDueKM != nil {
			next.NextDueKM = req.NextDueKM
		}
		if req.Status != nil && strings.TrimSpace(*req.Status) != "" {
			next.Status = strings.ToUpper(strings.TrimSpace(*req.Status))
		}
		if req.VendorTicketRef != nil {
			v := strings.TrimSpace(*req.VendorTicketRef)
			if v == "" {
				next.VendorTicketRef = nil
			} else {
				next.VendorTicketRef = &v
			}
		}
		if req.Notes != nil {
			v := strings.TrimSpace(*req.Notes)
			if v == "" {
				next.Notes = nil
			} else {
				next.Notes = &v
			}
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		chkJSON, _ := json.Marshal(next.ChecklistItems)
		if _, err := tx.Exec(ctx, `
			UPDATE flt_maintenance_programs
			SET title = $3, interval_months = $4, interval_km = $5,
			    reminder_days_before = $6, reminder_km_before = $7,
			    responsibility = $8, vendor_id = $9, requires_replacement_unit = $10,
			    checklist_items_json = $11::jsonb, next_due_date = $12::date,
			    next_due_km = $13, status = $14, vendor_ticket_ref = $15,
			    notes = $16, is_active = $17, updated_at = NOW()
			WHERE tenant_id = $1 AND id = $2
		`, meta.TenantID, id, next.Title, next.IntervalMonths, next.IntervalKM,
			next.ReminderDaysBefore, next.ReminderKMBefore,
			next.Responsibility, next.VendorID, next.RequiresReplacementUnit,
			string(chkJSON), next.NextDueDate, next.NextDueKM,
			next.Status, next.VendorTicketRef, next.Notes, next.IsActive); err != nil {
			return err
		}
		after, err := s.repo.GetMaintenanceProgramByID(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		out = after
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "MAINTENANCE_PROGRAM_UPDATED", "flt_maintenance_programs", id.String(), before, after, ""))
	})
	return out, err
}

func (s *Service) CompleteMaintenanceProgram(ctx context.Context, id uuid.UUID, req CompleteMaintenanceProgramRequest) (*VehicleMedicalRecord, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if strings.TrimSpace(req.PerformedDate) == "" {
		req.PerformedDate = time.Now().Format("2006-01-02")
	}
	perfTime, err := time.Parse("2006-01-02", strings.TrimSpace(req.PerformedDate))
	if err != nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DATE", "Format performed_date harus YYYY-MM-DD")
	}

	var created *VehicleMedicalRecord
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		prog, err := s.repo.GetMaintenanceProgramByID(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		if prog == nil {
			return pkg.NewAppError(http.StatusNotFound, "PROGRAM_NOT_FOUND", "Program perawatan tidak ditemukan")
		}

		nextDateStr := strings.TrimSpace(req.NextRecommendedDate)
		if prog.ProgramType == "CONTRACT_RENEWAL" && strings.TrimSpace(req.NewContractEndDate) != "" {
			nextDateStr = strings.TrimSpace(req.NewContractEndDate)
		} else if nextDateStr == "" && prog.IntervalMonths != nil && *prog.IntervalMonths > 0 {
			nextDateStr = perfTime.AddDate(0, *prog.IntervalMonths, 0).Format("2006-01-02")
		}

		nextKM := req.NextRecommendedKM
		if nextKM == nil && req.OdometerKM != nil && prog.IntervalKM != nil && *prog.IntervalKM > 0 {
			v := *req.OdometerKM + *prog.IntervalKM
			nextKM = &v
		}

		summary := strings.TrimSpace(req.Summary)
		if summary == "" {
			summary = "Penyelesaian: " + prog.Title
		}
		provider := strings.TrimSpace(req.ProviderName)
		if provider == "" && prog.VendorName != nil {
			provider = *prog.VendorName
		}

		rec, err := s.repo.InsertMedicalRecord(ctx, tx, meta.TenantID, prog.VehicleID, &prog.ID, prog.VendorID, meta.UserID, CreateVehicleMedicalRecordRequest{
			RecordType:          mapProgramTypeToRecordType(prog.ProgramType),
			PerformedDate:       req.PerformedDate,
			OdometerKM:          req.OdometerKM,
			ProviderName:        provider,
			Responsibility:      prog.Responsibility,
			CoveredByRental:     req.CoveredByRental || prog.Responsibility == "RENTAL_VENDOR",
			CostAmount:          req.CostAmount,
			Summary:             summary,
			Findings:            req.Findings,
			ChecklistResult:     req.ChecklistResult,
			NextRecommendedDate: nextDateStr,
			NextRecommendedKM:   nextKM,
			ReplacementPlate:    req.ReplacementPlate,
		})
		if err != nil {
			return err
		}

		var nextDatePtr *string
		if nextDateStr != "" {
			nextDatePtr = &nextDateStr
		}
		if _, err := tx.Exec(ctx, `
			UPDATE flt_maintenance_programs
			SET last_done_date = $3::date,
			    last_done_km = COALESCE($4, last_done_km),
			    next_due_date = COALESCE($5::date, next_due_date),
			    next_due_km = COALESCE($6, next_due_km),
			    status = 'SCHEDULED',
			    vendor_ticket_ref = NULL,
			    updated_at = NOW()
			WHERE tenant_id = $1 AND id = $2
		`, meta.TenantID, prog.ID, req.PerformedDate, req.OdometerKM, nextDatePtr, nextKM); err != nil {
			return err
		}

		// Update odometer & kontrak/servis pada flt_vehicles jika relevan.
		if req.OdometerKM != nil {
			_, _ = tx.Exec(ctx, `
				UPDATE flt_vehicles
				SET current_odometer_km = GREATEST(current_odometer_km, $3), updated_at = NOW()
				WHERE tenant_id = $1 AND id = $2
			`, meta.TenantID, prog.VehicleID, *req.OdometerKM)
		}
		if prog.ProgramType == "PERIODIC_SERVICE" || prog.ProgramType == "RENTAL_MAINTENANCE" {
			_, _ = tx.Exec(ctx, `
				UPDATE flt_vehicles
				SET next_service_date = COALESCE($3::date, next_service_date),
				    next_service_km = COALESCE($4, next_service_km),
				    updated_at = NOW()
				WHERE tenant_id = $1 AND id = $2
			`, meta.TenantID, prog.VehicleID, nextDatePtr, nextKM)
		}
		if prog.ProgramType == "CONTRACT_RENEWAL" && strings.TrimSpace(req.NewContractEndDate) != "" {
			_, _ = tx.Exec(ctx, `
				UPDATE flt_vehicles
				SET contract_no = COALESCE(NULLIF($3, ''), contract_no),
				    contract_end_date = $4::date,
				    updated_at = NOW()
				WHERE tenant_id = $1 AND id = $2
			`, meta.TenantID, prog.VehicleID, strings.TrimSpace(req.NewContractNo), strings.TrimSpace(req.NewContractEndDate))
		}

		created = rec
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "MAINTENANCE_PROGRAM_COMPLETED", "flt_vehicle_medical_records", rec.ID.String(), nil, rec, summary))
	})
	return created, err
}

func (s *Service) CreateMedicalRecord(ctx context.Context, vehicleID uuid.UUID, req CreateVehicleMedicalRecordRequest) (*VehicleMedicalRecord, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.RecordType = strings.ToUpper(strings.TrimSpace(req.RecordType))
	req.Summary = strings.TrimSpace(req.Summary)
	if req.RecordType == "" || req.Summary == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "record_type dan summary wajib diisi")
	}
	if strings.TrimSpace(req.PerformedDate) == "" {
		req.PerformedDate = time.Now().Format("2006-01-02")
	}
	var out *VehicleMedicalRecord
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		v, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, vehicleID, false)
		if err != nil {
			return err
		}
		if v == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}
		rec, err := s.repo.InsertMedicalRecord(ctx, tx, meta.TenantID, vehicleID, nil, v.VendorID, meta.UserID, req)
		if err != nil {
			return err
		}
		if req.OdometerKM != nil {
			_, _ = tx.Exec(ctx, `UPDATE flt_vehicles SET current_odometer_km = GREATEST(current_odometer_km, $3), updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, meta.TenantID, vehicleID, *req.OdometerKM)
		}
		out = rec
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "VEHICLE_MEDICAL_RECORD_CREATED", "flt_vehicle_medical_records", rec.ID.String(), nil, rec, req.Summary))
	})
	return out, err
}

func (s *Service) GetVehicleMedicalHistory(ctx context.Context, vehicleID uuid.UUID) (*VehicleMedicalHistoryResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var resp *VehicleMedicalHistoryResponse
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		v, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, vehicleID, false)
		if err != nil {
			return err
		}
		if v == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}

		var vendorName *string
		if v.VendorID != nil {
			var vn string
			if qErr := tx.QueryRow(ctx, `SELECT name FROM flt_rental_vendors WHERE tenant_id = $1 AND id = $2`, meta.TenantID, *v.VendorID).Scan(&vn); qErr == nil {
				vendorName = &vn
			}
		}

		programs, err := s.repo.ListMaintenancePrograms(ctx, tx, meta.TenantID, ListMaintenanceProgramsFilter{VehicleID: &vehicleID})
		if err != nil {
			return err
		}

		summary := VehicleHealthSummary{HealthScore: 100}
		now := time.Now()
		today := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, time.UTC)
		ytdStart := fmt.Sprintf("%04d-01-01", now.Year())

		for _, p := range programs {
			switch p.ComputedStatus {
			case "OVERDUE":
				summary.OverduePrograms++
				summary.HealthScore -= 18
			case "DUE_SOON":
				summary.DueSoonPrograms++
				summary.HealthScore -= 6
			case "VENDOR_COORDINATING", "IN_SERVICE":
				summary.CoordinatingCount++
			}
		}

		if v.OwnershipType == "RENTED" {
			if v.ContractEndDate != nil && strings.TrimSpace(*v.ContractEndDate) != "" {
				if endDt, pErr := time.Parse("2006-01-02", *v.ContractEndDate); pErr == nil {
					days := int(endDt.Sub(today).Hours() / 24)
					summary.RentalDaysRemaining = &days
					switch {
					case days < 0:
						summary.RentalContractAlert = "EXPIRED"
					case days <= 30:
						summary.RentalContractAlert = "H30"
					case days <= 60:
						summary.RentalContractAlert = "H60"
					default:
						summary.RentalContractAlert = "OK"
					}
				}
			}
			if v.KMQuotaLimit != nil && *v.KMQuotaLimit > 0 {
				pct := int(float64(v.CurrentOdometerKM) / float64(*v.KMQuotaLimit) * 100)
				summary.KMQuotaUsedPct = &pct
			}
		}

		timeline := make([]VehicleMedicalTimelineItem, 0)

		// 1. flt_vehicle_medical_records
		mRows, mErr := tx.Query(ctx, `
			SELECT id, record_type, TO_CHAR(performed_date, 'YYYY-MM-DD'), odometer_km,
			       COALESCE(provider_name, ''), responsibility, covered_by_rental,
			       COALESCE(cost_amount, 0)::double precision, summary, COALESCE(findings, ''),
			       checklist_result_json, COALESCE(replacement_plate, '')
			FROM flt_vehicle_medical_records
			WHERE tenant_id = $1 AND vehicle_id = $2
			ORDER BY performed_date DESC, created_at DESC
			LIMIT 80
		`, meta.TenantID, vehicleID)
		if mErr == nil {
			for mRows.Next() {
				var it VehicleMedicalTimelineItem
				var rawChk []byte
				if scanErr := mRows.Scan(
					&it.ID, &it.EventType, &it.EventDate, &it.OdometerKM,
					&it.ProviderName, &it.Responsibility, &it.CoveredByRental,
					&it.CostAmount, &it.Title, &it.Description,
					&rawChk, &it.ReplacementUnit,
				); scanErr == nil {
					it.Source = "MEDICAL_RECORD"
					it.Status = "COMPLETED"
					if len(rawChk) > 0 {
						_ = json.Unmarshal(rawChk, &it.ChecklistResult)
					}
					if it.EventDate >= ytdStart && !it.CoveredByRental {
						summary.TotalCostYTD += it.CostAmount
					}
					timeline = append(timeline, it)
				}
			}
			mRows.Close()
		}

		// 2. ops_work_orders
		wRows, wErr := tx.Query(ctx, `
			SELECT id, order_type::text, status::text,
			       TO_CHAR(COALESCE(completed_at, created_at), 'YYYY-MM-DD'),
			       odometer_at_service, COALESCE(workshop_name, ''), issue_summary,
			       (COALESCE(parts_cost, 0) + COALESCE(labor_cost, 0))::double precision
			FROM ops_work_orders
			WHERE tenant_id = $1 AND vehicle_id = $2
			ORDER BY created_at DESC
			LIMIT 50
		`, meta.TenantID, vehicleID)
		if wErr == nil {
			for wRows.Next() {
				var it VehicleMedicalTimelineItem
				if scanErr := wRows.Scan(
					&it.ID, &it.EventType, &it.Status, &it.EventDate,
					&it.OdometerKM, &it.ProviderName, &it.Title, &it.CostAmount,
				); scanErr == nil {
					it.Source = "WORK_ORDER"
					if it.Status == "OPEN" || it.Status == "IN_PROGRESS" || it.Status == "WAITING_PARTS" {
						summary.OpenWorkOrders++
						summary.HealthScore -= 8
					}
					if it.EventDate >= ytdStart {
						summary.TotalCostYTD += it.CostAmount
					}
					timeline = append(timeline, it)
				}
			}
			wRows.Close()
		}

		// 3. ops_issues
		iRows, iErr := tx.Query(ctx, `
			SELECT id, issue_number, priority, status, TO_CHAR(created_at, 'YYYY-MM-DD'),
			       title, COALESCE(description, ''), odometer_km
			FROM ops_issues
			WHERE tenant_id = $1 AND vehicle_id = $2
			ORDER BY created_at DESC
			LIMIT 50
		`, meta.TenantID, vehicleID)
		if iErr == nil {
			for iRows.Next() {
				var it VehicleMedicalTimelineItem
				var num, prio string
				if scanErr := iRows.Scan(
					&it.ID, &num, &prio, &it.Status, &it.EventDate,
					&it.Title, &it.Description, &it.OdometerKM,
				); scanErr == nil {
					it.Source = "ISSUE"
					it.EventType = prio
					it.Title = fmt.Sprintf("[%s] %s", num, it.Title)
					if it.Status == "OPEN" || it.Status == "TRIAGED" || it.Status == "IN_WORK_ORDER" {
						summary.OpenIssues++
						if prio == "CRITICAL" || prio == "HIGH" {
							summary.HealthScore -= 12
						} else {
							summary.HealthScore -= 5
						}
					}
					timeline = append(timeline, it)
				}
			}
			iRows.Close()
		}

		// 4. flt_vehicle_documents
		dRows, dErr := tx.Query(ctx, `
			SELECT id, doc_type, COALESCE(doc_number, ''), TO_CHAR(expiry_date, 'YYYY-MM-DD'),
			       COALESCE(cost_amount, 0)::double precision
			FROM flt_vehicle_documents
			WHERE tenant_id = $1 AND vehicle_id = $2
			ORDER BY expiry_date DESC
			LIMIT 30
		`, meta.TenantID, vehicleID)
		if dErr == nil {
			for dRows.Next() {
				var it VehicleMedicalTimelineItem
				var docNo string
				if scanErr := dRows.Scan(&it.ID, &it.EventType, &docNo, &it.EventDate, &it.CostAmount); scanErr == nil {
					it.Source = "DOCUMENT"
					it.Title = fmt.Sprintf("Dokumen %s %s", it.EventType, docNo)
					it.Description = "Jatuh tempo / masa berlaku dokumen legal"
					if docDt, pErr := time.Parse("2006-01-02", it.EventDate); pErr == nil {
						if docDt.Before(today) {
							it.Status = "EXPIRED"
							summary.HealthScore -= 10
						} else if docDt.Sub(today).Hours()/24 <= 30 {
							it.Status = "DUE_SOON"
						} else {
							it.Status = "ACTIVE"
						}
					}
					timeline = append(timeline, it)
				}
			}
			dRows.Close()
		}

		sort.SliceStable(timeline, func(i, j int) bool {
			return timeline[i].EventDate > timeline[j].EventDate
		})
		if summary.HealthScore < 0 {
			summary.HealthScore = 0
		}

		resp = &VehicleMedicalHistoryResponse{
			Vehicle:       *v,
			VendorName:    vendorName,
			HealthSummary: summary,
			Programs:      programs,
			Timeline:      timeline,
		}
		return nil
	})
	return resp, err
}

// ============================================================================
// HTTP Handlers
// ============================================================================

func (h *Handler) GetVehicleMedicalHistory(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus UUID valid")
		return
	}
	res, err := h.svc.GetVehicleMedicalHistory(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Rekam medis kendaraan berhasil diambil", res, nil)
}

func (h *Handler) ListMaintenancePrograms(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	f := ListMaintenanceProgramsFilter{
		OwnershipType:  strings.TrimSpace(q.Get("ownership_type")),
		Responsibility: strings.TrimSpace(q.Get("responsibility")),
		Status:         strings.TrimSpace(q.Get("status")),
	}
	if raw := strings.TrimSpace(q.Get("vehicle_id")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Query vehicle_id harus UUID valid")
			return
		}
		f.VehicleID = &parsed
	}
	items, err := h.svc.ListMaintenancePrograms(r.Context(), f)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Jadwal perawatan rutin berhasil diambil", items, nil)
}

func (h *Handler) CreateMaintenanceProgram(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus UUID valid")
		return
	}
	var req CreateMaintenanceProgramRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid")
		return
	}
	p, err := h.svc.CreateMaintenanceProgram(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Program perawatan rutin berhasil ditambahkan", p, nil)
}

func (h *Handler) ApplyStandardMaintenancePrograms(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus UUID valid")
		return
	}
	items, createdCount, err := h.svc.ApplyStandardMaintenancePrograms(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, fmt.Sprintf("Paket standar diterapkan (%d jadwal baru)", createdCount), items, nil)
}

func (h *Handler) UpdateMaintenanceProgram(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_PROGRAM_ID", "Parameter id program harus UUID valid")
		return
	}
	var req UpdateMaintenanceProgramRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid")
		return
	}
	p, err := h.svc.UpdateMaintenanceProgram(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Jadwal perawatan berhasil diperbarui", p, nil)
}

func (h *Handler) CompleteMaintenanceProgram(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_PROGRAM_ID", "Parameter id program harus UUID valid")
		return
	}
	var req CompleteMaintenanceProgramRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid")
		return
	}
	rec, err := h.svc.CompleteMaintenanceProgram(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Perawatan selesai dicatat ke rekam medis kendaraan", rec, nil)
}

func (h *Handler) CreateVehicleMedicalRecord(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus UUID valid")
		return
	}
	var req CreateVehicleMedicalRecordRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid")
		return
	}
	rec, err := h.svc.CreateMedicalRecord(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Riwayat medis kendaraan berhasil dicatat", rec, nil)
}
