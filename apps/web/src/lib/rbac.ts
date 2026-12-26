import type { UserRole } from "./types";

export const ALL_ROLES: UserRole[] = [
  "SUPER_ADMIN",
  "ADMIN_GA",
  "APPROVER",
  "SECURITY",
  "DRIVER",
  "USER",
];

export const ROLE_LABELS: Record<UserRole, string> = {
  SUPER_ADMIN: "Super Admin / IT",
  ADMIN_GA: "Admin / GA",
  APPROVER: "Atasan / Approver",
  SECURITY: "Security Pos",
  DRIVER: "Supir",
  USER: "Karyawan",
};

export const PERMISSION_MODULE_LABELS: Record<string, string> = {
  command_center: "Command Center",
  booking: "Booking & Dispatch",
  handover: "Serah Terima QR",
  driver: "Supir & Jadwal",
  asset: "Enterprise Asset Management (EAM)",
  fleet: "Armada & Vendor",
  maintenance: "Perawatan & Insiden",
  finance: "BBM, Biaya & Laporan",
  master: "Master Data",
  system: "Sistem, RBAC & Integrasi",
  audit: "Audit & Privasi PII",
};

export type Permission =
  | "view:dashboard"
  | "view:board"
  | "view:kiosk"
  | "view:map"
  | "view:bookings"
  | "view:approvals"
  | "view:handover"
  | "view:drivers"
  | "view:assets"
  | "view:opname"
  | "view:erp_sync"
  | "view:fleet"
  | "view:vendors"
  | "view:issues"
  | "view:maintenance"
  | "view:incidents"
  | "view:fuel"
  | "view:expenses"
  | "view:master"
  | "view:settings_users"
  | "view:settings_integrations"
  | "view:settings_webhooks"
  | "view:settings_custom_fields"
  | "view:audit"
  | "action:create_booking"
  | "action:emergency_override"
  | "action:approve_booking"
  | "action:cancel_booking"
  | "action:swap_vehicle"
  | "action:manage_assets"
  | "action:execute_opname"
  | "action:manage_erp_sync"
  | "action:edit_master"
  | "action:manage_integrations"
  | "action:manage_users"
  | "action:manage_rbac"
  | "action:view_pii"
  | "action:handover_qr"
  | "action:report_issue"
  | "action:manage_wo"
  | "action:export_audit";

export const CANONICAL_PERMISSION_CODES: Record<Permission, string[]> = {
  "view:dashboard": ["dashboard:view"],
  "view:board": ["board:view"],
  "view:kiosk": ["board:kiosk"],
  "view:map": ["map:view"],
  "view:bookings": ["booking:view"],
  "view:approvals": ["booking:approve", "booking:dispatch", "booking:override"],
  "view:handover": ["handover:view", "handover:execute"],
  "view:drivers": ["driver:view"],
  "view:assets": ["asset:view"],
  "view:opname": ["opname:view", "opname:execute"],
  "view:erp_sync": ["erp_sync:view", "erp_sync:manage"],
  "view:fleet": ["fleet:view"],
  "view:vendors": ["vendor:view"],
  "view:issues": ["issue:view", "issue:report"],
  "view:maintenance": ["maintenance:view"],
  "view:incidents": ["incident:view", "incident:report"],
  "view:fuel": ["fuel:view", "fuel:manage"],
  "view:expenses": ["expense:view", "expense:manage"],
  "view:master": ["master:view"],
  "view:settings_users": ["users:view", "users:manage", "delegation:manage_self"],
  "view:settings_integrations": ["integration:view", "integration:manage"],
  "view:settings_webhooks": ["webhook:view", "webhook:manage"],
  "view:settings_custom_fields": ["custom_field:view", "custom_field:manage"],
  "view:audit": ["audit:view"],

  "action:create_booking": ["booking:create"],
  "action:emergency_override": ["booking:override"],
  "action:approve_booking": ["booking:approve"],
  "action:cancel_booking": ["booking:cancel"],
  "action:swap_vehicle": ["booking:swap_vehicle"],
  "action:manage_assets": ["asset:manage"],
  "action:execute_opname": ["opname:execute"],
  "action:manage_erp_sync": ["erp_sync:manage"],
  "action:edit_master": ["master:manage"],
  "action:manage_users": ["users:manage"],
  "action:manage_rbac": ["rbac:manage"],
  "action:manage_integrations": ["integration:manage", "webhook:manage"],
  "action:view_pii": ["pii:view"],
  "action:handover_qr": ["handover:execute"],
  "action:report_issue": ["issue:report"],
  "action:manage_wo": ["maintenance:manage"],
  "action:export_audit": ["audit:export"],
};

export interface PermissionDefinition {
  key: Permission;
  label: string;
  group: "Halaman" | "Aksi Kritis";
  description: string;
  roles: Record<UserRole, boolean>;
}

const r = (
  sa: boolean,
  ga: boolean,
  ap: boolean,
  sc: boolean,
  dr: boolean,
  us: boolean
): Record<UserRole, boolean> => ({
  SUPER_ADMIN: sa,
  ADMIN_GA: ga,
  APPROVER: ap,
  SECURITY: sc,
  DRIVER: dr,
  USER: us,
});

export const RBAC_MATRIX: PermissionDefinition[] = [
  { key: "view:dashboard", label: "Dashboard", group: "Halaman", description: "Exception-first KPI & alerts.", roles: r(true, true, true, true, false, true) },
  { key: "view:board", label: "Pool Station Board", group: "Halaman", description: "Gantt timeline jadwal unit.", roles: r(true, true, true, true, false, true) },
  { key: "view:kiosk", label: "Mode Kiosk", group: "Halaman", description: "Monitor Pos Security layar penuh.", roles: r(true, true, false, true, false, false) },
  { key: "view:map", label: "Live Fleet Map", group: "Halaman", description: "Peta GPS & Geofence.", roles: r(true, true, true, true, false, false) },
  { key: "view:bookings", label: "Motor Pool Bookings", group: "Halaman", description: "Daftar & pengajuan peminjaman.", roles: r(true, true, true, true, false, true) },
  { key: "view:approvals", label: "Antrean Approvals", group: "Halaman", description: "Persetujuan & delegasi SLA.", roles: r(true, true, true, false, false, false) },
  { key: "view:handover", label: "Serah Terima QR", group: "Halaman", description: "Check-Out/In QR & checklist dinamis.", roles: r(true, true, false, true, false, false) },
  { key: "view:drivers", label: "Jadwal Supir", group: "Halaman", description: "SHIFT/LEAVE/SICK HRIS supir.", roles: r(true, true, true, false, true, false) },
  { key: "view:assets", label: "Asset Register (EAM)", group: "Halaman", description: "Register aset lintas kategori & snapshot finansial ERP.", roles: r(true, true, true, true, false, false) },
  { key: "view:opname", label: "Stock Opname Aset QR", group: "Halaman", description: "Audit fisik aset & exception lokasi/custodian.", roles: r(true, true, true, true, false, false) },
  { key: "view:erp_sync", label: "Monitor Outbox ERP", group: "Halaman", description: "Antrean transaksi ke Business Objects ERP.", roles: r(true, true, false, false, false, false) },
  { key: "view:fleet", label: "Armada & Aset", group: "Halaman", description: "Kendaraan OWNED/RENTED & dokumen.", roles: r(true, true, true, true, false, false) },
  { key: "view:vendors", label: "Vendor Rental & Bengkel", group: "Halaman", description: "Daftar vendor & kontak darurat.", roles: r(true, true, true, false, false, false) },
  { key: "view:issues", label: "Issue Triage", group: "Halaman", description: "Backlog temuan & gabung ke WO.", roles: r(true, true, true, true, false, true) },
  { key: "view:maintenance", label: "Work Orders & PM", group: "Halaman", description: "Detail jasa/sparepart & garansi.", roles: r(true, true, true, true, false, false) },
  { key: "view:incidents", label: "Insiden & E-TLE", group: "Halaman", description: "Kecelakaan, klaim, & tilang.", roles: r(true, true, true, true, false, true) },
  { key: "view:fuel", label: "BBM & E-Toll", group: "Halaman", description: "Log pengisian BBM & saldo kartu.", roles: r(true, true, true, false, false, false) },
  { key: "view:expenses", label: "Biaya & TCO", group: "Halaman", description: "Rekap biaya & Cost Center.", roles: r(true, true, true, false, false, false) },
  { key: "view:master", label: "Master Data & Referensi", group: "Halaman", description: "Pools, Employees, Policies, Checklist, References.", roles: r(true, true, true, false, false, false) },
  { key: "view:settings_users", label: "User, Scopes, Plt & Kiosk", group: "Halaman", description: "RBAC 3.5D, delegasi, sesi & token kiosk.", roles: r(true, true, true, false, false, false) },
  { key: "view:settings_integrations", label: "Integration Hub", group: "Halaman", description: "Konektor HRIS, ERP, WA & Dry-Run.", roles: r(true, true, false, false, false, false) },
  { key: "view:settings_webhooks", label: "Webhooks & Delivery Logs", group: "Halaman", description: "Inbound/Outbound HMAC & Replay.", roles: r(true, true, false, false, false, false) },
  { key: "view:settings_custom_fields", label: "Custom Field Builder", group: "Halaman", description: "Definisi field dinamis per entitas.", roles: r(true, true, false, false, false, false) },
  { key: "view:audit", label: "Security & Audit Log", group: "Halaman", description: "Audit log immutable & export CSV.", roles: r(true, true, true, false, false, false) },

  { key: "action:create_booking", label: "Ajukan Booking", group: "Aksi Kritis", description: "SELF / INTERNAL / EXTERNAL.", roles: r(true, true, true, false, false, true) },
  { key: "action:emergency_override", label: "Booking Darurat (Override)", group: "Aksi Kritis", description: "Break-glass wajib alasan.", roles: r(true, true, false, false, false, false) },
  { key: "action:approve_booking", label: "Approve / Reject Booking", group: "Aksi Kritis", description: "Termasuk delegasi Plt aktif.", roles: r(true, true, true, false, false, false) },
  { key: "action:cancel_booking", label: "Batalkan Booking", group: "Aksi Kritis", description: "Sebelum status CHECKED_OUT.", roles: r(true, true, true, false, false, true) },
  { key: "action:swap_vehicle", label: "Swap / Relokasi Unit", group: "Aksi Kritis", description: "Wajib alasan & riwayat unit.", roles: r(true, true, false, false, false, false) },
  { key: "action:manage_assets", label: "Kelola Asset & Kirim Aksi ERP", group: "Aksi Kritis", description: "CRUD ast_assets & enqueue Transfer/Return/Retire.", roles: r(true, true, false, false, false, false) },
  { key: "action:execute_opname", label: "Eksekusi Scan Opname QR", group: "Aksi Kritis", description: "Catat scan fisik QR, kondisi & exception.", roles: r(true, true, false, true, false, false) },
  { key: "action:manage_erp_sync", label: "Sync Batch & Replay ERP Outbox", group: "Aksi Kritis", description: "Sinkronisasi ass_mstr & proses/replay outbox.", roles: r(true, false, false, false, false, false) },
  { key: "action:edit_master", label: "CRUD Master Data", group: "Aksi Kritis", description: "Ubah pools, policies, armada & refs.", roles: r(true, true, false, false, false, false) },
  { key: "action:manage_users", label: "Kelola Scopes & Kiosk", group: "Aksi Kritis", description: "Ubah RBAC 3.5D, revoke sesi/kiosk.", roles: r(true, true, false, false, false, false) },
  { key: "action:manage_rbac", label: "Kelola Role & Matriks RBAC", group: "Aksi Kritis", description: "Custom role & pemetaan permission.", roles: r(true, false, false, false, false, false) },
  { key: "action:manage_integrations", label: "CRUD Konektor & Webhooks", group: "Aksi Kritis", description: "Kredensial terenkripsi AES-256-GCM.", roles: r(true, false, false, false, false, false) },
  { key: "action:view_pii", label: "Akses PII KTP/SIM", group: "Aksi Kritis", description: "Mencatat PII_VIEWED ke audit log.", roles: r(true, true, true, true, false, false) },
  { key: "action:handover_qr", label: "Check-Out/In QR", group: "Aksi Kritis", description: "Scan QR, odometer, GPS & checklist.", roles: r(true, true, false, true, true, false) },
  { key: "action:report_issue", label: "Lapor Issue", group: "Aksi Kritis", description: "Temuan lapangan & unsafe-to-drive.", roles: r(true, true, true, true, true, true) },
  { key: "action:manage_wo", label: "Kelola Work Order & Items", group: "Aksi Kritis", description: "Konversi issue & line items.", roles: r(true, true, false, false, false, false) },
  { key: "action:export_audit", label: "Ekspor Audit Log CSV", group: "Aksi Kritis", description: "Unduh CSV aud_audit_logs.", roles: r(true, false, false, false, false, false) },
];

const MATRIX_MAP = new Map<Permission, Record<UserRole, boolean>>(
  RBAC_MATRIX.map((p) => [p.key, p.roles])
);

export function hasPermission(role: UserRole, permission: Permission): boolean {
  return Boolean(MATRIX_MAP.get(permission)?.[role]);
}

export function hasEffectivePermission(
  role: UserRole,
  permission: Permission,
  effectivePermissions: string[] | null,
  deniedPermissions: string[] = []
): boolean {
  if (role === "SUPER_ADMIN") return true;
  if (!effectivePermissions) {
    return hasPermission(role, permission);
  }

  const effSet = new Set(effectivePermissions.map((p) => p.toLowerCase().trim()));
  const denySet = new Set(deniedPermissions.map((d) => d.toLowerCase().trim()));
  const accepted = CANONICAL_PERMISSION_CODES[permission] ?? [permission];

  return accepted.some((code) => {
    const cl = code.toLowerCase();
    if (denySet.has(cl)) return false;
    return effSet.has("*") || effSet.has(cl);
  });
}

export function hasCanonicalPermission(
  roles: string[],
  code: string,
  effectivePermissions: string[] | null,
  deniedPermissions: string[] = []
): boolean {
  if (roles.some((item) => item.toUpperCase() === "SUPER_ADMIN")) return true;
  if (!effectivePermissions) return false;

  const target = code.toLowerCase().trim();
  if (deniedPermissions.some((d) => d.toLowerCase().trim() === target)) {
    return false;
  }
  return effectivePermissions.some((p) => {
    const pl = p.toLowerCase().trim();
    return pl === "*" || pl === target;
  });
}

export function getCanonicalCodesFor(permission: Permission): string[] {
  return CANONICAL_PERMISSION_CODES[permission] ?? [permission];
}
