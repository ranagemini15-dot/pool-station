import {
  AlertTriangle,
  Boxes,
  Building2,
  CalendarClock,
  CalendarRange,
  CarFront,
  CheckSquare,
  CircleDot,
  ClipboardCheck,
  Database,
  FileScan,
  Fuel,
  LayoutDashboard,
  ListChecks,
  type LucideIcon,
  MapPin,
  PieChart,
  PlugZap,
  QrCode,
  ReceiptText,
  Settings2,
  Shield,
  ShieldCheck,
  SlidersHorizontal,
  UserCog,
  Users,
  Webhook as WebhookIcon,
  Wrench,
  Zap,
} from "lucide-react";
import type { Permission } from "./rbac";

export type NavZone = "OPERATIONAL" | "ADMIN";

export interface NavItem {
  href: string;
  label: string;
  icon: LucideIcon;
  permission: Permission;
  description: string;
  keywords: string[];
}

export interface NavGroup {
  id: string;
  title: string;
  shortLabel: string;
  zone: NavZone;
  icon: LucideIcon;
  defaultOpen: boolean;
  items: NavItem[];
}

export interface SearchableNavItem extends NavItem {
  group: string;
}

export const NAV_ZONE_LABELS: Record<NavZone, string> = {
  OPERATIONAL: "Operasional Harian",
  ADMIN: "Data Master & Pengaturan",
};

/**
 * Satu sumber kebenaran navigasi Web Admin Pool Station:
 * - Digunakan serentak oleh Expanded Sidebar, Collapsed Icon Rail (6 ikon sinkron 1-ke-1),
 *   Mobile Drawer, Breadcrumb Header, dan Command Palette (Ctrl+K).
 */
export const NAV_GROUPS: NavGroup[] = [
  {
    id: "monitor",
    title: "Pantau Harian",
    shortLabel: "Pantau Harian",
    zone: "OPERATIONAL",
    icon: LayoutDashboard,
    defaultOpen: true,
    items: [
      {
        href: "/dashboard",
        label: "Ringkasan Hari Ini",
        icon: LayoutDashboard,
        permission: "view:dashboard",
        description: "KPI armada, antrean tindakan, dan peringatan mendesak.",
        keywords: [
          "dashboard",
          "kpi",
          "ringkasan",
          "alert",
          "peringatan",
          "harian",
          "beranda",
        ],
      },
      {
        href: "/board",
        label: "Papan Jadwal Pool",
        icon: CalendarClock,
        permission: "view:board",
        description: "Timeline alokasi unit, drag reschedule, dan mode kiosk.",
        keywords: [
          "board",
          "kalender",
          "jadwal",
          "timeline",
          "kiosk",
          "slot",
          "alokasi",
          "reschedule",
          "drag",
        ],
      },
      {
        href: "/map",
        label: "Peta Armada Live",
        icon: MapPin,
        permission: "view:map",
        description: "Lokasi GPS real-time, histori rute, dan batas geofence.",
        keywords: [
          "map",
          "peta",
          "gps",
          "live",
          "lokasi",
          "rute",
          "geofence",
          "osm",
          "lacak",
        ],
      },
    ],
  },
  {
    id: "dispatch",
    title: "Pemesanan & Perjalanan",
    shortLabel: "Pemesanan & Trip",
    zone: "OPERATIONAL",
    icon: CalendarRange,
    defaultOpen: true,
    items: [
      {
        href: "/bookings",
        label: "Daftar Booking",
        icon: CalendarRange,
        permission: "view:bookings",
        description: "Semua pengajuan peminjaman kendaraan & surat jalan.",
        keywords: [
          "booking",
          "pinjam",
          "pesan",
          "mobil",
          "perjalanan",
          "trip",
          "surat jalan",
          "carpool",
        ],
      },
      {
        href: "/approvals",
        label: "Persetujuan (Approval)",
        icon: CheckSquare,
        permission: "view:approvals",
        description: "Setujui, tolak, override darurat, dan delegasi Plt.",
        keywords: [
          "approval",
          "setuju",
          "tolak",
          "override",
          "darurat",
          "delegasi",
          "plt",
          "antrean",
        ],
      },
      {
        href: "/drivers/schedule",
        label: "Penugasan & Jadwal Supir",
        icon: Users,
        permission: "view:drivers",
        description: "Kalender supir, banding tugas, dan pantau fatigue.",
        keywords: [
          "supir",
          "driver",
          "jadwal",
          "banding",
          "appeal",
          "fatigue",
          "tugas",
          "pengemudi",
        ],
      },
      {
        href: "/handover",
        label: "Pos Gate & Serah Terima QR",
        icon: QrCode,
        permission: "view:handover",
        description: "Check-out/in QR security, kunci, dan verifikasi foto.",
        keywords: [
          "handover",
          "serah terima",
          "qr",
          "barcode",
          "gate",
          "security",
          "checkout",
          "checkin",
          "kunci",
          "preflight",
          "postflight",
        ],
      },
    ],
  },
  {
    id: "finance",
    title: "Biaya & Laporan",
    shortLabel: "Biaya & Laporan",
    zone: "OPERATIONAL",
    icon: PieChart,
    defaultOpen: true,
    items: [
      {
        href: "/reports",
        label: "Laporan Perjalanan & TCO",
        icon: PieChart,
        permission: "view:expenses",
        description: "Dossier Pre/Post-Flight, efisiensi BBM, dan ranking TCO.",
        keywords: [
          "laporan",
          "report",
          "tco",
          "efisiensi",
          "boros",
          "km/l",
          "preflight",
          "postflight",
          "dossier",
          "rekap",
          "export",
          "csv",
          "cetak",
        ],
      },
      {
        href: "/expenses",
        label: "Biaya Perjalanan & Bon",
        icon: ReceiptText,
        permission: "view:expenses",
        description: "Input & verifikasi bon BBM, tol, parkir, dan klaim.",
        keywords: [
          "biaya",
          "expense",
          "bon",
          "struk",
          "tol",
          "parkir",
          "bensin",
          "reimburse",
          "verifikasi",
        ],
      },
      {
        href: "/fuel",
        label: "Log BBM & Kartu E-Toll",
        icon: Fuel,
        permission: "view:fuel",
        description: "Catatan liter pengisian, saldo kartu, dan anomali BBM.",
        keywords: [
          "bbm",
          "bensin",
          "solar",
          "pertalite",
          "pertamax",
          "etoll",
          "kartu",
          "liter",
          "anomali",
          "spbu",
        ],
      },
      {
        href: "/smart-uploads",
        label: "Scan Struk Otomatis (OCR)",
        icon: FileScan,
        permission: "view:expenses",
        description: "Ekstrak nominal struk & nota otomatis berbantuan AI.",
        keywords: [
          "ocr",
          "scan",
          "upload",
          "struk",
          "nota",
          "ai",
          "smart upload",
        ],
      },
    ],
  },
  {
    id: "maintenance",
    title: "Perawatan & Insiden",
    shortLabel: "Perawatan & Insiden",
    zone: "OPERATIONAL",
    icon: Wrench,
    defaultOpen: true,
    items: [
      {
        href: "/issues",
        label: "Temuan & Masalah (Issue)",
        icon: AlertTriangle,
        permission: "view:issues",
        description: "Triage keluhan supir, defect ringan, dan status NO_GO.",
        keywords: [
          "issue",
          "temuan",
          "keluhan",
          "no_go",
          "mel",
          "rusak",
          "rem",
          "oli",
          "triage",
          "defect",
        ],
      },
      {
        href: "/maintenance",
        label: "Work Order & Servis Berkala",
        icon: Wrench,
        permission: "view:maintenance",
        description: "Jadwal servis PM, surat perintah bengkel, dan biaya WO.",
        keywords: [
          "work order",
          "wo",
          "servis",
          "service",
          "pm",
          "bengkel",
          "perbaikan",
          "maintenance",
          "ganti oli",
        ],
      },
      {
        href: "/parts",
        label: "Suku Cadang & PO",
        icon: Boxes,
        permission: "view:maintenance",
        description: "Stok sparepart, pemakaian WO, dan Purchase Order.",
        keywords: [
          "parts",
          "sparepart",
          "suku cadang",
          "stok",
          "inventory",
          "po",
          "purchase order",
        ],
      },
      {
        href: "/incidents",
        label: "Insiden, Asuransi & E-TLE",
        icon: Shield,
        permission: "view:incidents",
        description: "Laporan kecelakaan, klaim asuransi, dan tilang E-TLE.",
        keywords: [
          "insiden",
          "kecelakaan",
          "laka",
          "asuransi",
          "klaim",
          "etle",
          "tilang",
          "denda",
        ],
      },
    ],
  },
  {
    id: "master",
    title: "Armada & Master Data",
    shortLabel: "Armada & Master",
    zone: "ADMIN",
    icon: CarFront,
    defaultOpen: false,
    items: [
      {
        href: "/fleet",
        label: "Status Armada & Riwayat",
        icon: CarFront,
        permission: "view:fleet",
        description: "Daftar unit aktif, riwayat medis servis, dan histori trip.",
        keywords: [
          "armada",
          "fleet",
          "kendaraan",
          "mobil",
          "riwayat",
          "medis",
          "histori",
          "plat",
          "status",
        ],
      },
      {
        href: "/master/fleet",
        label: "Master Armada, Tangki & Dokumen",
        icon: Database,
        permission: "view:master",
        description: "Tambah/edit unit, tangki BBM, baseline km/L, STNK/KIR.",
        keywords: [
          "master armada",
          "tambah mobil",
          "edit mobil",
          "tangki",
          "baseline",
          "stnk",
          "kir",
          "pajak",
          "rental",
          "kartu bbm",
          "override gps",
          "penyusutan",
        ],
      },
      {
        href: "/assets",
        label: "Aset EAM & Opname QR",
        icon: Boxes,
        permission: "view:assets",
        description: "Register aset kendaraan/non-kendaraan dan stock opname.",
        keywords: [
          "aset",
          "asset",
          "eam",
          "opname",
          "stock opname",
          "inventaris",
          "erp",
        ],
      },
      {
        href: "/tires",
        label: "Ban, Garansi & Lifecycle",
        icon: CircleDot,
        permission: "view:fleet",
        description: "Tracking rotasi ban, masa garansi, dan siklus peremajaan.",
        keywords: [
          "ban",
          "tire",
          "garansi",
          "warranty",
          "lifecycle",
          "peremajaan",
          "rotasi",
        ],
      },
      {
        href: "/vendors",
        label: "Vendor Rental & Bengkel",
        icon: Building2,
        permission: "view:vendors",
        description: "Rekanan sewa kendaraan, bengkel resmi, dan supplier.",
        keywords: [
          "vendor",
          "rekanan",
          "rental",
          "bengkel",
          "supplier",
          "kontrak",
        ],
      },
      {
        href: "/master/pools",
        label: "Lokasi Pool & Geofence",
        icon: MapPin,
        permission: "view:master",
        description: "Master garasi/cabang, koordinat, dan radius geofence.",
        keywords: [
          "pool",
          "cabang",
          "garasi",
          "radius",
          "lokasi",
          "koordinat",
        ],
      },
      {
        href: "/master/employees",
        label: "Karyawan, Supir & SIM",
        icon: Users,
        permission: "view:master",
        description: "Data pegawai HRIS, departemen, dan masa berlaku SIM.",
        keywords: [
          "karyawan",
          "pegawai",
          "sim",
          "supir",
          "hris",
          "departemen",
          "driver",
        ],
      },
      {
        href: "/master/inspection-templates",
        label: "Template Checklist QR",
        icon: ClipboardCheck,
        permission: "view:master",
        description: "Atur poin ceklist inspeksi Pre-Flight & Post-Flight.",
        keywords: [
          "checklist",
          "inspeksi",
          "template",
          "form",
          "preflight",
          "postflight",
        ],
      },
      {
        href: "/master/references",
        label: "Referensi & Harga BBM",
        icon: ListChecks,
        permission: "view:master",
        description: "Kategori dinamis & harga acuan Pertalite/Pertamax/Solar.",
        keywords: [
          "referensi",
          "harga bbm",
          "pertalite",
          "pertamax",
          "master data",
          "kategori",
          "dropdown",
        ],
      },
    ],
  },
  {
    id: "system",
    title: "Pengaturan Sistem",
    shortLabel: "Pengaturan Sistem",
    zone: "ADMIN",
    icon: Settings2,
    defaultOpen: false,
    items: [
      {
        href: "/master/policies",
        label: "Kebijakan, SOP & Tracking GPS",
        icon: Settings2,
        permission: "view:master",
        description: "Saklar GPS 3 lapis, mode watchdog, SLA, dan no-show.",
        keywords: [
          "kebijakan",
          "policy",
          "sop",
          "gps",
          "tracking",
          "watchdog",
          "shadow",
          "ping",
          "sla",
          "no show",
          "denda",
        ],
      },
      {
        href: "/settings/users",
        label: "User, Role (RBAC) & Kiosk",
        icon: UserCog,
        permission: "view:settings_users",
        description: "Akun, multi-role, data scope, delegasi Plt, dan token kiosk.",
        keywords: [
          "user",
          "akun",
          "password",
          "role",
          "rbac",
          "hak akses",
          "scope",
          "delegasi",
          "plt",
          "kiosk",
          "sesi",
        ],
      },
      {
        href: "/settings/integrations",
        label: "Integrasi, Storage & Push",
        icon: PlugZap,
        permission: "view:settings_integrations",
        description: "Konektor HRIS/SYSPRO/WA, MinIO/S3, dan Firebase FCM.",
        keywords: [
          "integrasi",
          "minio",
          "s3",
          "rustfs",
          "storage",
          "push",
          "fcm",
          "firebase",
          "notifikasi",
          "hris",
          "whatsapp",
          "syspro",
          "erp",
        ],
      },
      {
        href: "/settings/automations",
        label: "Otomasi Alur Kerja",
        icon: Zap,
        permission: "view:settings_integrations",
        description: "Aturan pemicu otomatis untuk issue, WO, dan notifikasi.",
        keywords: ["otomasi", "automation", "workflow", "rule", "trigger"],
      },
      {
        href: "/settings/webhooks",
        label: "Webhook & Log Pengiriman",
        icon: WebhookIcon,
        permission: "view:settings_webhooks",
        description: "Endpoint event keluar dan status retry pengiriman.",
        keywords: ["webhook", "event", "delivery", "callback", "api"],
      },
      {
        href: "/settings/custom-fields",
        label: "Custom Fields",
        icon: SlidersHorizontal,
        permission: "view:settings_custom_fields",
        description: "Tambah kolom atribut dinamis pada form kendaraan & booking.",
        keywords: [
          "custom field",
          "kolom tambahan",
          "atribut",
          "dinamis",
        ],
      },
      {
        href: "/audit",
        label: "Audit Log Keamanan",
        icon: ShieldCheck,
        permission: "view:audit",
        description: "Jejak perubahan kritis immutable & akses PII KTP/SIM.",
        keywords: [
          "audit",
          "log",
          "keamanan",
          "pii",
          "ktp",
          "sim",
          "jejak",
          "riwayat perubahan",
        ],
      },
    ],
  },
];

export const EXTRA_COMMAND_ITEMS: SearchableNavItem[] = [
  {
    href: "/settings/rbac",
    label: "Matriks RBAC",
    icon: ShieldCheck,
    permission: "view:settings_users",
    group: "Pengaturan Sistem",
    description: "Perbandingan izin per role dan custom permission.",
    keywords: ["rbac", "matriks", "matrix", "izin", "permission", "role"],
  },
];

export function getInitialClosedGroups(): Record<string, boolean> {
  const closed: Record<string, boolean> = {};
  for (const g of NAV_GROUPS) {
    closed[g.id] = !g.defaultOpen;
  }
  return closed;
}

export function findGroupIdForPath(pathname: string): string | null {
  if (pathname === "/settings/rbac") return "system";
  // Prefer exact match first
  for (const g of NAV_GROUPS) {
    if (g.items.some((item) => item.href === pathname)) {
      return g.id;
    }
  }
  // Fallback to prefix match (longest href wins)
  let matchedGroupId: string | null = null;
  let longestHref = 0;
  for (const g of NAV_GROUPS) {
    for (const item of g.items) {
      if (
        pathname.startsWith(`${item.href}/`) &&
        item.href.length > longestHref
      ) {
        longestHref = item.href.length;
        matchedGroupId = g.id;
      }
    }
  }
  return matchedGroupId;
}

export function getBreadcrumbForPath(
  pathname: string,
  isDriverOnly: boolean
): string[] {
  if (isDriverOnly && pathname === "/drivers/schedule") {
    return ["Portal Supir", "Jadwal & Tugas Saya"];
  }
  if (pathname === "/help") {
    return ["Bantuan", "Pusat Bantuan & Panduan"];
  }
  if (pathname === "/settings/rbac") {
    return ["Pengaturan Sistem", "Matriks RBAC"];
  }

  // Exact match
  for (const g of NAV_GROUPS) {
    const exact = g.items.find((item) => item.href === pathname);
    if (exact) {
      return [g.title, exact.label];
    }
  }
  // Prefix match
  let bestGroup: NavGroup | null = null;
  let bestItem: NavItem | null = null;
  for (const g of NAV_GROUPS) {
    for (const item of g.items) {
      if (
        pathname.startsWith(`${item.href}/`) &&
        (!bestItem || item.href.length > bestItem.href.length)
      ) {
        bestGroup = g;
        bestItem = item;
      }
    }
  }
  if (bestGroup && bestItem) {
    return [bestGroup.title, bestItem.label];
  }
  return ["Pool Station"];
}

export function filterNavGroupsByQuery(
  groups: NavGroup[],
  query: string
): NavGroup[] {
  const tokens = query
    .toLowerCase()
    .trim()
    .split(/\s+/)
    .filter(Boolean);
  if (tokens.length === 0) return groups;

  return groups
    .map((group) => ({
      ...group,
      items: group.items.filter((item) => {
        const haystack = [
          item.label,
          item.description,
          group.title,
          item.href,
          ...item.keywords,
        ]
          .join(" ")
          .toLowerCase();
        return tokens.every((tok) => haystack.includes(tok));
      }),
    }))
    .filter((group) => group.items.length > 0);
}

export function searchNavItems(
  items: SearchableNavItem[],
  query: string
): SearchableNavItem[] {
  const tokens = query
    .toLowerCase()
    .trim()
    .split(/\s+/)
    .filter(Boolean);
  if (tokens.length === 0) return items;

  return items.filter((item) => {
    const haystack = [
      item.label,
      item.description,
      item.group,
      item.href,
      ...item.keywords,
    ]
      .join(" ")
      .toLowerCase();
    return tokens.every((tok) => haystack.includes(tok));
  });
}
