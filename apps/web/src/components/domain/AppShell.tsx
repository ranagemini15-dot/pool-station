"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import {
  Bell,
  BookOpen,
  CalendarRange,
  Check,
  ChevronDown,
  ChevronRight,
  Cloud,
  CloudOff,
  Database,
  HelpCircle,
  LogOut,
  MapPin,
  Menu,
  Plus,
  Search,
  Settings2,
  X,
} from "lucide-react";
import { getAlertsSummary, getHealth } from "@/lib/api";
import {
  describeRealtimeEvent,
  type RealtimeStatus,
  startRealtimeStream,
} from "@/lib/realtime";
import { isAllowedDriverWebPath } from "@/lib/auth";
import { changeOwnPassword, RbacApiError } from "@/lib/rbac-api";
import {
  EXTRA_COMMAND_ITEMS,
  filterNavGroupsByQuery,
  findGroupIdForPath,
  getBreadcrumbForPath,
  getInitialClosedGroups,
  NAV_GROUPS,
  NAV_ZONE_LABELS,
  type NavGroup,
  type NavItem,
  type SearchableNavItem,
  searchNavItems,
} from "@/lib/nav-config";
import type { Permission } from "@/lib/rbac";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { BookingCreateDialog } from "./BookingCreateDialog";
import { ContextualHelpDrawer } from "./ContextualHelpDrawer";
import { RoleProvider, useRole } from "./RoleContext";

const DRIVER_ONLY_GROUP: NavGroup = {
  id: "driver-portal",
  title: "Portal Supir",
  shortLabel: "Portal Supir",
  zone: "OPERATIONAL",
  icon: CalendarRange,
  defaultOpen: true,
  items: [
    {
      href: "/drivers/schedule",
      label: "Jadwal & Tugas Saya",
      icon: CalendarRange,
      permission: "view:drivers",
      description: "Lihat jadwal tugas, konfirmasi, dan riwayat perjalanan.",
      keywords: ["jadwal", "tugas", "supir", "driver", "trip"],
    },
    {
      href: "/help",
      label: "Pusat Bantuan",
      icon: BookOpen,
      permission: "view:drivers",
      description: "Panduan penggunaan aplikasi dan FAQ operasional.",
      keywords: ["bantuan", "help", "panduan", "manual", "faq"],
    },
  ],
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

  // Default terbuka di desktop agar alur 6 grup & label menu langsung terbaca
  const [collapsed, setCollapsed] = React.useState(false);
  const [mobileOpen, setMobileOpen] = React.useState(false);
  const [bookingOpen, setBookingOpen] = React.useState(false);
  const [apiOnline, setApiOnline] = React.useState<boolean | null>(null);
  const [closedGroups, setClosedGroups] = React.useState<Record<string, boolean>>(() =>
    getInitialClosedGroups()
  );
  const [hoveredSlotId, setHoveredSlotId] = React.useState<string | null>(null);
  const [openMenu, setOpenMenu] = React.useState<"pool" | "alert" | "profile" | null>(null);
  const [commandOpen, setCommandOpen] = React.useState(false);
  const [commandQuery, setCommandQuery] = React.useState("");
  const [sidebarQuery, setSidebarQuery] = React.useState("");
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
      const saved = window.localStorage.getItem("pool_station_sidebar_collapsed_v2");
      if (saved === "true") setCollapsed(true);
      else if (saved === "false") setCollapsed(false);
    } catch {
      // ignore storage errors
    }
  }, []);

  // Smart Accordion: otomatis buka grup tempat halaman aktif berada
  React.useEffect(() => {
    const activeGroupId = findGroupIdForPath(pathname);
    if (!activeGroupId) return;
    setClosedGroups((prev) =>
      prev[activeGroupId] ? { ...prev, [activeGroupId]: false } : prev
    );
  }, [pathname]);

  const toggleCollapsed = (next: boolean) => {
    setCollapsed(next);
    setHoveredSlotId(null);
    try {
      window.localStorage.setItem("pool_station_sidebar_collapsed_v2", String(next));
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
      const summary = await getAlertsSummary({ doc_days: 30 });

      setPendingApprovalsCount(summary.pending_approvals_count ?? 0);
      setCriticalIssuesCount(summary.critical_issues_count ?? 0);
      setPendingAppealsCount(summary.pending_appeals_count ?? 0);

      const next: AlertItem[] = [];
      if ((summary.pending_appeals_count ?? 0) > 0) {
        next.push({
          id: "pending-driver-appeals",
          label: `${summary.pending_appeals_count} Banding Supir`,
          detail: "Klik untuk meninjau & menunjuk supir pengganti.",
          href: "/drivers/schedule?tab=appeals",
          tone: "maintenance",
        });
      }
      for (const v of summary.overdue_vehicles ?? []) {
        next.push({
          id: `ov-${v.id}`,
          label: `Overdue · ${v.plate_number}`,
          detail: `${v.brand} ${v.model} terlambat kembali.`,
          href: "/board",
          tone: "overdue",
        });
      }
      for (const iss of summary.critical_issues ?? []) {
        next.push({
          id: `iss-${iss.id}`,
          label: `Issue Kritis · ${iss.issue_number}`,
          detail: iss.title,
          href: "/issues",
          tone: "overdue",
        });
      }
      if ((summary.pending_approvals_count ?? 0) > 0) {
        next.push({
          id: "pending-approvals",
          label: `${summary.pending_approvals_count} Menunggu Approval`,
          detail: "Klik untuk memproses antrean persetujuan.",
          href: "/approvals",
          tone: "due-soon",
        });
      }
      for (const ga of (summary.geofence_alerts ?? []).slice(0, 3)) {
        next.push({
          id: `geo-${ga.id}`,
          label: `Geofence · ${ga.alert_type}`,
          detail: ga.message || "Peringatan zona operasional.",
          href: "/map",
          tone: "maintenance",
        });
      }
      for (const d of summary.expiring_documents ?? []) {
        if (d.days_left <= 30) {
          next.push({
            id: `doc-${d.id}`,
            label: `${d.doc_type} · ${d.plate_number}`,
            detail:
              d.days_left < 0
                ? `Lewat tempo (${d.expiry_date})`
                : `Jatuh tempo H-${d.days_left}`,
            href: "/fleet",
            tone: d.days_left < 0 ? "overdue" : "due-soon",
          });
        }
      }
      setAlerts(next.slice(0, 12));
    } catch {
      // silent in header poll
    }
  }, [isDriverOnly]);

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

  const breadcrumbs = getBreadcrumbForPath(pathname, isDriverOnly);
  const visibleGroups: NavGroup[] = isDriverOnly
    ? [DRIVER_ONLY_GROUP]
    : NAV_GROUPS.map((g) => ({
        ...g,
        items: g.items.filter((i) => can(i.permission)),
      })).filter((g) => g.items.length > 0);

  const isSidebarSearching = sidebarQuery.trim().length > 0;
  const displayedGroups = isSidebarSearching
    ? filterNavGroupsByQuery(visibleGroups, sidebarQuery)
    : visibleGroups;
  const operationalGroups = displayedGroups.filter((g) => g.zone === "OPERATIONAL");
  const adminGroups = displayedGroups.filter((g) => g.zone === "ADMIN");

  const flatNavItems: SearchableNavItem[] = isDriverOnly
    ? DRIVER_ONLY_GROUP.items.map((item) => ({
        ...item,
        group: DRIVER_ONLY_GROUP.title,
      }))
    : [
        ...visibleGroups.flatMap((g) =>
          g.items.map((item) => ({ ...item, group: g.title }))
        ),
        ...EXTRA_COMMAND_ITEMS.filter((item) => can(item.permission)),
        {
          href: "/help",
          label: "Pusat Bantuan & Panduan",
          icon: BookOpen,
          permission: "view:dashboard" as Permission,
          group: "Bantuan",
          description: "SOP per role, arti status warna, dan FAQ operasional.",
          keywords: ["bantuan", "help", "panduan", "manual", "sop", "faq"],
        },
      ];
  const filteredNavItems = searchNavItems(flatNavItems, commandQuery);

  const activePool = pools.find((p) => p.id === activePoolId);
  const toggleGroup = (groupId: string) => {
    setClosedGroups((prev) => ({ ...prev, [groupId]: !prev[groupId] }));
  };

  const getItemBadgeCount = (href: string): number => {
    if (href === "/approvals") return pendingApprovalsCount;
    if (href === "/drivers/schedule") return pendingAppealsCount;
    if (href === "/issues") return criticalIssuesCount;
    return 0;
  };

  const getGroupBadgeCount = (group: NavGroup): number =>
    group.items.reduce((acc, item) => acc + getItemBadgeCount(item.href), 0);

  const renderGroupSection = (
    groups: NavGroup[],
    zoneLabel: string | null,
    options: { collapsible: boolean; onNavigate?: () => void }
  ) => (
    <div className="space-y-3">
      {zoneLabel && (
        <p className="px-2.5 pt-1 text-[10px] font-bold uppercase tracking-widest text-muted-subtle">
          {zoneLabel}
        </p>
      )}
      {groups.map((group) => {
        const isClosed =
          !isSidebarSearching &&
          options.collapsible &&
          Boolean(closedGroups[group.id]);
        const groupBadge = getGroupBadgeCount(group);
        return (
          <div key={group.id} className="space-y-0.5">
            {options.collapsible ? (
              <button
                type="button"
                onClick={() => toggleGroup(group.id)}
                className="flex w-full items-center justify-between rounded-md px-2.5 py-1 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle transition-colors hover:bg-secondary/60 hover:text-foreground"
              >
                <span className="flex items-center gap-1.5 truncate">
                  <span className="truncate">{group.title}</span>
                  {isClosed && groupBadge > 0 && (
                    <span className="inline-flex h-4 min-w-4 items-center justify-center rounded-full bg-status-overdue-soft px-1 text-[9px] font-bold text-status-overdue tabular-nums">
                      {groupBadge}
                    </span>
                  )}
                </span>
                {isClosed ? (
                  <ChevronRight className="h-3 w-3 shrink-0" />
                ) : (
                  <ChevronDown className="h-3 w-3 shrink-0" />
                )}
              </button>
            ) : (
              <p className="px-2.5 py-1 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle">
                {group.title}
              </p>
            )}
            {!isClosed &&
              group.items.map((item: NavItem) => {
                const Icon = item.icon;
                const active =
                  pathname === item.href ||
                  (item.href !== "/dashboard" &&
                    pathname.startsWith(`${item.href}/`));
                const badgeCount = getItemBadgeCount(item.href);
                return (
                  <Link
                    key={item.href}
                    href={item.href}
                    onClick={options.onNavigate}
                    className={cn(
                      "group flex items-center justify-between gap-2 rounded-lg px-2.5 py-2 text-[13px] transition-colors",
                      active
                        ? "bg-accent font-semibold text-primary"
                        : "font-medium text-muted-foreground hover:bg-secondary hover:text-foreground"
                    )}
                  >
                    <span className="flex min-w-0 items-center gap-2.5">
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
                          "inline-flex h-5 min-w-5 shrink-0 items-center justify-center rounded-full px-1.5 text-[10px] font-semibold tabular-nums",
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
    </div>
  );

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
            title="Pencarian cepat menu atau tugas (Ctrl+K)"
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
          {/* Inline Menu Search (Expanded) / Expand Button (Collapsed) */}
          <div className={cn("shrink-0 pt-3.5 pb-2", collapsed ? "px-3" : "px-3")}>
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
              <div className="flex items-center gap-1.5">
                <div className="relative min-w-0 flex-1">
                  <Search className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-muted-subtle" />
                  <input
                    type="text"
                    value={sidebarQuery}
                    onChange={(e) => setSidebarQuery(e.target.value)}
                    placeholder="Cari menu..."
                    aria-label="Cari menu navigasi"
                    className="h-9 w-full rounded-lg border border-border bg-muted/40 pl-8 pr-7 text-xs text-foreground placeholder:text-muted-subtle transition-colors focus:border-primary focus:bg-card focus:outline-none"
                  />
                  {sidebarQuery && (
                    <button
                      type="button"
                      onClick={() => setSidebarQuery("")}
                      aria-label="Hapus pencarian menu"
                      className="absolute right-2 top-1/2 -translate-y-1/2 text-muted-subtle hover:text-foreground"
                    >
                      <X className="h-3.5 w-3.5" />
                    </button>
                  )}
                </div>
                <button
                  type="button"
                  onClick={() => toggleCollapsed(true)}
                  title="Ciutkan sidebar"
                  aria-label="Ciutkan sidebar"
                  className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-border bg-card text-muted-foreground transition-colors hover:border-primary/40 hover:bg-accent/50 hover:text-primary"
                >
                  <SidebarToggleGlyph direction="left" />
                </button>
              </div>
            )}
          </div>

          {/* Navigation Content */}
          {collapsed ? (
            /* 6-ICON RAIL SINKRON 1-KE-1 DENGAN 6 GRUP SIDEBAR TERBUKA */
            <nav className="flex-1 flex flex-col items-center gap-2 py-2 px-2">
              {visibleGroups.map((group, groupIdx) => {
                const Icon = group.icon;
                const isActive = group.items.some(
                  (item) =>
                    pathname === item.href ||
                    (item.href !== "/dashboard" &&
                      pathname.startsWith(`${item.href}/`))
                );
                const badgeCount = getGroupBadgeCount(group);
                const primaryHref =
                  group.items[0]?.href ??
                  (isDriverOnly ? "/drivers/schedule" : "/dashboard");
                const isHovered = hoveredSlotId === group.id;
                const prevZone =
                  groupIdx > 0 ? visibleGroups[groupIdx - 1]?.zone : null;
                const showZoneDivider =
                  prevZone === "OPERATIONAL" && group.zone === "ADMIN";

                return (
                  <React.Fragment key={group.id}>
                    {showZoneDivider && (
                      <div
                        className="my-1 w-7 border-t border-border"
                        aria-hidden="true"
                      />
                    )}
                    <div
                      className="relative flex w-full justify-center"
                      onMouseEnter={() => setHoveredSlotId(group.id)}
                      onMouseLeave={() => setHoveredSlotId(null)}
                    >
                      <Link
                        href={primaryHref}
                        aria-label={group.title}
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
                              ? "stroke-[2.1] text-primary"
                              : "stroke-[1.65]"
                          )}
                        />
                        {badgeCount > 0 && (
                          <span className="absolute right-2 top-2 h-2.5 w-2.5 rounded-full bg-brand-decline ring-2 ring-card" />
                        )}
                      </Link>

                      {/* Floating Flyout Menu identik dengan Expanded Sidebar */}
                      {isHovered && (
                        <div className="absolute left-full top-0 z-50 pl-2">
                          <div className="min-w-[244px] rounded-xl border border-border bg-card p-1.5 shadow-card-overlap">
                            <p className="px-2.5 py-1.5 text-[10px] font-semibold uppercase tracking-wider text-muted-subtle">
                              {group.title}
                            </p>
                            <div className="space-y-0.5">
                              {group.items.map((item) => {
                                const SubIcon = item.icon;
                                const subActive =
                                  pathname === item.href ||
                                  (item.href !== "/dashboard" &&
                                    pathname.startsWith(`${item.href}/`));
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
                                    <span className="flex min-w-0 items-center gap-2">
                                      <SubIcon className="h-3.5 w-3.5 shrink-0" />
                                      <span className="truncate">{item.label}</span>
                                    </span>
                                    {subCount > 0 && (
                                      <span className="inline-flex h-4 min-w-4 shrink-0 items-center justify-center rounded-full bg-brand-decline px-1 text-[10px] font-bold text-primary-foreground tabular-nums">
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
                  </React.Fragment>
                );
              })}
            </nav>
          ) : (
            /* EXPANDED 6-GROUP WORKFLOW SIDEBAR (SMART ACCORDION) */
            <nav className="min-h-0 flex-1 overflow-y-auto px-3 py-2 space-y-4">
              {displayedGroups.length === 0 ? (
                <div className="rounded-lg border border-dashed border-border bg-muted/30 px-3 py-6 text-center">
                  <p className="text-xs font-medium text-muted-foreground">
                    Menu tidak ditemukan
                  </p>
                  <button
                    type="button"
                    onClick={() => setSidebarQuery("")}
                    className="mt-2 text-xs font-semibold text-primary hover:underline"
                  >
                    Reset
                  </button>
                </div>
              ) : (
                <>
                  {operationalGroups.length > 0 &&
                    renderGroupSection(
                      operationalGroups,
                      adminGroups.length > 0 ? NAV_ZONE_LABELS.OPERATIONAL : null,
                      { collapsible: true }
                    )}
                  {adminGroups.length > 0 && (
                    <div
                      className={cn(
                        operationalGroups.length > 0 &&
                          "border-t border-border pt-3"
                      )}
                    >
                      {renderGroupSection(adminGroups, NAV_ZONE_LABELS.ADMIN, {
                        collapsible: true,
                      })}
                    </div>
                  )}
                </>
              )}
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
              <div className="shrink-0 border-b border-border px-3 py-2.5">
                <div className="relative">
                  <Search className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-muted-subtle" />
                  <input
                    type="text"
                    value={sidebarQuery}
                    onChange={(e) => setSidebarQuery(e.target.value)}
                    placeholder="Cari menu..."
                    aria-label="Cari menu navigasi"
                    className="h-9 w-full rounded-lg border border-border bg-muted/40 pl-8 pr-7 text-xs text-foreground placeholder:text-muted-subtle transition-colors focus:border-primary focus:bg-card focus:outline-none"
                  />
                  {sidebarQuery && (
                    <button
                      type="button"
                      onClick={() => setSidebarQuery("")}
                      aria-label="Hapus pencarian menu"
                      className="absolute right-2 top-1/2 -translate-y-1/2 text-muted-subtle hover:text-foreground"
                    >
                      <X className="h-3.5 w-3.5" />
                    </button>
                  )}
                </div>
              </div>
              <nav className="min-h-0 flex-1 overflow-y-auto p-3 space-y-4">
                {displayedGroups.length === 0 ? (
                  <div className="rounded-lg border border-dashed border-border bg-muted/30 px-3 py-6 text-center">
                    <p className="text-xs font-medium text-muted-foreground">
                      Menu tidak ditemukan
                    </p>
                    <button
                      type="button"
                      onClick={() => setSidebarQuery("")}
                      className="mt-2 text-xs font-semibold text-primary hover:underline"
                    >
                      Reset
                    </button>
                  </div>
                ) : (
                  <>
                    {operationalGroups.length > 0 &&
                      renderGroupSection(
                        operationalGroups,
                        adminGroups.length > 0 ? NAV_ZONE_LABELS.OPERATIONAL : null,
                        {
                          collapsible: false,
                          onNavigate: () => setMobileOpen(false),
                        }
                      )}
                    {adminGroups.length > 0 && (
                      <div
                        className={cn(
                          operationalGroups.length > 0 &&
                            "border-t border-border pt-3"
                        )}
                      >
                        {renderGroupSection(adminGroups, NAV_ZONE_LABELS.ADMIN, {
                          collapsible: false,
                          onNavigate: () => setMobileOpen(false),
                        })}
                      </div>
                    )}
                  </>
                )}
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
                placeholder="Cari menu atau tugas (contoh: gps, tangki, bon, banding, tco, minio)..."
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
            <div className="max-h-80 overflow-y-auto p-2 space-y-0.5">
              {filteredNavItems.length === 0 ? (
                <p className="py-6 text-center text-xs text-muted-foreground">
                  Menu atau tugas tidak ditemukan. Coba kata kunci seperti &ldquo;gps&rdquo;, &ldquo;bon&rdquo;, &ldquo;stnk&rdquo;, atau &ldquo;tco&rdquo;.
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
                      className="flex w-full items-center justify-between gap-3 rounded-lg px-3 py-2 text-left text-foreground transition-colors hover:bg-accent hover:text-primary"
                    >
                      <span className="flex min-w-0 items-start gap-2.5">
                        <Icon className="mt-0.5 h-4 w-4 shrink-0" />
                        <span className="min-w-0">
                          <span className="block truncate text-sm font-medium">
                            {item.label}
                          </span>
                          <span className="block truncate text-[11px] text-muted-foreground">
                            {item.description}
                          </span>
                        </span>
                      </span>
                      <span className="shrink-0 text-[11px] text-muted-subtle">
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
