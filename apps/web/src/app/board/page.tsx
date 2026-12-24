"use client";

import * as React from "react";
import { useRouter, useSearchParams } from "next/navigation";
import {
  AlertCircle,
  ArrowLeftRight,
  Check,
  Eye,
  Maximize2,
  Minimize2,
  RefreshCw,
  ShieldAlert,
  XCircle,
} from "lucide-react";
import {
  ApiClientError,
  approveBooking,
  cancelBooking,
  getBookingPII,
  getBookings,
  getEmployees,
  getPools,
  getVehicles,
  getWorkOrders,
} from "@/lib/api";
import type {
  Booking,
  BookingPIIRecord,
  Employee,
  Pool,
  Vehicle,
  WorkOrder,
} from "@/lib/types";
import {
  formatDateTimeID,
  formatTimeID,
  toLocalDateInputValue,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { BookingCreateDialog } from "@/components/domain/BookingCreateDialog";
import { useRole } from "@/components/domain/RoleContext";
import { SwapVehicleModal } from "@/components/domain/SwapVehicleModal";
import {
  TimelineSlotBlock,
  WorkOrderTimelineBlock,
} from "@/components/domain/TimelineSlotBlock";

const HOUR_START = 6;
const HOUR_END = 22;
const TOTAL_MINUTES = (HOUR_END - HOUR_START) * 60;
const HOURS = Array.from(
  { length: HOUR_END - HOUR_START + 1 },
  (_, i) => HOUR_START + i
);

function BoardContent() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const isKiosk = searchParams.get("kiosk") === "true";
  const { can, activePoolId } = useRole();

  const [selectedDate, setSelectedDate] = React.useState(toLocalDateInputValue());
  const [poolFilter, setPoolFilter] = React.useState(activePoolId);
  const [ownershipFilter, setOwnershipFilter] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState("");
  const [filtersOpen, setFiltersOpen] = React.useState(true);

  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [workOrders, setWorkOrders] = React.useState<WorkOrder[]>([]);
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [lastSyncedAt, setLastSyncedAt] = React.useState<string>("-");
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [selectedBooking, setSelectedBooking] = React.useState<Booking | null>(null);
  const [piiData, setPiiData] = React.useState<BookingPIIRecord | null>(null);
  const [piiError, setPiiError] = React.useState<string | null>(null);
  const [swapOpen, setSwapOpen] = React.useState(false);

  const [actionLoading, setActionLoading] = React.useState(false);
  const [actionError, setActionError] = React.useState<string | null>(null);
  const [confirmState, setConfirmState] = React.useState<{
    type: "APPROVED" | "REJECTED" | "CANCELLED";
    booking: Booking;
  } | null>(null);
  const [actionReason, setActionReason] = React.useState("");

  const [createOpen, setCreateOpen] = React.useState(false);
  const [createVehicleId, setCreateVehicleId] = React.useState<string | undefined>();

  React.useEffect(() => {
    setPoolFilter(activePoolId);
  }, [activePoolId]);

  const loadBoard = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vehRes, poolList, bkgRes, woRes, empRes] = await Promise.all([
        getVehicles({ limit: 100 }),
        getPools(),
        getBookings({ limit: 200 }),
        getWorkOrders({ limit: 100 }),
        getEmployees({ limit: 100 }).catch(() => ({ items: [] as Employee[] })),
      ]);
      setVehicles(vehRes.items);
      setPools(poolList);
      setBookings(bkgRes.items);
      setWorkOrders(woRes.items);
      setEmployees(empRes.items);
      setLastSyncedAt(
        new Intl.DateTimeFormat("id-ID", {
          hour: "2-digit",
          minute: "2-digit",
          second: "2-digit",
        }).format(new Date())
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat data Pool Station Board."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadBoard();
    const onRefresh = () => loadBoard();
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () => window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [loadBoard]);

  React.useEffect(() => {
    if (!isKiosk) return;
    const timer = window.setInterval(() => {
      loadBoard();
    }, 30000);
    return () => window.clearInterval(timer);
  }, [isKiosk, loadBoard]);

  const employeeMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e.full_name])),
    [employees]
  );

  const filteredVehicles = React.useMemo(() => {
    return vehicles.filter((v) => {
      if (poolFilter && v.current_pool_id !== poolFilter) return false;
      if (ownershipFilter && v.ownership_type !== ownershipFilter) return false;
      if (statusFilter && v.status !== statusFilter) return false;
      return true;
    });
  }, [vehicles, poolFilter, ownershipFilter, statusFilter]);

  const activeFilterCount =
    (poolFilter ? 1 : 0) + (ownershipFilter ? 1 : 0) + (statusFilter ? 1 : 0);

  const dayRange = React.useMemo(() => {
    const start = new Date(`${selectedDate}T00:00:00`);
    const axisStart = new Date(start);
    axisStart.setHours(HOUR_START, 0, 0, 0);
    const axisEnd = new Date(start);
    axisEnd.setHours(HOUR_END, 0, 0, 0);
    return { axisStart, axisEnd };
  }, [selectedDate]);

  const nowPercent = React.useMemo(() => {
    const now = new Date();
    if (toLocalDateInputValue(now) !== selectedDate) return null;
    if (now < dayRange.axisStart || now > dayRange.axisEnd) return null;
    return ((now.getTime() - dayRange.axisStart.getTime()) / 60000 / TOTAL_MINUTES) * 100;
  }, [selectedDate, dayRange]);

  const getBookingsForVehicle = (vehicleId: string) =>
    bookings
      .filter((b) => b.vehicle_id === vehicleId && b.status !== "CANCELLED")
      .map((b) => {
        const s = new Date(b.start_time);
        const e = new Date(b.end_time);
        if (e <= dayRange.axisStart || s >= dayRange.axisEnd) return null;
        const clampedStart = s < dayRange.axisStart ? dayRange.axisStart : s;
        const clampedEnd = e > dayRange.axisEnd ? dayRange.axisEnd : e;
        const startMin =
          (clampedStart.getTime() - dayRange.axisStart.getTime()) / 60000;
        const durMin = Math.max(
          (clampedEnd.getTime() - clampedStart.getTime()) / 60000,
          20
        );
        return {
          booking: b,
          leftPercent: (startMin / TOTAL_MINUTES) * 100,
          widthPercent: Math.min(
            (durMin / TOTAL_MINUTES) * 100,
            100 - (startMin / TOTAL_MINUTES) * 100
          ),
        };
      })
      .filter((x): x is NonNullable<typeof x> => x !== null);

  const getWorkOrdersForVehicle = (vehicleId: string) =>
    workOrders
      .filter(
        (w) =>
          w.vehicle_id === vehicleId &&
          ["OPEN", "IN_PROGRESS", "WAITING_PARTS"].includes(w.status)
      )
      .map((w) => {
        if (!w.blocked_range) {
          return { workOrder: w, leftPercent: 0, widthPercent: 100 };
        }
        const match = w.blocked_range.match(/"([^"]+)","([^"]+)"/);
        if (!match) return { workOrder: w, leftPercent: 0, widthPercent: 100 };
        const s = new Date(match[1]);
        const e = new Date(match[2]);
        if (e <= dayRange.axisStart || s >= dayRange.axisEnd) return null;
        const clampedStart = s < dayRange.axisStart ? dayRange.axisStart : s;
        const clampedEnd = e > dayRange.axisEnd ? dayRange.axisEnd : e;
        const startMin =
          (clampedStart.getTime() - dayRange.axisStart.getTime()) / 60000;
        const durMin = Math.max(
          (clampedEnd.getTime() - clampedStart.getTime()) / 60000,
          30
        );
        return {
          workOrder: w,
          leftPercent: (startMin / TOTAL_MINUTES) * 100,
          widthPercent: Math.min(
            (durMin / TOTAL_MINUTES) * 100,
            100 - (startMin / TOTAL_MINUTES) * 100
          ),
        };
      })
      .filter((x): x is NonNullable<typeof x> => x !== null);

  const handleConfirmAction = async () => {
    if (!confirmState) return;
    if (confirmState.type === "CANCELLED" && !actionReason.trim()) {
      setActionError("Alasan pembatalan wajib diisi.");
      return;
    }
    setActionLoading(true);
    setActionError(null);
    try {
      if (confirmState.type === "CANCELLED") {
        await cancelBooking(confirmState.booking.id, actionReason.trim());
      } else {
        await approveBooking(
          confirmState.booking.id,
          confirmState.type,
          actionReason.trim()
        );
      }
      setConfirmState(null);
      setSelectedBooking(null);
      setActionReason("");
      await loadBoard();
    } catch (err) {
      setActionError(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal memproses aksi booking."
      );
    } finally {
      setActionLoading(false);
    }
  };

  const handleViewPII = async (bookingId: string) => {
    setPiiError(null);
    setPiiData(null);
    try {
      const data = await getBookingPII(bookingId, "Verifikasi dokumen via Pool Board");
      setPiiData(data);
    } catch (err) {
      setPiiError(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal membuka data PII."
      );
    }
  };

  // =========================================================================
  // MODE KIOSK (/board?kiosk=true) — Solid Deep Teal Header + 3 Columns
  // =========================================================================
  if (isKiosk) {
    const inPool = filteredVehicles.filter(
      (v) =>
        v.status === "AVAILABLE" ||
        v.status === "DUE_SOON" ||
        v.status === "BOOKED"
    );
    const onRoad = filteredVehicles.filter(
      (v) => v.status === "IN_USE" || v.status === "OVERDUE"
    );
    const inWorkshop = filteredVehicles.filter(
      (v) => v.status === "MAINTENANCE" || v.status === "OUT_OF_SERVICE"
    );

    const activeBookingFor = (vehId: string) =>
      bookings.find(
        (b) =>
          b.vehicle_id === vehId &&
          (b.status === "CHECKED_OUT" || b.status === "APPROVED")
      );

    return (
      <div className="flex min-h-screen flex-col bg-background">
        {/* Solid Deep Teal Kiosk Top Bar */}
        <header className="flex flex-wrap items-center justify-between gap-4 bg-primary px-6 py-4 text-primary-foreground shadow-sm">
          <div>
            <h1 className="font-heading text-2xl font-bold tracking-tight">
              POOL STATION — MONITOR POS SECURITY
            </h1>
            <p className="text-sm text-primary-foreground/85 tabular-nums">
              Tanggal {selectedDate} · {filteredVehicles.length} unit terdaftar
            </p>
          </div>
          <div className="flex items-center gap-3">
            <span className="inline-flex items-center gap-2 rounded-full bg-card px-3.5 py-1.5 text-xs font-semibold text-status-available tabular-nums">
              <span className="h-2 w-2 rounded-full bg-status-available animate-pulse" />
              Live Sync (30s) · {lastSyncedAt}
            </span>
            <button
              type="button"
              onClick={() => router.push("/board")}
              className="inline-flex h-9 items-center gap-2 rounded-lg border border-primary-foreground/40 bg-primary-foreground/10 px-3.5 text-xs font-semibold text-primary-foreground transition-colors hover:bg-primary-foreground/20"
            >
              <Minimize2 className="h-4 w-4" />
              Keluar Kiosk
            </button>
          </div>
        </header>

        <div className="grid flex-1 grid-cols-1 gap-5 p-6 lg:grid-cols-3">
          {/* Di Pool */}
          <Card className="flex flex-col border-t-4 border-t-status-available p-5">
            <div className="mb-4 flex items-center justify-between border-b border-border pb-3">
              <h2 className="font-heading text-xl font-bold text-status-available">
                DI POOL
              </h2>
              <span className="rounded-full bg-status-available-soft px-3.5 py-1 font-heading text-lg font-bold text-status-available tabular-nums">
                {inPool.length}
              </span>
            </div>
            <div className="space-y-3">
              {inPool.map((v) => (
                <div
                  key={v.id}
                  className="rounded-xl border border-border bg-muted p-4 space-y-1"
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-heading text-2xl font-bold text-foreground tabular-nums">
                      {v.plate_number}
                    </span>
                    <StatusBadge status={v.status} />
                  </div>
                  <p className="text-base text-muted-foreground">
                    {v.brand} {v.model} · {v.ownership_type}
                  </p>
                </div>
              ))}
              {inPool.length === 0 && (
                <p className="text-base text-muted-foreground">Tidak ada unit di pool.</p>
              )}
            </div>
          </Card>

          {/* Sedang Di Luar */}
          <Card className="flex flex-col border-t-4 border-t-status-booked p-5">
            <div className="mb-4 flex items-center justify-between border-b border-border pb-3">
              <h2 className="font-heading text-xl font-bold text-status-booked">
                SEDANG DI LUAR
              </h2>
              <span className="rounded-full bg-status-booked-soft px-3.5 py-1 font-heading text-lg font-bold text-status-booked tabular-nums">
                {onRoad.length}
              </span>
            </div>
            <div className="space-y-3">
              {onRoad.map((v) => {
                const active = activeBookingFor(v.id);
                return (
                  <div
                    key={v.id}
                    className="rounded-xl border border-border bg-muted p-4 space-y-1.5"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="font-heading text-2xl font-bold text-foreground tabular-nums">
                        {v.plate_number}
                      </span>
                      <StatusBadge status={v.status} />
                    </div>
                    <p className="text-base text-muted-foreground">
                      {v.brand} {v.model}
                    </p>
                    {active && (
                      <p className="text-base font-medium text-foreground tabular-nums">
                        {active.destination} · Kembali {formatTimeID(active.end_time)}
                      </p>
                    )}
                  </div>
                );
              })}
              {onRoad.length === 0 && (
                <p className="text-base text-muted-foreground">
                  Tidak ada unit sedang di luar.
                </p>
              )}
            </div>
          </Card>

          {/* Di Bengkel */}
          <Card className="flex flex-col border-t-4 border-t-status-maintenance p-5">
            <div className="mb-4 flex items-center justify-between border-b border-border pb-3">
              <h2 className="font-heading text-xl font-bold text-status-maintenance">
                DI BENGKEL
              </h2>
              <span className="rounded-full bg-status-maintenance-soft px-3.5 py-1 font-heading text-lg font-bold text-status-maintenance tabular-nums">
                {inWorkshop.length}
              </span>
            </div>
            <div className="space-y-3">
              {inWorkshop.map((v) => (
                <div
                  key={v.id}
                  className="rounded-xl border border-border bg-muted p-4 space-y-1"
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-heading text-2xl font-bold text-foreground tabular-nums">
                      {v.plate_number}
                    </span>
                    <StatusBadge status={v.status} />
                  </div>
                  <p className="text-base text-muted-foreground">
                    {v.brand} {v.model} · {v.ownership_type}
                  </p>
                </div>
              ))}
              {inWorkshop.length === 0 && (
                <p className="text-base text-muted-foreground">
                  Tidak ada unit di bengkel.
                </p>
              )}
            </div>
          </Card>
        </div>
      </div>
    );
  }

  // =========================================================================
  // STANDARD GANTT TIMELINE VIEW (/board)
  // =========================================================================
  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Pool Station Board"
        count={filteredVehicles.length}
        countLabel="unit"
        subtitle="Timeline jadwal 06:00–22:00 dengan indikator buffer 30 menit dan blok Work Order."
        onFiltersClick={() => setFiltersOpen((o) => !o)}
        activeFilterCount={activeFilterCount}
        extraActions={
          <div className="flex items-center gap-2">
            <Button
              variant="outline"
              className="h-10"
              onClick={loadBoard}
              disabled={loading}
            >
              <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
            {can("view:kiosk") && (
              <Button
                variant="outline-teal"
                className="h-10"
                onClick={() => router.push("/board?kiosk=true")}
              >
                <Maximize2 className="h-4 w-4" />
                Mode Kiosk
              </Button>
            )}
          </div>
        }
        primaryAction={
          can("action:create_booking")
            ? {
                label: "Buat Booking",
                onClick: () => {
                  setCreateVehicleId(undefined);
                  setCreateOpen(true);
                },
              }
            : undefined
        }
      >
        {filtersOpen && (
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <div className="space-y-1">
              <Label htmlFor="board-date">Tanggal</Label>
              <Input
                id="board-date"
                type="date"
                value={selectedDate}
                onChange={(e) => setSelectedDate(e.target.value)}
              />
            </div>
            <div className="space-y-1">
              <Label htmlFor="board-pool">Pool</Label>
              <Select
                id="board-pool"
                value={poolFilter}
                onChange={(e) => setPoolFilter(e.target.value)}
              >
                <option value="">Semua Pool</option>
                {pools.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.code} — {p.name}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1">
              <Label htmlFor="board-ownership">Kepemilikan</Label>
              <Select
                id="board-ownership"
                value={ownershipFilter}
                onChange={(e) => setOwnershipFilter(e.target.value)}
              >
                <option value="">Semua</option>
                <option value="OWNED">OWNED</option>
                <option value="RENTED">RENTED</option>
              </Select>
            </div>
            <div className="space-y-1">
              <Label htmlFor="board-status">Status Unit</Label>
              <Select
                id="board-status"
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value)}
              >
                <option value="">Semua Status</option>
                <option value="AVAILABLE">AVAILABLE</option>
                <option value="DUE_SOON">DUE_SOON</option>
                <option value="BOOKED">BOOKED</option>
                <option value="IN_USE">IN_USE</option>
                <option value="MAINTENANCE">MAINTENANCE</option>
                <option value="OVERDUE">OVERDUE</option>
                <option value="OUT_OF_SERVICE">OUT_OF_SERVICE</option>
              </Select>
            </div>
          </div>
        )}
      </FilterToolbar>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* Timeline Gantt */}
      <Card className="overflow-hidden">
        <div className="overflow-x-auto">
          <div className="min-w-[980px]">
            {/* X-Axis */}
            <div className="grid grid-cols-[152px_1fr] sm:grid-cols-[224px_1fr] border-b border-border bg-muted text-xs font-semibold text-muted-foreground">
              <div className="sticky left-0 z-20 border-r border-border bg-muted px-3 py-3 sm:px-4">
                Kendaraan ({filteredVehicles.length})
              </div>
              <div className="relative flex items-center justify-between px-3 py-3">
                {HOURS.filter((_, idx) => idx % 2 === 0).map((hour) => (
                  <span key={hour} className="font-mono text-[11px] tabular-nums">
                    {String(hour).padStart(2, "0")}:00
                  </span>
                ))}
              </div>
            </div>

            {loading ? (
              <div className="divide-y divide-border">
                {[1, 2, 3].map((i) => (
                  <div key={i} className="grid grid-cols-[224px_1fr] h-16">
                    <div className="border-r border-border px-4 py-3 space-y-1.5">
                      <div className="h-4 w-24 animate-pulse rounded bg-secondary" />
                      <div className="h-3 w-32 animate-pulse rounded bg-secondary" />
                    </div>
                    <div className="px-4 py-4">
                      <div className="h-8 w-1/3 animate-pulse rounded bg-secondary" />
                    </div>
                  </div>
                ))}
              </div>
            ) : filteredVehicles.length === 0 ? (
              <div className="px-6 py-12 text-center text-sm text-muted-foreground">
                Belum ada unit kendaraan yang sesuai filter.
              </div>
            ) : (
              <div className="divide-y divide-border">
                {filteredVehicles.map((v) => {
                  const slots = getBookingsForVehicle(v.id);
                  const woSlots = getWorkOrdersForVehicle(v.id);
                  return (
                    <div
                      key={v.id}
                      className="grid grid-cols-[152px_1fr] sm:grid-cols-[224px_1fr] items-stretch"
                    >
                      {/* Sticky Y-Axis */}
                      <div className="sticky left-0 z-10 flex flex-col justify-center gap-1 border-r border-border bg-card px-3 py-2.5 sm:px-4">
                        <div className="flex items-center justify-between gap-2">
                          <span className="font-mono text-sm font-bold text-primary tabular-nums">
                            {v.plate_number}
                          </span>
                          <span
                            title={v.status}
                            className={`h-2 w-2 rounded-full shrink-0 ${
                              v.status === "AVAILABLE"
                                ? "bg-status-available"
                                : v.status === "MAINTENANCE"
                                  ? "bg-status-maintenance"
                                  : v.status === "OVERDUE"
                                    ? "bg-status-overdue"
                                    : v.status === "DUE_SOON"
                                      ? "bg-status-due-soon"
                                      : v.status === "OUT_OF_SERVICE"
                                        ? "bg-status-out-of-service"
                                        : "bg-status-booked"
                            }`}
                          />
                        </div>
                        <div className="flex items-center gap-1.5 min-w-0">
                          <span className="truncate text-xs text-muted-foreground">
                            {v.model}
                          </span>
                          <StatusBadge
                            status={v.ownership_type}
                            showDot={false}
                            className="px-1.5 py-0 text-[10px]"
                          />
                        </div>
                      </div>

                      {/* Timeline Track */}
                      <div className="relative min-h-[66px] bg-card">
                        <div
                          style={{ gridTemplateColumns: "repeat(16, minmax(0, 1fr))" }}
                          className="pointer-events-none absolute inset-0 grid"
                        >
                          {Array.from({ length: 16 }).map((_, i) => (
                            <div
                              key={i}
                              className="border-r border-border/50 last:border-r-0"
                            />
                          ))}
                        </div>

                        {nowPercent !== null && (
                          <div
                            style={{ left: `${nowPercent}%` }}
                            className="pointer-events-none absolute top-0 bottom-0 z-20 w-[2px] bg-status-overdue"
                          />
                        )}

                        {woSlots.map(({ workOrder, leftPercent, widthPercent }) => (
                          <WorkOrderTimelineBlock
                            key={workOrder.id}
                            workOrder={workOrder}
                            leftPercent={leftPercent}
                            widthPercent={widthPercent}
                          />
                        ))}

                        {slots.map(({ booking, leftPercent, widthPercent }) => (
                          <TimelineSlotBlock
                            key={booking.id}
                            booking={booking}
                            leftPercent={leftPercent}
                            widthPercent={widthPercent}
                            requesterName={employeeMap.get(booking.requester_id)}
                            onClick={(b) => {
                              setActionError(null);
                              setPiiData(null);
                              setPiiError(null);
                              setSelectedBooking(b);
                            }}
                          />
                        ))}

                        {slots.length === 0 && woSlots.length === 0 && (
                          <div className="flex h-full items-center justify-center">
                            {can("action:create_booking") && (
                              <button
                                type="button"
                                onClick={() => {
                                  setCreateVehicleId(v.id);
                                  setCreateOpen(true);
                                }}
                                className="rounded-lg px-2.5 py-1 text-[11px] font-medium text-muted-subtle transition-colors hover:bg-accent hover:text-primary"
                              >
                                Belum ada jadwal — Buat Booking
                              </button>
                            )}
                          </div>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        </div>
      </Card>

      {/* Legend */}
      <div className="flex flex-wrap items-center gap-4 text-xs text-muted-foreground">
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-5 rounded border border-status-booked/40 bg-status-booked-soft" />
          Jadwal Booking
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="bg-buffer-hatch h-3 w-5 rounded border border-dashed border-status-booked/50" />
          Buffer 30 Menit
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-5 rounded border border-status-maintenance/40 bg-status-maintenance-soft" />
          Work Order Bengkel
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-0.5 bg-status-overdue" />
          Waktu Sekarang
        </span>
      </div>

      {/* Right Slide-Over Booking Detail Drawer */}
      <DrawerModal
        open={Boolean(selectedBooking)}
        onClose={() => setSelectedBooking(null)}
        title={selectedBooking ? `Booking ${selectedBooking.booking_code}` : ""}
        description={selectedBooking?.destination}
        size="md"
        footer={
          selectedBooking && (
            <div className="flex w-full flex-wrap items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                {can("action:swap_vehicle") &&
                  !["COMPLETED", "CANCELLED", "REJECTED", "AUTO_RELEASED"].includes(
                    selectedBooking.status
                  ) && (
                    <Button
                      variant="outline-teal"
                      size="sm"
                      onClick={() => setSwapOpen(true)}
                    >
                      <ArrowLeftRight className="h-3.5 w-3.5" />
                      Swap Unit
                    </Button>
                  )}
                {can("action:cancel_booking") &&
                  ["DRAFT", "PENDING_APPROVAL", "APPROVED"].includes(
                    selectedBooking.status
                  ) && (
                    <Button
                      variant="decline"
                      size="sm"
                      onClick={() => {
                        setActionReason("");
                        setActionError(null);
                        setConfirmState({
                          type: "CANCELLED",
                          booking: selectedBooking,
                        });
                      }}
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      Batalkan
                    </Button>
                  )}
              </div>

              {can("action:approve_booking") &&
                selectedBooking.status === "PENDING_APPROVAL" && (
                  <div className="flex items-center gap-2">
                    <Button
                      variant="decline"
                      size="sm"
                      onClick={() => {
                        setActionReason("");
                        setActionError(null);
                        setConfirmState({
                          type: "REJECTED",
                          booking: selectedBooking,
                        });
                      }}
                    >
                      Tolak
                    </Button>
                    <Button
                      variant="accent"
                      size="sm"
                      onClick={() => {
                        setActionReason("");
                        setActionError(null);
                        setConfirmState({
                          type: "APPROVED",
                          booking: selectedBooking,
                        });
                      }}
                    >
                      <Check className="h-3.5 w-3.5" />
                      Setujui
                    </Button>
                  </div>
                )}
            </div>
          )
        }
      >
        {selectedBooking && (
          <div className="space-y-4 text-xs">
            <div className="rounded-xl bg-primary p-4 text-primary-foreground space-y-1.5">
              <div className="flex items-center justify-between gap-2">
                <span className="font-mono font-bold tabular-nums">
                  {selectedBooking.booking_code}
                </span>
                <span className="rounded-full bg-card px-1 py-0.5">
                  <StatusBadge status={selectedBooking.status} />
                </span>
              </div>
              <p className="font-heading text-sm font-bold">
                {selectedBooking.destination}
              </p>
            </div>

            <div className="grid grid-cols-2 gap-3 rounded-xl border border-border bg-muted p-3.5">
              <div>
                <p className="text-muted-foreground">Peminjam</p>
                <p className="font-semibold text-foreground">
                  {employeeMap.get(selectedBooking.requester_id) ??
                    selectedBooking.requester_id.slice(0, 8)}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Mode Supir</p>
                <p className="font-semibold text-foreground">
                  {selectedBooking.driver_mode}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Mulai</p>
                <p className="font-semibold text-foreground tabular-nums">
                  {formatDateTimeID(selectedBooking.start_time)}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Selesai</p>
                <p className="font-semibold text-foreground tabular-nums">
                  {formatDateTimeID(selectedBooking.end_time)}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Keperluan</p>
                <p className="font-semibold text-foreground">
                  {selectedBooking.trip_purpose}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">QR Gate Pass</p>
                <p className="font-mono font-semibold text-foreground tabular-nums">
                  {selectedBooking.gate_pass_qr || "-"}
                </p>
              </div>
            </div>

            {selectedBooking.driver_mode === "EXTERNAL_DRIVER" && (
              <div className="rounded-xl border border-status-due-soon/30 bg-status-due-soon-soft p-3.5 space-y-2">
                <div className="flex items-center justify-between gap-2">
                  <span className="inline-flex items-center gap-1.5 font-semibold text-foreground">
                    <ShieldAlert className="h-4 w-4 text-status-due-soon" />
                    Supir Eksternal (UU PDP)
                  </span>
                  {can("action:view_pii") && (
                    <Button
                      size="sm"
                      variant="outline-teal"
                      onClick={() => handleViewPII(selectedBooking.id)}
                    >
                      <Eye className="h-3.5 w-3.5" />
                      Lihat PII
                    </Button>
                  )}
                </div>
                {piiError && (
                  <p className="text-status-overdue">{piiError}</p>
                )}
                {piiData && (
                  <div className="space-y-1 rounded-lg border border-border bg-card p-2.5 text-[11px]">
                    <p>
                      <strong>{piiData.external_driver_name}</strong> (
                      {piiData.external_driver_relation}) ·{" "}
                      <span className="tabular-nums">{piiData.external_driver_phone}</span>
                    </p>
                    <p className="font-mono">
                      SIM: {piiData.external_driver_license_no} (exp:{" "}
                      {piiData.external_driver_license_expiry || "-"})
                    </p>
                    <p className="font-mono text-muted-foreground truncate">
                      KTP: {piiData.external_driver_ktp_url}
                    </p>
                    <p className="font-mono text-muted-foreground truncate">
                      SIM URL: {piiData.external_driver_sim_url}
                    </p>
                  </div>
                )}
              </div>
            )}
          </div>
        )}
      </DrawerModal>

      <SwapVehicleModal
        open={swapOpen}
        onClose={() => setSwapOpen(false)}
        booking={selectedBooking}
        vehicles={vehicles}
        onSuccess={() => {
          setSelectedBooking(null);
          loadBoard();
        }}
      />

      <ConfirmDialog
        open={Boolean(confirmState)}
        onClose={() => setConfirmState(null)}
        onConfirm={handleConfirmAction}
        loading={actionLoading}
        destructive={confirmState?.type !== "APPROVED"}
        title={
          confirmState?.type === "APPROVED"
            ? "Setujui Booking?"
            : confirmState?.type === "REJECTED"
              ? "Tolak Booking?"
              : "Batalkan Booking?"
        }
        description={
          confirmState
            ? `Ubah status ${confirmState.booking.booking_code} menjadi ${confirmState.type}.`
            : ""
        }
        confirmLabel={
          confirmState?.type === "APPROVED"
            ? "Ya, Setujui"
            : confirmState?.type === "REJECTED"
              ? "Ya, Tolak"
              : "Ya, Batalkan"
        }
      >
        <div className="space-y-1.5">
          <Label htmlFor="board-action-reason">
            Alasan {confirmState?.type === "CANCELLED" ? "(Wajib)" : "(Opsional)"}
          </Label>
          <Textarea
            id="board-action-reason"
            placeholder="Tuliskan alasan keputusan ini..."
            value={actionReason}
            onChange={(e) => setActionReason(e.target.value)}
          />
          {actionError && (
            <p className="text-xs text-status-overdue">{actionError}</p>
          )}
        </div>
      </ConfirmDialog>

      <BookingCreateDialog
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        defaultVehicleId={createVehicleId}
        onSuccess={loadBoard}
      />
    </div>
  );
}

export default function BoardPage() {
  return (
    <React.Suspense
      fallback={
        <div className="rounded-xl border border-border bg-card p-8 text-center text-sm text-muted-foreground">
          Memuat Pool Station Board...
        </div>
      }
    >
      <BoardContent />
    </React.Suspense>
  );
}
