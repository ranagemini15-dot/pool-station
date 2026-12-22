"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname, useSearchParams } from "next/navigation";
import {
  AlertTriangle,
  Bell,
  Building2,
  CalendarClock,
  CalendarRange,
  CarFront,
  CheckSquare,
  ChevronDown,
  ChevronRight,
  ClipboardCheck,
  Database,
  Fuel,
  LayoutDashboard,
  ListChecks,
  MapPin,
  Menu,
  PanelLeftClose,
  PanelLeftOpen,
  PlugZap,
  Plus,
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
  X,
} from "lucide-react";
import {
  DEV_PERSONAS,
  getBookings,
  getGeofenceAlerts,
  getHealth,
  getIssues,
  getVehicleDocuments,
  getVehicles,
} from "@/lib/api";
import type { Permission } from "@/lib/rbac";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { BookingCreateDialog } from "./BookingCreateDialog";
import { RoleProvider, useRole } from "./RoleContext";

interface NavItem {
  href: string;
  label: string;
  icon: React.ComponentType<{ className?: string }>;
  permission: Permission;
}

// Exactly 7 Sidebar Navigation Groups matching docs/DESIGN.md v2.6 Section 4B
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
      { href: "/fleet", label: "Armada & Dokumen", icon: CarFront, permission: "view:fleet" },
      { href: "/vendors", label: "Vendor & Bengkel", icon: Building2, permission: "view:vendors" },
    ],
  },
  {
    title: "Perawatan & Insiden",
    items: [
      { href: "/issues", label: "Issue Triage", icon: AlertTriangle, permission: "view:issues" },
      { href: "/maintenance", label: "Work Orders & PM", icon: Wrench, permission: "view:maintenance" },
      { href: "/incidents", label: "Insiden & E-TLE", icon: Shield, permission: "view:incidents" },
    ],
  },
  {
    title: "BBM, Biaya & Analitik",
    items: [
      { href: "/fuel", label: "BBM & E-Toll", icon: Fuel, permission: "view:fuel" },
      { href: "/expenses", label: "Biaya & TCO", icon: ReceiptText, permission: "view:expenses" },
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
      { href: "/settings/integrations", label: "Integration Hub", icon: PlugZap, permission: "view:settings_integrations" },
      { href: "/settings/webhooks", label: "Webhooks", icon: WebhookIcon, permission: "view:settings_webhooks" },
      { href: "/settings/custom-fields", label: "Custom Fields", icon: SlidersHorizontal, permission: "view:settings_custom_fields" },
      { href: "/audit", label: "Audit Log", icon: ShieldCheck, permission: "view:audit" },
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
  "/fleet": ["Armada & Aset", "Kendaraan, Dokumen & Kartu"],
  "/master/fleet": ["Armada & Aset", "Master Armada & Rental"],
  "/vendors": ["Armada & Aset", "Vendor Rental & Bengkel"],
  "/issues": ["Perawatan & Insiden", "Issue Triage"],
  "/maintenance": ["Perawatan & Insiden", "Work Orders & PM"],
  "/incidents": ["Perawatan & Insiden", "Insiden & E-TLE"],
  "/fuel": ["BBM & Biaya", "Log BBM & Kartu E-Toll"],
  "/expenses": ["BBM & Biaya", "Biaya & TCO"],
  "/master/pools": ["Master Data", "Lokasi Pools"],
  "/master/employees": ["Master Data", "Karyawan & SIM"],
  "/master/policies": ["Master Data", "Kebijakan Tenant"],
  "/master/inspection-templates": ["Master Data", "Checklist Dinamis"],
  "/master/references": ["Master Data", "Referensi Dinamis"],
  "/settings/users": ["Sistem & Integrasi", "User, Scopes, Plt & Kiosk"],
  "/settings/integrations": ["Sistem & Integrasi", "Integration Hub"],
  "/settings/webhooks": ["Sistem & Integrasi", "Webhooks & Delivery Logs"],
  "/settings/custom-fields": ["Sistem & Integrasi", "Custom Field Builder"],
  "/settings/rbac": ["Sistem & Integrasi", "Matriks RBAC"],
  "/audit": ["Sistem & Integrasi", "Security & Audit Log"],
};

interface AlertItem {
  id: string;
  label: string;
  detail: string;
  href: string;
  tone: "overdue" | "due-soon" | "maintenance";
}

function ShellInner({ children }: { children: React.ReactNode }) {
  const pathname = usePathname() || "/dashboard";
  const searchParams = useSearchParams();
  const isKiosk = pathname === "/board" && searchParams.get("kiosk") === "true";

  const {
    persona,
    switchPersona,
    tenantId,
    setTenantId,
    can,
    pools,
    activePoolId,
    setActivePoolId,
  } = useRole();

  const [collapsed, setCollapsed] = React.useState(false);
  const [mobileOpen, setMobileOpen] = React.useState(false);
  const [bookingOpen, setBookingOpen] = React.useState(false);
  const [apiOnline, setApiOnline] = React.useState<boolean | null>(null);
  const [closedGroups, setClosedGroups] = React.useState<Record<string, boolean>>({});
  const [alertOpen, setAlertOpen] = React.useState(false);
  const [alerts, setAlerts] = React.useState<AlertItem[]>([]);
  const [tenantEditOpen, setTenantEditOpen] = React.useState(false);
  const [draftTenant, setDraftTenant] = React.useState(tenantId);

  React.useEffect(() => {
    setDraftTenant(tenantId);
  }, [tenantId]);

  const loadAlerts = React.useCallback(async () => {
    try {
      const [vehRes, bkgRes, issueRes, geoRes] = await Promise.all([
        getVehicles({ limit: 50 }).catch(() => ({ items: [] })),
        getBookings({ status: "PENDING_APPROVAL", limit: 20 }).catch(() => ({ items: [] })),
        getIssues({ priority: "CRITICAL", status: "OPEN", limit: 10 }).catch(() => ({ items: [] })),
        getGeofenceAlerts().catch(() => []),
      ]);

      const next: AlertItem[] = [];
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
  }, []);

  React.useEffect(() => {
    if (isKiosk) return;
    getHealth()
      .then(() => setApiOnline(true))
      .catch(() => setApiOnline(false));
    loadAlerts();
    const onRefresh = () => loadAlerts();
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () => window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [isKiosk, loadAlerts, tenantId]);

  if (isKiosk) {
    return <div className="min-h-screen bg-background">{children}</div>;
  }

  const breadcrumbs = BREADCRUMB_MAP[pathname] ?? ["Pool Station"];
  const visibleGroups = NAV_GROUPS.map((g) => ({
    ...g,
    items: g.items.filter((i) => can(i.permission)),
  })).filter((g) => g.items.length > 0);

  const toggleGroup = (title: string) => {
    setClosedGroups((prev) => ({ ...prev, [title]: !prev[title] }));
  };

  return (
    <div className="flex min-h-screen bg-background">
      {/* Desktop Sidebar */}
      <aside
        className={cn(
          "hidden shrink-0 flex-col border-r border-border bg-card transition-all duration-150 lg:flex",
          collapsed ? "w-16" : "w-60"
        )}
      >
        <div
          className={cn(
            "flex h-14 items-center border-b border-border px-3",
            collapsed ? "justify-center" : "justify-between"
          )}
        >
          {!collapsed && (
            <Link href="/dashboard" className="flex items-center gap-2 min-w-0">
              <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md bg-primary text-primary-foreground">
                <CarFront className="h-4 w-4" />
              </div>
              <div className="min-w-0">
                <p className="truncate font-heading text-sm font-bold leading-none text-foreground">
                  Pool Station
                </p>
                <p className="mt-0.5 truncate text-[11px] text-muted-foreground">
                  Enterprise v2.6
                </p>
              </div>
            </Link>
          )}
          <Button
            variant="ghost"
            size="icon"
            onClick={() => setCollapsed((c) => !c)}
            aria-label={collapsed ? "Perluas sidebar" : "Ciutkan sidebar"}
          >
            {collapsed ? (
              <PanelLeftOpen className="h-4 w-4" />
            ) : (
              <PanelLeftClose className="h-4 w-4" />
            )}
          </Button>
        </div>

        <nav className="flex-1 overflow-y-auto p-2 space-y-3">
          {visibleGroups.map((group) => {
            const isClosed = Boolean(closedGroups[group.title]) && !collapsed;
            return (
              <div key={group.title} className="space-y-0.5">
                {!collapsed && (
                  <button
                    type="button"
                    onClick={() => toggleGroup(group.title)}
                    className="flex w-full items-center justify-between px-2 py-1 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle hover:text-foreground"
                  >
                    <span className="truncate">{group.title}</span>
                    {isClosed ? (
                      <ChevronRight className="h-3 w-3 shrink-0" />
                    ) : (
                      <ChevronDown className="h-3 w-3 shrink-0" />
                    )}
                  </button>
                )}
                {!isClosed &&
                  group.items.map((item) => {
                    const Icon = item.icon;
                    const active = pathname === item.href;
                    return (
                      <Link
                        key={item.href}
                        href={item.href}
                        title={collapsed ? item.label : undefined}
                        className={cn(
                          "flex items-center gap-2.5 rounded-md px-2.5 py-1.5 text-[13px] font-medium transition-colors",
                          collapsed && "justify-center px-0 py-2",
                          active
                            ? "bg-primary text-primary-foreground"
                            : "text-muted-foreground hover:bg-secondary hover:text-foreground"
                        )}
                      >
                        <Icon className="h-4 w-4 shrink-0" />
                        {!collapsed && (
                          <span className="truncate">{item.label}</span>
                        )}
                      </Link>
                    );
                  })}
              </div>
            );
          })}
        </nav>

        {!collapsed && (
          <div className="border-t border-border p-3 text-xs text-muted-foreground space-y-1.5">
            <div className="flex items-center justify-between">
              <span>Tenant</span>
              <button
                type="button"
                onClick={() => setTenantEditOpen((o) => !o)}
                title={tenantId}
                className="inline-flex items-center gap-1 rounded bg-secondary px-1.5 py-0.5 font-mono text-[10px] font-semibold text-foreground tabular-nums hover:bg-secondary/80"
              >
                <Database className="h-2.5 w-2.5" />
                {tenantId.slice(0, 8)}
              </button>
            </div>
            {tenantEditOpen && (
              <div className="flex items-center gap-1 pt-1">
                <Input
                  value={draftTenant}
                  onChange={(e) => setDraftTenant(e.target.value)}
                  className="h-7 text-[10px] font-mono tabular-nums"
                  placeholder="UUID Tenant"
                />
                <Button
                  size="sm"
                  variant="secondary"
                  className="h-7 px-2 text-[10px]"
                  onClick={() => {
                    setTenantId(draftTenant);
                    setTenantEditOpen(false);
                  }}
                >
                  Set
                </Button>
              </div>
            )}
            <div className="flex items-center justify-between">
              <span>API Status</span>
              <span
                className={cn(
                  "inline-flex items-center gap-1 font-medium",
                  apiOnline === true
                    ? "text-status-available"
                    : apiOnline === false
                      ? "text-status-overdue"
                      : "text-muted-foreground"
                )}
              >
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
                {apiOnline === true
                  ? "Online"
                  : apiOnline === false
                    ? "Offline"
                    : "Cek..."}
              </span>
            </div>
          </div>
        )}
      </aside>

      {/* Mobile Drawer */}
      {mobileOpen && (
        <div
          className="fixed inset-0 z-50 flex bg-foreground/40 lg:hidden"
          onClick={(e) => {
            if (e.target === e.currentTarget) setMobileOpen(false);
          }}
        >
          <aside className="flex h-full w-64 flex-col border-r border-border bg-card shadow-sm">
            <div className="flex h-14 items-center justify-between border-b border-border px-4">
              <span className="font-heading text-sm font-bold text-foreground">
                Pool Station v2.6
              </span>
              <Button
                variant="ghost"
                size="icon"
                onClick={() => setMobileOpen(false)}
                aria-label="Tutup menu"
              >
                <X className="h-4 w-4" />
              </Button>
            </div>
            <nav className="flex-1 overflow-y-auto p-3 space-y-3">
              {visibleGroups.map((group) => (
                <div key={group.title} className="space-y-0.5">
                  <p className="px-2.5 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle">
                    {group.title}
                  </p>
                  {group.items.map((item) => {
                    const Icon = item.icon;
                    const active = pathname === item.href;
                    return (
                      <Link
                        key={item.href}
                        href={item.href}
                        onClick={() => setMobileOpen(false)}
                        className={cn(
                          "flex items-center gap-2.5 rounded-md px-2.5 py-2 text-sm font-medium",
                          active
                            ? "bg-primary text-primary-foreground"
                            : "text-muted-foreground hover:bg-secondary hover:text-foreground"
                        )}
                      >
                        <Icon className="h-4 w-4 shrink-0" />
                        <span>{item.label}</span>
                      </Link>
                    );
                  })}
                </div>
              ))}
            </nav>
          </aside>
        </div>
      )}

      {/* Main Content */}
      <div className="flex min-w-0 flex-1 flex-col">
        {/* Sticky Top Bar (56px) */}
        <header className="sticky top-0 z-30 flex h-14 items-center justify-between gap-2 border-b border-border bg-card px-4 shadow-sm lg:px-6">
          <div className="flex items-center gap-2 min-w-0">
            <Button
              variant="ghost"
              size="icon"
              className="lg:hidden shrink-0"
              onClick={() => setMobileOpen(true)}
              aria-label="Buka menu navigasi"
            >
              <Menu className="h-5 w-5" />
            </Button>
            <nav
              aria-label="Breadcrumb"
              className="flex items-center gap-1.5 text-sm min-w-0"
            >
              {breadcrumbs.map((crumb, idx) => (
                <React.Fragment key={crumb}>
                  {idx > 0 && (
                    <ChevronRight className="hidden sm:inline h-3.5 w-3.5 shrink-0 text-muted-subtle" />
                  )}
                  <span
                    className={cn(
                      "truncate",
                      idx === breadcrumbs.length - 1
                        ? "font-heading font-semibold text-foreground"
                        : "hidden sm:inline text-muted-foreground"
                    )}
                  >
                    {crumb}
                  </span>
                </React.Fragment>
              ))}
            </nav>
          </div>

          <div className="flex items-center gap-2 shrink-0">
            {/* Active Pool Scope Selector */}
            <div className="hidden xl:block">
              <Select
                id="header-active-pool"
                className="h-8 w-44 text-xs"
                value={activePoolId}
                onChange={(e) => setActivePoolId(e.target.value)}
                aria-label="Filter pool aktif"
              >
                <option value="">Semua Pool</option>
                {pools.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.code} — {p.name}
                  </option>
                ))}
              </Select>
            </div>

            {/* Alert Center */}
            <div className="relative">
              <Button
                variant="ghost"
                size="icon"
                onClick={() => setAlertOpen((o) => !o)}
                aria-label="Pusat peringatan"
                className="relative"
              >
                <Bell className="h-4 w-4" />
                {alerts.length > 0 && (
                  <span className="absolute right-1 top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-status-overdue px-1 text-[10px] font-bold text-primary-foreground tabular-nums">
                    {alerts.length}
                  </span>
                )}
              </Button>
              {alertOpen && (
                <div className="absolute right-0 mt-2 w-80 rounded-lg border border-border bg-card shadow-sm z-40">
                  <div className="flex items-center justify-between border-b border-border px-3.5 py-2.5">
                    <span className="font-heading text-xs font-semibold text-foreground">
                      Alert Center ({alerts.length})
                    </span>
                    <button
                      type="button"
                      onClick={() => setAlertOpen(false)}
                      className="text-muted-foreground hover:text-foreground"
                    >
                      <X className="h-3.5 w-3.5" />
                    </button>
                  </div>
                  <div className="max-h-80 divide-y divide-border overflow-y-auto">
                    {alerts.length === 0 ? (
                      <p className="p-4 text-center text-xs text-muted-foreground">
                        Tidak ada peringatan aktif.
                      </p>
                    ) : (
                      alerts.map((a) => (
                        <Link
                          key={a.id}
                          href={a.href}
                          onClick={() => setAlertOpen(false)}
                          className="block px-3.5 py-2.5 hover:bg-secondary/60 transition-colors"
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
                          <p className="text-[11px] text-muted-foreground truncate">
                            {a.detail}
                          </p>
                        </Link>
                      ))
                    )}
                  </div>
                </div>
              )}
            </div>

            {/* Dev Role/Actor Switcher */}
            <Select
              id="header-dev-role"
              className="h-8 w-32 sm:w-48 text-xs"
              value={persona.id}
              onChange={(e) => switchPersona(e.target.value)}
              aria-label="Pilih role dev"
            >
              {DEV_PERSONAS.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.label}
                </option>
              ))}
            </Select>

            {can("action:create_booking") && (
              <Button
                size="sm"
                variant="accent"
                onClick={() => setBookingOpen(true)}
                className="shrink-0"
                aria-label="Buat Booking"
              >
                <Plus className="h-4 w-4" />
                <span className="hidden sm:inline">Booking</span>
              </Button>
            )}
          </div>
        </header>

        <main className="flex-1 p-4 lg:p-6 min-w-0">{children}</main>
      </div>

      <BookingCreateDialog
        open={bookingOpen}
        onClose={() => setBookingOpen(false)}
        onSuccess={() =>
          window.dispatchEvent(new CustomEvent("pool-station:data-refresh"))
        }
      />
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
