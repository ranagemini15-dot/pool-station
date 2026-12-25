package hris

import "time"

type APIResponse struct {
	Success bool      `json:"success"`
	Data    any       `json:"data,omitempty"`
	Meta    any       `json:"meta,omitempty"`
	Error   *APIError `json:"error,omitempty"`
}

type APIError struct {
	Code    string `json:"code"`
	Message string `json:"message"`
}

type Employee struct {
	EmpID               int64    `json:"emp_id"`
	EmpOID              string   `json:"emp_oid"`
	EmployeeID          string   `json:"employee_id"`
	FirstName           string   `json:"emp_fname"`
	MiddleName          *string  `json:"emp_mname,omitempty"`
	FullName            string   `json:"full_name"`
	Email               string   `json:"email"`
	EmailRaw            *string  `json:"email_raw"`
	EmailIsFallback     bool     `json:"email_is_fallback"`
	EmailIsDuplicate    bool     `json:"email_is_duplicate"`
	Phone               *string  `json:"phone"`
	PhoneIsDuplicate    bool     `json:"phone_is_duplicate"`
	EmpEnID             *int64   `json:"emp_en_id"`
	EnCode              *string  `json:"en_code"`
	EntityName          *string  `json:"entity_name"`
	EmpAreaID           *int64   `json:"emp_area_id"`
	EmpDirektorat       *string  `json:"emp_direktorat"`
	EmpDivisi           *string  `json:"emp_divisi"`
	EmpDepartemen       *string  `json:"emp_departemen"`
	JobTitle            *string  `json:"job_title"`
	EmpJabatan          *int64   `json:"emp_jabatan"`
	JabatanName         *string  `json:"hrjbt_name"`
	JabatanRank         *float64 `json:"hrjbt_rank"`
	RoleLevel           string   `json:"role_level"`
	IsDirector          bool     `json:"is_director"`
	IsApproverCandidate bool     `json:"is_approver_candidate"`
	EmpPangkatID        *float64 `json:"emp_pangkat_id"`
	PangkatName         *string  `json:"pangkat_name"`
	EmpHirarki          *int64   `json:"emp_hirarki"`
	MissingHierarchy    bool     `json:"missing_hierarchy"`
	EmpWorkGroup        *string  `json:"emp_work_group"`
	EmpIDFinger         *int64   `json:"emp_id_finger"`
	EmpHRStatusID       *int64   `json:"emp_hrstatus_id"`
	NormalizedStatus    string   `json:"normalized_status"`
	EmpTglMasuk         *string  `json:"emp_tgl_masuk"`
	EmpTglKeluar        *string  `json:"emp_tgl_keluar"`
	UpdatedAt           *string  `json:"updated_at"`
}

type Driver struct {
	EmpID          int64   `json:"emp_id"`
	EmployeeID     string  `json:"employee_id"`
	FirstName      string  `json:"emp_fname"`
	MiddleName     *string `json:"emp_mname,omitempty"`
	FullName       string  `json:"full_name"`
	Phone          *string `json:"phone"`
	EmpEnID        *int64  `json:"emp_en_id"`
	EnCode         *string `json:"en_code"`
	EntityName     *string `json:"entity_name"`
	EmpAreaID      *int64  `json:"emp_area_id"`
	EmpDirektorat  *string `json:"emp_direktorat"`
	EmpDivisi      *string `json:"emp_divisi"`
	EmpDepartemen  *string `json:"emp_departemen"`
	PosisiEmpMstr  *string `json:"posisi_emp_mstr"`
	PosisiHRPosisi *string `json:"posisi_hr_posisi"`
	EmpHirarki     *int64  `json:"emp_hirarki"`
	EmpWorkGroup   *string `json:"emp_work_group"`
	EmpIDFinger    *int64  `json:"emp_id_finger"`
	EmpActive      string  `json:"emp_active"`
	IsAvailable    bool    `json:"is_available"`
	UpdatedAt      *string `json:"updated_at"`
}

type AttendanceItem struct {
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

type HierarchyItem struct {
	EmpID                int64   `json:"emp_id"`
	EmployeeID           string  `json:"employee_id"`
	FullName             string  `json:"full_name"`
	EmpEnID              *int64  `json:"emp_en_id"`
	EmpHirarki           *int64  `json:"emp_hirarki"`
	EmpPosisi            *string `json:"emp_posisi"`
	MissingHierarchy     bool    `json:"missing_hierarchy"`
	SupervisorEmpID      *int64  `json:"supervisor_emp_id"`
	SupervisorEmployeeID *string `json:"supervisor_employee_id"`
	SupervisorName       *string `json:"supervisor_name"`
	SupervisorEnID       *int64  `json:"supervisor_en_id"`
	SupervisorPosisi     *string `json:"supervisor_posisi"`
	SupervisorJabatan    *int64  `json:"supervisor_jabatan"`
	ApproverNodeName     *string `json:"approver_node_name"`
	HierarchyHops        *int64  `json:"hierarchy_hops"`
}

type LookupBundle struct {
	PengajuanStatus []CodeItem      `json:"pengajuan_status"`
	PengajuanType   []CodeItem      `json:"pengajuan_type"`
	KetTidakMasuk   []CodeItem      `json:"hr_ket_tdk_msk"`
	StatusSakit     []CodeItem      `json:"hr_status_sakit"`
	ShiftCodes      []ShiftCodeItem `json:"shift_code_mstr"`
	WorkGroups      []WorkGroupItem `json:"hr_work_group"`
}

type CodeItem struct {
	Code   string  `json:"code"`
	Desc   *string `json:"desc"`
	Active *string `json:"active,omitempty"`
}

type ShiftCodeItem struct {
	ShiftCode          string  `json:"shift_code"`
	ShiftName          *string `json:"shift_name"`
	ShiftMasuk         *string `json:"shift_masuk"`
	ShiftPulang        *string `json:"shift_pulang"`
	ShiftLibur         *string `json:"shift_libur"`
	ShiftLiburNasional *string `json:"shift_libur_nasional"`
}

type WorkGroupItem struct {
	WGID     string  `json:"wg_id"`
	WGDesc   *string `json:"wg_desc"`
	WGActive *string `json:"wg_active"`
	UseShift *string `json:"use_shift"`
}

type EmployeeFilter struct {
	EnID         *int64
	UpdatedSince *time.Time
	RoleType     string
	Search       string
	Limit        int
	Offset       int
}

type DriverFilter struct {
	EnID         *int64
	EmpID        *int64
	UpdatedSince *time.Time
}

type AttendanceFilter struct {
	From  string
	To    string
	EmpID *int64
}

type HierarchyFilter struct {
	EnID  *int64
	EmpID *int64
}
