# ==============================================================================
# Pool Station -- Patch Auto-Role (DRIVER/APPROVER), Jadwal Reguler N1 & UI
# Simpan di : D:\Rana Nugraha\Documents\AntiGravity\pool-station\scripts\patch-hris-roles-schedules-ui.ps1
# Target    :
#   1. services\hris-bridge\internal\hris\repository.go (fallback SHIFT/OFF reguler N1)
#   2. apps\api\internal\modules\integration\repository.go (PromoteUserRoleIfDefault)
#   3. apps\api\internal\modules\integration\hris_sync.go (auto-role APPROVER & DRIVER)
#   4. apps\web\src\app\master\employees\page.tsx (total asli, search semua halaman, filter role/SIM, paginasi)
#   5. apps\web\src\app\drivers\schedule\page.tsx (ringkasan supir unik, filter per supir, paginasi)
# Aman      : Backup otomatis ke .patch_backup\hris_roles_ui_<timestamp>
#             lalu verifikasi go build hris-bridge, go build integration, dan npx tsc --noEmit
# ==============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    $root = "D:\Rana Nugraha\Documents\AntiGravity\pool-station"
} else {
    $parent = Split-Path -Parent $scriptDir
    if (Test-Path (Join-Path $parent "apps\api") -PathType Container) {
        $root = $parent
    } else {
        $root = "D:\Rana Nugraha\Documents\AntiGravity\pool-station"
    }
}

$hrisDir   = Join-Path $root "services\hris-bridge"
$apiDir    = Join-Path $root "apps\api"
$webDir    = Join-Path $root "apps\web"
$stamp     = Get-Date -Format "yyyyMMdd_HHmmss"
$backupDir = Join-Path $root ".patch_backup\hris_roles_ui_$stamp"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

foreach ($d in @($hrisDir, $apiDir, $webDir)) {
    if (-not (Test-Path $d -PathType Container)) {
        throw "Folder tidak ditemukan: $d"
    }
}

function Backup-RelFile {
    param([Parameter(Mandatory = $true)][string]$RelPath)
    $fullPath = Join-Path $root $RelPath
    if (Test-Path $fullPath -PathType Leaf) {
        $bakPath   = Join-Path $backupDir $RelPath
        $bakParent = Split-Path -Parent $bakPath
        if (-not (Test-Path $bakParent -PathType Container)) {
            New-Item -ItemType Directory -Force -Path $bakParent | Out-Null
        }
        Copy-Item -Path $fullPath -Destination $bakPath -Force
    }
}

function Write-PatchedFile {
    param(
        [Parameter(Mandatory = $true)][string]$RelPath,
        [Parameter(Mandatory = $true)][string]$Content
    )
    $fullPath = Join-Path $root $RelPath
    $parent   = Split-Path -Parent $fullPath
    if (-not (Test-Path $parent -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }
    $action = "CREATED"
    if (Test-Path $fullPath -PathType Leaf) {
        Backup-RelFile -RelPath $RelPath
        $action = "UPDATED"
    }
    $normalized = $Content.Replace("`r`n", "`n").TrimStart("`n").TrimEnd() + "`n"
    [System.IO.File]::WriteAllText($fullPath, $normalized, $utf8NoBom)
    Write-Host "[$action] $RelPath" -ForegroundColor Green
}

Write-Host ""
Write-Host "=== Pool Station Patch: Auto-Role, Jadwal N1 & Paginasi UI ===" -ForegroundColor Cyan
Write-Host "Root   : $root"
Write-Host "Backup : $backupDir"
Write-Host ""

# ------------------------------------------------------------------------------
# 1. services/hris-bridge/internal/hris/repository.go (Fallback SHIFT/OFF N1)
# ------------------------------------------------------------------------------
Write-PatchedFile -RelPath "services\hris-bridge\internal\hris\repository.go" -Content @'
package hris

import (
	"context"
	"database/sql"
	"fmt"
	"strings"
	"time"

	"github.com/lib/pq"
)

var wibZone = time.FixedZone("WIB", 7*3600)

type Repository struct {
	db                  *sql.DB
	includeGMAsDirector bool
	leaveApprovedCodes  []string
	permitApprovedCodes []string
}

func NewRepository(db *sql.DB, includeGMAsDirector bool, leaveApprovedCodes, permitApprovedCodes []string) *Repository {
	return &Repository{
		db:                  db,
		includeGMAsDirector: includeGMAsDirector,
		leaveApprovedCodes:  leaveApprovedCodes,
		permitApprovedCodes: permitApprovedCodes,
	}
}

func (r *Repository) Ping(ctx context.Context) error {
	return r.db.PingContext(ctx)
}

func (r *Repository) beginReadOnly(ctx context.Context) (*sql.Tx, error) {
	return r.db.BeginTx(ctx, &sql.TxOptions{ReadOnly: true})
}

func (r *Repository) ListEmployees(ctx context.Context, f EmployeeFilter) ([]Employee, bool, error) {
	tx, err := r.beginReadOnly(ctx)
	if err != nil {
		return nil, false, err
	}
	defer tx.Rollback()

	directorCond := "emp_jabatan IN (5, 6)"
	if r.includeGMAsDirector {
		directorCond = "emp_jabatan IN (4, 5, 6)"
	}

	args := make([]any, 0, 6)
	where := []string{"1=1"}
	nextArg := func(v any) string {
		args = append(args, v)
		return fmt.Sprintf("$%d", len(args))
	}

	if f.EnID != nil {
		where = append(where, "emp_en_id = "+nextArg(*f.EnID))
	}
	if f.UpdatedSince != nil {
		where = append(where, "updated_at >= "+nextArg(f.UpdatedSince.In(wibZone).Format("2006-01-02 15:04:05")))
	}
	switch strings.ToLower(strings.TrimSpace(f.RoleType)) {
	case "":
	case "director":
		where = append(where, directorCond)
	case "director_only":
		where = append(where, "emp_jabatan IN (5, 6)")
	case "gm":
		where = append(where, "emp_jabatan = 4")
	case "manager":
		where = append(where, "emp_jabatan = 3")
	case "approver":
		where = append(where, "emp_jabatan IN (2, 3, 4, 5, 6)")
	default:
		return nil, false, fmt.Errorf("role_type tidak dikenali: %s", f.RoleType)
	}
	if s := strings.TrimSpace(f.Search); s != "" {
		p := nextArg("%" + s + "%")
		where = append(where, fmt.Sprintf("(full_name ILIKE %s OR employee_id ILIKE %s OR COALESCE(job_title, '') ILIKE %s)", p, p, p))
	}

	limitPlaceholder := nextArg(f.Limit + 1)
	offsetPlaceholder := nextArg(f.Offset)

	query := fmt.Sprintf(`
WITH raw_emp AS (
    SELECT
        e.emp_id,
        e.emp_oid::text AS emp_oid,
        COALESCE(NULLIF(TRIM(e.emp_nik_new), ''), NULLIF(TRIM(e.emp_nik_old), ''), e.emp_id::text) AS employee_id,
        TRIM(REGEXP_REPLACE(
            COALESCE(e.emp_fname, '') || ' ' ||
            COALESCE(e.emp_mname, '') || ' ' ||
            COALESCE(e.emp_lname, ''),
            '\s+', ' ', 'g'
        )) AS full_name,
        COALESCE(NULLIF(NULLIF(TRIM(e.emp_email), ''), '-'), NULLIF(NULLIF(TRIM(e.emp_email_alt), ''), '-')) AS raw_email,
        REGEXP_REPLACE(
            COALESCE(NULLIF(TRIM(e.emp_hp_wa), ''), NULLIF(TRIM(e.emp_hp), ''), ''),
            '[^0-9]', '', 'g'
        ) AS raw_phone_digits,
        e.emp_en_id,
        en.en_code,
        TRIM(en.en_desc) AS entity_name,
        e.emp_area_id,
        NULLIF(NULLIF(TRIM(e.emp_direktorat), ''), '-') AS emp_direktorat,
        NULLIF(NULLIF(TRIM(e.emp_divisi), ''), '-') AS emp_divisi,
        NULLIF(NULLIF(TRIM(e.emp_departemen), ''), '-') AS emp_departemen,
        TRIM(e.emp_posisi) AS job_title,
        e.emp_jabatan,
        j.hrjbt_name,
        j.hrjbt_rank,
        e.emp_pangkat_id,
        pk.pangkat_name,
        e.emp_hirarki,
        e.emp_work_group,
        e.emp_id_finger,
        e.emp_hrstatus_id,
        e.emp_tgl_masuk,
        e.emp_tgl_keluar,
        COALESCE(e.emp_upd_date, e.emp_add_date) AS updated_at
    FROM public.emp_mstr e
    LEFT JOIN public.en_mstr en ON en.en_id = e.emp_en_id
    LEFT JOIN hris.hrjabatan_mstr j ON j.hrjbt_id = e.emp_jabatan
    LEFT JOIN hris.pangkat_mstr pk ON pk.pangkat_id = e.emp_pangkat_id
    WHERE e.emp_active = 'Y'
      AND (e.emp_tgl_keluar IS NULL OR e.emp_tgl_keluar > CURRENT_DATE)
),
normalized AS (
    SELECT
        r.*,
        CASE
            WHEN r.raw_email IS NOT NULL
             AND r.raw_email ~ '^[A-Za-z0-9._%%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'
                THEN LOWER(r.raw_email)
            ELSE NULL
        END AS valid_email,
        CASE
            WHEN r.raw_phone_digits = '' THEN NULL
            WHEN r.raw_phone_digits LIKE '0%%' THEN '62' || SUBSTRING(r.raw_phone_digits FROM 2)
            ELSE r.raw_phone_digits
        END AS clean_phone
    FROM raw_emp r
),
counted AS (
    SELECT
        n.*,
        CASE
            WHEN n.valid_email IS NOT NULL THEN COUNT(*) OVER (PARTITION BY n.valid_email)
            ELSE 0
        END AS email_dup_cnt,
        CASE
            WHEN n.clean_phone IS NOT NULL THEN COUNT(*) OVER (PARTITION BY n.clean_phone)
            ELSE 0
        END AS phone_dup_cnt
    FROM normalized n
),
final_emp AS (
    SELECT
        emp_id,
        emp_oid,
        employee_id,
        full_name,
        CASE
            WHEN valid_email IS NOT NULL AND email_dup_cnt = 1 THEN valid_email
            ELSE 'emp-' || emp_id::text || '@hris.local'
        END AS email,
        raw_email AS email_raw,
        NOT (valid_email IS NOT NULL AND email_dup_cnt = 1) AS email_is_fallback,
        (email_dup_cnt > 1) AS email_is_duplicate,
        clean_phone AS phone,
        (phone_dup_cnt > 1) AS phone_is_duplicate,
        emp_en_id,
        en_code,
        entity_name,
        emp_area_id,
        emp_direktorat,
        emp_divisi,
        emp_departemen,
        job_title,
        emp_jabatan,
        hrjbt_name,
        hrjbt_rank,
        CASE
            WHEN emp_jabatan = 6 THEN 'PRESIDENT_DIRECTOR'
            WHEN emp_jabatan = 5 THEN 'DIRECTOR'
            WHEN emp_jabatan = 4 THEN 'GENERAL_MANAGER'
            WHEN emp_jabatan = 3 THEN 'MANAGER'
            WHEN emp_jabatan = 2 THEN 'SUPERVISOR'
            WHEN emp_jabatan = 1 THEN 'STAFF'
            WHEN emp_jabatan = 9 THEN 'HELPER'
            ELSE 'OTHER'
        END AS role_level,
        (%s) AS is_director,
        (emp_jabatan IN (2, 3, 4, 5, 6)) AS is_approver_candidate,
        emp_pangkat_id,
        pangkat_name,
        emp_hirarki,
        (emp_hirarki IS NULL) AS missing_hierarchy,
        emp_work_group,
        emp_id_finger,
        emp_hrstatus_id,
        'ACTIVE'::text AS normalized_status,
        emp_tgl_masuk,
        emp_tgl_keluar,
        updated_at
    FROM counted
)
SELECT
    emp_id, emp_oid, employee_id, full_name,
    email, email_raw, email_is_fallback, email_is_duplicate,
    phone, phone_is_duplicate,
    emp_en_id, en_code, entity_name, emp_area_id,
    emp_direktorat, emp_divisi, emp_departemen,
    job_title, emp_jabatan, hrjbt_name, hrjbt_rank,
    role_level, is_director, is_approver_candidate,
    emp_pangkat_id, pangkat_name,
    emp_hirarki, missing_hierarchy,
    emp_work_group, emp_id_finger, emp_hrstatus_id,
    normalized_status, emp_tgl_masuk, emp_tgl_keluar, updated_at
FROM final_emp
WHERE %s
ORDER BY emp_id
LIMIT %s OFFSET %s`, directorCond, strings.Join(where, " AND "), limitPlaceholder, offsetPlaceholder)

	rows, err := tx.QueryContext(ctx, query, args...)
	if err != nil {
		return nil, false, err
	}
	defer rows.Close()

	items := make([]Employee, 0)
	for rows.Next() {
		var (
			it                                                       Employee
			emailRaw, phone, enCode, entityName                      sql.NullString
			direktorat, divisi, departemen, jobTitle                 sql.NullString
			jabatanName, pangkatName, workGroup                      sql.NullString
			enID, areaID, jabatanID, hirarkiID, fingerID, hrStatusID sql.NullInt64
			jabatanRank, pangkatID                                   sql.NullFloat64
			tglMasuk, tglKeluar, updatedAt                           sql.NullTime
		)
		if err := rows.Scan(
			&it.EmpID, &it.EmpOID, &it.EmployeeID, &it.FullName,
			&it.Email, &emailRaw, &it.EmailIsFallback, &it.EmailIsDuplicate,
			&phone, &it.PhoneIsDuplicate,
			&enID, &enCode, &entityName, &areaID,
			&direktorat, &divisi, &departemen,
			&jobTitle, &jabatanID, &jabatanName, &jabatanRank,
			&it.RoleLevel, &it.IsDirector, &it.IsApproverCandidate,
			&pangkatID, &pangkatName,
			&hirarkiID, &it.MissingHierarchy,
			&workGroup, &fingerID, &hrStatusID,
			&it.NormalizedStatus, &tglMasuk, &tglKeluar, &updatedAt,
		); err != nil {
			return nil, false, err
		}
		it.EmailRaw = nullStr(emailRaw)
		it.Phone = nullStr(phone)
		it.EmpEnID = nullInt(enID)
		it.EnCode = nullStr(enCode)
		it.EntityName = nullStr(entityName)
		it.EmpAreaID = nullInt(areaID)
		it.EmpDirektorat = nullStr(direktorat)
		it.EmpDivisi = nullStr(divisi)
		it.EmpDepartemen = nullStr(departemen)
		it.JobTitle = nullStr(jobTitle)
		it.EmpJabatan = nullInt(jabatanID)
		it.JabatanName = nullStr(jabatanName)
		it.JabatanRank = nullFloat(jabatanRank)
		it.EmpPangkatID = nullFloat(pangkatID)
		it.PangkatName = nullStr(pangkatName)
		it.EmpHirarki = nullInt(hirarkiID)
		it.EmpWorkGroup = nullStr(workGroup)
		it.EmpIDFinger = nullInt(fingerID)
		it.EmpHRStatusID = nullInt(hrStatusID)
		it.EmpTglMasuk = nullDate(tglMasuk)
		it.EmpTglKeluar = nullDate(tglKeluar)
		it.UpdatedAt = nullTimestampWIB(updatedAt)
		items = append(items, it)
	}
	if err := rows.Err(); err != nil {
		return nil, false, err
	}

	hasMore := false
	if len(items) > f.Limit {
		hasMore = true
		items = items[:f.Limit]
	}
	return items, hasMore, tx.Commit()
}

func (r *Repository) ListDrivers(ctx context.Context, f DriverFilter) ([]Driver, error) {
	tx, err := r.beginReadOnly(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	args := make([]any, 0, 3)
	where := []string{"1=1"}
	nextArg := func(v any) string {
		args = append(args, v)
		return fmt.Sprintf("$%d", len(args))
	}

	if f.EnID != nil {
		where = append(where, "emp_en_id = "+nextArg(*f.EnID))
	}
	if f.EmpID != nil {
		where = append(where, "emp_id = "+nextArg(*f.EmpID))
	}
	if f.UpdatedSince != nil {
		where = append(where, "updated_at >= "+nextArg(f.UpdatedSince.In(wibZone).Format("2006-01-02 15:04:05")))
	}

	query := fmt.Sprintf(`
WITH raw_drv AS (
    SELECT
        e.emp_id,
        COALESCE(NULLIF(TRIM(e.emp_nik_new), ''), NULLIF(TRIM(e.emp_nik_old), ''), e.emp_id::text) AS employee_id,
        TRIM(REGEXP_REPLACE(
            COALESCE(e.emp_fname, '') || ' ' ||
            COALESCE(e.emp_mname, '') || ' ' ||
            COALESCE(e.emp_lname, ''),
            '\s+', ' ', 'g'
        )) AS full_name,
        REGEXP_REPLACE(
            COALESCE(NULLIF(TRIM(e.emp_hp_wa), ''), NULLIF(TRIM(e.emp_hp), ''), ''),
            '[^0-9]', '', 'g'
        ) AS raw_phone_digits,
        e.emp_en_id,
        en.en_code,
        TRIM(en.en_desc) AS entity_name,
        e.emp_area_id,
        NULLIF(NULLIF(TRIM(e.emp_direktorat), ''), '-') AS emp_direktorat,
        NULLIF(NULLIF(TRIM(e.emp_divisi), ''), '-') AS emp_divisi,
        NULLIF(NULLIF(TRIM(e.emp_departemen), ''), '-') AS emp_departemen,
        TRIM(e.emp_posisi) AS posisi_emp_mstr,
        TRIM(p.hrpos_posisi) AS posisi_hr_posisi,
        e.emp_hirarki,
        e.emp_work_group,
        e.emp_id_finger,
        e.emp_active,
        TRUE AS is_available,
        COALESCE(e.emp_upd_date, e.emp_add_date) AS updated_at
    FROM public.emp_mstr e
    LEFT JOIN public.en_mstr en ON en.en_id = e.emp_en_id
    LEFT JOIN (
        SELECT DISTINCT ON (hp.hrpos_emp_id)
            hp.hrpos_emp_id,
            hp.hrpos_posisi
        FROM hris.hr_posisi hp
        WHERE hp.hrpos_end IS NULL OR hp.hrpos_end >= CURRENT_DATE
        ORDER BY
            hp.hrpos_emp_id,
            (CASE WHEN hp.hrpos_posisi ~* '(driver|supir|sopir)' THEN 0 ELSE 1 END) ASC,
            hp.hrpos_start DESC NULLS LAST,
            hp.hrpos_seq DESC NULLS LAST
    ) p ON p.hrpos_emp_id = e.emp_id
    WHERE e.emp_active = 'Y'
      AND (e.emp_tgl_keluar IS NULL OR e.emp_tgl_keluar > CURRENT_DATE)
      AND (
            COALESCE(e.emp_posisi, '') ~* '(driver|supir|sopir)'
            OR COALESCE(p.hrpos_posisi, '') ~* '(driver|supir|sopir)'
            OR EXISTS (
                SELECT 1
                FROM hris.hr_posisi hpx
                WHERE hpx.hrpos_emp_id = e.emp_id
                  AND (hpx.hrpos_end IS NULL OR hpx.hrpos_end >= CURRENT_DATE)
                  AND hpx.hrpos_posisi ~* '(driver|supir|sopir)'
            )
          )
)
SELECT
    emp_id,
    employee_id,
    full_name,
    CASE
        WHEN raw_phone_digits = '' THEN NULL
        WHEN raw_phone_digits LIKE '0%%' THEN '62' || SUBSTRING(raw_phone_digits FROM 2)
        ELSE raw_phone_digits
    END AS phone,
    emp_en_id, en_code, entity_name, emp_area_id,
    emp_direktorat, emp_divisi, emp_departemen,
    posisi_emp_mstr, posisi_hr_posisi,
    emp_hirarki, emp_work_group, emp_id_finger,
    emp_active, is_available, updated_at
FROM raw_drv
WHERE %s
ORDER BY emp_en_id, emp_id`, strings.Join(where, " AND "))

	rows, err := tx.QueryContext(ctx, query, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := make([]Driver, 0)
	for rows.Next() {
		var (
			it                                Driver
			phone, enCode, entityName         sql.NullString
			direktorat, divisi, departemen    sql.NullString
			posisiEmp, posisiHR, workGroup    sql.NullString
			enID, areaID, hirarkiID, fingerID sql.NullInt64
			updatedAt                         sql.NullTime
		)
		if err := rows.Scan(
			&it.EmpID, &it.EmployeeID, &it.FullName, &phone,
			&enID, &enCode, &entityName, &areaID,
			&direktorat, &divisi, &departemen,
			&posisiEmp, &posisiHR,
			&hirarkiID, &workGroup, &fingerID,
			&it.EmpActive, &it.IsAvailable, &updatedAt,
		); err != nil {
			return nil, err
		}
		it.Phone = nullStr(phone)
		it.EmpEnID = nullInt(enID)
		it.EnCode = nullStr(enCode)
		it.EntityName = nullStr(entityName)
		it.EmpAreaID = nullInt(areaID)
		it.EmpDirektorat = nullStr(direktorat)
		it.EmpDivisi = nullStr(divisi)
		it.EmpDepartemen = nullStr(departemen)
		it.PosisiEmpMstr = nullStr(posisiEmp)
		it.PosisiHRPosisi = nullStr(posisiHR)
		it.EmpHirarki = nullInt(hirarkiID)
		it.EmpWorkGroup = nullStr(workGroup)
		it.EmpIDFinger = nullInt(fingerID)
		it.UpdatedAt = nullTimestampWIB(updatedAt)
		items = append(items, it)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, tx.Commit()
}

func (r *Repository) ListDriverAttendance(ctx context.Context, f AttendanceFilter) ([]AttendanceItem, error) {
	tx, err := r.beginReadOnly(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	args := []any{f.From, f.To}
	nextArg := func(v any) string {
		args = append(args, v)
		return fmt.Sprintf("$%d", len(args))
	}

	empCond := ""
	if f.EmpID != nil {
		empCond = "AND e.emp_id = " + nextArg(*f.EmpID)
	}
	leaveStatusCond := ""
	if len(r.leaveApprovedCodes) > 0 {
		leaveStatusCond = "AND UPPER(TRIM(COALESCE(pc.pengc_status, ''))) = ANY(" + nextArg(pq.Array(r.leaveApprovedCodes)) + ")"
	}
	permitStatusCond := ""
	if len(r.permitApprovedCodes) > 0 {
		permitStatusCond = "AND UPPER(TRIM(COALESCE(pi.peng_ijin_status, ''))) = ANY(" + nextArg(pq.Array(r.permitApprovedCodes)) + ")"
	}

	query := fmt.Sprintf(`
WITH driver_ids AS (
    SELECT e.emp_id, e.emp_work_group
    FROM public.emp_mstr e
    WHERE e.emp_active = 'Y'
      AND (e.emp_tgl_keluar IS NULL OR e.emp_tgl_keluar > CURRENT_DATE)
      %s
      AND (
            COALESCE(e.emp_posisi, '') ~* '(driver|supir|sopir)'
            OR EXISTS (
                SELECT 1
                FROM hris.hr_posisi hpx
                WHERE hpx.hrpos_emp_id = e.emp_id
                  AND (hpx.hrpos_end IS NULL OR hpx.hrpos_end >= CURRENT_DATE)
                  AND hpx.hrpos_posisi ~* '(driver|supir|sopir)'
            )
          )
),
office_hours AS (
    SELECT DISTINCT ON (day_code)
        day_code,
        hour_in,
        hour_leave
    FROM hris.hr_office_hours_default
    WHERE day_code IS NOT NULL
    ORDER BY day_code
)
-- 1. Jadwal shift eksplisit (hrshift_jadwal, mis. supir P3 & K1)
SELECT
    'SHIFT_PLAN'::text AS source_type,
    'SHF:' || j.jdwl_id::text AS hris_ref_id,
    j.jdwl_emp_id::bigint AS emp_id,
    j.jdwl_tanggal AS work_date,
    j.jdwl_tanggal AS end_date,
    COALESCE(sc.shift_code, j.jdwl_shift_code)::text AS raw_status_code,
    COALESCE(sc.shift_name, j.jdwl_shift_code)::text AS raw_status_desc,
    j.jdwl_shift_code::text AS shift_code,
    sc.shift_libur::text AS shift_is_holiday_raw,
    (hd.hr_day_date IS NOT NULL) AS is_public_holiday,
    CASE
        WHEN sc.shift_masuk IS NOT NULL THEN (j.jdwl_tanggal + sc.shift_masuk)
        ELSE NULL
    END::timestamp AS time_in,
    CASE
        WHEN sc.shift_pulang IS NOT NULL AND sc.shift_masuk IS NOT NULL AND sc.shift_pulang < sc.shift_masuk
            THEN ((j.jdwl_tanggal + 1) + sc.shift_pulang)
        WHEN sc.shift_pulang IS NOT NULL
            THEN (j.jdwl_tanggal + sc.shift_pulang)
        ELSE NULL
    END::timestamp AS time_out,
    'PLAN'::text AS approval_status,
    COALESCE(j.jdwl_ket, hd.hr_day_remark)::text AS notes
FROM hris.hrshift_jadwal j
JOIN driver_ids d ON d.emp_id = j.jdwl_emp_id
LEFT JOIN hris.shift_code_mstr sc ON sc.shift_code = j.jdwl_shift_code
LEFT JOIN hris.hr_day_holiday hd ON hd.hr_day_date = j.jdwl_tanggal
WHERE j.jdwl_tanggal BETWEEN $1::date AND $2::date

UNION ALL

-- 1B. Fallback jadwal jam kerja reguler (supir N1 / non-shift yang belum punya baris di hrshift_jadwal)
SELECT
    'SHIFT_PLAN'::text AS source_type,
    'REG:' || d.emp_id::text || ':' || to_char(gs.dt::date, 'YYYYMMDD') AS hris_ref_id,
    d.emp_id::bigint AS emp_id,
    gs.dt::date AS work_date,
    gs.dt::date AS end_date,
    CASE
        WHEN hd.hr_day_date IS NOT NULL THEN 'OFF'
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 6 AND UPPER(COALESCE(wg.libur_sabtu, 'Y')) = 'Y' THEN 'OFF'
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 7 AND UPPER(COALESCE(wg.libur_minggu, 'Y')) = 'Y' THEN 'OFF'
        ELSE COALESCE(d.emp_work_group, 'N1')
    END::text AS raw_status_code,
    CASE
        WHEN hd.hr_day_date IS NOT NULL THEN COALESCE(hd.hr_day_remark, 'Hari Libur Nasional')
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 6 AND UPPER(COALESCE(wg.libur_sabtu, 'Y')) = 'Y' THEN 'Libur Akhir Pekan (Sabtu)'
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 7 AND UPPER(COALESCE(wg.libur_minggu, 'Y')) = 'Y' THEN 'Libur Akhir Pekan (Minggu)'
        ELSE 'Jam Kerja Reguler (' || COALESCE(d.emp_work_group, 'N1') || ')'
    END::text AS raw_status_desc,
    COALESCE(d.emp_work_group, 'N1')::text AS shift_code,
    CASE
        WHEN hd.hr_day_date IS NOT NULL THEN 'Y'
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 6 AND UPPER(COALESCE(wg.libur_sabtu, 'Y')) = 'Y' THEN 'Y'
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 7 AND UPPER(COALESCE(wg.libur_minggu, 'Y')) = 'Y' THEN 'Y'
        ELSE 'N'
    END::text AS shift_is_holiday_raw,
    (hd.hr_day_date IS NOT NULL) AS is_public_holiday,
    CASE
        WHEN hd.hr_day_date IS NOT NULL THEN NULL
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 6 AND UPPER(COALESCE(wg.libur_sabtu, 'Y')) = 'Y' THEN NULL
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 7 AND UPPER(COALESCE(wg.libur_minggu, 'Y')) = 'Y' THEN NULL
        ELSE (gs.dt::date + COALESCE(ohd.hour_in, TIME '08:00:00'))
    END::timestamp AS time_in,
    CASE
        WHEN hd.hr_day_date IS NOT NULL THEN NULL
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 6 AND UPPER(COALESCE(wg.libur_sabtu, 'Y')) = 'Y' THEN NULL
        WHEN EXTRACT(ISODOW FROM gs.dt::date) = 7 AND UPPER(COALESCE(wg.libur_minggu, 'Y')) = 'Y' THEN NULL
        ELSE (gs.dt::date + COALESCE(ohd.hour_leave, TIME '17:00:00'))
    END::timestamp AS time_out,
    'PLAN'::text AS approval_status,
    COALESCE(hd.hr_day_remark, wg.wg_desc, 'Jadwal Reguler Kantor')::text AS notes
FROM driver_ids d
CROSS JOIN generate_series($1::date, $2::date, interval '1 day') AS gs(dt)
LEFT JOIN hris.hr_work_group wg ON wg.wg_id = d.emp_work_group
LEFT JOIN hris.hr_day_holiday hd ON hd.hr_day_date = gs.dt::date
LEFT JOIN office_hours ohd ON ohd.day_code = EXTRACT(ISODOW FROM gs.dt::date)::int
WHERE NOT EXISTS (
    SELECT 1
    FROM hris.hrshift_jadwal j2
    WHERE j2.jdwl_emp_id = d.emp_id
      AND j2.jdwl_tanggal = gs.dt::date
)

UNION ALL

-- 2. Realisasi absensi harian
SELECT
    'ATTENDANCE'::text,
    'ABS:' || a.hrabs_oid::text,
    a.hrabs_emp_id::bigint,
    a.hrabs_tanggal,
    a.hrabs_tanggal,
    COALESCE(NULLIF(TRIM(a.hrabs_ket_tidak_masuk), ''), NULLIF(TRIM(a.hrabs_status_sakit), ''), NULLIF(TRIM(a.hrabs_status), ''))::text,
    COALESCE(k.ket_desc, sk.hrskt_ket, a.hrabs_status)::text,
    a.hrabs_kode_shift::text,
    NULL::text,
    FALSE,
    COALESCE(a.hrabs_nmasuk, a.hrabs_dinas_keluar)::timestamp,
    COALESCE(a.hrabs_nkeluar, a.hrabs_lpulang, a.hrabs_dinas_masuk)::timestamp,
    a.hrabs_apprv_lembur::text,
    a.hrabs_ket_alasan::text
FROM hris.hrabs_mstr a
JOIN driver_ids d ON d.emp_id = a.hrabs_emp_id
LEFT JOIN hris.hr_ket_tdk_msk k ON k.ket_id = a.hrabs_ket_tidak_masuk
LEFT JOIN hris.hr_status_sakit sk ON sk.hrskt_code = a.hrabs_status_sakit
WHERE a.hrabs_tanggal BETWEEN $1::date AND $2::date

UNION ALL

-- 3. Pengajuan cuti
SELECT
    'LEAVE_REQ'::text,
    'CUTI:' || pc.id::text,
    pc.pengc_emp_id::bigint,
    pc.pengc_tanggal,
    COALESCE(pc.pengc_tanggal_to, pc.pengc_tanggal + (GREATEST(COALESCE(pc.lama_cuti, 1), 1) - 1)),
    COALESCE(NULLIF(TRIM(pc.jenis_cuti), ''), NULLIF(TRIM(pc.type), ''))::text,
    pt.type_desc::text,
    NULL::text,
    NULL::text,
    FALSE,
    CASE WHEN pc.jam_keluar IS NOT NULL THEN (pc.pengc_tanggal + pc.jam_keluar) ELSE NULL END::timestamp,
    CASE WHEN pc.jam_masuk IS NOT NULL THEN (pc.pengc_tanggal + pc.jam_masuk) ELSE NULL END::timestamp,
    TRIM(pc.pengc_status)::text,
    pc.pengc_keterangan::text
FROM hris.pengajuan_cuti pc
JOIN driver_ids d ON d.emp_id = pc.pengc_emp_id
LEFT JOIN hris.pengajuan_type pt ON pt.type_code = pc.type
WHERE pc.pengc_tanggal <= $2::date
  AND COALESCE(pc.pengc_tanggal_to, pc.pengc_tanggal + (GREATEST(COALESCE(pc.lama_cuti, 1), 1) - 1)) >= $1::date
  %s

UNION ALL

-- 4. Pengajuan izin harian
SELECT
    'PERMIT_REQ'::text,
    'IJIN:' || pi.id::text,
    pi.peng_emp_id::bigint,
    pi.peng_ijin_tanggal,
    pi.peng_ijin_tanggal,
    'IJIN'::text,
    'Pengajuan Ijin'::text,
    NULL::text,
    NULL::text,
    FALSE,
    NULL::timestamp,
    NULL::timestamp,
    TRIM(pi.peng_ijin_status)::text,
    pi.peng_ijin_keterangan::text
FROM hris.pengajuan_ijin pi
JOIN driver_ids d ON d.emp_id = pi.peng_emp_id
WHERE pi.peng_ijin_tanggal BETWEEN $1::date AND $2::date
  %s

UNION ALL

-- 5. Pengajuan WFH
SELECT
    'WFH_REQ'::text,
    'WFH:' || w.id::text,
    w.wfh_emp_id::bigint,
    w.wfh_tanggal_from,
    COALESCE(w.wfh_tanggal_to, w.wfh_tanggal_from),
    'WFH'::text,
    'Work From Home'::text,
    NULL::text,
    NULL::text,
    FALSE,
    NULL::timestamp,
    NULL::timestamp,
    NULL::text,
    NULL::text
FROM hris.peng_wfh_mstr w
JOIN driver_ids d ON d.emp_id = w.wfh_emp_id
WHERE w.wfh_tanggal_from <= $2::date
  AND COALESCE(w.wfh_tanggal_to, w.wfh_tanggal_from) >= $1::date

ORDER BY emp_id, work_date, source_type`, empCond, leaveStatusCond, permitStatusCond)

	rows, err := tx.QueryContext(ctx, query, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := make([]AttendanceItem, 0)
	for rows.Next() {
		var (
			it                                                      AttendanceItem
			workDate, endDate                                       sql.NullTime
			timeIn, timeOut                                         sql.NullTime
			rawCode, rawDesc, shiftCode, shiftHoliday, apprv, notes sql.NullString
		)
		if err := rows.Scan(
			&it.SourceType, &it.HRISRefID, &it.EmpID,
			&workDate, &endDate,
			&rawCode, &rawDesc, &shiftCode, &shiftHoliday, &it.IsPublicHoliday,
			&timeIn, &timeOut, &apprv, &notes,
		); err != nil {
			return nil, err
		}
		if wd := nullDate(workDate); wd != nil {
			it.WorkDate = *wd
		}
		if ed := nullDate(endDate); ed != nil {
			it.EndDate = *ed
		}
		it.RawStatusCode = nullStr(rawCode)
		it.RawStatusDesc = nullStr(rawDesc)
		it.ShiftCode = nullStr(shiftCode)
		it.ShiftIsHolidayRaw = nullStr(shiftHoliday)
		it.TimeIn = nullTimestampWIB(timeIn)
		it.TimeOut = nullTimestampWIB(timeOut)
		it.ApprovalStatus = nullStr(apprv)
		it.Notes = nullStr(notes)
		items = append(items, it)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, tx.Commit()
}

func (r *Repository) ListApprovalHierarchy(ctx context.Context, f HierarchyFilter) ([]HierarchyItem, error) {
	tx, err := r.beginReadOnly(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	args := make([]any, 0, 2)
	where := []string{"1=1"}
	nextArg := func(v any) string {
		args = append(args, v)
		return fmt.Sprintf("$%d", len(args))
	}

	if f.EnID != nil {
		where = append(where, "s.emp_en_id = "+nextArg(*f.EnID))
	}
	if f.EmpID != nil {
		where = append(where, "s.emp_id = "+nextArg(*f.EmpID))
	}

	query := fmt.Sprintf(`
WITH RECURSIVE active_emp AS (
    SELECT
        e.emp_id,
        COALESCE(NULLIF(TRIM(e.emp_nik_new), ''), NULLIF(TRIM(e.emp_nik_old), ''), e.emp_id::text) AS employee_id,
        TRIM(REGEXP_REPLACE(
            COALESCE(e.emp_fname, '') || ' ' ||
            COALESCE(e.emp_mname, '') || ' ' ||
            COALESCE(e.emp_lname, ''),
            '\s+', ' ', 'g'
        )) AS full_name,
        e.emp_en_id,
        e.emp_hirarki,
        e.emp_jabatan,
        TRIM(e.emp_posisi) AS emp_posisi,
        CASE e.emp_jabatan
            WHEN 6 THEN 1
            WHEN 5 THEN 2
            WHEN 4 THEN 3
            WHEN 3 THEN 4
            WHEN 2 THEN 5
            WHEN 1 THEN 6
            WHEN 9 THEN 7
            ELSE 99
        END AS authority_order
    FROM public.emp_mstr e
    WHERE e.emp_active = 'Y'
      AND (e.emp_tgl_keluar IS NULL OR e.emp_tgl_keluar > CURRENT_DATE)
),
chain AS (
    SELECT
        e.emp_id AS subject_emp_id,
        h.id AS node_id,
        h.parent AS parent_node_id,
        h.description AS node_name,
        0 AS depth,
        ARRAY[h.id] AS visited_nodes
    FROM active_emp e
    JOIN hris.hrhirarki h ON h.id = e.emp_hirarki

    UNION ALL

    SELECT
        c.subject_emp_id,
        p.id,
        p.parent,
        p.description,
        c.depth + 1,
        c.visited_nodes || p.id
    FROM chain c
    JOIN hris.hrhirarki p ON p.id = c.parent_node_id
    WHERE c.parent_node_id IS NOT NULL
      AND c.parent_node_id <> c.node_id
      AND NOT (p.id = ANY(c.visited_nodes))
      AND c.depth < 10
),
occupied_ancestors AS (
    SELECT
        c.subject_emp_id,
        c.depth,
        c.node_name AS approver_node_name,
        a.emp_id AS approver_emp_id,
        a.employee_id AS approver_employee_id,
        a.full_name AS approver_name,
        a.emp_en_id AS approver_en_id,
        a.emp_posisi AS approver_posisi,
        a.emp_jabatan AS approver_jabatan,
        a.authority_order
    FROM chain c
    JOIN active_emp a
      ON a.emp_hirarki = c.node_id
     AND a.emp_id <> c.subject_emp_id
    WHERE c.depth > 0
      AND COALESCE(a.emp_jabatan, 0) <> 9
)
SELECT DISTINCT ON (s.emp_id)
    s.emp_id,
    s.employee_id,
    s.full_name,
    s.emp_en_id,
    s.emp_hirarki,
    s.emp_posisi,
    (s.emp_hirarki IS NULL) AS missing_hierarchy,
    oa.approver_emp_id AS supervisor_emp_id,
    oa.approver_employee_id AS supervisor_employee_id,
    oa.approver_name AS supervisor_name,
    oa.approver_en_id AS supervisor_en_id,
    oa.approver_posisi AS supervisor_posisi,
    oa.approver_jabatan AS supervisor_jabatan,
    oa.approver_node_name,
    oa.depth AS hierarchy_hops
FROM active_emp s
LEFT JOIN occupied_ancestors oa ON oa.subject_emp_id = s.emp_id
WHERE %s
ORDER BY
    s.emp_id,
    oa.depth ASC NULLS LAST,
    oa.authority_order ASC NULLS LAST,
    oa.approver_emp_id ASC`, strings.Join(where, " AND "))

	rows, err := tx.QueryContext(ctx, query, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	items := make([]HierarchyItem, 0)
	for rows.Next() {
		var (
			it                                                     HierarchyItem
			enID, hirarkiID, supEmpID, supEnID, supJabatan, hops   sql.NullInt64
			empPosisi, supEmployeeID, supName, supPosisi, nodeName sql.NullString
		)
		if err := rows.Scan(
			&it.EmpID, &it.EmployeeID, &it.FullName,
			&enID, &hirarkiID, &empPosisi, &it.MissingHierarchy,
			&supEmpID, &supEmployeeID, &supName, &supEnID, &supPosisi, &supJabatan,
			&nodeName, &hops,
		); err != nil {
			return nil, err
		}
		it.EmpEnID = nullInt(enID)
		it.EmpHirarki = nullInt(hirarkiID)
		it.EmpPosisi = nullStr(empPosisi)
		it.SupervisorEmpID = nullInt(supEmpID)
		it.SupervisorEmployeeID = nullStr(supEmployeeID)
		it.SupervisorName = nullStr(supName)
		it.SupervisorEnID = nullInt(supEnID)
		it.SupervisorPosisi = nullStr(supPosisi)
		it.SupervisorJabatan = nullInt(supJabatan)
		it.ApproverNodeName = nullStr(nodeName)
		it.HierarchyHops = nullInt(hops)
		items = append(items, it)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	return items, tx.Commit()
}

func (r *Repository) GetLookups(ctx context.Context) (*LookupBundle, error) {
	tx, err := r.beginReadOnly(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback()

	bundle := &LookupBundle{
		PengajuanStatus: make([]CodeItem, 0),
		PengajuanType:   make([]CodeItem, 0),
		KetTidakMasuk:   make([]CodeItem, 0),
		StatusSakit:     make([]CodeItem, 0),
		ShiftCodes:      make([]ShiftCodeItem, 0),
		WorkGroups:      make([]WorkGroupItem, 0),
	}

	if err := scanSimpleCode(ctx, tx, `SELECT status_code, status_desc, NULL::text FROM hris.pengajuan_status ORDER BY status_code`, &bundle.PengajuanStatus); err != nil {
		return nil, err
	}
	if err := scanSimpleCode(ctx, tx, `SELECT type_code, type_desc, NULL::text FROM hris.pengajuan_type ORDER BY type_code`, &bundle.PengajuanType); err != nil {
		return nil, err
	}
	if err := scanSimpleCode(ctx, tx, `SELECT ket_id, ket_desc, ket_active FROM hris.hr_ket_tdk_msk ORDER BY ket_id`, &bundle.KetTidakMasuk); err != nil {
		return nil, err
	}
	if err := scanSimpleCode(ctx, tx, `SELECT hrskt_code, hrskt_ket, NULL::text FROM hris.hr_status_sakit ORDER BY hrskt_code`, &bundle.StatusSakit); err != nil {
		return nil, err
	}

	sRows, err := tx.QueryContext(ctx, `
		SELECT shift_code, shift_name, shift_masuk::text, shift_pulang::text, shift_libur, shift_libur_nasional
		FROM hris.shift_code_mstr
		ORDER BY shift_code`)
	if err != nil {
		return nil, err
	}
	for sRows.Next() {
		var it ShiftCodeItem
		var name, masuk, pulang, libur, liburNas sql.NullString
		if err := sRows.Scan(&it.ShiftCode, &name, &masuk, &pulang, &libur, &liburNas); err != nil {
			sRows.Close()
			return nil, err
		}
		it.ShiftName = nullStr(name)
		it.ShiftMasuk = nullStr(masuk)
		it.ShiftPulang = nullStr(pulang)
		it.ShiftLibur = nullStr(libur)
		it.ShiftLiburNasional = nullStr(liburNas)
		bundle.ShiftCodes = append(bundle.ShiftCodes, it)
	}
	if err := sRows.Err(); err != nil {
		sRows.Close()
		return nil, err
	}
	sRows.Close()

	wRows, err := tx.QueryContext(ctx, `
		SELECT wg_id, wg_desc, wg_active, use_shift
		FROM hris.hr_work_group
		ORDER BY wg_id`)
	if err != nil {
		return nil, err
	}
	for wRows.Next() {
		var it WorkGroupItem
		var desc, active, useShift sql.NullString
		if err := wRows.Scan(&it.WGID, &desc, &active, &useShift); err != nil {
			wRows.Close()
			return nil, err
		}
		it.WGDesc = nullStr(desc)
		it.WGActive = nullStr(active)
		it.UseShift = nullStr(useShift)
		bundle.WorkGroups = append(bundle.WorkGroups, it)
	}
	if err := wRows.Err(); err != nil {
		wRows.Close()
		return nil, err
	}
	wRows.Close()

	return bundle, tx.Commit()
}

func scanSimpleCode(ctx context.Context, tx *sql.Tx, query string, dst *[]CodeItem) error {
	rows, err := tx.QueryContext(ctx, query)
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		var it CodeItem
		var desc, active sql.NullString
		if err := rows.Scan(&it.Code, &desc, &active); err != nil {
			return err
		}
		it.Desc = nullStr(desc)
		it.Active = nullStr(active)
		*dst = append(*dst, it)
	}
	return rows.Err()
}

func nullStr(v sql.NullString) *string {
	if !v.Valid {
		return nil
	}
	s := v.String
	return &s
}

func nullInt(v sql.NullInt64) *int64 {
	if !v.Valid {
		return nil
	}
	n := v.Int64
	return &n
}

func nullFloat(v sql.NullFloat64) *float64 {
	if !v.Valid {
		return nil
	}
	f := v.Float64
	return &f
}

func nullDate(v sql.NullTime) *string {
	if !v.Valid {
		return nil
	}
	s := v.Time.Format("2006-01-02")
	return &s
}

func nullTimestampWIB(v sql.NullTime) *string {
	if !v.Valid {
		return nil
	}
	t := time.Date(v.Time.Year(), v.Time.Month(), v.Time.Day(), v.Time.Hour(), v.Time.Minute(), v.Time.Second(), v.Time.Nanosecond(), wibZone)
	s := t.Format(time.RFC3339)
	return &s
}
'@

# ------------------------------------------------------------------------------
# 2. Patch idempoten apps/api/internal/modules/integration/repository.go
#    Tambah PromoteUserRoleIfDefault (aman: hanya ubah jika role saat ini = 'USER')
# ------------------------------------------------------------------------------
$intRepoRel  = "apps\api\internal\modules\integration\repository.go"
$intRepoFull = Join-Path $root $intRepoRel
$intRepoText = ([System.IO.File]::ReadAllText($intRepoFull, $utf8NoBom)).Replace("`r`n", "`n")

if (-not $intRepoText.Contains("func (r *Repository) PromoteUserRoleIfDefault(")) {
    $anchor = "func (r *Repository) UpdateEmployeeSupervisor("
    if (-not $intRepoText.Contains($anchor)) {
        throw "Anchor '$anchor' tidak ditemukan di $intRepoRel. Jalankan patch-integrations-hris-sync.ps1 terlebih dahulu."
    }
    $promoteFn = @'
// PromoteUserRoleIfDefault menaikkan role ke DRIVER atau APPROVER hanya bila role saat ini masih 'USER'
// (melindungi SUPER_ADMIN, ADMIN_GA, SECURITY, dan penyesuaian manual lainnya).
func (r *Repository) PromoteUserRoleIfDefault(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID, targetRole string) (bool, error) {
	var q string
	switch strings.ToUpper(strings.TrimSpace(targetRole)) {
	case "DRIVER":
		q = `UPDATE emp_user SET role = 'DRIVER', updated_at = NOW() WHERE tenant_id = $1 AND id = $2 AND role::text = 'USER'`
	case "APPROVER":
		q = `UPDATE emp_user SET role = 'APPROVER', updated_at = NOW() WHERE tenant_id = $1 AND id = $2 AND role::text = 'USER'`
	default:
		return false, nil
	}
	tag, err := tx.Exec(ctx, q, tenantID, userID)
	if err != nil {
		return false, err
	}
	return tag.RowsAffected() > 0, nil
}

'@.Replace("`r`n", "`n")
    Backup-RelFile -RelPath $intRepoRel
    $intRepoText = $intRepoText.Replace($anchor, $promoteFn + $anchor)
    [System.IO.File]::WriteAllText($intRepoFull, $intRepoText, $utf8NoBom)
    Write-Host "[UPDATED] $intRepoRel (PromoteUserRoleIfDefault)" -ForegroundColor Green
} else {
    Write-Host "[SKIP] $intRepoRel sudah memiliki PromoteUserRoleIfDefault." -ForegroundColor Yellow
}

# ------------------------------------------------------------------------------
# 3. Patch idempoten apps/api/internal/modules/integration/hris_sync.go
#    Auto-promote APPROVER (kandidat atasan/direksi & supervisor) & DRIVER (supir)
# ------------------------------------------------------------------------------
$syncRel  = "apps\api\internal\modules\integration\hris_sync.go"
$syncFull = Join-Path $root $syncRel
$syncText = ([System.IO.File]::ReadAllText($syncFull, $utf8NoBom)).Replace("`r`n", "`n")

if (-not $syncText.Contains("PromoteUserRoleIfDefault")) {
    $empAnchor = @'
			uid, isNew, uErr := s.repo.UpsertSyncedEmployeeFull(ctx, sp, tenantID, empNo, fullName, email, phone, dept, jobTitle, status, fallbackEmail)
			if uErr != nil {
				_ = sp.Rollback(ctx)
				empFailed++
				addErr(fmt.Sprintf("emp %s: %v", empNo, uErr))
				continue
			}
			if cErr := sp.Commit(ctx); cErr != nil {
'@.Replace("`r`n", "`n")

    $empReplace = @'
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
'@.Replace("`r`n", "`n")

    $hierAnchor = @'
			changed, uErr := s.repo.UpdateEmployeeSupervisor(ctx, sp, tenantID, userUUID, supUUID)
			if uErr != nil {
				_ = sp.Rollback(ctx)
				hierFailed++
				addErr(fmt.Sprintf("hierarchy %s: %v", empNo, uErr))
				continue
			}
			if cErr := sp.Commit(ctx); cErr != nil {
'@.Replace("`r`n", "`n")

    $hierReplace = @'
			changed, uErr := s.repo.UpdateEmployeeSupervisor(ctx, sp, tenantID, userUUID, supUUID)
			if uErr != nil {
				_ = sp.Rollback(ctx)
				hierFailed++
				addErr(fmt.Sprintf("hierarchy %s: %v", empNo, uErr))
				continue
			}
			_, _ = s.repo.PromoteUserRoleIfDefault(ctx, sp, tenantID, supUUID, "APPROVER")
			if cErr := sp.Commit(ctx); cErr != nil {
'@.Replace("`r`n", "`n")

    $drvAnchor = @'
			drvUUID, isNew, dErr := s.repo.UpsertSyncedDriver(ctx, sp, tenantID, userUUID, d.IsAvailable)
			if dErr != nil {
				_ = sp.Rollback(ctx)
				drvFailed++
				addErr(fmt.Sprintf("driver %s: %v", empNo, dErr))
				continue
			}
			if cErr := sp.Commit(ctx); cErr != nil {
'@.Replace("`r`n", "`n")

    $drvReplace = @'
			drvUUID, isNew, dErr := s.repo.UpsertSyncedDriver(ctx, sp, tenantID, userUUID, d.IsAvailable)
			if dErr != nil {
				_ = sp.Rollback(ctx)
				drvFailed++
				addErr(fmt.Sprintf("driver %s: %v", empNo, dErr))
				continue
			}
			_, _ = s.repo.PromoteUserRoleIfDefault(ctx, sp, tenantID, userUUID, "DRIVER")
			if cErr := sp.Commit(ctx); cErr != nil {
'@.Replace("`r`n", "`n")

    if (-not $syncText.Contains($empAnchor) -or -not $syncText.Contains($hierAnchor) -or -not $syncText.Contains($drvAnchor)) {
        throw "Anchor di $syncRel tidak cocok. Pastikan patch-integrations-hris-sync.ps1 sudah dijalankan."
    }

    $boolHelper = @'

func isBoolTrue(v any) bool {
	b, ok := v.(bool)
	return ok && b
}
'@.Replace("`r`n", "`n")

    Backup-RelFile -RelPath $syncRel
    $syncText = $syncText.Replace($empAnchor, $empReplace)
    $syncText = $syncText.Replace($hierAnchor, $hierReplace)
    $syncText = $syncText.Replace($drvAnchor, $drvReplace)
    $syncText = $syncText.TrimEnd() + "`n" + $boolHelper
    [System.IO.File]::WriteAllText($syncFull, $syncText, $utf8NoBom)
    Write-Host "[UPDATED] $syncRel (auto-role APPROVER & DRIVER)" -ForegroundColor Green
} else {
    Write-Host "[SKIP] $syncRel sudah memiliki auto-role APPROVER & DRIVER." -ForegroundColor Yellow
}

# ------------------------------------------------------------------------------
# 4. apps/web/src/app/master/employees/page.tsx
# ------------------------------------------------------------------------------
Write-PatchedFile -RelPath "apps\web\src\app\master\employees\page.tsx" -Content @'
"use client";

import * as React from "react";
import {
  AlertCircle,
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  RefreshCw,
  Search,
  Users,
} from "lucide-react";
import {
  ApiClientError,
  getDriverSchedules,
  getEmployees,
} from "@/lib/api";
import type { DriverScheduleView, Employee } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard } from "@/components/domain/RoleContext";

async function fetchAllEmployees(): Promise<{ items: Employee[]; total: number }> {
  const all: Employee[] = [];
  let page = 1;
  let total = 0;
  const limit = 100;
  for (let i = 0; i < 30; i++) {
    const res = await getEmployees({ page, limit });
    const batch = res.items ?? [];
    all.push(...batch);
    total = res.meta?.total ?? all.length;
    if (batch.length < limit || all.length >= total) {
      break;
    }
    page++;
  }
  return { items: all, total: Math.max(total, all.length) };
}

async function fetchAllDriverSchedules(): Promise<{
  items: DriverScheduleView[];
  total: number;
}> {
  const all: DriverScheduleView[] = [];
  let page = 1;
  let total = 0;
  const limit = 100;
  for (let i = 0; i < 30; i++) {
    const res = await getDriverSchedules({ page, limit });
    const batch = res.items ?? [];
    all.push(...batch);
    total = res.meta?.total ?? all.length;
    if (batch.length < limit || all.length >= total) {
      break;
    }
    page++;
  }
  return { items: all, total: Math.max(total, all.length) };
}

function EmployeesContent() {
  const [tab, setTab] = React.useState<"employees" | "schedules">("employees");
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [schedules, setSchedules] = React.useState<DriverScheduleView[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // Filters for Employees
  const [search, setSearch] = React.useState("");
  const [roleFilter, setRoleFilter] = React.useState("");
  const [simFilter, setSimFilter] = React.useState<"" | "HAS_SIM" | "NO_SIM">("");
  const [empPage, setEmpPage] = React.useState(1);
  const [empPageSize, setEmpPageSize] = React.useState(25);

  // Filters for Schedules tab
  const [schedDriverFilter, setSchedDriverFilter] = React.useState("");
  const [schedTypeFilter, setSchedTypeFilter] = React.useState("");
  const [schedPage, setSchedPage] = React.useState(1);
  const schedPageSize = 25;

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [empRes, schedRes] = await Promise.all([
        fetchAllEmployees(),
        fetchAllDriverSchedules(),
      ]);
      setEmployees(empRes.items);
      setSchedules(schedRes.items);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat data karyawan dan jadwal HRIS."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  React.useEffect(() => {
    setEmpPage(1);
  }, [search, roleFilter, simFilter, empPageSize]);

  React.useEffect(() => {
    setSchedPage(1);
  }, [schedDriverFilter, schedTypeFilter]);

  const roleCounts = React.useMemo(() => {
    const counts: Record<string, number> = {};
    for (const e of employees) {
      const r = (e.role || "USER").toUpperCase();
      counts[r] = (counts[r] || 0) + 1;
    }
    return counts;
  }, [employees]);

  const filteredEmployees = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return employees.filter((e) => {
      if (roleFilter && (e.role || "").toUpperCase() !== roleFilter) {
        return false;
      }
      if (simFilter === "HAS_SIM" && !e.sim_number) {
        return false;
      }
      if (simFilter === "NO_SIM" && e.sim_number) {
        return false;
      }
      if (!q) return true;
      return (
        (e.full_name || "").toLowerCase().includes(q) ||
        (e.employee_id || "").toLowerCase().includes(q) ||
        (e.email || "").toLowerCase().includes(q) ||
        (e.department || "").toLowerCase().includes(q) ||
        (e.job_title || "").toLowerCase().includes(q)
      );
    });
  }, [employees, search, roleFilter, simFilter]);

  const empTotalPages = Math.max(
    1,
    Math.ceil(filteredEmployees.length / empPageSize)
  );
  const safeEmpPage = Math.min(empPage, empTotalPages);
  const pagedEmployees = React.useMemo(() => {
    const start = (safeEmpPage - 1) * empPageSize;
    return filteredEmployees.slice(start, start + empPageSize);
  }, [filteredEmployees, safeEmpPage, empPageSize]);

  const uniqueDrivers = React.useMemo(() => {
    const map = new Map<string, { id: string; name: string; empNo: string }>();
    for (const s of schedules) {
      if (!map.has(s.driver_id)) {
        map.set(s.driver_id, {
          id: s.driver_id,
          name: s.driver_name,
          empNo: s.employee_id,
        });
      }
    }
    return Array.from(map.values()).sort((a, b) =>
      a.name.localeCompare(b.name, "id")
    );
  }, [schedules]);

  const filteredSchedules = React.useMemo(() => {
    return schedules.filter((s) => {
      if (schedDriverFilter && s.driver_id !== schedDriverFilter) return false;
      if (schedTypeFilter && s.schedule_type !== schedTypeFilter) return false;
      return true;
    });
  }, [schedules, schedDriverFilter, schedTypeFilter]);

  const schedTotalPages = Math.max(
    1,
    Math.ceil(filteredSchedules.length / schedPageSize)
  );
  const safeSchedPage = Math.min(schedPage, schedTotalPages);
  const pagedSchedules = React.useMemo(() => {
    const start = (safeSchedPage - 1) * schedPageSize;
    return filteredSchedules.slice(start, start + schedPageSize);
  }, [filteredSchedules, safeSchedPage]);

  const empStartIdx =
    filteredEmployees.length === 0 ? 0 : (safeEmpPage - 1) * empPageSize + 1;
  const empEndIdx = Math.min(
    safeEmpPage * empPageSize,
    filteredEmployees.length
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Karyawan, Status SIM &amp; Jadwal Supir HRIS
          </h1>
          <p className="text-sm text-muted-foreground">
            Cache lokal sinkronisasi HRIS untuk validasi peminjam, atasan approval, status SIM, dan jadwal SHIFT/LEAVE.
          </p>
        </div>
        <Button
          variant="outline"
          size="sm"
          onClick={loadData}
          disabled={loading}
        >
          <RefreshCw
            className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
          />
          Muat Ulang
        </Button>
      </div>

      {/* Ringkasan Cepat */}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-4 tabular-nums">
        <Card className="p-3.5">
          <p className="text-xs text-muted-foreground">Total Karyawan</p>
          <p className="mt-1 font-heading text-xl font-bold text-foreground">
            {employees.length.toLocaleString("id-ID")}
          </p>
        </Card>
        <Card className="p-3.5">
          <p className="text-xs text-muted-foreground">Approver / Pimpinan</p>
          <p className="mt-1 font-heading text-xl font-bold text-primary">
            {(roleCounts["APPROVER"] ?? 0).toLocaleString("id-ID")}
          </p>
        </Card>
        <Card className="p-3.5">
          <p className="text-xs text-muted-foreground">Supir Internal</p>
          <p className="mt-1 font-heading text-xl font-bold text-status-available">
            {(roleCounts["DRIVER"] ?? 0).toLocaleString("id-ID")}
          </p>
        </Card>
        <Card className="p-3.5">
          <p className="text-xs text-muted-foreground">Baris Jadwal Supir</p>
          <p className="mt-1 font-heading text-xl font-bold text-foreground">
            {schedules.length.toLocaleString("id-ID")}{" "}
            <span className="text-xs font-normal text-muted-foreground">
              ({uniqueDrivers.length} supir)
            </span>
          </p>
        </Card>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap items-center gap-2">
        <Button
          size="sm"
          variant={tab === "employees" ? "accent" : "outline"}
          onClick={() => setTab("employees")}
          className="tabular-nums"
        >
          <Users className="h-3.5 w-3.5" />
          Karyawan &amp; SIM ({employees.length})
        </Button>
        <Button
          size="sm"
          variant={tab === "schedules" ? "accent" : "outline"}
          onClick={() => setTab("schedules")}
          className="tabular-nums"
        >
          <CalendarDays className="h-3.5 w-3.5" />
          Jadwal SHIFT / LEAVE ({schedules.length})
        </Button>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {tab === "employees" && (
        <div className="space-y-4">
          <Card className="p-4">
            <div className="grid grid-cols-1 gap-3 md:grid-cols-12">
              <div className="space-y-1 md:col-span-6">
                <Label>Cari Nama / NIP / Email / Jabatan / Departemen</Label>
                <div className="relative">
                  <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-subtle" />
                  <Input
                    placeholder="Mis. Enjang, Direktur, 1.05.0028, General Affairs..."
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                    className="pl-9"
                  />
                </div>
              </div>
              <div className="space-y-1 md:col-span-3">
                <Label>Filter Role</Label>
                <Select
                  value={roleFilter}
                  onChange={(e) => setRoleFilter(e.target.value)}
                >
                  <option value="">Semua Role ({employees.length})</option>
                  <option value="DRIVER">
                    DRIVER ({roleCounts["DRIVER"] ?? 0})
                  </option>
                  <option value="APPROVER">
                    APPROVER ({roleCounts["APPROVER"] ?? 0})
                  </option>
                  <option value="ADMIN_GA">
                    ADMIN_GA ({roleCounts["ADMIN_GA"] ?? 0})
                  </option>
                  <option value="SUPER_ADMIN">
                    SUPER_ADMIN ({roleCounts["SUPER_ADMIN"] ?? 0})
                  </option>
                  <option value="SECURITY">
                    SECURITY ({roleCounts["SECURITY"] ?? 0})
                  </option>
                  <option value="USER">
                    USER ({roleCounts["USER"] ?? 0})
                  </option>
                </Select>
              </div>
              <div className="space-y-1 md:col-span-3">
                <Label>Filter SIM</Label>
                <Select
                  value={simFilter}
                  onChange={(e) =>
                    setSimFilter(e.target.value as "" | "HAS_SIM" | "NO_SIM")
                  }
                >
                  <option value="">Semua Status SIM</option>
                  <option value="HAS_SIM">Punya SIM</option>
                  <option value="NO_SIM">Tanpa SIM</option>
                </Select>
              </div>
            </div>
          </Card>

          <Card className="overflow-hidden">
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                  <tr>
                    <th className="px-4 py-3">NIP / ID</th>
                    <th className="px-4 py-3">Nama &amp; Email</th>
                    <th className="px-4 py-3">Departemen &amp; Jabatan</th>
                    <th className="px-4 py-3">Role</th>
                    <th className="px-4 py-3">Status SIM</th>
                    <th className="px-4 py-3">Status HRIS</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {loading ? (
                    <tr>
                      <td
                        colSpan={6}
                        className="px-4 py-8 text-center text-sm text-muted-foreground"
                      >
                        Memuat seluruh data karyawan...
                      </td>
                    </tr>
                  ) : pagedEmployees.length === 0 ? (
                    <tr>
                      <td
                        colSpan={6}
                        className="px-4 py-8 text-center text-sm text-muted-foreground"
                      >
                        Tidak ada karyawan yang cocok dengan filter pencarian.
                      </td>
                    </tr>
                  ) : (
                    pagedEmployees.map((emp) => (
                      <tr
                        key={emp.id}
                        className="hover:bg-secondary/30 transition-colors"
                      >
                        <td className="px-4 py-3 font-mono text-xs font-semibold tabular-nums whitespace-nowrap">
                          {emp.employee_id}
                        </td>
                        <td className="px-4 py-3">
                          <p className="font-semibold text-foreground">
                            {emp.full_name}
                          </p>
                          <p className="text-xs text-muted-foreground">
                            {emp.email}
                          </p>
                        </td>
                        <td className="px-4 py-3">
                          <p className="text-sm text-foreground">
                            {emp.department || "-"}
                          </p>
                          {emp.job_title && (
                            <p className="text-xs text-muted-foreground">
                              {emp.job_title}
                            </p>
                          )}
                        </td>
                        <td className="px-4 py-3">
                          <span className="inline-flex rounded-md border border-border bg-secondary px-2 py-0.5 font-mono text-[11px] font-semibold text-foreground">
                            {emp.role}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-xs">
                          {emp.sim_number ? (
                            <div>
                              <p className="font-mono font-semibold text-foreground tabular-nums">
                                {emp.sim_number}
                              </p>
                              {emp.sim_expiry_date && (
                                <p className="text-[11px] text-muted-foreground tabular-nums">
                                  Exp: {emp.sim_expiry_date}
                                </p>
                              )}
                            </div>
                          ) : (
                            <StatusBadge status="OUT_OF_SERVICE" label="Tanpa SIM" />
                          )}
                        </td>
                        <td className="px-4 py-3">
                          <StatusBadge status={emp.status} />
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>

            {/* Pagination Footer */}
            <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border bg-muted/40 px-4 py-3 text-xs text-muted-foreground">
              <div className="tabular-nums">
                Menampilkan{" "}
                <span className="font-semibold text-foreground">
                  {empStartIdx}-{empEndIdx}
                </span>{" "}
                dari{" "}
                <span className="font-semibold text-foreground">
                  {filteredEmployees.length.toLocaleString("id-ID")}
                </span>{" "}
                karyawan
              </div>
              <div className="flex items-center gap-2">
                <Select
                  value={String(empPageSize)}
                  onChange={(e) => setEmpPageSize(Number(e.target.value))}
                  className="h-8 w-24 text-xs"
                >
                  <option value="25">25 / hal</option>
                  <option value="50">50 / hal</option>
                  <option value="100">100 / hal</option>
                </Select>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safeEmpPage <= 1}
                  onClick={() => setEmpPage((p) => Math.max(1, p - 1))}
                  className="h-8 px-2"
                >
                  <ChevronLeft className="h-4 w-4" />
                </Button>
                <span className="tabular-nums font-medium text-foreground">
                  Hal {safeEmpPage} / {empTotalPages}
                </span>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safeEmpPage >= empTotalPages}
                  onClick={() =>
                    setEmpPage((p) => Math.min(empTotalPages, p + 1))
                  }
                  className="h-8 px-2"
                >
                  <ChevronRight className="h-4 w-4" />
                </Button>
              </div>
            </div>
          </Card>
        </div>
      )}

      {tab === "schedules" && (
        <div className="space-y-4">
          <Card className="p-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Filter Supir ({uniqueDrivers.length} supir)</Label>
                <Select
                  value={schedDriverFilter}
                  onChange={(e) => setSchedDriverFilter(e.target.value)}
                >
                  <option value="">Semua Supir</option>
                  {uniqueDrivers.map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.name} ({d.empNo})
                    </option>
                  ))}
                </Select>
              </div>
              <div className="space-y-1">
                <Label>Filter Tipe Jadwal</Label>
                <Select
                  value={schedTypeFilter}
                  onChange={(e) => setSchedTypeFilter(e.target.value)}
                >
                  <option value="">Semua Tipe</option>
                  <option value="SHIFT">SHIFT</option>
                  <option value="LEAVE">CUTI (LEAVE)</option>
                  <option value="SICK">SAKIT (SICK)</option>
                  <option value="PERMIT">IZIN (PERMIT)</option>
                  <option value="OFF">OFF / LIBUR</option>
                </Select>
              </div>
            </div>
          </Card>

          <Card className="overflow-hidden">
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                  <tr>
                    <th className="px-4 py-3">Supir</th>
                    <th className="px-4 py-3">Tipe Jadwal</th>
                    <th className="px-4 py-3">Rentang Waktu</th>
                    <th className="px-4 py-3">Ref HRIS</th>
                    <th className="px-4 py-3">Catatan</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {pagedSchedules.length === 0 ? (
                    <tr>
                      <td
                        colSpan={5}
                        className="px-4 py-8 text-center text-sm text-muted-foreground"
                      >
                        Belum ada data jadwal supir untuk filter ini.
                      </td>
                    </tr>
                  ) : (
                    pagedSchedules.map((s) => (
                      <tr
                        key={s.id}
                        className="hover:bg-secondary/30 transition-colors"
                      >
                        <td className="px-4 py-3">
                          <p className="font-semibold text-foreground">
                            {s.driver_name}
                          </p>
                          <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                            {s.employee_id} &middot; SIM {s.sim_type || "-"}
                          </p>
                        </td>
                        <td className="px-4 py-3">
                          <StatusBadge status={s.schedule_type} />
                        </td>
                        <td className="px-4 py-3 font-mono text-xs tabular-nums whitespace-nowrap">
                          {formatDateTimeID(s.start_time)} -{" "}
                          {formatDateTimeID(s.end_time)}
                        </td>
                        <td className="px-4 py-3 font-mono text-xs text-muted-foreground">
                          {s.hris_ref_id || "-"}
                        </td>
                        <td className="px-4 py-3 text-xs text-muted-foreground">
                          {s.notes || "-"}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border bg-muted/40 px-4 py-3 text-xs text-muted-foreground">
              <span className="tabular-nums">
                Total {filteredSchedules.length.toLocaleString("id-ID")} baris
                jadwal
              </span>
              <div className="flex items-center gap-2">
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safeSchedPage <= 1}
                  onClick={() => setSchedPage((p) => Math.max(1, p - 1))}
                  className="h-8 px-2"
                >
                  <ChevronLeft className="h-4 w-4" />
                </Button>
                <span className="tabular-nums font-medium text-foreground">
                  Hal {safeSchedPage} / {schedTotalPages}
                </span>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safeSchedPage >= schedTotalPages}
                  onClick={() =>
                    setSchedPage((p) => Math.min(schedTotalPages, p + 1))
                  }
                  className="h-8 px-2"
                >
                  <ChevronRight className="h-4 w-4" />
                </Button>
              </div>
            </div>
          </Card>
        </div>
      )}
    </div>
  );
}

export default function MasterEmployeesPage() {
  return (
    <RouteGuard permission="view:master">
      <EmployeesContent />
    </RouteGuard>
  );
}
'@

# ------------------------------------------------------------------------------
# 5. apps/web/src/app/drivers/schedule/page.tsx
# ------------------------------------------------------------------------------
Write-PatchedFile -RelPath "apps\web\src\app\drivers\schedule\page.tsx" -Content @'
"use client";

import * as React from "react";
import {
  AlertCircle,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  RefreshCw,
  Search,
  Users,
} from "lucide-react";
import {
  ApiClientError,
  getAvailableDrivers,
  getDriverSchedules,
} from "@/lib/api";
import type { AvailableDriver, DriverScheduleView } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard } from "@/components/domain/RoleContext";

function defaultDateTimeLocal(daysOffset: number, hhmm: string): string {
  const d = new Date();
  d.setDate(d.getDate() + daysOffset);
  const yyyy = d.getFullYear();
  const mm = String(d.getMonth() + 1).padStart(2, "0");
  const dd = String(d.getDate()).padStart(2, "0");
  return `${yyyy}-${mm}-${dd}T${hhmm}`;
}

async function fetchAllSchedules(): Promise<DriverScheduleView[]> {
  const all: DriverScheduleView[] = [];
  let page = 1;
  const limit = 100;
  for (let i = 0; i < 30; i++) {
    const res = await getDriverSchedules({ page, limit });
    const batch = res.items ?? [];
    all.push(...batch);
    const total = res.meta?.total ?? all.length;
    if (batch.length < limit || all.length >= total) {
      break;
    }
    page++;
  }
  return all;
}

function DriverScheduleContent() {
  const [schedules, setSchedules] = React.useState<DriverScheduleView[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // Availability checker
  const [startInput, setStartInput] = React.useState(() =>
    defaultDateTimeLocal(1, "08:00")
  );
  const [endInput, setEndInput] = React.useState(() =>
    defaultDateTimeLocal(1, "17:00")
  );
  const [checking, setChecking] = React.useState(false);
  const [availableDrivers, setAvailableDrivers] = React.useState<
    AvailableDriver[] | null
  >(null);

  // Filters & Pagination
  const [driverFilter, setDriverFilter] = React.useState("");
  const [typeFilter, setTypeFilter] = React.useState("");
  const [page, setPage] = React.useState(1);
  const [pageSize, setPageSize] = React.useState(25);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const items = await fetchAllSchedules();
      setSchedules(items);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat jadwal supir HRIS."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  React.useEffect(() => {
    setPage(1);
  }, [driverFilter, typeFilter, pageSize]);

  const uniqueDrivers = React.useMemo(() => {
    const map = new Map<
      string,
      { id: string; name: string; empNo: string; simType?: string; count: number }
    >();
    for (const s of schedules) {
      const prev = map.get(s.driver_id);
      if (prev) {
        prev.count += 1;
      } else {
        map.set(s.driver_id, {
          id: s.driver_id,
          name: s.driver_name,
          empNo: s.employee_id,
          simType: s.sim_type,
          count: 1,
        });
      }
    }
    return Array.from(map.values()).sort((a, b) =>
      a.name.localeCompare(b.name, "id")
    );
  }, [schedules]);

  const filtered = React.useMemo(() => {
    return schedules.filter((s) => {
      if (driverFilter && s.driver_id !== driverFilter) return false;
      if (typeFilter && s.schedule_type !== typeFilter) return false;
      return true;
    });
  }, [schedules, driverFilter, typeFilter]);

  const totalPages = Math.max(1, Math.ceil(filtered.length / pageSize));
  const safePage = Math.min(page, totalPages);
  const paged = React.useMemo(() => {
    const start = (safePage - 1) * pageSize;
    return filtered.slice(start, start + pageSize);
  }, [filtered, safePage, pageSize]);

  const handleCheckAvailability = async (e: React.FormEvent) => {
    e.preventDefault();
    setChecking(true);
    setErrorMsg(null);
    try {
      const startISO = new Date(startInput).toISOString();
      const endISO = new Date(endInput).toISOString();
      const res = await getAvailableDrivers(startISO, endISO);
      setAvailableDrivers(res);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memeriksa ketersediaan supir."
      );
    } finally {
      setChecking(false);
    }
  };

  const startIdx = filtered.length === 0 ? 0 : (safePage - 1) * pageSize + 1;
  const endIdx = Math.min(safePage * pageSize, filtered.length);

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Jadwal Supir HRIS
          </h1>
          <p className="text-sm text-muted-foreground">
            Sinkronisasi SHIFT, CUTI, SAKIT, IZIN, dan OFF untuk validasi anti-bentrok (1 baris = 1 supir per tanggal).
          </p>
        </div>
        <Button
          variant="outline"
          size="sm"
          onClick={loadData}
          disabled={loading}
        >
          <RefreshCw
            className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
          />
          Muat Ulang
        </Button>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* Ringkasan Supir Terdaftar */}
      <Card>
        <CardHeader className="pb-2 flex flex-row items-center justify-between space-y-0">
          <CardTitle className="text-sm flex items-center gap-2">
            <Users className="h-4 w-4 text-primary" />
            Supir Internal Terdaftar ({uniqueDrivers.length} supir &middot;{" "}
            {schedules.length} baris jadwal)
          </CardTitle>
          {driverFilter && (
            <Button
              size="sm"
              variant="ghost"
              className="h-7 px-2 text-xs"
              onClick={() => setDriverFilter("")}
            >
              Reset Filter Supir
            </Button>
          )}
        </CardHeader>
        <CardContent>
          {uniqueDrivers.length === 0 ? (
            <p className="text-xs text-muted-foreground">
              Belum ada jadwal supir yang tersinkronkan. Jalankan Sync Now di menu Integration Hub.
            </p>
          ) : (
            <div className="flex flex-wrap gap-2">
              {uniqueDrivers.map((d) => {
                const active = driverFilter === d.id;
                return (
                  <button
                    key={d.id}
                    type="button"
                    onClick={() =>
                      setDriverFilter((prev) => (prev === d.id ? "" : d.id))
                    }
                    className={`inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-xs transition-colors tabular-nums ${
                      active
                        ? "border-primary bg-accent font-semibold text-primary"
                        : "border-border bg-card text-foreground hover:bg-secondary/60"
                    }`}
                  >
                    <span>{d.name}</span>
                    <span className="rounded bg-secondary px-1.5 py-0.5 font-mono text-[10px] text-muted-foreground">
                      {d.count} jadwal
                    </span>
                  </button>
                );
              })}
            </div>
          )}
        </CardContent>
      </Card>

      {/* Cek Ketersediaan Supir Internal */}
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="text-sm">
            Cek Ketersediaan Supir Internal
          </CardTitle>
        </CardHeader>
        <CardContent className="space-y-4">
          <form
            onSubmit={handleCheckAvailability}
            className="flex flex-wrap items-end gap-3"
          >
            <div className="space-y-1">
              <Label>Mulai</Label>
              <Input
                type="datetime-local"
                value={startInput}
                onChange={(e) => setStartInput(e.target.value)}
                className="font-mono text-xs tabular-nums"
                required
              />
            </div>
            <div className="space-y-1">
              <Label>Selesai</Label>
              <Input
                type="datetime-local"
                value={endInput}
                onChange={(e) => setEndInput(e.target.value)}
                className="font-mono text-xs tabular-nums"
                required
              />
            </div>
            <Button type="submit" variant="accent" size="sm" disabled={checking}>
              <Search className="h-3.5 w-3.5" />
              {checking ? "Memeriksa..." : "Cek Supir Tersedia"}
            </Button>
          </form>

          {availableDrivers !== null && (
            <div className="rounded-md border border-border bg-secondary/30 p-3 space-y-2">
              <p className="text-xs font-semibold text-foreground flex items-center gap-1.5">
                <CheckCircle2 className="h-4 w-4 text-status-available" />
                Supir Tersedia pada Rentang Ini ({availableDrivers.length} orang)
              </p>
              {availableDrivers.length === 0 ? (
                <p className="text-xs text-muted-foreground">
                  Tidak ada supir internal yang tersedia (belum memiliki blok SHIFT atau sedang bentrok/CUTI/OFF).
                </p>
              ) : (
                <div className="grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-3">
                  {availableDrivers.map((drv) => (
                    <div
                      key={drv.driver_id}
                      className="rounded-md border border-border bg-card p-2.5 text-xs"
                    >
                      <p className="font-semibold text-foreground">
                        {drv.full_name}
                      </p>
                      <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                        {drv.employee_id} &middot; SIM {drv.sim_type || "-"}
                      </p>
                      {drv.phone && (
                        <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                          {drv.phone}
                        </p>
                      )}
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}
        </CardContent>
      </Card>

      {/* Filter Baris Jadwal */}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <div className="space-y-1">
          <Label>Filter Supir</Label>
          <Select
            value={driverFilter}
            onChange={(e) => setDriverFilter(e.target.value)}
          >
            <option value="">Semua Supir ({uniqueDrivers.length})</option>
            {uniqueDrivers.map((d) => (
              <option key={d.id} value={d.id}>
                {d.name} ({d.empNo})
              </option>
            ))}
          </Select>
        </div>
        <div className="space-y-1">
          <Label>Filter Tipe Jadwal</Label>
          <Select
            value={typeFilter}
            onChange={(e) => setTypeFilter(e.target.value)}
          >
            <option value="">Semua Tipe</option>
            <option value="SHIFT">SHIFT</option>
            <option value="LEAVE">CUTI (LEAVE)</option>
            <option value="SICK">SAKIT (SICK)</option>
            <option value="PERMIT">IZIN (PERMIT)</option>
            <option value="OFF">OFF / LIBUR</option>
          </Select>
        </div>
      </div>

      {/* Tabel Jadwal */}
      <Card className="overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-sm">
            <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
              <tr>
                <th className="px-4 py-3">Supir</th>
                <th className="px-4 py-3">Tipe Jadwal</th>
                <th className="px-4 py-3">Rentang Waktu</th>
                <th className="px-4 py-3">Ref HRIS</th>
                <th className="px-4 py-3">Catatan</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-border">
              {loading ? (
                <tr>
                  <td
                    colSpan={5}
                    className="px-4 py-8 text-center text-sm text-muted-foreground"
                  >
                    Memuat jadwal supir...
                  </td>
                </tr>
              ) : paged.length === 0 ? (
                <tr>
                  <td
                    colSpan={5}
                    className="px-4 py-8 text-center text-sm text-muted-foreground"
                  >
                    Tidak ada baris jadwal untuk filter ini.
                  </td>
                </tr>
              ) : (
                paged.map((s) => (
                  <tr
                    key={s.id}
                    className="hover:bg-secondary/30 transition-colors"
                  >
                    <td className="px-4 py-3">
                      <p className="font-semibold text-foreground">
                        {s.driver_name}
                      </p>
                      <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                        {s.employee_id} &middot; SIM {s.sim_type || "-"}
                      </p>
                    </td>
                    <td className="px-4 py-3">
                      <StatusBadge status={s.schedule_type} />
                    </td>
                    <td className="px-4 py-3 font-mono text-xs tabular-nums whitespace-nowrap">
                      {formatDateTimeID(s.start_time)} -{" "}
                      {formatDateTimeID(s.end_time)}
                    </td>
                    <td className="px-4 py-3 font-mono text-xs text-muted-foreground">
                      {s.hris_ref_id || "-"}
                    </td>
                    <td className="px-4 py-3 text-xs text-muted-foreground">
                      {s.notes || "-"}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>

        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border bg-muted/40 px-4 py-3 text-xs text-muted-foreground">
          <div className="tabular-nums">
            Menampilkan{" "}
            <span className="font-semibold text-foreground">
              {startIdx}-{endIdx}
            </span>{" "}
            dari{" "}
            <span className="font-semibold text-foreground">
              {filtered.length.toLocaleString("id-ID")}
            </span>{" "}
            baris jadwal
          </div>
          <div className="flex items-center gap-2">
            <Select
              value={String(pageSize)}
              onChange={(e) => setPageSize(Number(e.target.value))}
              className="h-8 w-24 text-xs"
            >
              <option value="25">25 / hal</option>
              <option value="50">50 / hal</option>
              <option value="100">100 / hal</option>
            </Select>
            <Button
              size="sm"
              variant="outline"
              disabled={safePage <= 1}
              onClick={() => setPage((p) => Math.max(1, p - 1))}
              className="h-8 px-2"
            >
              <ChevronLeft className="h-4 w-4" />
            </Button>
            <span className="tabular-nums font-medium text-foreground">
              Hal {safePage} / {totalPages}
            </span>
            <Button
              size="sm"
              variant="outline"
              disabled={safePage >= totalPages}
              onClick={() => setPage((p) => Math.min(totalPages, p + 1))}
              className="h-8 px-2"
            >
              <ChevronRight className="h-4 w-4" />
            </Button>
          </div>
        </div>
      </Card>
    </div>
  );
}

export default function DriverSchedulePage() {
  return (
    <RouteGuard permission="view:drivers">
      <DriverScheduleContent />
    </RouteGuard>
  );
}
'@

# ------------------------------------------------------------------------------
# Verifikasi Build: HRIS Bridge (Go), Integration (Go), dan Web (TypeScript)
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "1/3 Mengompilasi services\hris-bridge..." -ForegroundColor Cyan
Push-Location $hrisDir
try {
    go build ./...
    if ($LASTEXITCODE -ne 0) {
        throw "go build hris-bridge gagal (exit code $LASTEXITCODE)"
    }
    Write-Host "[OK] services\hris-bridge lulus build." -ForegroundColor Green
} finally {
    Pop-Location
}

Write-Host "2/3 Mengompilasi apps\api\internal\modules\integration..." -ForegroundColor Cyan
Push-Location $apiDir
try {
    go vet ./internal/modules/integration/...
    if ($LASTEXITCODE -ne 0) {
        throw "go vet integration gagal (exit code $LASTEXITCODE)"
    }
    go build ./internal/modules/integration/...
    if ($LASTEXITCODE -ne 0) {
        throw "go build integration gagal (exit code $LASTEXITCODE)"
    }
    Write-Host "[OK] Modul integration lulus vet & build." -ForegroundColor Green
} finally {
    Pop-Location
}

Write-Host "3/3 Menjalankan npx tsc --noEmit di apps\web..." -ForegroundColor Cyan
Push-Location $webDir
try {
    npx tsc --noEmit
    if ($LASTEXITCODE -ne 0) {
        throw "TypeScript check gagal (exit code $LASTEXITCODE)"
    }
    Write-Host "[OK] TypeScript check lulus 0 error." -ForegroundColor Green
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "[SUKSES] Semua patch selesai!" -ForegroundColor Green
Write-Host "Langkah berikutnya:" -ForegroundColor Cyan
Write-Host "  1. Restart semua service: powershell -ExecutionPolicy Bypass -File `".\scripts\start-all.ps1`" -ForceRestart" -ForegroundColor Cyan
Write-Host "  2. Buka http://localhost:3002/settings/integrations -> Tab Jadwal & Sync -> klik Sync Now" -ForegroundColor Cyan
Write-Host "  3. Cek http://localhost:3002/master/employees dan http://localhost:3002/drivers/schedule" -ForegroundColor Cyan
