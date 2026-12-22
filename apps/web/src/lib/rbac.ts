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

export type Permission =
  | "view:dashboard"
  | "view:board"
  | "view:kiosk"
  | "view:map"
  | "view:bookings"
  | "view:approvals"
  | "view:handover"
  | "view:drivers"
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
  | "action:edit_master"
  | "action:manage_integrations"
  | "action:manage_users"
  | "action:view_pii"
  | "action:handover_qr"
  | "action:report_issue"
  | "action:manage_wo";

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
  { key: "view:dashboard", label: "Dashboard", group: "Halaman", description: "Exception-first KPI & alerts.", roles: r(true, true, true, true, true, true) },
  { key: "view:board", label: "Pool Station Board", group: "Halaman", description: "Gantt timeline jadwal unit.", roles: r(true, true, true, true, true, true) },
  { key: "view:kiosk", label: "Mode Kiosk", group: "Halaman", description: "Monitor Pos Security layar penuh.", roles: r(true, true, false, true, false, false) },
  { key: "view:map", label: "Live Fleet Map", group: "Halaman", description: "Peta GPS & Geofence.", roles: r(true, true, true, true, false, false) },
  { key: "view:bookings", label: "Motor Pool Bookings", group: "Halaman", description: "Daftar & pengajuan peminjaman.", roles: r(true, true, true, false, false, true) },
  { key: "view:approvals", label: "Antrean Approvals", group: "Halaman", description: "Persetujuan & delegasi SLA.", roles: r(true, true, true, false, false, false) },
  { key: "view:handover", label: "Serah Terima QR", group: "Halaman", description: "Check-Out/In QR & checklist dinamis.", roles: r(true, true, false, true, true, false) },
  { key: "view:drivers", label: "Jadwal Supir", group: "Halaman", description: "SHIFT/LEAVE/SICK HRIS supir.", roles: r(true, true, true, false, true, false) },
  { key: "view:fleet", label: "Armada & Aset", group: "Halaman", description: "Kendaraan OWNED/RENTED & dokumen.", roles: r(true, true, true, true, false, false) },
  { key: "view:vendors", label: "Vendor Rental & Bengkel", group: "Halaman", description: "Daftar vendor & kontak darurat.", roles: r(true, true, true, false, false, false) },
  { key: "view:issues", label: "Issue Triage", group: "Halaman", description: "Backlog temuan & gabung ke WO.", roles: r(true, true, true, true, true, true) },
  { key: "view:maintenance", label: "Work Orders & PM", group: "Halaman", description: "Detail jasa/sparepart & garansi.", roles: r(true, true, true, true, false, false) },
  { key: "view:incidents", label: "Insiden & E-TLE", group: "Halaman", description: "Kecelakaan, klaim, & tilang.", roles: r(true, true, true, true, true, true) },
  { key: "view:fuel", label: "BBM & E-Toll", group: "Halaman", description: "Log pengisian BBM & saldo kartu.", roles: r(true, true, true, false, true, false) },
  { key: "view:expenses", label: "Biaya & TCO", group: "Halaman", description: "Rekap biaya & Cost Center.", roles: r(true, true, true, false, true, false) },
  { key: "view:master", label: "Master Data & Referensi", group: "Halaman", description: "Pools, Employees, Policies, Checklist, References.", roles: r(true, true, true, false, false, false) },
  { key: "view:settings_users", label: "User, Scopes, Plt & Kiosk", group: "Halaman", description: "RBAC 3D, delegasi, sesi & token kiosk.", roles: r(true, true, true, false, false, false) },
  { key: "view:settings_integrations", label: "Integration Hub", group: "Halaman", description: "Konektor HRIS, ERP, WA & Dry-Run.", roles: r(true, true, false, false, false, false) },
  { key: "view:settings_webhooks", label: "Webhooks & Delivery Logs", group: "Halaman", description: "Inbound/Outbound HMAC & Replay.", roles: r(true, true, false, false, false, false) },
  { key: "view:settings_custom_fields", label: "Custom Field Builder", group: "Halaman", description: "Definisi field dinamis per entitas.", roles: r(true, false, false, false, false, false) },
  { key: "view:audit", label: "Security & Audit Log", group: "Halaman", description: "Audit log immutable & export CSV.", roles: r(true, true, true, false, false, false) },

  { key: "action:create_booking", label: "Ajukan Booking", group: "Aksi Kritis", description: "SELF / INTERNAL / EXTERNAL.", roles: r(true, true, true, false, false, true) },
  { key: "action:emergency_override", label: "Booking Darurat (Override)", group: "Aksi Kritis", description: "Break-glass wajib alasan.", roles: r(true, true, false, false, false, false) },
  { key: "action:approve_booking", label: "Approve / Reject Booking", group: "Aksi Kritis", description: "Termasuk delegasi Plt aktif.", roles: r(true, true, true, false, false, false) },
  { key: "action:cancel_booking", label: "Batalkan Booking", group: "Aksi Kritis", description: "Sebelum status CHECKED_OUT.", roles: r(true, true, true, false, false, true) },
  { key: "action:swap_vehicle", label: "Swap / Relokasi Unit", group: "Aksi Kritis", description: "Wajib alasan & riwayat unit.", roles: r(true, true, false, false, false, false) },
  { key: "action:edit_master", label: "CRUD Master Data", group: "Aksi Kritis", description: "Ubah pools, policies, armada & refs.", roles: r(true, true, false, false, false, false) },
  { key: "action:manage_users", label: "Kelola Scopes & Kiosk", group: "Aksi Kritis", description: "Ubah RBAC 3D, revoke sesi/kiosk.", roles: r(true, true, false, false, false, false) },
  { key: "action:manage_integrations", label: "CRUD Konektor & Webhooks", group: "Aksi Kritis", description: "Kredensial terenkripsi AES-256-GCM.", roles: r(true, false, false, false, false, false) },
  { key: "action:view_pii", label: "Akses PII KTP/SIM", group: "Aksi Kritis", description: "Mencatat PII_VIEWED ke audit log.", roles: r(true, true, true, true, false, false) },
  { key: "action:handover_qr", label: "Check-Out/In QR", group: "Aksi Kritis", description: "Scan QR, odometer, GPS & checklist.", roles: r(true, true, false, true, true, false) },
  { key: "action:report_issue", label: "Lapor Issue", group: "Aksi Kritis", description: "Temuan lapangan & unsafe-to-drive.", roles: r(true, true, true, true, true, true) },
  { key: "action:manage_wo", label: "Kelola Work Order & Items", group: "Aksi Kritis", description: "Konversi issue & line items.", roles: r(true, true, false, false, false, false) },
];

const MATRIX_MAP = new Map<Permission, Record<UserRole, boolean>>(
  RBAC_MATRIX.map((p) => [p.key, p.roles])
);

export function hasPermission(role: UserRole, permission: Permission): boolean {
  return Boolean(MATRIX_MAP.get(permission)?.[role]);
}
