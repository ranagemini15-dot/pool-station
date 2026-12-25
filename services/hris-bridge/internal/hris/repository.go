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
        TRIM(COALESCE(e.emp_fname, '')) AS emp_fname,
        NULLIF(TRIM(COALESCE(e.emp_mname, '')), '') AS emp_mname,
        COALESCE(
            NULLIF(TRIM(REGEXP_REPLACE(
                COALESCE(e.emp_fname, '') ||
                CASE
                    WHEN NULLIF(TRIM(COALESCE(e.emp_lname, '')), '') IS NOT NULL
                     AND POSITION(LOWER(TRIM(e.emp_lname)) IN LOWER(COALESCE(e.emp_fname, ''))) = 0
                    THEN ' ' || TRIM(e.emp_lname)
                    ELSE ''
                END,
                '\s+', ' ', 'g'
            )), ''),
            NULLIF(TRIM(COALESCE(e.emp_mname, '')), ''),
            e.emp_id::text
        ) AS full_name,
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
        emp_fname,
        emp_mname,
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
    emp_id, emp_oid, employee_id, emp_fname, emp_mname, full_name,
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
			middleName                                               sql.NullString
			emailRaw, phone, enCode, entityName                      sql.NullString
			direktorat, divisi, departemen, jobTitle                 sql.NullString
			jabatanName, pangkatName, workGroup                      sql.NullString
			enID, areaID, jabatanID, hirarkiID, fingerID, hrStatusID sql.NullInt64
			jabatanRank, pangkatID                                   sql.NullFloat64
			tglMasuk, tglKeluar, updatedAt                           sql.NullTime
		)
		if err := rows.Scan(
			&it.EmpID, &it.EmpOID, &it.EmployeeID, &it.FirstName, &middleName, &it.FullName,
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
		it.MiddleName = nullStr(middleName)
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
        TRIM(COALESCE(e.emp_fname, '')) AS emp_fname,
        NULLIF(TRIM(COALESCE(e.emp_mname, '')), '') AS emp_mname,
        COALESCE(
            NULLIF(TRIM(REGEXP_REPLACE(
                COALESCE(e.emp_fname, '') ||
                CASE
                    WHEN NULLIF(TRIM(COALESCE(e.emp_lname, '')), '') IS NOT NULL
                     AND POSITION(LOWER(TRIM(e.emp_lname)) IN LOWER(COALESCE(e.emp_fname, ''))) = 0
                    THEN ' ' || TRIM(e.emp_lname)
                    ELSE ''
                END,
                '\s+', ' ', 'g'
            )), ''),
            NULLIF(TRIM(COALESCE(e.emp_mname, '')), ''),
            e.emp_id::text
        ) AS full_name,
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
    emp_fname,
    emp_mname,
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
			middleName                        sql.NullString
			phone, enCode, entityName         sql.NullString
			direktorat, divisi, departemen    sql.NullString
			posisiEmp, posisiHR, workGroup    sql.NullString
			enID, areaID, hirarkiID, fingerID sql.NullInt64
			updatedAt                         sql.NullTime
		)
		if err := rows.Scan(
			&it.EmpID, &it.EmployeeID, &it.FirstName, &middleName, &it.FullName, &phone,
			&enID, &enCode, &entityName, &areaID,
			&direktorat, &divisi, &departemen,
			&posisiEmp, &posisiHR,
			&hirarkiID, &workGroup, &fingerID,
			&it.EmpActive, &it.IsAvailable, &updatedAt,
		); err != nil {
			return nil, err
		}
		it.MiddleName = nullStr(middleName)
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
        COALESCE(
            NULLIF(TRIM(REGEXP_REPLACE(
                COALESCE(e.emp_fname, '') ||
                CASE
                    WHEN NULLIF(TRIM(COALESCE(e.emp_lname, '')), '') IS NOT NULL
                     AND POSITION(LOWER(TRIM(e.emp_lname)) IN LOWER(COALESCE(e.emp_fname, ''))) = 0
                    THEN ' ' || TRIM(e.emp_lname)
                    ELSE ''
                END,
                '\s+', ' ', 'g'
            )), ''),
            NULLIF(TRIM(COALESCE(e.emp_mname, '')), ''),
            e.emp_id::text
        ) AS full_name,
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
