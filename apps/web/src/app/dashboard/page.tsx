"use client";

import * as React from "react";
import Link from "next/link";
import {
  AlertCircle,
  AlertTriangle,
  CalendarClock,
  CarFront,
  CheckCircle2,
  Clock,
  MapPinOff,
  QrCode,
  RefreshCw,
  Wrench,
} from "lucide-react";
import {
  ApiClientError,
  getBookings,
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
import { useRole } from "@/components/domain/RoleContext";
import { BookingCreateDialog } from "@/components/domain/BookingCreateDialog";

function daysUntil(dateStr: string): number {
  const target = new Date(`${dateStr}T00:00:00`).getTime();
  const today = new Date().setHours(0, 0, 0, 0);
  return Math.ceil((target - today) / 86400000);
}

export default function DashboardPage() {
  const { activePoolId, can } = useRole();
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [workOrders, setWorkOrders] = React.useState<WorkOrder[]>([]);
  const [issues, setIssues] = React.useState<Issue[]>([]);
  const [alerts, setAlerts] = React.useState<GeofenceAlert[]>([]);
  const [dueDocs, setDueDocs] = React.useState<Array<VehicleDocument & { plate: string }>>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [bookingOpen, setBookingOpen] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vehRes, bkgRes, woRes, geoAlerts, issRes] = await Promise.all([
        getVehicles({ pool_id: activePoolId || undefined, limit: 100 }),
        getBookings({ limit: 50 }),
        getWorkOrders({ limit: 50 }),
        getGeofenceAlerts().catch(() => []),
        getIssues({ status: "OPEN", limit: 20 }).catch(() => ({ items: [] as Issue[] })),
      ]);
      setVehicles(vehRes.items);
      setBookings(bkgRes.items);
      setWorkOrders(woRes.items);
      setAlerts(geoAlerts);
      setIssues(issRes.items);

      // Load expiring documents across vehicles (STNK/KIR/Asuransi/Kontrak <= 30 days)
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
  }, [activePoolId]);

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

  const activeFleet = vehicles.filter((v) => v.is_active).length;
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

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold leading-7 text-foreground">
            Operational Command Center
          </h1>
          <p className="text-sm text-muted-foreground">
            Ringkasan status armada, jadwal serah terima QR, dan peringatan operasional.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          <Link href="/board?kiosk=true">
            <Button variant="secondary" size="sm">
              Mode Kiosk
            </Button>
          </Link>
        </div>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* 4-Column KPI Strip — DESIGN.md Section 5A */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <MetricStatCard
          label="Total Armada Aktif"
          value={activeFleet}
          subtitle={`${vehicles.filter((v) => v.ownership_type === "OWNED").length} OWNED · ${vehicles.filter((v) => v.ownership_type === "RENTED").length} RENTED`}
          icon={CarFront}
          tone="primary"
          loading={loading}
        />
        <MetricStatCard
          label="Sedang Dipakai (IN_USE)"
          value={inUseCount}
          subtitle={`${vehicles.filter((v) => v.status === "AVAILABLE").length} unit siap di pool`}
          icon={CheckCircle2}
          tone="booked"
          loading={loading}
        />
        <MetricStatCard
          label="Menunggu Approval"
          value={pendingCount}
          subtitle="Pengajuan PENDING_APPROVAL"
          icon={Clock}
          tone="due-soon"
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

      {/* Main Split Grid 8:4 — DESIGN.md Section 5A */}
      <div className="grid grid-cols-1 gap-5 lg:grid-cols-12">
        {/* Left (8 cols): Today's schedule & QR handover queue */}
        <div className="space-y-5 lg:col-span-8">
          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-3">
              <div>
                <CardTitle>Jadwal & Antrean Serah Terima QR</CardTitle>
                <CardDescription>
                  Booking aktif yang membutuhkan Check-Out / Check-In atau approval.
                </CardDescription>
              </div>
              <Link
                href="/board"
                className="shrink-0 whitespace-nowrap text-xs font-medium text-brand-accent hover:underline"
              >
                Buka Timeline →
              </Link>
            </CardHeader>
            <CardContent className="p-0">
              {loading ? (
                <div className="divide-y divide-border">
                  {[1, 2, 3].map((i) => (
                    <div key={i} className="flex items-center justify-between px-5 py-3">
                      <div className="h-4 w-48 animate-pulse rounded bg-secondary" />
                      <div className="h-5 w-20 animate-pulse rounded-full bg-secondary" />
                    </div>
                  ))}
                </div>
              ) : bookings.length === 0 ? (
                <div className="flex flex-col items-center gap-2 px-5 py-10 text-center">
                  <CalendarClock className="h-7 w-7 text-muted-subtle" />
                  <p className="text-sm text-muted-foreground">
                    Belum ada jadwal booking tercatat.
                  </p>
                  {can("action:create_booking") && (
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={() => setBookingOpen(true)}
                    >
                      Buat Booking
                    </Button>
                  )}
                </div>
              ) : (
                <div className="divide-y divide-border">
                  {(handoverQueue.length > 0 ? handoverQueue : bookings.slice(0, 6)).map(
                    (b) => {
                      const veh = vehicleMap.get(b.vehicle_id);
                      return (
                        <div
                          key={b.id}
                          className="flex flex-wrap items-center justify-between gap-3 px-5 py-3 hover:bg-secondary/50 transition-colors"
                        >
                          <div className="min-w-0 space-y-0.5">
                            <div className="flex items-center gap-2">
                              <span className="font-mono text-xs font-semibold text-foreground tabular-nums">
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
                              <span className="inline-flex items-center gap-1 rounded bg-secondary px-2 py-0.5 text-[11px] font-medium text-foreground">
                                <QrCode className="h-3 w-3" />
                                Perlu Check-Out
                              </span>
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

          <Card>
            <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-3">
              <div>
                <CardTitle>Status Cepat Armada</CardTitle>
                <CardDescription>Daftar unit aktif pada pool terpilih.</CardDescription>
              </div>
              <Link
                href="/fleet"
                className="shrink-0 whitespace-nowrap text-xs font-medium text-brand-accent hover:underline"
              >
                Kelola Armada →
              </Link>
            </CardHeader>
            <CardContent className="p-0">
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead className="border-y border-border bg-secondary text-xs font-medium uppercase tracking-wider text-muted-foreground">
                    <tr>
                      <th className="px-4 py-2 text-left">Plat Nomor</th>
                      <th className="px-4 py-2 text-left">Unit</th>
                      <th className="px-4 py-2 text-left">Tipe</th>
                      <th className="px-4 py-2 text-right">Odometer</th>
                      <th className="px-4 py-2 text-left">Status</th>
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
                        <tr key={v.id} className="hover:bg-secondary/50">
                          <td className="px-4 py-2.5 whitespace-nowrap font-mono text-xs font-semibold text-foreground tabular-nums">
                            {v.plate_number}
                          </td>
                          <td className="px-4 py-2.5 whitespace-nowrap text-sm text-foreground">
                            {v.brand} {v.model}
                          </td>
                          <td className="px-4 py-2.5">
                            <StatusBadge status={v.ownership_type} showDot={false} />
                          </td>
                          <td className="px-4 py-2.5 text-right font-mono text-xs text-muted-foreground tabular-nums">
                            {formatNumberID(v.current_odometer_km)} km
                          </td>
                          <td className="px-4 py-2.5">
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
        </div>

        {/* Right (4 cols): Actionable Alerts Panel */}
        <div className="space-y-4 lg:col-span-4">
          <Card>
            <CardHeader className="pb-3">
              <CardTitle>Actionable Alerts</CardTitle>
              <CardDescription>
                Dokumen jatuh tempo, Work Order aktif, dan alert geofence.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-3">
              {loading ? (
                <div className="space-y-2">
                  {[1, 2, 3].map((i) => (
                    <div key={i} className="h-14 animate-pulse rounded-md bg-secondary" />
                  ))}
                </div>
              ) : (
                <>
                  {criticalIssues.slice(0, 3).map((iss) => (
                    <Link
                      key={iss.id}
                      href="/issues"
                      className="block rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs space-y-1 hover:opacity-90"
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
                        className="rounded-md border border-status-due-soon/30 bg-status-due-soon-soft p-3 text-xs space-y-1"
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
                      className="rounded-md border border-status-maintenance/30 bg-status-maintenance-soft p-3 text-xs space-y-1"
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
                      className="rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs space-y-1"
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

                  {dueDocs.length === 0 &&
                    activeWorkOrders.length === 0 &&
                    alerts.length === 0 && (
                      <div className="rounded-md border border-border bg-secondary/40 px-4 py-6 text-center text-xs text-muted-foreground">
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
