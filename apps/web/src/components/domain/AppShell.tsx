"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import {
  AlertTriangle,
  Bell,
  BookOpen,
  Boxes,
  Building2,
  CalendarClock,
  CalendarRange,
  CarFront,
  Check,
  CheckSquare,
  ChevronDown,
  ChevronRight,
  CircleDot,
  ClipboardCheck,
  Cloud,
  CloudOff,
  CreditCard,
  Database,
  FileScan,
  Fuel,
  HelpCircle,
  Home,
  LayoutDashboard,
  ListChecks,
  LogOut,
  Mail,
  MapPin,
  Menu,
  PieChart,
  PlugZap,
  Plus,
  QrCode,
  ReceiptText,
  Search,
  Settings2,
  Shield,
  ShieldCheck,
  SlidersHorizontal,
  UserCog,
  Users,
  Webhook as WebhookIcon,
  Wrench,
  X,
  Zap,
} from "lucide-react";
import {
  getBookings,
  getDriverAppeals,
  getGeofenceAlerts,
  getHealth,
  getIssues,
  getVehicleDocuments,
  getVehicles,
} from "@/lib/api";
import {
  describeRealtimeEvent,
  type RealtimeStatus,
  startRealtimeStream,
} from "@/lib/realtime";
import { isAllowedDriverWebPath } from "@/lib/auth";
import { changeOwnPassword, RbacApiError } from "@/lib/rbac-api";
import type { Permission } from "@/lib/rbac";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { BookingCreateDialog } from "./BookingCreateDialog";
import { ContextualHelpDrawer } from "./ContextualHelpDrawer";
import { RoleProvider, useRole } from "./RoleContext";

interface NavItem {
  href: string;
  label: string;
  icon: React.ComponentType<{ className?: string }>;
  permission: Permission;
}

interface RailSlot {
  id: string;
  label: string;
  icon: React.ComponentType<{ className?: string }>;
  items: NavItem[];
}

// 7 Full Sidebar Groups (Expanded Mode)
const NAV_GROUPS: Array<{ title: string; items: NavItem[] }> = [
  {
    title: "Command Center",
    items: [
      { href: "/dashboard", label: "Dashboard", icon: LayoutDashboard, permission: "view:dashboard" },
      { href: "/board", label: "Pool Board", icon: CalendarClock, permission: "view:board" },
      { href: "/map", label: "Live Fleet Map", icon: MapPin, permission: "view:map" },
    ],
  },
  {
    title: "Motor Pool & Penugasan",
    items: [
      { href: "/bookings", label: "Bookings", icon: CalendarRange, permission: "view:bookings" },
      { href: "/approvals", label: "Approvals", icon: CheckSquare, permission: "view:approvals" },
      { href: "/handover", label: "Serah Terima QR", icon: QrCode, permission: "view:handover" },
      { href: "/drivers/schedule", label: "Jadwal Supir", icon: Users, permission: "view:drivers" },
    ],
  },
  {
    title: "Armada & Aset",
    items: [
      { href: "/assets", label: "Asset Register (EAM)", icon: Boxes, permission: "view:assets" },
      { href: "/fleet", label: "Armada & Dokumen", icon: CarFront, permission: "view:fleet" },
      { href: "/tires", label: "Ban, Garansi & Lifecycle", icon: CircleDot, permission: "view:fleet" },
      { href: "/vendors", label: "Vendor & Bengkel", icon: Building2, permission: "view:vendors" },
    ],
  },
  {
    title: "Perawatan & Insiden",
    items: [
      { href: "/issues", label: "Issue Triage", icon: AlertTriangle, permission: "view:issues" },
      { href: "/maintenance", label: "Work Orders & PM", icon: Wrench, permission: "view:maintenance" },
      { href: "/parts", label: "Suku Cadang & PO", icon: Boxes, permission: "view:maintenance" },
      { href: "/incidents", label: "Insiden & E-TLE", icon: Shield, permission: "view:incidents" },
    ],
  },
  {
    title: "BBM, Biaya & Analitik",
    items: [
      { href: "/fuel", label: "BBM & E-Toll", icon: Fuel, permission: "view:fuel" },
      { href: "/expenses", label: "Biaya & TCO", icon: ReceiptText, permission: "view:expenses" },
      { href: "/smart-uploads", label: "Smart Uploads (OCR)", icon: FileScan, permission: "view:expenses" },
      { href: "/reports", label: "Laporan & Analitik", icon: PieChart, permission: "view:expenses" },
    ],
  },
  {
    title: "Master Data",
    items: [
      { href: "/master/pools", label: "Lokasi Pools", icon: MapPin, permission: "view:master" },
      { href: "/master/employees", label: "Karyawan & SIM", icon: Users, permission: "view:master" },
      { href: "/master/policies", label: "Kebijakan Tenant", icon: Settings2, permission: "view:master" },
      { href: "/master/inspection-templates", label: "Checklist QR", icon: ClipboardCheck, permission: "view:master" },
      { href: "/master/references", label: "Referensi Dinamis", icon: ListChecks, permission: "view:master" },
    ],
  },
  {
    title: "Sistem & Integrasi",
    items: [
      { href: "/settings/users", label: "User, Scopes & Kiosk", icon: UserCog, permission: "view:settings_users" },
      { href: "/settings/automations", label: "Workflow Automations", icon: Zap, permission: "view:settings_integrations" },
      { href: "/settings/integrations", label: "Integration Hub", icon: PlugZap, permission: "view:settings_integrations" },
      { href: "/settings/webhooks", label: "Webhooks", icon: WebhookIcon, permission: "view:settings_webhooks" },
      { href: "/settings/custom-fields", label: "Custom Fields", icon: SlidersHorizontal, permission: "view:settings_custom_fields" },
      { href: "/audit", label: "Audit Log", icon: ShieldCheck, permission: "view:audit" },
    ],
  },
];

// 10-Icon MedServ Collapsed Rail Mapping (exact rhythm matching reference)
const RAIL_SLOTS: RailSlot[] = [
  {
    id: "dashboard",
    label: "Dashboard",
    icon: Home,
    items: [
      { href: "/dashboard", label: "Dashboard", icon: LayoutDashboard, permission: "view:dashboard" },
    ],
  },
  {
    id: "approvals",
    label: "Approvals & Antrean",
    icon: Mail,
    items: [
      { href: "/approvals", label: "Approvals & Delegasi", icon: CheckSquare, permission: "view:approvals" },
    ],
  },
  {
    id: "fleet",
    label: "Armada & Pool",
    icon: Building2,
    items: [
      { href: "/assets", label: "Asset Register (EAM)", icon: Boxes, permission: "view:assets" },
      { href: "/fleet", label: "Armada & Dokumen", icon: CarFront, permission: "view:fleet" },
      { href: "/tires", label: "Ban, Garansi & Lifecycle", icon: CircleDot, permission: "view:fleet" },
      { href: "/vendors", label: "Vendor & Bengkel", icon: Building2, permission: "view:vendors" },
      { href: "/map", label: "Live Fleet Map", icon: MapPin, permission: "view:map" },
    ],
  },
  {
    id: "drivers",
    label: "Supir & Karyawan",
    icon: Users,
    items: [
      { href: "/drivers/schedule", label: "Jadwal Supir", icon: Users, permission: "view:drivers" },
      { href: "/master/employees", label: "Karyawan & SIM", icon: Users, permission: "view:master" },
    ],
  },
  {
    id: "board",
    label: "Pool Board & Jadwal",
    icon: CalendarRange,
    items: [
      { href: "/board", label: "Pool Station Board", icon: CalendarClock, permission: "view:board" },
      { href: "/bookings", label: "Bookings", icon: CalendarRange, permission: "view:bookings" },
      { href: "/handover", label: "Serah Terima QR", icon: QrCode, permission: "view:handover" },
    ],
  },
  {
    id: "maintenance",
    label: "Perawatan & Insiden",
    icon: ClipboardCheck,
    items: [
      { href: "/issues", label: "Issue Triage", icon: AlertTriangle, permission: "view:issues" },
      { href: "/maintenance", label: "Work Orders & PM", icon: Wrench, permission: "view:maintenance" },
      { href: "/parts", label: "Suku Cadang & PO", icon: Boxes, permission: "view:maintenance" },
      { href: "/incidents", label: "Insiden & E-TLE", icon: Shield, permission: "view:incidents" },
    ],
  },
  {
    id: "finance",
    label: "BBM & Biaya TCO",
    icon: CreditCard,
    items: [
      { href: "/fuel", label: "BBM & E-Toll", icon: Fuel, permission: "view:fuel" },
      { href: "/expenses", label: "Biaya & TCO", icon: ReceiptText, permission: "view:expenses" },
      { href: "/smart-uploads", label: "Smart Uploads (OCR)", icon: FileScan, permission: "view:expenses" },
      { href: "/reports", label: "Laporan & Analitik", icon: PieChart, permission: "view:expenses" },
    ],
  },
  {
    id: "master",
    label: "Master Data",
    icon: ListChecks,
    items: [
      { href: "/master/pools", label: "Lokasi Pools", icon: MapPin, permission: "view:master" },
      { href: "/master/policies", label: "Kebijakan Tenant", icon: Settings2, permission: "view:master" },
      { href: "/master/inspection-templates", label: "Checklist QR", icon: ClipboardCheck, permission: "view:master" },
      { href: "/master/references", label: "Referensi Dinamis", icon: ListChecks, permission: "view:master" },
    ],
  },
  {
    id: "audit",
    label: "Audit & Analitik",
    icon: PieChart,
    items: [
      { href: "/audit", label: "Security & Audit Log", icon: ShieldCheck, permission: "view:audit" },
    ],
  },
  {
    id: "settings",
    label: "Sistem & Integrasi",
    icon: SlidersHorizontal,
    items: [
      { href: "/settings/users", label: "User, Scopes & Kiosk", icon: UserCog, permission: "view:settings_users" },
      { href: "/settings/automations", label: "Workflow Automations", icon: Zap, permission: "view:settings_integrations" },
      { href: "/settings/integrations", label: "Integration Hub", icon: PlugZap, permission: "view:settings_integrations" },
      { href: "/settings/webhooks", label: "Webhooks", icon: WebhookIcon, permission: "view:settings_webhooks" },
      { href: "/settings/custom-fields", label: "Custom Fields", icon: SlidersHorizontal, permission: "view:settings_custom_fields" },
    ],
  },
];

const BREADCRUMB_MAP: Record<string, string[]> = {
  "/dashboard": ["Command Center", "Dashboard"],
  "/board": ["Command Center", "Pool Station Board"],
  "/map": ["Command Center", "Live Fleet Map & Geofence"],
  "/bookings": ["Motor Pool", "Bookings"],
  "/approvals": ["Motor Pool", "Approvals & Delegasi"],
  "/handover": ["Motor Pool", "Serah Terima QR"],
  "/drivers/schedule": ["Motor Pool", "Jadwal Supir HRIS"],
  "/assets": ["Armada & Aset", "Asset Register (EAM) & Opname"],
  "/fleet": ["Armada & Aset", "Kendaraan, Dokumen & Kartu"],
  "/tires": ["Armada & Aset", "Ban, Garansi & Lifecycle"],
  "/master/fleet": ["Armada & Aset", "Master Armada & Rental"],
  "/vendors": ["Armada & Aset", "Vendor Rental & Bengkel"],
  "/issues": ["Perawatan & Insiden", "Issue Triage"],
  "/maintenance": ["Perawatan & Insiden", "Work Orders & PM"],
  "/parts": ["Perawatan & Insiden", "Suku Cadang & PO"],
  "/incidents": ["Perawatan & Insiden", "Insiden & E-TLE"],
  "/fuel": ["BBM & Biaya", "Log BBM & Kartu E-Toll"],
  "/expenses": ["BBM & Biaya", "Biaya & TCO"],
  "/smart-uploads": ["BBM & Biaya", "Smart Uploads (AI OCR)"],
  "/reports": ["BBM & Biaya", "Laporan & Analitik Eksekutif"],
  "/master/pools": ["Master Data", "Lokasi Pools"],
  "/master/employees": ["Master Data", "Karyawan & SIM"],
  "/master/policies": ["Master Data", "Kebijakan Tenant"],
  "/master/inspection-templates": ["Master Data", "Checklist Dinamis"],
  "/master/references": ["Master Data", "Referensi Dinamis"],
  "/settings/users": ["Sistem & Integrasi", "User, Scopes, Plt & Kiosk"],
  "/settings/automations": ["Sistem & Integrasi", "Workflow Automations"],
  "/settings/integrations": ["Sistem & Integrasi", "Integration Hub"],
  "/settings/webhooks": ["Sistem & Integrasi", "Webhooks & Delivery Logs"],
  "/settings/custom-fields": ["Sistem & Integrasi", "Custom Field Builder"],
  "/settings/rbac": ["Sistem & Integrasi", "Matriks RBAC"],
  "/audit": ["Sistem & Integrasi", "Security & Audit Log"],
  "/help": ["Bantuan", "Pusat Bantuan & Panduan"],
};

interface AlertItem {
  id: string;
  label: string;
  detail: string;
  href: string;
  tone: "overdue" | "due-soon" | "maintenance";
}

function getInitials(label: string): string {
  const clean = label.replace(/\(.*?\)/g, "").trim();
  const parts = clean.split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "PS";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
}

/** Exact MedServ-style expand/collapse glyph matching reference icon rail */
function SidebarToggleGlyph({ direction }: { direction: "right" | "left" }) {
  return direction === "right" ? (
    <svg
      viewBox="0 0 20 20"
      fill="none"
      className="h-[18px] w-[18px]"
      aria-hidden="true"
    >
      <path
        d="M3.5 6.5H8.5M3.5 10H15.5M12 6.5L15.5 10L12 13.5M3.5 13.5H8.5"
        stroke="currentColor"
        strokeWidth="1.65"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  ) : (
    <svg
      viewBox="0 0 20 20"
      fill="none"
      className="h-[18px] w-[18px]"
      aria-hidden="true"
    >
      <path
        d="M16.5 6.5H11.5M16.5 10H4.5M8 6.5L4.5 10L8 13.5M16.5 13.5H11.5"
        stroke="currentColor"
        strokeWidth="1.65"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}

/** Crisp geometric Deep Teal brand mark matching MedServ header cadence */
function PoolStationBrandMark() {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      className="h-6 w-6 shrink-0 text-primary"
      aria-hidden="true"
    >
      <path
        d="M12 3V21M3 12H21M5.64 5.64L18.36 18.36M18.36 5.64L5.64 18.36"
        stroke="currentColor"
        strokeWidth="2.4"
        strokeLinecap="round"
      />
      <circle cx="12" cy="12" r="2.6" fill="hsl(var(--card))" />
    </svg>
  );
}

function ShellInner({ children }: { children: React.ReactNode }) {
  const pathname = usePathname() || "/dashboard";
  const router = useRouter();
  const searchParams = useSearchParams();
  const isKiosk =
    (pathname === "/board" && searchParams.get("kiosk") === "true") ||
    pathname === "/login" ||
    pathname === "/book" ||
    pathname.startsWith("/book/") ||
    pathname.startsWith("/m/");

  const {
    authReady,
    isAuthenticated,
    authUser,
    roles: activeRoles,
    isDriverOnly,
    logout,
    persona,
    tenantId,
    setTenantId,
    can,
    pools,
    activePoolId,
    setActivePoolId,
  } = useRole();

  const [pwOpen, setPwOpen] = React.useState(false);
  const [curPw, setCurPw] = React.useState("");
  const [newPw, setNewPw] = React.useState("");
  const [confirmPw, setConfirmPw] = React.useState("");
  const [pwSaving, setPwSaving] = React.useState(false);
  const [pwErr, setPwErr] = React.useState<string | null>(null);
  const [pwOk, setPwOk] = React.useState<string | null>(null);

  // Default collapsed icon rail matching image_fdbebc.png
  const [collapsed, setCollapsed] = React.useState(true);
  const [mobileOpen, setMobileOpen] = React.useState(false);
  const [bookingOpen, setBookingOpen] = React.useState(false);
  const [apiOnline, setApiOnline] = React.useState<boolean | null>(null);
  const [closedGroups, setClosedGroups] = React.useState<Record<string, boolean>>({});
  const [hoveredSlotId, setHoveredSlotId] = React.useState<string | null>(null);
  const [openMenu, setOpenMenu] = React.useState<"pool" | "alert" | "profile" | null>(null);
  const [commandOpen, setCommandOpen] = React.useState(false);
  const [commandQuery, setCommandQuery] = React.useState("");
  const [helpDrawerOpen, setHelpDrawerOpen] = React.useState(false);
  const [alerts, setAlerts] = React.useState<AlertItem[]>([]);
  const [pendingApprovalsCount, setPendingApprovalsCount] = React.useState(0);
  const [pendingAppealsCount, setPendingAppealsCount] = React.useState(0);
  const [criticalIssuesCount, setCriticalIssuesCount] = React.useState(0);
  const [liveStatus, setLiveStatus] =
    React.useState<RealtimeStatus>("connecting");
  const [liveToast, setLiveToast] = React.useState<{
    id: string;
    title: string;
    detail: string;
    href: string;
    tone: "info" | "success" | "warning";
  } | null>(null);
  const sseRefreshTimerRef = React.useRef<number | null>(null);
  const liveToastTimerRef = React.useRef<number | null>(null);
  const [draftTenant, setDraftTenant] = React.useState(tenantId);

  const headerRightRef = React.useRef<HTMLDivElement>(null);

  React.useEffect(() => {
    try {
      const saved = window.localStorage.getItem("pool_station_sidebar_collapsed");
      if (saved === "false") setCollapsed(false);
    } catch {
      // ignore storage errors
    }
  }, []);

  const toggleCollapsed = (next: boolean) => {
    setCollapsed(next);
    setHoveredSlotId(null);
    try {
      window.localStorage.setItem("pool_station_sidebar_collapsed", String(next));
    } catch {
      // ignore storage errors
    }
  };

  React.useEffect(() => {
    setDraftTenant(tenantId);
  }, [tenantId]);

  React.useEffect(() => {
    const onPointerDown = (e: MouseEvent) => {
      if (
        headerRightRef.current &&
        !headerRightRef.current.contains(e.target as Node)
      ) {
        setOpenMenu(null);
      }
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        setCommandOpen((o) => !o);
        setOpenMenu(null);
      } else if (e.key === "Escape") {
        setOpenMenu(null);
        setCommandOpen(false);
        setHelpDrawerOpen(false);
      }
    };
    document.addEventListener("mousedown", onPointerDown);
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("mousedown", onPointerDown);
      document.removeEventListener("keydown", onKeyDown);
    };
  }, []);

  const loadAlerts = React.useCallback(async () => {
    if (isDriverOnly) {
      setAlerts([]);
      setPendingApprovalsCount(0);
      setCriticalIssuesCount(0);
      setPendingAppealsCount(0);
      return;
    }
    try {
      const [vehRes, bkgRes, issueRes, geoRes, appealRes] = await Promise.all([
        getVehicles({ limit: 50 }).catch(() => ({ items: [] })),
        getBookings({ status: "PENDING_APPROVAL", limit: 20 }).catch(() => ({ items: [] })),
        getIssues({ priority: "CRITICAL", status: "OPEN", limit: 10 }).catch(() => ({ items: [] })),
        getGeofenceAlerts().catch(() => []),
        can("view:drivers")
          ? getDriverAppeals("APPEALED").catch(() => ({
              pending_count: 0,
              total: 0,
              items: [],
            }))
          : Promise.resolve({ pending_count: 0, total: 0, items: [] }),
      ]);

      setPendingApprovalsCount(bkgRes.items.length);
      setCriticalIssuesCount(issueRes.items.length);
      setPendingAppealsCount(appealRes.pending_count ?? 0);

      const next: AlertItem[] = [];
      if ((appealRes.pending_count ?? 0) > 0) {
        next.push({
          id: "pending-driver-appeals",
          label: `${appealRes.pending_count} Banding Supir`,
          detail: "Klik untuk meninjau & menunjuk supir pengganti.",
          href: "/drivers/schedule?tab=appeals",
          tone: "maintenance",
        });
      }
      for (const v of vehRes.items) {
        if (v.status === "OVERDUE") {
          next.push({
            id: `ov-${v.id}`,
            label: `Overdue · ${v.plate_number}`,
            detail: `${v.brand} ${v.model} terlambat kembali.`,
            href: "/board",
            tone: "overdue",
          });
        }
      }
      for (const iss of issueRes.items) {
        next.push({
          id: `iss-${iss.id}`,
          label: `Issue Kritis · ${iss.issue_number}`,
          detail: iss.title,
          href: "/issues",
          tone: "overdue",
        });
      }
      if (bkgRes.items.length > 0) {
        next.push({
          id: "pending-approvals",
          label: `${bkgRes.items.length} Menunggu Approval`,
          detail: "Klik untuk memproses antrean persetujuan.",
          href: "/approvals",
          tone: "due-soon",
        });
      }
      for (const ga of geoRes.slice(0, 3)) {
        next.push({
          id: `geo-${ga.id}`,
          label: `Geofence · ${ga.alert_type}`,
          detail: ga.message || "Peringatan zona operasional.",
          href: "/map",
          tone: "maintenance",
        });
      }
      const docArrays = await Promise.all(
        vehRes.items.slice(0, 8).map((v) =>
          getVehicleDocuments(v.id)
            .then((docs) => docs.map((d) => ({ ...d, plate: v.plate_number })))
            .catch(() => [])
        )
      );
      const today = new Date().setHours(0, 0, 0, 0);
      for (const d of docArrays.flat()) {
        const diff = Math.ceil(
          (new Date(`${d.expiry_date}T00:00:00`).getTime() - today) / 86400000
        );
        if (diff <= 30) {
          next.push({
            id: `doc-${d.id}`,
            label: `${d.doc_type} · ${d.plate}`,
            detail: diff < 0 ? `Lewat tempo (${d.expiry_date})` : `Jatuh tempo H-${diff}`,
            href: "/fleet",
            tone: diff < 0 ? "overdue" : "due-soon",
          });
        }
      }
      setAlerts(next.slice(0, 12));
    } catch {
      // silent in header poll
    }
  }, [can, isDriverOnly]);

  React.useEffect(() => {
    if (isKiosk || !authReady) return;
    if (!isAuthenticated) {
      router.replace(`/login?next=${encodeURIComponent(pathname)}`);
      return;
    }
    if (isDriverOnly && !isAllowedDriverWebPath(pathname)) {
      router.replace("/drivers/schedule");
    }
  }, [isKiosk, authReady, isAuthenticated, isDriverOnly, pathname, router]);

  React.useEffect(() => {
    if (isKiosk || !isAuthenticated) return;
    getHealth()
      .then(() => setApiOnline(true))
      .catch(() => setApiOnline(false));
    loadAlerts();
    const onRefresh = () => loadAlerts();
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () => window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [isKiosk, isAuthenticated, loadAlerts, tenantId]);

  // Tenant-scoped SSE Real-Time Stream (auto-refresh badge & halaman aktif tanpa flicker)
  React.useEffect(() => {
    if (isKiosk || !isAuthenticated) return;

    const stopStream = startRealtimeStream({
      onStatusChange: (st) => setLiveStatus(st),
      onEvent: (ev) => {
        window.dispatchEvent(
          new CustomEvent("pool-station:realtime-event", { detail: ev })
        );

        if (!isDriverOnly) {
          const desc = describeRealtimeEvent(ev);
          if (desc) {
            if (liveToastTimerRef.current !== null) {
              window.clearTimeout(liveToastTimerRef.current);
            }
            setLiveToast({ id: ev.id, ...desc });
            liveToastTimerRef.current = window.setTimeout(() => {
              setLiveToast(null);
            }, 4500);
          }
        }

        if (sseRefreshTimerRef.current !== null) {
          window.clearTimeout(sseRefreshTimerRef.current);
        }
        sseRefreshTimerRef.current = window.setTimeout(() => {
          window.dispatchEvent(
            new CustomEvent("pool-station:data-refresh", {
              detail: { silent: true, source: "sse", event: ev.event },
            })
          );
        }, 350);
      },
    });

    return () => {
      stopStream();
      if (sseRefreshTimerRef.current !== null) {
        window.clearTimeout(sseRefreshTimerRef.current);
        sseRefreshTimerRef.current = null;
      }
      if (liveToastTimerRef.current !== null) {
        window.clearTimeout(liveToastTimerRef.current);
        liveToastTimerRef.current = null;
      }
    };
  }, [isKiosk, isAuthenticated, isDriverOnly, tenantId]);

  if (isKiosk) {
    return <div className="min-h-screen bg-background">{children}</div>;
  }

  if (!authReady || !isAuthenticated) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background text-sm text-muted-foreground">
        Memeriksa sesi login...
      </div>
    );
  }

  if (isDriverOnly && !isAllowedDriverWebPath(pathname)) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background text-sm text-muted-foreground">
        Mengalihkan ke halaman Jadwal &amp; Tugas Anda...
      </div>
    );
  }

  const breadcrumbs =
    isDriverOnly && pathname === "/drivers/schedule"
      ? ["Portal Supir", "Jadwal & Tugas Saya"]
      : BREADCRUMB_MAP[pathname] ?? ["Pool Station"];
  const driverOnlyGroupItems: NavItem[] = [
    {
      href: "/drivers/schedule",
      label: "Jadwal & Tugas Saya",
      icon: CalendarRange,
      permission: "view:drivers",
    },
    {
      href: "/help",
      label: "Pusat Bantuan",
      icon: BookOpen,
      permission: "view:drivers",
    },
  ];
  const visibleGroups = isDriverOnly
    ? [{ title: "Portal Supir", items: driverOnlyGroupItems }]
    : NAV_GROUPS.map((g) => ({
        ...g,
        items: g.items.filter((i) => can(i.permission)),
      })).filter((g) => g.items.length > 0);

  const visibleRailSlots: RailSlot[] = isDriverOnly
    ? [
        {
          id: "driver-portal",
          label: "Jadwal & Tugas Saya",
          icon: CalendarRange,
          items: [driverOnlyGroupItems[0]],
        },
        {
          id: "help",
          label: "Pusat Bantuan",
          icon: BookOpen,
          items: [driverOnlyGroupItems[1]],
        },
      ]
    : RAIL_SLOTS.map((slot) => ({
        ...slot,
        items: slot.items.filter((i) => can(i.permission)),
      })).filter((slot) => slot.items.length > 0);

  const flatNavItems = isDriverOnly
    ? driverOnlyGroupItems.map((item) => ({ ...item, group: "Portal Supir" }))
    : [
        ...visibleGroups.flatMap((g) =>
          g.items.map((item) => ({ ...item, group: g.title }))
        ),
        {
          href: "/help",
          label: "Pusat Bantuan & Panduan",
          icon: BookOpen,
          permission: "view:dashboard" as Permission,
          group: "Bantuan",
        },
      ];
  const filteredNavItems = commandQuery.trim()
    ? flatNavItems.filter((item) => {
        const q = commandQuery.toLowerCase();
        return (
          item.label.toLowerCase().includes(q) ||
          item.group.toLowerCase().includes(q) ||
          item.href.toLowerCase().includes(q)
        );
      })
    : flatNavItems;

  const activePool = pools.find((p) => p.id === activePoolId);
  const toggleGroup = (title: string) => {
    setClosedGroups((prev) => ({ ...prev, [title]: !prev[title] }));
  };

  const getItemBadgeCount = (href: string): number => {
    if (href === "/approvals") return pendingApprovalsCount;
    if (href === "/drivers/schedule") return pendingAppealsCount;
    if (href === "/issues") return criticalIssuesCount;
    return 0;
  };

  const getSlotBadgeCount = (slot: RailSlot): number =>
    slot.items.reduce((acc, item) => acc + getItemBadgeCount(item.href), 0);

  return (
    <div className="flex min-h-screen flex-col bg-background">
      {/* FULL-WIDTH MedServ Top Bar (56px) */}
      <header className="sticky top-0 z-40 flex h-14 w-full items-center justify-between gap-3 border-b border-border bg-card px-4 lg:px-5">
        <div className="flex items-center gap-3 min-w-0">
          <Button
            variant="ghost"
            size="icon"
            className="lg:hidden shrink-0"
            onClick={() => setMobileOpen(true)}
            aria-label="Buka menu navigasi"
          >
            <Menu className="h-5 w-5" />
          </Button>

          {/* Brand Logo (kiri atas, sejajar breadcrumb seperti MedServ) */}
          <Link
            href={isDriverOnly ? "/drivers/schedule" : "/dashboard"}
            className="flex items-center gap-2 shrink-0 pr-2 lg:pr-5"
          >
            <PoolStationBrandMark />
            <span className="font-heading text-[17px] font-bold tracking-tight text-foreground">
              PoolStation
            </span>
          </Link>

          {/* Breadcrumb */}
          <nav
            aria-label="Breadcrumb"
            className="hidden sm:flex items-center gap-2 text-sm min-w-0"
          >
            {breadcrumbs.map((crumb, idx) => (
              <React.Fragment key={crumb}>
                {idx > 0 && (
                  <span className="text-muted-subtle select-none">/</span>
                )}
                <span
                  className={cn(
                    "truncate",
                    idx === 0
                      ? "font-medium text-foreground"
                      : "font-normal text-muted-subtle"
                  )}
                >
                  {crumb}
                </span>
              </React.Fragment>
            ))}
          </nav>
        </div>

        {/* Right Controls (Cloud, Help/Search, Pool Scope, Bell, User + Avatar) */}
        <div
          ref={headerRightRef}
          className="flex items-center gap-1 sm:gap-2 shrink-0"
        >
          {/* API Sync Cloud Icon (exact MedServ green cloud) */}
          <div
            title={
              apiOnline === true
                ? "API Pool Station tersambung"
                : apiOnline === false
                  ? "API Pool Station offline"
                  : "Memeriksa status API..."
            }
            className="hidden sm:flex h-9 w-9 items-center justify-center rounded-lg"
          >
            {apiOnline === false ? (
              <CloudOff className="h-[19px] w-[19px] text-status-overdue" />
            ) : (
              <span className="relative flex items-center justify-center">
                <Cloud
                  className={cn(
                    "h-[19px] w-[19px]",
                    apiOnline === true
                      ? "text-foreground"
                      : "text-muted-subtle"
                  )}
                />
                {apiOnline === true && (
                  <span className="absolute -bottom-0.5 -right-0.5 flex h-2.5 w-2.5 items-center justify-center rounded-full bg-status-available ring-2 ring-card" />
                )}
              </span>
            )}
          </div>

          {/* Quick Module Search (Ctrl+K) */}
          <button
            type="button"
            onClick={() => {
              setCommandOpen(true);
              setHelpDrawerOpen(false);
              setOpenMenu(null);
            }}
            title="Pencarian cepat modul (Ctrl+K)"
            aria-label="Pencarian cepat modul"
            className="flex h-9 w-9 items-center justify-center rounded-lg text-muted-foreground transition-colors hover:bg-secondary hover:text-foreground"
          >
            <Search className="h-[19px] w-[19px]" />
          </button>

          {/* Contextual Help Drawer Trigger (?) */}
          <button
            type="button"
            onClick={() => {
              setHelpDrawerOpen((prev) => !prev);
              setCommandOpen(false);
              setOpenMenu(null);
            }}
            title="Bantuan kontekstual halaman ini"
            aria-label="Bantuan kontekstual"
            className={cn(
              "flex h-9 w-9 items-center justify-center rounded-lg transition-colors hover:bg-secondary hover:text-primary",
              helpDrawerOpen
                ? "bg-accent text-primary"
                : "text-muted-foreground"
            )}
          >
            <HelpCircle className="h-[19px] w-[19px]" />
          </button>

          {/* Pool Scope Popover */}
          {!isDriverOnly && (
          <div className="relative hidden xl:block">
            <button
              type="button"
              onClick={() =>
                setOpenMenu((prev) => (prev === "pool" ? null : "pool"))
              }
              aria-label="Pilih cakupan pool"
              className={cn(
                "inline-flex h-9 max-w-[180px] items-center gap-1.5 rounded-lg border border-border bg-card px-2.5 text-xs font-medium text-foreground transition-colors hover:border-primary/50 hover:bg-accent/40",
                openMenu === "pool" && "border-primary bg-accent text-primary"
              )}
            >
              <MapPin className="h-3.5 w-3.5 shrink-0 text-primary" />
              <span className="truncate">
                {activePool ? activePool.name : "Semua Pool"}
              </span>
              <ChevronDown className="h-3.5 w-3.5 shrink-0 text-muted-subtle" />
            </button>

            {openMenu === "pool" && (
              <div className="absolute right-0 mt-2 w-64 rounded-xl border border-border bg-card p-1.5 shadow-card-overlap z-50">
                <p className="px-2.5 py-1.5 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle">
                  Cakupan Pool Aktif
                </p>
                <button
                  type="button"
                  onClick={() => {
                    setActivePoolId("");
                    setOpenMenu(null);
                  }}
                  className={cn(
                    "flex w-full items-center justify-between rounded-lg px-2.5 py-2 text-left text-xs transition-colors",
                    activePoolId === ""
                      ? "bg-accent font-semibold text-primary"
                      : "text-foreground hover:bg-secondary"
                  )}
                >
                  <span>Semua Pool</span>
                  {activePoolId === "" && <Check className="h-3.5 w-3.5" />}
                </button>
                <div className="max-h-60 overflow-y-auto mt-0.5 space-y-0.5">
                  {pools.map((p) => (
                    <button
                      key={p.id}
                      type="button"
                      onClick={() => {
                        setActivePoolId(p.id);
                        setOpenMenu(null);
                      }}
                      className={cn(
                        "flex w-full items-center justify-between gap-2 rounded-lg px-2.5 py-2 text-left text-xs transition-colors",
                        activePoolId === p.id
                          ? "bg-accent font-semibold text-primary"
                          : "text-foreground hover:bg-secondary"
                      )}
                    >
                      <span className="truncate">
                        <span className="font-mono font-semibold">{p.code}</span>{" "}
                        — {p.name}
                      </span>
                      {activePoolId === p.id && (
                        <Check className="h-3.5 w-3.5 shrink-0" />
                      )}
                    </button>
                  ))}
                </div>
              </div>
            )}
          </div>
          )}

          {/* Notification Bell with Coral Dot */}
          <span
            title={
              liveStatus === "live"
                ? "Sinkronisasi real-time aktif (SSE)"
                : liveStatus === "reconnecting"
                  ? "Menyambung ulang stream real-time..."
                  : liveStatus === "connecting"
                    ? "Menghubungkan real-time..."
                    : "Stream real-time offline"
            }
            className="hidden sm:inline-flex items-center gap-1.5 rounded-full border border-border bg-muted/60 px-2 py-1 text-[10px] font-semibold text-muted-foreground"
          >
            <span
              className={cn(
                "h-1.5 w-1.5 rounded-full",
                liveStatus === "live"
                  ? "bg-status-available animate-pulse"
                  : liveStatus === "reconnecting" || liveStatus === "connecting"
                    ? "bg-status-due-soon"
                    : "bg-muted-foreground"
              )}
            />
            {liveStatus === "live"
              ? "Live"
              : liveStatus === "offline"
                ? "Offline"
                : "Sync"}
          </span>

          <div className="relative">
            <button
              type="button"
              onClick={() =>
                setOpenMenu((prev) => (prev === "alert" ? null : "alert"))
              }
              aria-label="Pusat peringatan"
              className="relative flex h-9 w-9 items-center justify-center rounded-lg text-muted-foreground transition-colors hover:bg-secondary hover:text-foreground"
            >
              <Bell className="h-[19px] w-[19px]" />
              {alerts.length > 0 && (
                <span className="absolute right-2 top-1.5 h-2 w-2 rounded-full bg-brand-decline ring-2 ring-card" />
              )}
            </button>

            {openMenu === "alert" && (
              <div className="absolute right-0 mt-2 w-80 rounded-xl border border-border bg-card shadow-card-overlap z-50">
                <div className="flex items-center justify-between border-b border-border px-4 py-3">
                  <span className="font-heading text-xs font-semibold text-foreground">
                    Alert Center ({alerts.length})
                  </span>
                  <button
                    type="button"
                    onClick={() => setOpenMenu(null)}
                    className="text-muted-foreground hover:text-foreground"
                  >
                    <X className="h-3.5 w-3.5" />
                  </button>
                </div>
                <div className="max-h-80 divide-y divide-border overflow-y-auto">
                  {alerts.length === 0 ? (
                    <p className="p-5 text-center text-xs text-muted-foreground">
                      Tidak ada peringatan aktif.
                    </p>
                  ) : (
                    alerts.map((a) => (
                      <Link
                        key={a.id}
                        href={a.href}
                        onClick={() => setOpenMenu(null)}
                        className="block px-4 py-3 hover:bg-muted transition-colors"
                      >
                        <p
                          className={cn(
                            "text-xs font-semibold",
                            a.tone === "overdue"
                              ? "text-status-overdue"
                              : a.tone === "maintenance"
                                ? "text-status-maintenance"
                                : "text-status-due-soon"
                          )}
                        >
                          {a.label}
                        </p>
                        <p className="mt-0.5 text-[11px] text-muted-foreground truncate">
                          {a.detail}
                        </p>
                      </Link>
                    ))
                  )}
                </div>
              </div>
            )}
          </div>

          {/* User Name + Circular Avatar with Green Dot (exact MedServ top-right) */}
          <div className="relative">
            <button
              type="button"
              onClick={() =>
                setOpenMenu((prev) => (prev === "profile" ? null : "profile"))
              }
              aria-label="Profil dan pengaturan peran"
              className={cn(
                "flex items-center gap-2.5 rounded-lg px-2 py-1 text-right transition-colors hover:bg-secondary",
                openMenu === "profile" && "bg-secondary"
              )}
            >
              <span className="hidden md:block max-w-[140px] truncate text-xs font-semibold text-foreground">
                {persona.label}
              </span>
              <span className="relative flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-accent text-xs font-bold text-primary ring-1 ring-primary/20">
                {getInitials(persona.label)}
                <span className="absolute bottom-0 right-0 h-2.5 w-2.5 rounded-full bg-status-available ring-2 ring-card" />
              </span>
            </button>

            {openMenu === "profile" && (
              <div className="absolute right-0 mt-2 w-72 rounded-xl border border-border bg-card shadow-card-overlap z-50">
                <div className="border-b border-border px-4 py-3 space-y-1">
                  <p className="font-heading text-xs font-bold text-foreground truncate">
                    {authUser?.full_name ?? persona.name}
                  </p>
                  <p className="font-mono text-[10px] text-muted-foreground truncate">
                    {authUser ? `${authUser.employee_id} · ${authUser.email}` : persona.label}
                  </p>
                  <div className="flex flex-wrap items-center gap-1 pt-1">
                    {activeRoles.map((rc) => (
                      <span
                        key={rc}
                        className="rounded bg-accent px-1.5 py-0.5 font-mono text-[9px] font-semibold text-primary"
                      >
                        {rc}
                      </span>
                    ))}
                  </div>
                  <p className="pt-0.5 flex items-center gap-1.5 text-[11px] text-muted-foreground">
                    <span
                      className={cn(
                        "h-1.5 w-1.5 rounded-full",
                        apiOnline === true
                          ? "bg-status-available"
                          : apiOnline === false
                            ? "bg-status-overdue"
                            : "bg-status-out-of-service"
                      )}
                    />
                    API{" "}
                    {apiOnline === true
                      ? "Online"
                      : apiOnline === false
                        ? "Offline"
                        : "Memeriksa..."}
                  </p>
                </div>

                {/* Account Actions: Ganti Password & Logout */}
                <div className="border-b border-border p-1.5 space-y-0.5">
                  <button
                    type="button"
                    onClick={() => {
                      setPwErr(null);
                      setPwOk(null);
                      setCurPw("");
                      setNewPw("");
                      setConfirmPw("");
                      setOpenMenu(null);
                      setPwOpen(true);
                    }}
                    className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-left text-xs font-medium text-foreground transition-colors hover:bg-secondary"
                  >
                    <Settings2 className="h-3.5 w-3.5 text-primary" />
                    <span>Ganti Password</span>
                  </button>
                  <button
                    type="button"
                    onClick={async () => {
                      setOpenMenu(null);
                      await logout();
                      router.replace("/login");
                    }}
                    className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-left text-xs font-semibold text-status-overdue transition-colors hover:bg-status-overdue-soft"
                  >
                    <LogOut className="h-3.5 w-3.5" />
                    <span>Keluar (Logout)</span>
                  </button>
                </div>

                {/* Tenant UUID Config */}
                {!isDriverOnly && (
                <div className="p-3 space-y-2">
                  <div className="flex items-center justify-between text-[11px] text-muted-foreground">
                    <span className="inline-flex items-center gap-1 font-medium">
                      <Database className="h-3 w-3" />
                      Tenant UUID
                    </span>
                    <span className="font-mono text-[10px] tabular-nums">
                      {tenantId.slice(0, 8)}…
                    </span>
                  </div>
                  <div className="flex items-center gap-1.5">
                    <Input
                      value={draftTenant}
                      onChange={(e) => setDraftTenant(e.target.value)}
                      className="h-8 text-[11px] font-mono tabular-nums"
                      placeholder="UUID Tenant"
                    />
                    <Button
                      size="sm"
                      variant="secondary"
                      className="h-8 px-2.5 text-xs shrink-0"
                      onClick={() => {
                        setTenantId(draftTenant);
                        setOpenMenu(null);
                      }}
                    >
                      Set
                    </Button>
                  </div>
                </div>
                )}
              </div>
            )}
          </div>

          {can("action:create_booking") && (
            <Button
              size="sm"
              variant="accent"
              onClick={() => setBookingOpen(true)}
              className="ml-1 h-9 rounded-lg px-3 font-semibold shrink-0"
              aria-label="Buat Booking"
            >
              <Plus className="h-4 w-4" />
              <span className="hidden sm:inline">Booking</span>
            </Button>
          )}
        </div>
      </header>

      {/* BODY BELOW FULL-WIDTH TOP BAR */}
      <div className="flex flex-1 min-w-0">
        {/* Desktop Sidebar: Collapsed Icon Rail (72px) OR Expanded Full Sidebar (252px) */}
        <aside
          className={cn(
            "hidden sticky top-14 z-30 h-[calc(100vh-3.5rem)] shrink-0 flex-col border-r border-border bg-card transition-all duration-150 lg:flex",
            collapsed ? "w-[72px]" : "w-[252px]"
          )}
        >
          {/* Toggle Button matching image_fdbebc.png */}
          <div className={cn("shrink-0 pt-3.5 pb-2", collapsed ? "px-3" : "px-3.5")}>
            {collapsed ? (
              <button
                type="button"
                onClick={() => toggleCollapsed(false)}
                title="Buka sidebar penuh"
                aria-label="Buka sidebar penuh"
                className="mx-auto flex h-11 w-11 items-center justify-center rounded-xl border border-border bg-card text-foreground shadow-rail-btn transition-colors hover:border-primary/40 hover:bg-accent/50 hover:text-primary"
              >
                <SidebarToggleGlyph direction="right" />
              </button>
            ) : (
              <button
                type="button"
                onClick={() => toggleCollapsed(true)}
                className="flex h-10 w-full items-center gap-2.5 rounded-xl border border-border bg-card px-3 text-xs font-medium text-muted-foreground shadow-rail-btn transition-colors hover:border-primary/40 hover:bg-accent/50 hover:text-primary"
              >
                <SidebarToggleGlyph direction="left" />
                <span>Sembunyikan sidebar</span>
              </button>
            )}
          </div>

          {/* Navigation Content */}
          {collapsed ? (
            /* EXACT 10-ICON RAIL (image_fdbebc.png) */
            <nav className="flex-1 flex flex-col items-center gap-2 py-2 px-2">
              {visibleRailSlots.map((slot) => {
                const Icon = slot.icon;
                const isActive = slot.items.some((item) => item.href === pathname);
                const badgeCount = getSlotBadgeCount(slot);
                const primaryHref =
                  slot.items[0]?.href ??
                  (isDriverOnly ? "/drivers/schedule" : "/dashboard");
                const isHovered = hoveredSlotId === slot.id;

                return (
                  <div
                    key={slot.id}
                    className="relative flex w-full justify-center"
                    onMouseEnter={() => setHoveredSlotId(slot.id)}
                    onMouseLeave={() => setHoveredSlotId(null)}
                  >
                    <Link
                      href={primaryHref}
                      aria-label={slot.label}
                      className={cn(
                        "relative flex h-11 w-11 items-center justify-center rounded-xl transition-colors",
                        isActive
                          ? "bg-accent text-primary"
                          : "text-muted-foreground hover:bg-secondary hover:text-primary"
                      )}
                    >
                      <Icon
                        className={cn(
                          "h-[21px] w-[21px] transition-colors",
                          isActive
                            ? "stroke-[2.1] fill-primary/20 text-primary"
                            : "stroke-[1.65]"
                        )}
                      />
                      {badgeCount > 0 && (
                        <span className="absolute right-2 top-2 h-2.5 w-2.5 rounded-full bg-brand-decline ring-2 ring-card" />
                      )}
                    </Link>

                    {/* Floating Flyout Menu / Tooltip beside Icon Rail */}
                    {isHovered && (
                      <div className="absolute left-full top-0 z-50 pl-2">
                        <div className="min-w-[204px] rounded-xl border border-border bg-card p-1.5 shadow-card-overlap">
                          <p className="px-2.5 py-1.5 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle">
                            {slot.label}
                          </p>
                          <div className="space-y-0.5">
                            {slot.items.map((item) => {
                              const SubIcon = item.icon;
                              const subActive = pathname === item.href;
                              const subCount = getItemBadgeCount(item.href);
                              return (
                                <Link
                                  key={item.href}
                                  href={item.href}
                                  onClick={() => setHoveredSlotId(null)}
                                  className={cn(
                                    "flex items-center justify-between gap-2 rounded-lg px-2.5 py-2 text-xs transition-colors",
                                    subActive
                                      ? "bg-accent font-semibold text-primary"
                                      : "font-medium text-foreground hover:bg-secondary hover:text-primary"
                                  )}
                                >
                                  <span className="flex items-center gap-2 min-w-0">
                                    <SubIcon className="h-3.5 w-3.5 shrink-0" />
                                    <span className="truncate">{item.label}</span>
                                  </span>
                                  {subCount > 0 && (
                                    <span className="inline-flex h-4 min-w-4 items-center justify-center rounded-full bg-brand-decline px-1 text-[10px] font-bold text-primary-foreground tabular-nums">
                                      {subCount}
                                    </span>
                                  )}
                                </Link>
                              );
                            })}
                          </div>
                        </div>
                      </div>
                    )}
                  </div>
                );
              })}
            </nav>
          ) : (
            /* EXPANDED 7-GROUP SIDEBAR */
            <nav className="min-h-0 flex-1 overflow-y-auto px-3 py-2 space-y-3">
              {visibleGroups.map((group) => {
                const isClosed = Boolean(closedGroups[group.title]);
                return (
                  <div key={group.title} className="space-y-0.5">
                    <button
                      type="button"
                      onClick={() => toggleGroup(group.title)}
                      className="flex w-full items-center justify-between px-2.5 py-1 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle transition-colors hover:text-foreground"
                    >
                      <span className="truncate">{group.title}</span>
                      {isClosed ? (
                        <ChevronRight className="h-3 w-3 shrink-0" />
                      ) : (
                        <ChevronDown className="h-3 w-3 shrink-0" />
                      )}
                    </button>
                    {!isClosed &&
                      group.items.map((item) => {
                        const Icon = item.icon;
                        const active = pathname === item.href;
                        const badgeCount = getItemBadgeCount(item.href);
                        return (
                          <Link
                            key={item.href}
                            href={item.href}
                            className={cn(
                              "group flex items-center justify-between gap-2 rounded-lg px-2.5 py-2 text-[13px] transition-colors",
                              active
                                ? "bg-accent font-semibold text-primary"
                                : "font-medium text-muted-foreground hover:bg-secondary hover:text-foreground"
                            )}
                          >
                            <span className="flex items-center gap-2.5 min-w-0">
                              <span className="relative shrink-0">
                                <Icon
                                  className={cn(
                                    "h-4 w-4 transition-colors",
                                    active
                                      ? "text-primary"
                                      : "text-muted-foreground group-hover:text-foreground"
                                  )}
                                />
                                {badgeCount > 0 && (
                                  <span className="absolute -right-0.5 -top-0.5 h-1.5 w-1.5 rounded-full bg-brand-decline" />
                                )}
                              </span>
                              <span className="truncate">{item.label}</span>
                            </span>
                            {badgeCount > 0 && (
                              <span
                                className={cn(
                                  "inline-flex h-5 min-w-5 items-center justify-center rounded-full px-1.5 text-[10px] font-semibold tabular-nums",
                                  active
                                    ? "bg-primary text-primary-foreground"
                                    : "bg-status-overdue-soft text-status-overdue"
                                )}
                              >
                                {badgeCount}
                              </span>
                            )}
                          </Link>
                        );
                      })}
                  </div>
                );
              })}
            </nav>
          )}

          {/* Sidebar Footer: Help Center Link */}
          <div
            className={cn(
              "shrink-0 border-t border-border p-2",
              collapsed ? "flex justify-center" : "px-3 py-2.5"
            )}
          >
            {collapsed ? (
              <Link
                href="/help"
                title="Pusat Bantuan & Panduan"
                aria-label="Pusat Bantuan & Panduan"
                className={cn(
                  "flex h-10 w-10 items-center justify-center rounded-xl transition-colors",
                  pathname === "/help"
                    ? "bg-accent text-primary"
                    : "text-muted-foreground hover:bg-secondary hover:text-primary"
                )}
              >
                <BookOpen className="h-[19px] w-[19px]" />
              </Link>
            ) : (
              <Link
                href="/help"
                className={cn(
                  "flex w-full items-center gap-2.5 rounded-lg px-2.5 py-2 text-[13px] transition-colors",
                  pathname === "/help"
                    ? "bg-accent font-semibold text-primary"
                    : "font-medium text-muted-foreground hover:bg-secondary hover:text-foreground"
                )}
              >
                <BookOpen className="h-4 w-4 shrink-0" />
                <span className="truncate">Pusat Bantuan</span>
              </Link>
            )}
          </div>
        </aside>

        {/* Mobile Drawer */}
        {mobileOpen && (
          <div
            className="fixed inset-0 z-50 flex bg-foreground/30 backdrop-blur-[2px] lg:hidden"
            onClick={(e) => {
              if (e.target === e.currentTarget) setMobileOpen(false);
            }}
          >
            <aside className="flex h-full w-72 flex-col border-r border-border bg-card shadow-card-overlap">
              <div className="flex h-14 shrink-0 items-center justify-between border-b border-border px-4">
                <div className="flex items-center gap-2">
                  <PoolStationBrandMark />
                  <span className="font-heading text-sm font-bold text-foreground">
                    PoolStation
                  </span>
                </div>
                <Button
                  variant="ghost"
                  size="icon"
                  onClick={() => setMobileOpen(false)}
                  aria-label="Tutup menu"
                >
                  <X className="h-4 w-4" />
                </Button>
              </div>
              <nav className="min-h-0 flex-1 overflow-y-auto p-3 space-y-3">
                {visibleGroups.map((group) => (
                  <div key={group.title} className="space-y-0.5">
                    <p className="px-2.5 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle">
                      {group.title}
                    </p>
                    {group.items.map((item) => {
                      const Icon = item.icon;
                      const active = pathname === item.href;
                      const badgeCount = getItemBadgeCount(item.href);
                      return (
                        <Link
                          key={item.href}
                          href={item.href}
                          onClick={() => setMobileOpen(false)}
                          className={cn(
                            "flex items-center justify-between rounded-lg px-2.5 py-2 text-sm transition-colors",
                            active
                              ? "bg-accent font-semibold text-primary"
                              : "font-medium text-muted-foreground hover:bg-secondary hover:text-foreground"
                          )}
                        >
                          <span className="flex items-center gap-2.5">
                            <Icon className="h-4 w-4 shrink-0" />
                            <span>{item.label}</span>
                          </span>
                          {badgeCount > 0 && (
                            <span className="inline-flex h-5 min-w-5 items-center justify-center rounded-full bg-status-overdue-soft px-1.5 text-[10px] font-semibold text-status-overdue tabular-nums">
                              {badgeCount}
                            </span>
                          )}
                        </Link>
                      );
                    })}
                  </div>
                ))}
              </nav>
              <div className="shrink-0 border-t border-border p-3">
                <Link
                  href="/help"
                  onClick={() => setMobileOpen(false)}
                  className={cn(
                    "flex items-center gap-2.5 rounded-lg px-2.5 py-2 text-sm transition-colors",
                    pathname === "/help"
                      ? "bg-accent font-semibold text-primary"
                      : "font-medium text-muted-foreground hover:bg-secondary hover:text-foreground"
                  )}
                >
                  <BookOpen className="h-4 w-4 shrink-0" />
                  <span>Pusat Bantuan & Panduan</span>
                </Link>
              </div>
            </aside>
          </div>
        )}

        {/* Main Workspace Canvas */}
        <main className="flex-1 p-4 lg:p-6 min-w-0">{children}</main>
      </div>

      {/* Quick Module Command Palette (Ctrl+K) */}
      {commandOpen && (
        <div
          className="fixed inset-0 z-50 flex items-start justify-center bg-foreground/30 backdrop-blur-[2px] p-4 pt-20"
          onClick={(e) => {
            if (e.target === e.currentTarget) setCommandOpen(false);
          }}
        >
          <div className="w-full max-w-lg rounded-xl border border-border bg-card shadow-card-overlap overflow-hidden">
            <div className="flex items-center gap-2 border-b border-border px-4 py-3">
              <Search className="h-4 w-4 text-muted-subtle shrink-0" />
              <input
                autoFocus
                type="text"
                value={commandQuery}
                onChange={(e) => setCommandQuery(e.target.value)}
                placeholder="Ketik nama modul (contoh: Approvals, Armada, Audit)..."
                className="w-full bg-transparent text-sm text-foreground placeholder:text-muted-subtle focus:outline-none"
              />
              <button
                type="button"
                onClick={() => setCommandOpen(false)}
                className="text-muted-subtle hover:text-foreground"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
            <div className="max-h-72 overflow-y-auto p-2 space-y-0.5">
              {filteredNavItems.length === 0 ? (
                <p className="py-6 text-center text-xs text-muted-foreground">
                  Modul tidak ditemukan.
                </p>
              ) : (
                filteredNavItems.map((item) => {
                  const Icon = item.icon;
                  return (
                    <button
                      key={item.href}
                      type="button"
                      onClick={() => {
                        setCommandOpen(false);
                        setCommandQuery("");
                        router.push(item.href);
                      }}
                      className="flex w-full items-center justify-between rounded-lg px-3 py-2 text-left text-sm text-foreground transition-colors hover:bg-accent hover:text-primary"
                    >
                      <span className="flex items-center gap-2.5">
                        <Icon className="h-4 w-4 shrink-0" />
                        <span className="font-medium">{item.label}</span>
                      </span>
                      <span className="text-[11px] text-muted-subtle">
                        {item.group}
                      </span>
                    </button>
                  );
                })
              )}
            </div>
          </div>
        </div>
      )}

      <BookingCreateDialog
        open={bookingOpen}
        onClose={() => setBookingOpen(false)}
        onSuccess={() =>
          window.dispatchEvent(new CustomEvent("pool-station:data-refresh"))
        }
      />

      <ContextualHelpDrawer
        open={helpDrawerOpen}
        onClose={() => setHelpDrawerOpen(false)}
      />

      <DrawerModal
        open={pwOpen}
        onClose={() => setPwOpen(false)}
        title="Ganti Password Akun"
        description="Perbarui password login Anda. Password baru minimal 6 karakter."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setPwOpen(false)}>
              Batal
            </Button>
            <Button variant="accent" form="self-pw-form" type="submit" disabled={pwSaving}>
              {pwSaving ? "Menyimpan..." : "Simpan Password"}
            </Button>
          </>
        }
      >
        <form
          id="self-pw-form"
          className="space-y-4"
          onSubmit={async (e) => {
            e.preventDefault();
            setPwErr(null);
            setPwOk(null);
            if (newPw.length < 6) {
              setPwErr("Password baru minimal 6 karakter.");
              return;
            }
            if (newPw !== confirmPw) {
              setPwErr("Konfirmasi password baru tidak cocok.");
              return;
            }
            setPwSaving(true);
            try {
              await changeOwnPassword({
                current_password: curPw,
                new_password: newPw,
              });
              setPwOk("Password berhasil diperbarui.");
              setCurPw("");
              setNewPw("");
              setConfirmPw("");
            } catch (err) {
              setPwErr(
                err instanceof RbacApiError
                  ? err.message
                  : "Gagal mengganti password."
              );
            } finally {
              setPwSaving(false);
            }
          }}
        >
          {pwErr && (
            <div className="rounded-lg border border-status-overdue/30 bg-status-overdue-soft px-3 py-2 text-xs text-status-overdue">
              {pwErr}
            </div>
          )}
          {pwOk && (
            <div className="rounded-lg border border-status-available/30 bg-status-available-soft px-3 py-2 text-xs text-status-available">
              {pwOk}
            </div>
          )}
          <div className="space-y-1.5">
            <Label htmlFor="cur-pw">Password Saat Ini</Label>
            <Input
              id="cur-pw"
              type="password"
              value={curPw}
              onChange={(e) => setCurPw(e.target.value)}
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="new-pw">Password Baru</Label>
            <Input
              id="new-pw"
              type="password"
              value={newPw}
              onChange={(e) => setNewPw(e.target.value)}
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="confirm-pw">Ulangi Password Baru</Label>
            <Input
              id="confirm-pw"
              type="password"
              value={confirmPw}
              onChange={(e) => setConfirmPw(e.target.value)}
              required
            />
          </div>
        </form>
      </DrawerModal>

      {/* Live Real-Time Toast Notification */}
      {liveToast && (
        <div
          role="status"
          className="fixed bottom-4 right-4 z-50 w-80 overflow-hidden rounded-xl border border-border bg-card shadow-card-overlap"
        >
          <div className="flex items-start gap-2.5 p-3">
            <span
              className={cn(
                "mt-1 h-2.5 w-2.5 shrink-0 rounded-full",
                liveToast.tone === "warning"
                  ? "bg-status-maintenance"
                  : liveToast.tone === "success"
                    ? "bg-status-available"
                    : "bg-primary"
              )}
            />
            <Link
              href={liveToast.href}
              onClick={() => setLiveToast(null)}
              className="min-w-0 flex-1"
            >
              <p className="text-xs font-semibold text-foreground">
                {liveToast.title}
              </p>
              <p className="mt-0.5 text-[11px] text-muted-foreground">
                {liveToast.detail}
              </p>
            </Link>
            <button
              type="button"
              aria-label="Tutup notifikasi"
              onClick={() => setLiveToast(null)}
              className="text-muted-foreground hover:text-foreground"
            >
              <X className="h-3.5 w-3.5" />
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

export function AppShell({ children }: { children: React.ReactNode }) {
  return (
    <RoleProvider>
      <React.Suspense fallback={<div className="min-h-screen bg-background" />}>
        <ShellInner>{children}</ShellInner>
      </React.Suspense>
    </RoleProvider>
  );
}
