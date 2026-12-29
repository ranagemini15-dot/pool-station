/**
 * Centralized Design Tokens & Semantic Status Mapping for Pool Station (Web).
 * Follows docs/DESIGN.md v2.7 (MedServ Deep Teal Enterprise Edition).
 * Hex values are ONLY declared here and mirrored as HSL CSS variables in globals.css.
 */

export const DESIGN_TOKENS = {
  fonts: {
    heading: '"Plus Jakarta Sans", "Inter", ui-sans-serif, system-ui, sans-serif',
    body: '"Inter", "Plus Jakarta Sans", ui-sans-serif, system-ui, sans-serif',
  },
  spacing: {
    1: "4px",
    2: "8px",
    3: "12px",
    4: "16px",
    5: "20px",
    6: "24px",
    8: "32px",
  },
  radius: {
    md: "6px",
    lg: "8px",
    xl: "12px",
    pill: "9999px",
  },
  neutrals: {
    bgCanvas: "#F6F9FA",
    bgSurface: "#FFFFFF",
    bgSubtle: "#F8FAFB",
    borderDefault: "#E2ECEF",
    textPrimary: "#0F172A",
    textSecondary: "#475569",
    textMuted: "#8DA0B5",
    brandPrimary: "#0E7C86",
    brandPrimaryHover: "#0B666F",
    brandTint: "#EDF7F8",
    brandAccent: "#0E7C86",
    actionDecline: "#E34F26",
    tooltipDark: "#111827",
  },
  semanticColors: {
    AVAILABLE: "#16A34A",
    DUE_SOON: "#F59E0B",
    BOOKED: "#2563EB",
    IN_USE: "#2563EB",
    MAINTENANCE: "#F97316",
    OVERDUE: "#DC2626",
    ALERT: "#DC2626",
    OUT_OF_SERVICE: "#64748B",
  },
} as const;

export type SemanticStatusTone =
  | "available"
  | "due-soon"
  | "booked"
  | "maintenance"
  | "overdue"
  | "out-of-service";

export interface StatusMeta {
  label: string;
  tone: SemanticStatusTone;
  badgeClass: string;
  dotClass: string;
  barClass: string;
  borderClass: string;
}

const TONE_CLASSES: Record<
  SemanticStatusTone,
  Pick<StatusMeta, "badgeClass" | "dotClass" | "barClass" | "borderClass">
> = {
  available: {
    badgeClass:
      "bg-status-available-soft text-status-available border-status-available/30",
    dotClass: "bg-status-available",
    barClass:
      "bg-status-available-soft text-status-available border-status-available/40",
    borderClass: "border-status-available/30",
  },
  "due-soon": {
    badgeClass:
      "bg-status-due-soon-soft text-status-due-soon border-status-due-soon/30",
    dotClass: "bg-status-due-soon",
    barClass:
      "bg-status-due-soon-soft text-status-due-soon border-status-due-soon/40",
    borderClass: "border-status-due-soon/30",
  },
  booked: {
    badgeClass:
      "bg-status-booked-soft text-status-booked border-status-booked/30",
    dotClass: "bg-status-booked",
    barClass:
      "bg-status-booked-soft text-status-booked border-status-booked/40",
    borderClass: "border-status-booked/30",
  },
  maintenance: {
    badgeClass:
      "bg-status-maintenance-soft text-status-maintenance border-status-maintenance/30",
    dotClass: "bg-status-maintenance",
    barClass:
      "bg-status-maintenance-soft text-status-maintenance border-status-maintenance/40",
    borderClass: "border-status-maintenance/30",
  },
  overdue: {
    badgeClass:
      "bg-status-overdue-soft text-status-overdue border-status-overdue/30",
    dotClass: "bg-status-overdue",
    barClass:
      "bg-status-overdue-soft text-status-overdue border-status-overdue/40",
    borderClass: "border-status-overdue/30",
  },
  "out-of-service": {
    badgeClass:
      "bg-status-out-of-service-soft text-status-out-of-service border-status-out-of-service/30",
    dotClass: "bg-status-out-of-service",
    barClass:
      "bg-status-out-of-service-soft text-status-out-of-service border-status-out-of-service/40",
    borderClass: "border-status-out-of-service/30",
  },
};

export const STATUS_META: Record<string, StatusMeta> = {
  AVAILABLE: { label: "Tersedia", tone: "available", ...TONE_CLASSES.available },
  DUE_SOON: { label: "Due Soon", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  BOOKED: { label: "Dipesan", tone: "booked", ...TONE_CLASSES.booked },
  IN_USE: { label: "Digunakan", tone: "booked", ...TONE_CLASSES.booked },
  MAINTENANCE: { label: "Maintenance", tone: "maintenance", ...TONE_CLASSES.maintenance },
  OVERDUE: { label: "Overdue", tone: "overdue", ...TONE_CLASSES.overdue },
  OUT_OF_SERVICE: { label: "Nonaktif", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  REPLACEMENT: { label: "Unit Pengganti", tone: "due-soon", ...TONE_CLASSES["due-soon"] },

  DRAFT: { label: "Draft", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  PENDING_APPROVAL: { label: "Menunggu Approval", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  SCHEDULED: { label: "Dijadwalkan", tone: "booked", ...TONE_CLASSES.booked },
  APPROVED: { label: "Disetujui", tone: "booked", ...TONE_CLASSES.booked },
  REJECTED: { label: "Ditolak", tone: "overdue", ...TONE_CLASSES.overdue },
  CHECKED_OUT: { label: "Sedang Jalan", tone: "booked", ...TONE_CLASSES.booked },
  CHECKED_IN: { label: "Kembali", tone: "available", ...TONE_CLASSES.available },
  COMPLETED: { label: "Selesai", tone: "available", ...TONE_CLASSES.available },
  CANCELLED: { label: "Dibatalkan", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  AUTO_RELEASED: { label: "Rilis Otomatis", tone: "maintenance", ...TONE_CLASSES.maintenance },

  OPEN: { label: "Terbuka", tone: "maintenance", ...TONE_CLASSES.maintenance },
  IN_PROGRESS: { label: "Dikerjakan", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  WAITING_PARTS: { label: "Tunggu Part", tone: "due-soon", ...TONE_CLASSES["due-soon"] },

  GO: { label: "GO · Layak Jalan", tone: "available", ...TONE_CLASSES.available },
  GO_WITH_DEFECT: { label: "GO + Defect", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  NO_GO: { label: "NO GO · Terkunci", tone: "overdue", ...TONE_CLASSES.overdue },

  OWNED: { label: "OWNED", tone: "available", ...TONE_CLASSES.available },
  RENTED: { label: "RENTED", tone: "booked", ...TONE_CLASSES.booked },

  ACTIVE: { label: "Aktif", tone: "available", ...TONE_CLASSES.available },
  RESIGNED: { label: "Resign", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  INACTIVE: { label: "Nonaktif", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  SUSPENDED: { label: "Suspend", tone: "overdue", ...TONE_CLASSES.overdue },
  SHIFT: { label: "SHIFT", tone: "available", ...TONE_CLASSES.available },
  LEAVE: { label: "CUTI", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  SICK: { label: "SAKIT", tone: "overdue", ...TONE_CLASSES.overdue },
  PERMIT: { label: "IZIN", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  OFF: { label: "OFF", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  EXPIRED: { label: "Kadaluarsa", tone: "overdue", ...TONE_CLASSES.overdue },

  EXIT_ZONE: { label: "Keluar Zona", tone: "overdue", ...TONE_CLASSES.overdue },
  AFTER_HOURS: { label: "Luar Jam Kerja", tone: "overdue", ...TONE_CLASSES.overdue },
  ALERT: { label: "Alert", tone: "overdue", ...TONE_CLASSES.overdue },

  CRITICAL: { label: "CRITICAL", tone: "overdue", ...TONE_CLASSES.overdue },
  HIGH: { label: "HIGH", tone: "maintenance", ...TONE_CLASSES.maintenance },
  MEDIUM: { label: "MEDIUM", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  LOW: { label: "LOW", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  TRIAGED: { label: "Triaged", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  IN_WORK_ORDER: { label: "Di Work Order", tone: "maintenance", ...TONE_CLASSES.maintenance },
  RESOLVED: { label: "Selesai", tone: "available", ...TONE_CLASSES.available },
  CLOSED: { label: "Ditutup", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  WONT_FIX: { label: "Tidak Diperbaiki", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },

  CONNECTED: { label: "Terhubung", tone: "available", ...TONE_CLASSES.available },
  SUCCESS: { label: "Sukses", tone: "available", ...TONE_CLASSES.available },
  PARTIAL: { label: "Sebagian", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  FAILED: { label: "Gagal", tone: "overdue", ...TONE_CLASSES.overdue },
  DELIVERED: { label: "Terkirim", tone: "available", ...TONE_CLASSES.available },
  RETRYING: { label: "Retry", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  PENDING: { label: "Pending", tone: "booked", ...TONE_CLASSES.booked },
  DEAD_LETTER: { label: "Dead Letter", tone: "overdue", ...TONE_CLASSES.overdue },
  INBOUND: { label: "INBOUND", tone: "booked", ...TONE_CLASSES.booked },
  OUTBOUND: { label: "OUTBOUND", tone: "available", ...TONE_CLASSES.available },

  PAID: { label: "Lunas", tone: "available", ...TONE_CLASSES.available },
  UNPAID: { label: "Belum Bayar", tone: "overdue", ...TONE_CLASSES.overdue },
  DISPUTED: { label: "Sengketa", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  ACCIDENT: { label: "Kecelakaan", tone: "overdue", ...TONE_CLASSES.overdue },
  BREAKDOWN: { label: "Mogok", tone: "maintenance", ...TONE_CLASSES.maintenance },
  DAMAGE: { label: "Kerusakan", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  THEFT: { label: "Kehilangan", tone: "overdue", ...TONE_CLASSES.overdue },

  KIOSK_DEVICE: { label: "KIOSK", tone: "booked", ...TONE_CLASSES.booked },
  WEB: { label: "WEB", tone: "available", ...TONE_CLASSES.available },
  MOBILE: { label: "MOBILE", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  API_TOKEN: { label: "API", tone: "out-of-service", ...TONE_CLASSES["out-of-service"] },
  REVOKED: { label: "Dicabut", tone: "overdue", ...TONE_CLASSES.overdue },
  OWNERSHIP: { label: "Ownership", tone: "booked", ...TONE_CLASSES.booked },
  DEPARTMENT: { label: "Divisi", tone: "due-soon", ...TONE_CLASSES["due-soon"] },
  POOL: { label: "Pool", tone: "available", ...TONE_CLASSES.available },
  ALL_TENANT: { label: "All Tenant", tone: "booked", ...TONE_CLASSES.booked },
};

export function getStatusMeta(status: string): StatusMeta {
  const key = (status || "").toUpperCase();
  return (
    STATUS_META[key] ?? {
      label: status || "Tidak Diketahui",
      tone: "out-of-service",
      ...TONE_CLASSES["out-of-service"],
    }
  );
}
