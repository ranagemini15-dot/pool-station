"use client";

import * as React from "react";
import {
  AlertCircle,
  ArrowLeftRight,
  Check,
  Clock,
  LayoutGrid,
  List,
  RefreshCw,
  ShieldCheck,
  SlidersHorizontal,
  UserCheck,
  XCircle,
} from "lucide-react";
import {
  ApiClientError,
  approveBooking,
  dispatchBooking,
  getAvailableDrivers,
  getBookings,
  getDriverSchedules,
  getEmployees,
  getVehicles,
} from "@/lib/api";
import type {
  ApprovalStageType,
  AvailableDriver,
  Booking,
  DriverMode,
  DriverScheduleView,
  Employee,
  Vehicle,
} from "@/lib/types";
import { formatDateTimeID, formatTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { ActionQueueCard } from "@/components/domain/ActionQueueCard";
import { ApprovalSopRiskPanel } from "@/components/domain/ApprovalSopRiskPanel";
import { DriverAvailabilityPill } from "@/components/domain/DriverAvailabilityPill";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { SwapVehicleModal } from "@/components/domain/SwapVehicleModal";

function getStageBadgeClass(stageType?: ApprovalStageType): string {
  switch (stageType) {
    case "REQUESTER_CONFIRMATION":
      return "border-status-booked/30 bg-status-booked-soft text-status-booked";
    case "GA_DISPATCH":
      return "border-status-due-soon/30 bg-status-due-soon-soft text-status-due-soon";
    default:
      return "border-primary/25 bg-accent text-primary";
  }
}

function ApprovalsContent() {
  const { can, activeDelegations, persona, role } = useRole();
  const isGA = role === "ADMIN_GA" || role === "SUPER_ADMIN";

  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [driverSchedules, setDriverSchedules] = React.useState<DriverScheduleView[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [search, setSearch] = React.useState("");
  const [viewMode, setViewMode] = React.useState<"kanban" | "list">("kanban");

  // Approval confirm dialog state
  const [comment, setComment] = React.useState("");
  const [overrideReason, setOverrideReason] = React.useState("");
  const [acting, setActing] = React.useState(false);
  const [confirmTarget, setConfirmTarget] = React.useState<{
    booking: Booking;
    decision: "APPROVED" | "REJECTED";
  } | null>(null);

  // Swap modal state
  const [swapBooking, setSwapBooking] = React.useState<Booking | null>(null);

  // Dispatch drawer state (Atur Unit & Supir GA)
  const [dispatchTarget, setDispatchTarget] = React.useState<Booking | null>(null);
  const [dspVehicleId, setDspVehicleId] = React.useState("");
  const [dspDriverMode, setDspDriverMode] = React.useState<DriverMode>("INTERNAL_DRIVER");
  const [dspDriverId, setDspDriverId] = React.useState("");
  const [dspFinalize, setDspFinalize] = React.useState(false);
  const [dspReason, setDspReason] = React.useState("");
  const [dspOverrideReason, setDspOverrideReason] = React.useState("");
  const [dspDrivers, setDspDrivers] = React.useState<AvailableDriver[]>([]);
  const [dspLoadingDrivers, setDspLoadingDrivers] = React.useState(false);
  const [dspError, setDspError] = React.useState<string | null>(null);
  const [dspSubmitting, setDspSubmitting] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [bkgRes, vehRes, empRes, schedRes] = await Promise.all([
        getBookings({ status: "PENDING_APPROVAL", limit: 100 }),
        getVehicles({ limit: 100 }),
        getEmployees({ limit: 100 }).catch(() => ({ items: [] as Employee[] })),
        getDriverSchedules({ limit: 100 }).catch(() => ({ items: [] as DriverScheduleView[] })),
      ]);
      setBookings(bkgRes.items);
      setVehicles(vehRes.items);
      setEmployees(empRes.items);
      setDriverSchedules(schedRes.items);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat antrean approval."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  React.useEffect(() => {
    if (!dispatchTarget || dspDriverMode !== "INTERNAL_DRIVER") {
      setDspDrivers([]);
      return;
    }
    setDspLoadingDrivers(true);
    getAvailableDrivers(dispatchTarget.start_time, dispatchTarget.end_time)
      .then((list) => setDspDrivers(list))
      .catch(() => setDspDrivers([]))
      .finally(() => setDspLoadingDrivers(false));
  }, [dispatchTarget, dspDriverMode]);

  const vehMap = React.useMemo(
    () => new Map(vehicles.map((v) => [v.id, v])),
    [vehicles]
  );
  const empMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e])),
    [employees]
  );
  const driverNameMap = React.useMemo(
    () => new Map(driverSchedules.map((s) => [s.driver_id, s.driver_name])),
    [driverSchedules]
  );

  const filteredBookings = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return bookings;
    return bookings.filter((b) => {
      const v = vehMap.get(b.vehicle_id);
      const req = empMap.get(b.requester_id);
      return (
        b.booking_code.toLowerCase().includes(q) ||
        b.destination.toLowerCase().includes(q) ||
        (v?.plate_number.toLowerCase().includes(q) ?? false) ||
        (req?.full_name.toLowerCase().includes(q) ?? false)
      );
    });
  }, [bookings, search, vehMap, empMap]);

  const myDelegations = activeDelegations.filter(
    (d) => d.delegate_user_id === persona.id
  );

  const needsOverrideReason = React.useCallback(
    (b: Booking) => {
      if (!isGA || !b.pending_step) return false;
      if (b.pending_step.stage_type === "GA_DISPATCH") return false;
      if (b.pending_step.approver_id === persona.id) return false;
      return !myDelegations.some(
        (d) => d.delegator_user_id === b.pending_step?.approver_id
      );
    },
    [isGA, persona.id, myDelegations]
  );

  const openDispatchDrawer = (b: Booking, defaultFinalize?: boolean) => {
    setDispatchTarget(b);
    setDspVehicleId(b.vehicle_id);
    setDspDriverMode(b.driver_mode);
    setDspDriverId(b.internal_driver_id ?? "");
    setDspFinalize(
      defaultFinalize ?? b.pending_step?.stage_type === "GA_DISPATCH"
    );
    setDspReason("");
    setDspOverrideReason("");
    setDspError(null);
  };

  const handleDecision = async () => {
    if (!confirmTarget) return;
    if (
      needsOverrideReason(confirmTarget.booking) &&
      !overrideReason.trim()
    ) {
      setErrorMsg(
        "Alasan override (override_reason) wajib diisi saat memproses tahap milik user lain."
      );
      return;
    }

    setActing(true);
    setErrorMsg(null);
    try {
      await approveBooking(
        confirmTarget.booking.id,
        confirmTarget.decision,
        comment.trim(),
        needsOverrideReason(confirmTarget.booking)
          ? overrideReason.trim()
          : undefined
      );
      setConfirmTarget(null);
      setComment("");
      setOverrideReason("");
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal memproses keputusan approval."
      );
    } finally {
      setActing(false);
    }
  };

  const handleDispatchSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!dispatchTarget) return;
    setDspError(null);

    const vehicleChanged = dspVehicleId !== dispatchTarget.vehicle_id;
    if (vehicleChanged && !dspReason.trim()) {
      setDspError("Alasan perubahan (reason) wajib diisi saat mengganti kendaraan.");
      return;
    }
    if (
      dspFinalize &&
      dispatchTarget.pending_step &&
      dispatchTarget.pending_step.stage_type !== "GA_DISPATCH" &&
      !dspOverrideReason.trim()
    ) {
      setDspError(
        "Alasan override (override_reason) wajib diisi jika memfinalisasi tanpa menunggu approval atasan / konfirmasi pemohon."
      );
      return;
    }
    if (dspFinalize && dspDriverMode === "INTERNAL_DRIVER" && !dspDriverId) {
      setDspError(
        "Pilih supir internal terlebih dahulu sebelum finalisasi APPROVED."
      );
      return;
    }

    setDspSubmitting(true);
    try {
      await dispatchBooking(dispatchTarget.id, {
        vehicle_id: dspVehicleId,
        driver_mode: dspDriverMode,
        internal_driver_id:
          dspDriverMode === "INTERNAL_DRIVER" ? dspDriverId || null : null,
        finalize_approve: dspFinalize,
        reason: dspReason.trim() || undefined,
        override_reason: dspOverrideReason.trim() || undefined,
      });
      setDispatchTarget(null);
      await loadData();
    } catch (err) {
      setDspError(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menyimpan dispatch unit & supir."
      );
    } finally {
      setDspSubmitting(false);
    }
  };

  const confirmNeedsOverride = confirmTarget
    ? needsOverrideReason(confirmTarget.booking)
    : false;
  const dispatchNeedsOverride = Boolean(
    dispatchTarget &&
      dspFinalize &&
      dispatchTarget.pending_step &&
      dispatchTarget.pending_step.stage_type !== "GA_DISPATCH"
  );

  // Split into 3 MedServ Kanban Columns
  const colSupervisor = filteredBookings.filter(
    (b) =>
      b.pending_step?.stage_type !== "REQUESTER_CONFIRMATION" &&
      b.pending_step?.stage_type !== "GA_DISPATCH"
  );
  const colRequester = filteredBookings.filter(
    (b) => b.pending_step?.stage_type === "REQUESTER_CONFIRMATION"
  );
  const colGaDispatch = filteredBookings.filter(
    (b) => b.pending_step?.stage_type === "GA_DISPATCH"
  );

  const kanbanColumns = [
    {
      key: "supervisor",
      title: "Approval Atasan & Plt",
      icon: Clock,
      iconClass: "bg-primary text-primary-foreground",
      items: colSupervisor,
    },
    {
      key: "requester",
      title: "Konfirmasi Pemohon",
      icon: UserCheck,
      iconClass: "bg-status-booked text-primary-foreground",
      items: colRequester,
    },
    {
      key: "ga",
      title: "Dispatch & Finalisasi GA",
      icon: SlidersHorizontal,
      iconClass: "bg-status-due-soon text-primary-foreground",
      items: colGaDispatch,
    },
  ];

  const renderQueueCard = (b: Booking) => {
    const v = vehMap.get(b.vehicle_id);
    const requester = empMap.get(b.requester_id);
    const pending = b.pending_step;
    const driverMissing =
      b.driver_mode === "INTERNAL_DRIVER" && !b.internal_driver_id;
    const driverLabel =
      b.driver_mode !== "INTERNAL_DRIVER"
        ? b.driver_mode
        : b.internal_driver_id
          ? driverNameMap.get(b.internal_driver_id) || "Supir ditetapkan"
          : "Belum ditetapkan";
    const approveText =
      pending?.stage_type === "REQUESTER_CONFIRMATION" &&
      pending.approver_id === persona.id
        ? "Konfirmasi"
        : needsOverrideReason(b)
          ? "Override"
          : pending?.stage_type === "GA_DISPATCH"
            ? "Finalisasi"
            : "Setujui";

    return (
      <ActionQueueCard
        key={b.id}
        scheduleText={`${formatDateTimeID(b.start_time)} – ${formatTimeID(b.end_time)}`}
        title={requester ? requester.full_name : b.requester_id.slice(0, 8)}
        subtitle={b.destination}
        entityCode={b.booking_code}
        onEntityClick={isGA ? () => openDispatchDrawer(b) : undefined}
        metaLines={[
          {
            label: "Unit",
            value: v ? `${v.plate_number} · ${v.model}` : "-",
          },
          {
            label: "Pengemudi",
            value: driverLabel,
            tone: driverMissing ? "warn" : "good",
          },
          {
            label: "Tahap",
            value: pending?.step_label || b.trip_purpose,
          },
        ]}
        onDecline={
          can("action:approve_booking")
            ? () => {
                setComment("");
                setOverrideReason("");
                setConfirmTarget({ booking: b, decision: "REJECTED" });
              }
            : undefined
        }
        onAccept={
          can("action:approve_booking")
            ? () => {
                if (pending?.stage_type === "GA_DISPATCH" && driverMissing) {
                  openDispatchDrawer(b, true);
                  return;
                }
                setComment("");
                setOverrideReason("");
                setConfirmTarget({ booking: b, decision: "APPROVED" });
              }
            : undefined
        }
        acceptLabel={approveText}
        extraFooter={
          isGA || can("action:swap_vehicle") ? (
            <>
              {isGA && (
                <button
                  type="button"
                  onClick={() => openDispatchDrawer(b)}
                  className="inline-flex items-center gap-1 text-[11px] font-semibold text-primary hover:underline"
                >
                  <SlidersHorizontal className="h-3 w-3" />
                  Atur Unit & Supir
                </button>
              )}
              {can("action:swap_vehicle") && (
                <button
                  type="button"
                  onClick={() => setSwapBooking(b)}
                  className="inline-flex items-center gap-1 text-[11px] font-semibold text-muted-foreground hover:text-primary"
                >
                  <ArrowLeftRight className="h-3 w-3" />
                  Swap Unit
                </button>
              )}
            </>
          ) : undefined
        }
      />
    );
  };

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Antrean Approval & Dispatch"
        count={filteredBookings.length}
        countLabel="antrean"
        subtitle="Alur 2 tahap (Atasan → Dispatch GA) serta Konfirmasi Pemohon On-Behalf."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari kode booking, pemohon, plat nomor, atau destinasi..."
        extraActions={
          <div className="flex items-center gap-2">
            <div className="inline-flex h-10 items-center rounded-lg border border-border bg-card p-1">
              <button
                type="button"
                onClick={() => setViewMode("kanban")}
                className={`inline-flex h-8 items-center gap-1.5 rounded-md px-2.5 text-xs font-semibold transition-colors ${
                  viewMode === "kanban"
                    ? "bg-primary text-primary-foreground"
                    : "text-muted-foreground hover:text-foreground"
                }`}
              >
                <LayoutGrid className="h-3.5 w-3.5" />
                Kanban
              </button>
              <button
                type="button"
                onClick={() => setViewMode("list")}
                className={`inline-flex h-8 items-center gap-1.5 rounded-md px-2.5 text-xs font-semibold transition-colors ${
                  viewMode === "list"
                    ? "bg-primary text-primary-foreground"
                    : "text-muted-foreground hover:text-foreground"
                }`}
              >
                <List className="h-3.5 w-3.5" />
                Daftar
              </button>
            </div>
            <Button
              variant="outline-teal"
              className="h-10"
              onClick={loadData}
              disabled={loading}
            >
              <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
          </div>
        }
      />

      {myDelegations.length > 0 && (
        <div className="flex items-center gap-2 rounded-xl border border-status-booked/30 bg-status-booked-soft px-4 py-3 text-xs text-foreground">
          <ShieldCheck className="h-4 w-4 shrink-0 text-status-booked" />
          <span>
            Anda sedang memegang{" "}
            <strong>{myDelegations.length} delegasi Plt/Acting aktif</strong>.
          </span>
        </div>
      )}

      <ApprovalSopRiskPanel />

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {loading ? (
        <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
          {[1, 2, 3].map((i) => (
            <div key={i} className="space-y-3">
              <div className="h-7 w-40 animate-pulse rounded-md bg-secondary" />
              <div className="h-48 animate-pulse rounded-xl bg-secondary" />
            </div>
          ))}
        </div>
      ) : filteredBookings.length === 0 ? (
        <Card className="p-10 text-center text-sm text-muted-foreground">
          Tidak ada pengajuan booking yang menunggu persetujuan atau dispatch.
        </Card>
      ) : viewMode === "kanban" ? (
        <div className="grid grid-cols-1 gap-5 lg:grid-cols-3 items-start">
          {kanbanColumns.map((col) => {
            const ColIcon = col.icon;
            return (
              <div key={col.key} className="space-y-3">
                <div className="flex items-center justify-between gap-2 px-1">
                  <div className="flex items-center gap-2.5">
                    <span
                      className={`flex h-7 w-7 items-center justify-center rounded-md ${col.iconClass}`}
                    >
                      <ColIcon className="h-4 w-4" />
                    </span>
                    <h2 className="font-heading text-sm font-bold text-foreground">
                      {col.title}
                    </h2>
                  </div>
                  <span className="rounded-full bg-accent px-2 py-0.5 text-xs font-semibold text-primary tabular-nums">
                    {col.items.length}
                  </span>
                </div>

                {col.items.length === 0 ? (
                  <div className="rounded-xl border border-dashed border-border bg-card/60 px-4 py-8 text-center text-xs text-muted-subtle">
                    Tidak ada antrean pada tahap ini.
                  </div>
                ) : (
                  <div className="space-y-3">
                    {col.items.map((b) => renderQueueCard(b))}
                  </div>
                )}
              </div>
            );
          })}
        </div>
      ) : (
        <div className="space-y-3">
          {filteredBookings.map((b) => {
            const v = vehMap.get(b.vehicle_id);
            const requester = empMap.get(b.requester_id);
            const pending = b.pending_step;
            const stageLabel = pending?.step_label || "Menunggu Persetujuan";
            const driverMissing =
              b.driver_mode === "INTERNAL_DRIVER" && !b.internal_driver_id;
            const driverLabel =
              b.driver_mode !== "INTERNAL_DRIVER"
                ? b.driver_mode
                : b.internal_driver_id
                  ? driverNameMap.get(b.internal_driver_id) ||
                    "Supir internal ditetapkan"
                  : "Belum ditetapkan (atur via Dispatch GA)";
            const approveText =
              pending?.stage_type === "REQUESTER_CONFIRMATION" &&
              pending.approver_id === persona.id
                ? "Konfirmasi & Setujui"
                : needsOverrideReason(b)
                  ? "Override Setujui"
                  : pending?.stage_type === "GA_DISPATCH"
                    ? "Finalisasi"
                    : "Setujui";

            return (
              <Card
                key={b.id}
                className="flex flex-wrap items-start justify-between gap-4 p-4 transition-shadow hover:shadow-row-hover"
              >
                <div className="min-w-0 flex-1 space-y-1.5">
                  <div className="flex flex-wrap items-center gap-2">
                    <span className="font-mono text-xs font-bold text-primary tabular-nums">
                      {b.booking_code}
                    </span>
                    <StatusBadge status={b.status} />
                    <span
                      className={`inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[11px] font-semibold ${getStageBadgeClass(
                        pending?.stage_type
                      )}`}
                    >
                      {pending?.stage_type === "REQUESTER_CONFIRMATION" ? (
                        <UserCheck className="h-3 w-3" />
                      ) : (
                        <Clock className="h-3 w-3" />
                      )}
                      {stageLabel}
                    </span>
                    <span className="text-xs text-muted-foreground">
                      {b.trip_purpose} · {b.driver_mode}
                    </span>
                  </div>

                  <p className="text-sm font-semibold text-foreground">
                    {b.destination}
                  </p>

                  <p className="text-xs text-muted-foreground tabular-nums">
                    Pemohon:{" "}
                    <strong>
                      {requester ? requester.full_name : b.requester_id.slice(0, 8)}
                    </strong>{" "}
                    · Unit: <strong>{v?.plate_number ?? "-"}</strong> ({v?.model ?? ""}) ·{" "}
                    {formatDateTimeID(b.start_time)} – {formatTimeID(b.end_time)}
                  </p>

                  <p
                    className={`text-xs ${
                      driverMissing
                        ? "font-medium text-status-due-soon"
                        : "text-muted-foreground"
                    }`}
                  >
                    Pengemudi: {driverLabel}
                  </p>
                </div>

                <div className="flex flex-wrap items-center gap-2">
                  {isGA && (
                    <Button
                      variant="outline-teal"
                      size="sm"
                      onClick={() => openDispatchDrawer(b)}
                    >
                      <SlidersHorizontal className="h-3.5 w-3.5" />
                      Atur Unit & Supir
                    </Button>
                  )}

                  {can("action:swap_vehicle") && (
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() => setSwapBooking(b)}
                    >
                      <ArrowLeftRight className="h-3.5 w-3.5" />
                      Swap Unit
                    </Button>
                  )}

                  {can("action:approve_booking") && (
                    <>
                      <Button
                        variant="decline"
                        size="sm"
                        onClick={() => {
                          setComment("");
                          setOverrideReason("");
                          setConfirmTarget({ booking: b, decision: "REJECTED" });
                        }}
                      >
                        <XCircle className="h-3.5 w-3.5" />
                        Tolak
                      </Button>
                      <Button
                        variant="accent"
                        size="sm"
                        onClick={() => {
                          if (
                            pending?.stage_type === "GA_DISPATCH" &&
                            driverMissing
                          ) {
                            openDispatchDrawer(b, true);
                            return;
                          }
                          setComment("");
                          setOverrideReason("");
                          setConfirmTarget({ booking: b, decision: "APPROVED" });
                        }}
                      >
                        <Check className="h-3.5 w-3.5" />
                        {approveText}
                      </Button>
                    </>
                  )}
                </div>
              </Card>
            );
          })}
        </div>
      )}

      {/* Dialog Keputusan Approval / Konfirmasi Pemohon */}
      <ConfirmDialog
        open={Boolean(confirmTarget)}
        onClose={() => setConfirmTarget(null)}
        onConfirm={handleDecision}
        loading={acting}
        title={
          confirmTarget?.decision === "APPROVED"
            ? confirmTarget.booking.pending_step?.step_label || "Setujui Booking"
            : "Tolak Booking"
        }
        description={`Proses keputusan ${confirmTarget?.decision} untuk ${confirmTarget?.booking.booking_code}?`}
        confirmLabel={
          confirmTarget?.decision === "APPROVED"
            ? confirmNeedsOverride
              ? "Override Setujui"
              : "Setujui"
            : "Tolak"
        }
        destructive={confirmTarget?.decision === "REJECTED"}
      >
        <div className="space-y-3">
          {confirmNeedsOverride && (
            <div className="space-y-1.5 rounded-lg border border-status-due-soon/40 bg-status-due-soon-soft p-3">
              <Label htmlFor="apr-override-reason">
                Alasan Override (Wajib — tahap ini milik user lain)
              </Label>
              <Textarea
                id="apr-override-reason"
                placeholder="Contoh: Direktur sudah mengonfirmasi unit & supir via WA..."
                value={overrideReason}
                onChange={(e) => setOverrideReason(e.target.value)}
                required
              />
            </div>
          )}
          <div className="space-y-1.5">
            <Label htmlFor="apr-comment">Catatan / Alasan</Label>
            <Textarea
              id="apr-comment"
              placeholder="Tambahkan catatan approval/konfirmasi (opsional)..."
              value={comment}
              onChange={(e) => setComment(e.target.value)}
            />
          </div>
        </div>
      </ConfirmDialog>

      {/* Drawer Dispatch GA */}
      <DrawerModal
        open={Boolean(dispatchTarget)}
        onClose={() => setDispatchTarget(null)}
        title={
          dispatchTarget
            ? `Atur Unit & Supir — ${dispatchTarget.booking_code}`
            : ""
        }
        description="Validasi anti-bentrok 3 arah dan jadwal SHIFT/LEAVE HRIS dijalankan ulang saat menyimpan."
        size="lg"
        footer={
          <>
            <Button
              variant="outline"
              onClick={() => setDispatchTarget(null)}
              disabled={dspSubmitting}
            >
              Batal
            </Button>
            <Button
              type="submit"
              form="dispatch-booking-form"
              variant="accent"
              disabled={dspSubmitting}
            >
              {dspSubmitting
                ? "Menyimpan..."
                : dspFinalize
                  ? "Simpan & Finalisasi APPROVED"
                  : "Simpan Perubahan Unit/Supir"}
            </Button>
          </>
        }
      >
        {dispatchTarget && (
          <form
            id="dispatch-booking-form"
            onSubmit={handleDispatchSubmit}
            className="space-y-4"
          >
            {dspError && (
              <div className="flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue">
                <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
                <span>{dspError}</span>
              </div>
            )}

            <div className="rounded-xl bg-primary p-4 text-xs text-primary-foreground space-y-1">
              <p className="font-heading text-sm font-bold">
                {dispatchTarget.destination}
              </p>
              <p className="text-primary-foreground/85 tabular-nums">
                {formatDateTimeID(dispatchTarget.start_time)} –{" "}
                {formatTimeID(dispatchTarget.end_time)} · Tahap:{" "}
                <strong>
                  {dispatchTarget.pending_step?.step_label || "Menunggu"}
                </strong>
              </p>
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="dsp-vehicle">Kendaraan</Label>
              <Select
                id="dsp-vehicle"
                value={dspVehicleId}
                onChange={(e) => setDspVehicleId(e.target.value)}
              >
                {vehicles.map((v) => (
                  <option key={v.id} value={v.id}>
                    {v.plate_number} — {v.brand} {v.model} ({v.ownership_type} ·{" "}
                    {v.status})
                  </option>
                ))}
              </Select>
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="dsp-driver-mode">Mode Pengemudi</Label>
              <Select
                id="dsp-driver-mode"
                value={dspDriverMode}
                onChange={(e) => setDspDriverMode(e.target.value as DriverMode)}
              >
                <option value="SELF">SELF — Lepas Kunci</option>
                <option value="INTERNAL_DRIVER">
                  INTERNAL_DRIVER — Supir Kantor (HRIS)
                </option>
                <option value="EXTERNAL_DRIVER">
                  EXTERNAL_DRIVER — Pihak Ketiga
                </option>
                <option value="VENDOR_DRIVER">
                  VENDOR_DRIVER — Supir Rental
                </option>
              </Select>
            </div>

            {dspDriverMode === "INTERNAL_DRIVER" && (
              <div className="space-y-2 rounded-xl border border-border bg-muted p-3.5">
                <div className="flex items-center justify-between">
                  <Label>Pilih Supir Internal (SHIFT Aktif HRIS)</Label>
                  {dspLoadingDrivers && (
                    <span className="text-xs text-muted-foreground">
                      Memeriksa jadwal...
                    </span>
                  )}
                </div>
                {dspDrivers.length === 0 ? (
                  <p className="text-xs text-status-due-soon">
                    Tidak ada supir internal bebas bentrok pada jadwal ini.
                  </p>
                ) : (
                  <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
                    {dspDrivers.map((drv) => (
                      <DriverAvailabilityPill
                        key={drv.driver_id}
                        driver={drv}
                        selected={dspDriverId === drv.driver_id}
                        onSelect={(d) => setDspDriverId(d.driver_id)}
                      />
                    ))}
                  </div>
                )}
              </div>
            )}

            <div className="space-y-1.5">
              <Label htmlFor="dsp-reason">
                Catatan / Alasan Dispatch{" "}
                {dspVehicleId !== dispatchTarget.vehicle_id
                  ? "(Wajib karena unit diganti)"
                  : "(Opsional)"}
              </Label>
              <Textarea
                id="dsp-reason"
                placeholder="Contoh: Penetapan final unit Innova & supir Asep (SHIFT aktif)..."
                value={dspReason}
                onChange={(e) => setDspReason(e.target.value)}
                required={dspVehicleId !== dispatchTarget.vehicle_id}
              />
            </div>

            <div className="space-y-2 rounded-xl border border-border p-3.5">
              <label className="flex items-start gap-2.5 text-xs text-foreground cursor-pointer">
                <input
                  type="checkbox"
                  className="mt-0.5 h-4 w-4 rounded border-input accent-primary"
                  checked={dspFinalize}
                  onChange={(e) => setDspFinalize(e.target.checked)}
                />
                <span>
                  <strong>Langsung finalisasi ke APPROVED & terbitkan QR Gate Pass</strong>
                  <span className="block text-muted-foreground">
                    Biarkan tidak dicentang bila hanya mengganti mobil/supir agar
                    Direktur tetap mengonfirmasi ulang.
                  </span>
                </span>
              </label>

              {dispatchNeedsOverride && (
                <div className="space-y-1.5 border-t border-border pt-2.5">
                  <Label htmlFor="dsp-override">
                    Alasan Override (Wajib — bypass tahap{" "}
                    {dispatchTarget.pending_step?.step_label})
                  </Label>
                  <Textarea
                    id="dsp-override"
                    placeholder="Contoh: Direktur sudah konfirmasi lisan via WA..."
                    value={dspOverrideReason}
                    onChange={(e) => setDspOverrideReason(e.target.value)}
                    required
                  />
                </div>
              )}
            </div>
          </form>
        )}
      </DrawerModal>

      <SwapVehicleModal
        open={Boolean(swapBooking)}
        booking={swapBooking}
        vehicles={vehicles}
        onClose={() => setSwapBooking(null)}
        onSuccess={loadData}
      />
    </div>
  );
}

export default function ApprovalsPage() {
  return (
    <RouteGuard permission="view:approvals">
      <ApprovalsContent />
    </RouteGuard>
  );
}
