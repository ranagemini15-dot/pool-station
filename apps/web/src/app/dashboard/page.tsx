"use client";

import * as React from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import {
  AlertCircle,
  AlertTriangle,
  CalendarClock,
  CarFront,
  CheckCircle2,
  Clock,
  Gavel,
  MapPinOff,
  Maximize2,
  Plus,
  QrCode,
  RefreshCw,
  Wrench,
} from "lucide-react";
import {
  ApiClientError,
  getBookings,
  getDriverAppeals,
  getGeofenceAlerts,
  getIssues,
  getVehicleDocuments,
  getVehicles,
  getWorkOrders,
} from "@/lib/api";
import type {
  Booking,
  GeofenceAlert,
  Issue,
  Vehicle,
  VehicleDocument,
  WorkOrder,
} from "@/lib/types";
import { formatDateTimeID, formatNumberID, formatTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { StatusBadge } from "@/components/ui/StatusBadge";
import {
  EntityHeroBanner,
  type EntityStackedAction,
} from "@/components/domain/EntityHeroBanner";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { BookingCreateDialog } from "@/components/domain/BookingCreateDialog";

function daysUntil(dateStr: string): number {
  const target = new Date(`${dateStr}T00:00:00`).getTime();
  const today = new Date().setHours(0, 0, 0, 0);
  return Math.ceil((target - today) / 86400000);
}

function DashboardContent() {
  const router = useRouter();
  const { activePoolId, pools, can } = useRole();

  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [workOrders, setWorkOrders] = React.useState<WorkOrder[]>([]);
  const [issues, setIssues] = React.useState<Issue[]>([]);
  const [alerts, setAlerts] = React.useState<GeofenceAlert[]>([]);
  const [dueDocs, setDueDocs] = React.useState<Array<VehicleDocument & { plate: string }>>([]);
  const [pendingAppeals, setPendingAppeals] = React.useState(0);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [bookingOpen, setBookingOpen] = React.useState(false);
  const [activeTab, setActiveTab] = React.useState<"handover" | "fleet">("handover");

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vehRes, bkgRes, woRes, geoAlerts, issRes, appealRes] = await Promise.all([
        getVehicles({ pool_id: activePoolId || undefined, limit: 100 }),
        getBookings({ limit: 50 }),
        getWorkOrders({ limit: 50 }),
        getGeofenceAlerts().catch(() => []),
        getIssues({ status: "OPEN", limit: 20 }).catch(() => ({ items: [] as Issue[] })),
        can("view:drivers")
          ? getDriverAppeals("APPEALED").catch(() => ({ pending_count: 0, total: 0, items: [] }))
          : Promise.resolve({ pending_count: 0, total: 0, items: [] }),
      ]);
      setVehicles(vehRes.items);
      setBookings(bkgRes.items);
      setWorkOrders(woRes.items);
      setAlerts(geoAlerts);
      setIssues(issRes.items);
      setPendingAppeals(appealRes.pending_count ?? 0);

      const docArrays = await Promise.all(
        vehRes.items.slice(0, 20).map((v) =>
          getVehicleDocuments(v.id)
            .then((docs) => docs.map((d) => ({ ...d, plate: v.plate_number })))
            .catch(() => [])
        )
      );
      const upcoming = docArrays
        .flat()
        .filter((d) => daysUntil(d.expiry_date) <= 45)
        .sort((a, b) => a.expiry_date.localeCompare(b.expiry_date));
      setDueDocs(upcoming);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat data operasional dashboard."
      );
    } finally {
      setLoading(false);
    }
  }, [activePoolId, can]);

  React.useEffect(() => {
    loadData();
    const onRefresh = () => loadData();
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () => window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [loadData]);

  const vehicleMap = React.useMemo(
    () => new Map(vehicles.map((v) => [v.id, v])),
    [vehicles]
  );

  const activePool = pools.find((p) => p.id === activePoolId);
  const activeFleet = vehicles.filter((v) => v.is_active).length;
  const availableCount = vehicles.filter((v) => v.status === "AVAILABLE").length;
  const ownedCount = vehicles.filter((v) => v.ownership_type === "OWNED").length;
  const rentedCount = vehicles.filter((v) => v.ownership_type === "RENTED").length;
  const inUseCount = vehicles.filter((v) => v.status === "IN_USE").length;
  const pendingCount = bookings.filter((b) => b.status === "PENDING_APPROVAL").length;
  const activeWorkOrders = workOrders.filter((w) =>
    ["OPEN", "IN_PROGRESS", "WAITING_PARTS"].includes(w.status)
  );
  const overdueCount = vehicles.filter((v) => v.status === "OVERDUE").length;
  const criticalIssues = issues.filter(
    (i) => i.priority === "CRITICAL" || i.is_unsafe_to_drive
  );
  const criticalCount =
    overdueCount +
    criticalIssues.length +
    activeWorkOrders.length +
    dueDocs.filter((d) => daysUntil(d.expiry_date) <= 30).length +
    alerts.length;

  const handoverQueue = bookings.filter(
    (b) => b.status === "APPROVED" || b.status === "CHECKED_OUT"
  );

  const stackedActions: EntityStackedAction[] = [
    ...(can("action:create_booking")
      ? [
          {
            label: "Buat Booking Baru",
            icon: <Plus className="h-4 w-4" />,
            variant: "primary" as const,
            onClick: () => setBookingOpen(true),
          },
        ]
      : [
          {
            label: "Buka Pool Board",
            icon: <CalendarClock className="h-4 w-4" />,
            variant: "primary" as const,
            onClick: () => router.push("/board"),
          },
        ]),
    {
      label: "Mode Kiosk Pos",
      icon: <Maximize2 className="h-4 w-4" />,
      variant: "outline",
      onClick: () => router.push("/board?kiosk=true"),
    },
    {
      label: loading ? "Memuat Data..." : "Muat Ulang Data",
      icon: <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />,
      variant: "outline",
      disabled: loading,
      onClick: loadData,
    },
  ];

  return (
    <div className="space-y-5">
      {/* MedServ Deep Teal Hero Banner + 2 Overlapping Summary Cards + Right Stacked Actions */}
      <EntityHeroBanner
        title="Operational Command Center"
        subtitle={
          activePool
            ? `Cakupan aktif: ${activePool.code} — ${activePool.name}`
            : "Pemantauan real-time armada, antrean approval, serah terima QR, dan peringatan operasional."
        }
        status={criticalCount > 0 ? "DUE_SOON" : "AVAILABLE"}
        stackedActions={stackedActions}
        tabs={[
          {
            key: "handover",
            label: "Antrean Serah Terima QR",
            count: handoverQueue.length > 0 ? handoverQueue.length : bookings.length,
          },
          {
            key: "fleet",
            label: "Status Cepat Armada",
            count: vehicles.length,
          },
        ]}
        activeTab={activeTab}
        onTabChange={(k) => setActiveTab(k as "handover" | "fleet")}
        summaryCards={
          <>
            <div className="rounded-xl border border-border bg-card p-4 shadow-card-overlap">
              <div className="flex items-center justify-between gap-2">
                <p className="font-heading text-sm font-semibold text-foreground">
                  Ringkasan Armada
                </p>
                <Link
                  href="/fleet"
                  className="text-xs font-semibold text-primary hover:underline"
                >
                  Lihat armada
                </Link>
              </div>
              <div className="mt-3 flex items-center gap-3">
                <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-accent text-primary">
                  <CarFront className="h-5 w-5" />
                </div>
                <div className="min-w-0">
                  <p className="font-heading text-lg font-bold text-foreground tabular-nums">
                    {loading ? "..." : `${activeFleet} Unit Aktif`}
                  </p>
                  <p className="text-xs text-muted-foreground tabular-nums">
                    {availableCount} siap di pool · {inUseCount} sedang digunakan
                  </p>
                </div>
              </div>
              <div className="mt-3 flex flex-wrap items-center gap-3 border-t border-border pt-2.5 text-xs text-muted-foreground tabular-nums">
                <span>
                  OWNED: <strong className="text-foreground">{ownedCount}</strong>
                </span>
                <span>
                  RENTED: <strong className="text-foreground">{rentedCount}</strong>
                </span>
                <span>
                  Bengkel: <strong className="text-status-maintenance">{activeWorkOrders.length}</strong>
                </span>
              </div>
            </div>

            <div className="rounded-xl border border-border bg-card p-4 shadow-card-overlap">
              <div className="flex items-center justify-between gap-2">
                <p className="font-heading text-sm font-semibold text-foreground">
                  Antrean & Peringatan
                </p>
                <Link
                  href="/approvals"
                  className="text-xs font-semibold text-primary hover:underline"
                >
                  Proses antrean
                </Link>
              </div>
              <div className="mt-3 flex items-center gap-3">
                <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-accent text-primary">
                  <Clock className="h-5 w-5" />
                </div>
                <div className="min-w-0">
                  <p className="font-heading text-lg font-bold text-foreground tabular-nums">
                    {loading ? "..." : `${pendingCount} Menunggu Approval`}
                  </p>
                  <p className="text-xs text-muted-foreground tabular-nums">
                    {handoverQueue.length} jadwal QR aktif · {criticalCount} perhatian kritis
                  </p>
                </div>
              </div>
              <div className="mt-3 flex flex-wrap items-center gap-3 border-t border-border pt-2.5 text-xs text-muted-foreground tabular-nums">
                <span>
                  Dokumen H-30: <strong className="text-status-due-soon">{dueDocs.length}</strong>
                </span>
                <span>
                  Issue Kritis: <strong className="text-status-overdue">{criticalIssues.length}</strong>
                </span>
                <span>
                  Geofence: <strong className="text-foreground">{alerts.length}</strong>
                </span>
                {pendingAppeals > 0 && (
                  <Link
                    href="/drivers/schedule?tab=appeals"
                    className="inline-flex items-center gap-1 font-semibold text-status-maintenance hover:underline"
                  >
                    <Gavel className="h-3 w-3" />
                    Banding Supir: {pendingAppeals}
                  </Link>
                )}
              </div>
            </div>
          </>
        }
      />

      {pendingAppeals > 0 && (
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-status-maintenance/40 bg-status-maintenance-soft px-4 py-3 text-xs text-status-maintenance">
          <div className="flex items-center gap-2 font-semibold">
            <Gavel className="h-4 w-4 shrink-0" />
            <span>
              Terdapat {pendingAppeals} banding penolakan penugasan supir yang menunggu review Admin GA.
            </span>
          </div>
          <Link
            href="/drivers/schedule?tab=appeals"
            className="font-semibold underline hover:opacity-80"
          >
            Tinjau &amp; Proses Banding →
          </Link>
        </div>
      )}

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* 4-Column MedServ Vital-Style KPI Strip */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <MetricStatCard
          label="Total Armada Aktif"
          value={activeFleet}
          subtitle={`${ownedCount} OWNED · ${rentedCount} RENTED`}
          icon={CarFront}
          tone="available"
          loading={loading}
        />
        <MetricStatCard
          label="Sedang Dipakai (IN_USE)"
          value={inUseCount}
          subtitle={`${availableCount} unit siap di pool`}
          icon={CheckCircle2}
          tone="booked"
          loading={loading}
        />
        <MetricStatCard
          label="Menunggu Approval"
          value={pendingCount}
          subtitle="Pengajuan PENDING_APPROVAL"
          icon={Clock}
          tone={pendingCount > 0 ? "due-soon" : "available"}
          loading={loading}
        />
        <MetricStatCard
          label="Peringatan Kritis"
          value={criticalCount}
          subtitle={`${activeWorkOrders.length} WO · ${dueDocs.length} dok. · ${alerts.length} geofence`}
          icon={AlertTriangle}
          tone={criticalCount > 0 ? "overdue" : "available"}
          loading={loading}
        />
      </div>

      {/* Main Split Grid 8:4 */}
      <div className="grid grid-cols-1 gap-5 lg:grid-cols-12">
        {/* Left (8 cols): Active Tab Panel */}
        <div className="space-y-5 lg:col-span-8">
          {activeTab === "handover" ? (
            <Card>
              <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-3">
                <div>
                  <CardTitle>Jadwal & Antrean Serah Terima QR</CardTitle>
                  <CardDescription>
                    Booking aktif yang membutuhkan Check-Out / Check-In atau persetujuan.
                  </CardDescription>
                </div>
                <Link
                  href="/board"
                  className="shrink-0 whitespace-nowrap text-xs font-semibold text-primary hover:underline"
                >
                  Buka Timeline →
                </Link>
              </CardHeader>
              <CardContent className="p-0">
                {loading ? (
                  <div className="divide-y divide-border">
                    {[1, 2, 3].map((i) => (
                      <div key={i} className="flex items-center justify-between px-5 py-3.5">
                        <div className="h-4 w-48 animate-pulse rounded bg-secondary" />
                        <div className="h-5 w-20 animate-pulse rounded-full bg-secondary" />
                      </div>
                    ))}
                  </div>
                ) : bookings.length === 0 ? (
                  <div className="flex flex-col items-center gap-2.5 px-5 py-12 text-center">
                    <div className="flex h-11 w-11 items-center justify-center rounded-full bg-accent text-primary">
                      <CalendarClock className="h-5 w-5" />
                    </div>
                    <p className="text-sm text-muted-foreground">
                      Belum ada jadwal booking tercatat.
                    </p>
                    {can("action:create_booking") && (
                      <Button
                        size="sm"
                        variant="outline-teal"
                        onClick={() => setBookingOpen(true)}
                      >
                        Buat Booking
                      </Button>
                    )}
                  </div>
                ) : (
                  <div className="divide-y divide-border">
                    {(handoverQueue.length > 0 ? handoverQueue : bookings.slice(0, 8)).map(
                      (b) => {
                        const veh = vehicleMap.get(b.vehicle_id);
                        return (
                          <div
                            key={b.id}
                            className="flex flex-wrap items-center justify-between gap-3 px-5 py-3.5 transition-all hover:bg-muted/60"
                          >
                            <div className="min-w-0 space-y-0.5">
                              <div className="flex items-center gap-2">
                                <span className="font-mono text-xs font-bold text-primary tabular-nums">
                                  {veh?.plate_number ?? b.booking_code}
                                </span>
                                <span className="text-xs text-muted-foreground truncate">
                                  {veh ? `${veh.brand} ${veh.model}` : ""}
                                </span>
                              </div>
                              <p className="text-sm font-medium text-foreground truncate">
                                {b.destination}
                              </p>
                              <p className="text-xs text-muted-foreground tabular-nums">
                                {formatDateTimeID(b.start_time)} – {formatTimeID(b.end_time)} ·{" "}
                                {b.driver_mode}
                              </p>
                            </div>
                            <div className="flex items-center gap-2">
                              {b.status === "APPROVED" && (
                                <Link
                                  href="/handover"
                                  className="inline-flex items-center gap-1 rounded-lg border border-primary/30 bg-accent px-2.5 py-1 text-[11px] font-semibold text-primary hover:bg-primary hover:text-primary-foreground transition-colors"
                                >
                                  <QrCode className="h-3 w-3" />
                                  Check-Out QR
                                </Link>
                              )}
                              <StatusBadge status={b.status} />
                            </div>
                          </div>
                        );
                      }
                    )}
                  </div>
                )}
              </CardContent>
            </Card>
          ) : (
            <Card>
              <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-3">
                <div>
                  <CardTitle>Status Cepat Armada</CardTitle>
                  <CardDescription>Daftar unit aktif pada pool terpilih.</CardDescription>
                </div>
                <Link
                  href="/fleet"
                  className="shrink-0 whitespace-nowrap text-xs font-semibold text-primary hover:underline"
                >
                  Kelola Armada →
                </Link>
              </CardHeader>
              <CardContent className="p-0">
                <div className="overflow-x-auto">
                  <table className="w-full text-sm">
                    <thead className="border-y border-border bg-muted text-xs font-medium text-muted-foreground">
                      <tr>
                        <th className="px-4 py-3 text-left">Plat Nomor</th>
                        <th className="px-4 py-3 text-left">Unit</th>
                        <th className="px-4 py-3 text-left">Tipe</th>
                        <th className="px-4 py-3 text-right">Odometer</th>
                        <th className="px-4 py-3 text-left">Status</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-border">
                      {loading ? (
                        <tr>
                          <td colSpan={5} className="px-4 py-6">
                            <div className="h-4 w-full animate-pulse rounded bg-secondary" />
                          </td>
                        </tr>
                      ) : (
                        vehicles.map((v) => (
                          <tr
                            key={v.id}
                            className="transition-all hover:bg-muted/50"
                          >
                            <td className="px-4 py-3 whitespace-nowrap font-mono text-xs font-bold text-primary tabular-nums">
                              {v.plate_number}
                            </td>
                            <td className="px-4 py-3 whitespace-nowrap text-sm font-medium text-foreground">
                              {v.brand} {v.model}
                            </td>
                            <td className="px-4 py-3">
                              <StatusBadge status={v.ownership_type} showDot={false} />
                            </td>
                            <td className="px-4 py-3 text-right font-mono text-xs text-muted-foreground tabular-nums">
                              {formatNumberID(v.current_odometer_km)} km
                            </td>
                            <td className="px-4 py-3">
                              <StatusBadge status={v.status} />
                            </td>
                          </tr>
                        ))
                      )}
                    </tbody>
                  </table>
                </div>
              </CardContent>
            </Card>
          )}
        </div>

        {/* Right (4 cols): Actionable Alerts Panel */}
        <div className="space-y-4 lg:col-span-4">
          <Card>
            <CardHeader className="pb-3">
              <CardTitle>Actionable Alerts</CardTitle>
              <CardDescription>
                Temuan kritis, dokumen jatuh tempo, Work Order aktif, dan alert geofence.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-2.5">
              {loading ? (
                <div className="space-y-2">
                  {[1, 2, 3].map((i) => (
                    <div key={i} className="h-14 animate-pulse rounded-lg bg-secondary" />
                  ))}
                </div>
              ) : (
                <>
                  {criticalIssues.slice(0, 3).map((iss) => (
                    <Link
                      key={iss.id}
                      href="/issues"
                      className="block rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs space-y-1 transition-opacity hover:opacity-90"
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-mono font-semibold text-status-overdue tabular-nums">
                          {iss.issue_number} · {vehicleMap.get(iss.vehicle_id)?.plate_number ?? "Unit"}
                        </span>
                        <StatusBadge status={iss.priority} />
                      </div>
                      <p className="text-foreground">{iss.title}</p>
                    </Link>
                  ))}

                  {dueDocs.slice(0, 4).map((d) => {
                    const left = daysUntil(d.expiry_date);
                    return (
                      <div
                        key={d.id}
                        className="rounded-lg border border-status-due-soon/30 bg-status-due-soon-soft p-3 text-xs space-y-1"
                      >
                        <div className="flex items-center justify-between gap-2">
                          <span className="font-mono font-semibold text-foreground tabular-nums">
                            {d.plate}
                          </span>
                          <StatusBadge
                            status={left < 0 ? "OVERDUE" : "DUE_SOON"}
                            label={left < 0 ? "Lewat Tempo" : `H-${left}`}
                          />
                        </div>
                        <p className="text-foreground">
                          {d.doc_type} · Exp:{" "}
                          <span className="tabular-nums font-medium">{d.expiry_date}</span>
                        </p>
                      </div>
                    );
                  })}

                  {activeWorkOrders.slice(0, 3).map((wo) => (
                    <div
                      key={wo.id}
                      className="rounded-lg border border-status-maintenance/30 bg-status-maintenance-soft p-3 text-xs space-y-1"
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="inline-flex items-center gap-1 font-semibold text-status-maintenance">
                          <Wrench className="h-3.5 w-3.5" />
                          {vehicleMap.get(wo.vehicle_id)?.plate_number ?? "Unit"}
                        </span>
                        <StatusBadge status={wo.status} />
                      </div>
                      <p className="text-foreground">{wo.issue_summary}</p>
                    </div>
                  ))}

                  {alerts.slice(0, 3).map((a) => (
                    <div
                      key={a.id}
                      className="rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs space-y-1"
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="inline-flex items-center gap-1 font-semibold text-status-overdue">
                          <MapPinOff className="h-3.5 w-3.5" />
                          {a.alert_type}
                        </span>
                        <span className="text-[11px] text-muted-foreground tabular-nums">
                          {formatTimeID(a.created_at)}
                        </span>
                      </div>
                      <p className="text-foreground">
                        {a.message || "Peringatan pelanggaran geofence."}
                      </p>
                    </div>
                  ))}

                  {criticalIssues.length === 0 &&
                    dueDocs.length === 0 &&
                    activeWorkOrders.length === 0 &&
                    alerts.length === 0 && (
                      <div className="rounded-lg border border-border bg-muted px-4 py-6 text-center text-xs text-muted-foreground">
                        Tidak ada peringatan aktif saat ini.
                      </div>
                    )}
                </>
              )}
            </CardContent>
          </Card>
        </div>
      </div>

      <BookingCreateDialog
        open={bookingOpen}
        onClose={() => setBookingOpen(false)}
        onSuccess={loadData}
      />
    </div>
  );
}

export default function DashboardPage() {
  return (
    <RouteGuard permission="view:dashboard">
      <DashboardContent />
    </RouteGuard>
  );
}
