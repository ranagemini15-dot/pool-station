"use client";

import * as React from "react";
import {
  AlertCircle,
  AlertTriangle,
  Ban,
  CheckCircle2,
  Clock,
  ShieldAlert,
  UserRound,
} from "lucide-react";
import {
  ApiClientError,
  createEmergencyBooking,
  getBookings,
  getDriverAssignments,
  getDriverSchedules,
  getDrivers,
  getEmployees,
  getVehicles,
} from "@/lib/api";
import type {
  AvailableDriver,
  Booking,
  DriverAssignment,
  DriverMode,
  DriverScheduleView,
  Employee,
  Vehicle,
} from "@/lib/types";
import {
  cn,
  formatDateTimeID,
  toLocalDateTimeInputValue,
  toRFC3339WithOffset,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DateTimeRangePicker } from "@/components/ui/DateTimeRangePicker";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import { useRole } from "./RoleContext";

const ALPA_REGEX = /(alpa|alpha|mangkir|tanpa keterangan)/i;

function isBlockingAbsence(s: DriverScheduleView): boolean {
  if (
    s.schedule_type === "LEAVE" ||
    s.schedule_type === "SICK" ||
    s.schedule_type === "PERMIT"
  ) {
    return true;
  }
  return s.schedule_type === "OFF" && ALPA_REGEX.test(s.notes || "");
}

interface EmergencyOverrideDrawerProps {
  open: boolean;
  onClose: () => void;
  defaultVehicleId?: string;
  onSuccess?: (created: Booking) => void;
}

export function EmergencyOverrideDrawer({
  open,
  onClose,
  defaultVehicleId,
  onSuccess,
}: EmergencyOverrideDrawerProps) {
  const { persona } = useRole();

  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [drivers, setDrivers] = React.useState<AvailableDriver[]>([]);
  const [schedules, setSchedules] = React.useState<DriverScheduleView[]>([]);
  const [windowBookings, setWindowBookings] = React.useState<Booking[]>([]);
  const [windowAssignments, setWindowAssignments] = React.useState<
    DriverAssignment[]
  >([]);
  const [ongoingBookings, setOngoingBookings] = React.useState<Booking[]>([]);
  const [ongoingAssignments, setOngoingAssignments] = React.useState<
    DriverAssignment[]
  >([]);
  const [loadingRefs, setLoadingRefs] = React.useState(false);

  const [requesterId, setRequesterId] = React.useState("");
  const [startTime, setStartTime] = React.useState("");
  const [endTime, setEndTime] = React.useState("");
  const [vehicleId, setVehicleId] = React.useState("");
  const [driverMode, setDriverMode] =
    React.useState<DriverMode>("INTERNAL_DRIVER");
  const [internalDriverId, setInternalDriverId] = React.useState("");
  const [destination, setDestination] = React.useState("");
  const [passengerCount, setPassengerCount] = React.useState(1);
  const [overrideReason, setOverrideReason] = React.useState("");
  const [cancelAllInRange, setCancelAllInRange] = React.useState(false);

  const [submitting, setSubmitting] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // Initialize refs & default dates when drawer opens
  React.useEffect(() => {
    if (!open) return;
    setErrorMsg(null);
    setDestination("");
    setOverrideReason("");
    setCancelAllInRange(false);
    setPassengerCount(1);
    setDriverMode("INTERNAL_DRIVER");
    setRequesterId(persona.id);

    const now = new Date();
    const start = new Date(now);
    start.setMinutes(Math.ceil((now.getMinutes() + 5) / 30) * 30, 0, 0);
    const end = new Date(start.getTime() + 4 * 3600000);
    setStartTime(toLocalDateTimeInputValue(start));
    setEndTime(toLocalDateTimeInputValue(end));

    setLoadingRefs(true);
    Promise.all([
      getVehicles({ limit: 100 }),
      getEmployees({ status: "ACTIVE", limit: 100 }),
      getDrivers(),
      getDriverSchedules({ limit: 200 }).catch(() => ({
        items: [] as DriverScheduleView[],
      })),
    ])
      .then(([vehRes, empRes, drvList, schedRes]) => {
        setVehicles(vehRes.items);
        setEmployees(empRes.items);
        setDrivers(drvList);
        setSchedules(schedRes.items);
        const preferredVeh =
          defaultVehicleId ||
          vehRes.items.find(
            (v) =>
              v.is_active &&
              v.status !== "MAINTENANCE" &&
              v.status !== "OUT_OF_SERVICE"
          )?.id ||
          "";
        setVehicleId(preferredVeh);
      })
      .catch((err) => {
        setErrorMsg(
          err instanceof ApiClientError
            ? err.message
            : "Gagal memuat data armada dan supir."
        );
      })
      .finally(() => setLoadingRefs(false));
  }, [open, defaultVehicleId, persona.id]);

  // Live query conflicts whenever time range changes
  React.useEffect(() => {
    if (!open || !startTime || !endTime) return;
    if (new Date(endTime) <= new Date(startTime)) return;
    const fromRFC = toRFC3339WithOffset(startTime);
    const toRFC = toRFC3339WithOffset(endTime);

    Promise.all([
      getBookings({ from: fromRFC, to: toRFC, limit: 200 }).catch(() => ({
        items: [] as Booking[],
      })),
      getDriverAssignments({ from: fromRFC, to: toRFC, limit: 100 }).catch(
        () => ({ items: [] as DriverAssignment[] })
      ),
      getBookings({ status: "CHECKED_OUT", limit: 100 }).catch(() => ({
        items: [] as Booking[],
      })),
      getDriverAssignments({ status: "IN_PROGRESS", limit: 100 }).catch(() => ({
        items: [] as DriverAssignment[],
      })),
    ]).then(([bkgRes, asgRes, activeBkgRes, activeAsgRes]) => {
      setWindowBookings(bkgRes.items);
      setWindowAssignments(asgRes.items);
      setOngoingBookings(activeBkgRes.items);
      setOngoingAssignments(activeAsgRes.items);
    });
  }, [open, startTime, endTime]);

  const empMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e.full_name])),
    [employees]
  );
  const vehMap = React.useMemo(
    () => new Map(vehicles.map((v) => [v.id, v])),
    [vehicles]
  );

  const rangeMs = React.useMemo(() => {
    const s = new Date(startTime).getTime();
    const e = new Date(endTime).getTime();
    return { s, e };
  }, [startTime, endTime]);

  const overlaps = React.useCallback(
    (isoStart: string, isoEnd: string) => {
      if (Number.isNaN(rangeMs.s) || Number.isNaN(rangeMs.e)) return false;
      const s = new Date(isoStart).getTime();
      const e = new Date(isoEnd).getTime();
      return s < rangeMs.e && e > rangeMs.s;
    },
    [rangeMs]
  );

  // Per-vehicle live status
  const vehicleStatuses = React.useMemo(() => {
    const map = new Map<
      string,
      { disabled: boolean; note: string; preemptCount: number }
    >();
    for (const v of vehicles) {
      if (!v.is_active || v.status === "MAINTENANCE" || v.status === "OUT_OF_SERVICE") {
        map.set(v.id, {
          disabled: true,
          note: v.status === "MAINTENANCE" ? "Bengkel / Maintenance" : "Nonaktif",
          preemptCount: 0,
        });
        continue;
      }
      const checkedOut = windowBookings.some(
        (b) =>
          b.vehicle_id === v.id &&
          b.status === "CHECKED_OUT" &&
          overlaps(b.start_time, b.end_time)
      );
      if (checkedOut) {
        map.set(v.id, {
          disabled: true,
          note: "Sedang Di Jalan (CHECKED_OUT)",
          preemptCount: 0,
        });
        continue;
      }
      const preemptCount = windowBookings.filter(
        (b) =>
          b.vehicle_id === v.id &&
          ["DRAFT", "PENDING_APPROVAL", "APPROVED"].includes(b.status) &&
          overlaps(b.start_time, b.end_time)
      ).length;
      map.set(v.id, {
        disabled: false,
        note:
          preemptCount > 0
            ? `${preemptCount} booking akan dibatalkan`
            : "Tersedia di Pool",
        preemptCount,
      });
    }
    return map;
  }, [vehicles, windowBookings, overlaps]);

  // Per-driver live status
  const driverCards = React.useMemo(() => {
    return drivers.map((d) => {
      const absence = schedules.find(
        (s) =>
          s.driver_id === d.driver_id &&
          isBlockingAbsence(s) &&
          overlaps(s.start_time, s.end_time)
      );
      if (absence) {
        return {
          driver: d,
          disabled: true,
          state: "ABSENT" as const,
          badge: `Tidak Masuk (${absence.schedule_type})`,
          note: absence.notes || "Absensi HRIS",
        };
      }
      const inProgress =
        ongoingBookings.some(
          (b) =>
            b.internal_driver_id === d.driver_id &&
            (overlaps(b.start_time, b.end_time) ||
              new Date(b.start_time).getTime() <= rangeMs.e)
        ) ||
        ongoingAssignments.some(
          (a) =>
            a.driver_id === d.driver_id &&
            (overlaps(a.start_time, a.end_time) ||
              new Date(a.start_time).getTime() <= rangeMs.e)
        ) ||
        windowBookings.some(
          (b) =>
            b.internal_driver_id === d.driver_id &&
            b.status === "CHECKED_OUT" &&
            overlaps(b.start_time, b.end_time)
        ) ||
        windowAssignments.some(
          (a) =>
            a.driver_id === d.driver_id &&
            a.status === "IN_PROGRESS" &&
            overlaps(a.start_time, a.end_time)
        );
      if (inProgress) {
        return {
          driver: d,
          disabled: true,
          state: "ON_TRIP" as const,
          badge: "On-Going (Diabaikan)",
          note: "Break-Glass hanya berlaku untuk supir Available / Scheduled",
        };
      }
      const willPreempt =
        windowBookings.some(
          (b) =>
            b.internal_driver_id === d.driver_id &&
            ["DRAFT", "PENDING_APPROVAL", "APPROVED"].includes(b.status) &&
            overlaps(b.start_time, b.end_time)
        ) ||
        windowAssignments.some(
          (a) =>
            a.driver_id === d.driver_id &&
            a.status === "SCHEDULED" &&
            overlaps(a.start_time, a.end_time)
        );
      const isHoliday = schedules.some(
        (s) =>
          s.driver_id === d.driver_id &&
          s.schedule_type === "OFF" &&
          !ALPA_REGEX.test(s.notes || "") &&
          overlaps(s.start_time, s.end_time)
      );
      return {
        driver: d,
        disabled: false,
        state: willPreempt ? ("PREEMPT" as const) : ("AVAILABLE" as const),
        badge: willPreempt
          ? "Dialihkan (Break-Glass)"
          : isHoliday
            ? "Tersedia · Libur/Lembur"
            : "Tersedia",
        note: willPreempt
          ? "Jadwal terjadwal akan dibatalkan otomatis"
          : isHoliday
            ? "Akhir pekan / libur (lembur dinas)"
            : "Siap ditugaskan segera",
      };
    }).sort((a, b) => {
      const rank = { AVAILABLE: 0, PREEMPT: 1, ON_TRIP: 2, ABSENT: 3 };
      return rank[a.state] - rank[b.state];
    });
  }, [drivers, schedules, windowBookings, windowAssignments, ongoingBookings, ongoingAssignments, overlaps, rangeMs.e]);

  // Auto-pick first eligible driver when INTERNAL_DRIVER selected and none chosen yet
  React.useEffect(() => {
    if (!open || driverMode !== "INTERNAL_DRIVER") return;
    const stillValid = driverCards.some(
      (c) => c.driver.driver_id === internalDriverId && !c.disabled
    );
    if (!stillValid) {
      const firstOk =
        driverCards.find((c) => !c.disabled && c.state === "AVAILABLE") ||
        driverCards.find((c) => !c.disabled);
      setInternalDriverId(firstOk?.driver.driver_id || "");
    }
  }, [open, driverMode, driverCards, internalDriverId]);

  // Live preemption preview lists
  const previewBookings = React.useMemo(() => {
    return windowBookings.filter((b) => {
      if (!["DRAFT", "PENDING_APPROVAL", "APPROVED"].includes(b.status)) {
        return false;
      }
      if (!overlaps(b.start_time, b.end_time)) return false;
      if (cancelAllInRange) return true;
      if (b.vehicle_id === vehicleId) return true;
      if (
        driverMode === "INTERNAL_DRIVER" &&
        internalDriverId &&
        b.internal_driver_id === internalDriverId
      ) {
        return true;
      }
      return false;
    });
  }, [
    windowBookings,
    overlaps,
    cancelAllInRange,
    vehicleId,
    driverMode,
    internalDriverId,
  ]);

  const previewAssignments = React.useMemo(() => {
    return windowAssignments.filter((a) => {
      if (a.status !== "SCHEDULED") return false;
      if (!overlaps(a.start_time, a.end_time)) return false;
      if (cancelAllInRange) return true;
      if (
        driverMode === "INTERNAL_DRIVER" &&
        internalDriverId &&
        a.driver_id === internalDriverId
      ) {
        return true;
      }
      return false;
    });
  }, [
    windowAssignments,
    overlaps,
    cancelAllInRange,
    driverMode,
    internalDriverId,
  ]);

  const totalPreempt = previewBookings.length + previewAssignments.length;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);
    if (!vehicleId) {
      setErrorMsg("Pilih kendaraan terlebih dahulu.");
      return;
    }
    const vStat = vehicleStatuses.get(vehicleId);
    if (vStat?.disabled) {
      setErrorMsg(`Kendaraan tidak dapat dipakai: ${vStat.note}.`);
      return;
    }
    if (driverMode === "INTERNAL_DRIVER" && !internalDriverId) {
      setErrorMsg("Pilih supir internal yang tersedia.");
      return;
    }
    if (!destination.trim()) {
      setErrorMsg("Destinasi / lokasi tujuan wajib diisi.");
      return;
    }
    if (!overrideReason.trim()) {
      setErrorMsg("Alasan perintah atasan / override wajib diisi untuk audit log.");
      return;
    }

    setSubmitting(true);
    try {
      const created = await createEmergencyBooking({
        requester_id:
          requesterId && requesterId !== persona.id ? requesterId : undefined,
        vehicle_id: vehicleId,
        trip_purpose: "OPERASIONAL",
        driver_mode: driverMode,
        internal_driver_id:
          driverMode === "INTERNAL_DRIVER" ? internalDriverId : null,
        destination: destination.trim(),
        passenger_count: Number(passengerCount) || 1,
        start_time: toRFC3339WithOffset(startTime),
        end_time: toRFC3339WithOffset(endTime),
        override_reason: overrideReason.trim(),
        cancel_conflicting: true,
        cancel_all_in_range: cancelAllInRange,
      });
      onSuccess?.(created);
      onClose();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menerbitkan Emergency Override."
      );
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <DrawerModal
      open={open}
      onClose={onClose}
      title="Emergency Override Booking (Break-Glass)"
      description="Penugasan langsung atas perintah atasan tanpa pengajuan/approval. Jadwal bentrok (belum check-out) dibatalkan otomatis & tercatat di audit log."
      size="lg"
      footer={
        <>
          <Button variant="outline" onClick={onClose} disabled={submitting}>
            Batal
          </Button>
          <Button
            variant="destructive"
            form="emg-override-form"
            type="submit"
            disabled={submitting || loadingRefs}
          >
            <AlertTriangle className="h-4 w-4" />
            {submitting
              ? "Memproses Override..."
              : totalPreempt > 0
                ? `Terbitkan & Batalkan ${totalPreempt} Jadwal`
                : "Terbitkan Override (QR Aktif)"}
          </Button>
        </>
      }
    >
      <form
        id="emg-override-form"
        onSubmit={handleSubmit}
        className="space-y-4"
      >
        <div className="flex items-start gap-2.5 rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-foreground">
          <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0 text-status-overdue" />
          <p>
            <strong>Mode Break-Glass:</strong> Booking langsung berstatus{" "}
            <span className="font-mono font-semibold">APPROVED</span> dengan{" "}
            <strong>Gate Pass QR aktif</strong>. Unit yang sedang{" "}
            <span className="font-mono">CHECKED_OUT</span> di jalan, di bengkel,
            atau supir yang cuti/sakit/izin tidak dapat diambil alih.
          </p>
        </div>

        {errorMsg && (
          <div className="flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{errorMsg}</span>
          </div>
        )}

        <div className="space-y-1.5">
          <Label htmlFor="emg-requester">
            Atas Perintah / Pejabat Pemohon
          </Label>
          <Select
            id="emg-requester"
            value={requesterId}
            onChange={(e) => setRequesterId(e.target.value)}
            disabled={loadingRefs}
          >
            <option value={persona.id}>Diri Sendiri ({persona.name})</option>
            {employees
              .filter((e) => e.id !== persona.id)
              .map((e) => (
                <option key={e.id} value={e.id}>
                  {e.full_name} — {e.department || e.job_title || e.role} (
                  {e.employee_id})
                </option>
              ))}
          </Select>
        </div>

        <div className="space-y-1.5">
          <Label>Periode Penugasan (Tanggal &amp; Jam)</Label>
          <DateTimeRangePicker
            startValue={startTime}
            endValue={endTime}
            onChange={(s, e) => {
              setStartTime(s);
              setEndTime(e);
            }}
            startLabel="Berangkat"
            endLabel="Estimasi Selesai"
            disablePast
            compact
          />
        </div>

        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
          <div className="space-y-1.5">
            <Label htmlFor="emg-veh">Kendaraan</Label>
            <Select
              id="emg-veh"
              value={vehicleId}
              onChange={(e) => setVehicleId(e.target.value)}
              required
            >
              <option value="">-- Pilih kendaraan --</option>
              {vehicles.map((v) => {
                const st = vehicleStatuses.get(v.id);
                return (
                  <option key={v.id} value={v.id} disabled={st?.disabled}>
                    {v.plate_number} — {v.model} ({st?.note || v.status})
                  </option>
                );
              })}
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="emg-driver-mode">Mode Pengemudi</Label>
            <Select
              id="emg-driver-mode"
              value={driverMode}
              onChange={(e) => setDriverMode(e.target.value as DriverMode)}
            >
              <option value="INTERNAL_DRIVER">
                INTERNAL_DRIVER — Supir Kantor
              </option>
              <option value="SELF">SELF — Lepas Kunci</option>
              <option value="VENDOR_DRIVER">VENDOR_DRIVER — Supir Vendor</option>
            </Select>
          </div>
        </div>

        {driverMode === "INTERNAL_DRIVER" && (
          <div className="space-y-2 rounded-lg border border-border bg-muted/40 p-3">
            <Label>Tetapkan Supir Internal</Label>
            <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
              {driverCards.map(({ driver, disabled, state, badge, note }) => {
                const selected = internalDriverId === driver.driver_id;
                return (
                  <button
                    key={driver.driver_id}
                    type="button"
                    disabled={disabled}
                    onClick={() => setInternalDriverId(driver.driver_id)}
                    className={cn(
                      "flex items-center justify-between gap-2 rounded-lg border px-2.5 py-2 text-left text-xs transition-colors",
                      disabled
                        ? "cursor-not-allowed border-border bg-muted/60 opacity-55"
                        : selected
                          ? "border-primary bg-accent ring-1 ring-primary"
                          : "border-border bg-card hover:bg-muted/60"
                    )}
                  >
                    <div className="flex min-w-0 items-center gap-2">
                      <span
                        className={cn(
                          "flex h-6 w-6 shrink-0 items-center justify-center rounded-full",
                          state === "AVAILABLE"
                            ? "bg-status-available-soft text-status-available"
                            : state === "PREEMPT"
                              ? "bg-status-due-soon-soft text-status-due-soon"
                              : "bg-status-overdue-soft text-status-overdue"
                        )}
                      >
                        {disabled ? (
                          <Ban className="h-3 w-3" />
                        ) : (
                          <UserRound className="h-3 w-3" />
                        )}
                      </span>
                      <div className="min-w-0">
                        <p className="truncate font-semibold text-foreground">
                          {driver.full_name}
                        </p>
                        <p className="truncate text-[10px] text-muted-foreground">
                          {note}
                        </p>
                      </div>
                    </div>
                    <span
                      className={cn(
                        "shrink-0 rounded-full px-1.5 py-0.5 text-[9px] font-semibold",
                        state === "AVAILABLE"
                          ? "bg-status-available-soft text-status-available"
                          : state === "PREEMPT"
                            ? "bg-status-due-soon-soft text-status-due-soon"
                            : "bg-status-overdue-soft text-status-overdue"
                      )}
                    >
                      {state === "AVAILABLE" && badge.includes("Libur") && (
                        <Clock className="mr-0.5 inline h-2.5 w-2.5" />
                      )}
                      {badge}
                    </span>
                  </button>
                );
              })}
            </div>
          </div>
        )}

        <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
          <div className="space-y-1.5 sm:col-span-2">
            <Label htmlFor="emg-dest">Destinasi / Lokasi Tujuan</Label>
            <Input
              id="emg-dest"
              placeholder="Contoh: Bandara Halim / Kunjungan Darurat Direksi"
              value={destination}
              onChange={(e) => setDestination(e.target.value)}
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="emg-pax">Penumpang</Label>
            <Input
              id="emg-pax"
              type="number"
              min={1}
              max={20}
              value={passengerCount}
              onChange={(e) => setPassengerCount(Number(e.target.value))}
              required
            />
          </div>
        </div>

        <label className="flex cursor-pointer items-start gap-2.5 rounded-lg border border-status-due-soon/40 bg-status-due-soon-soft/60 p-3 text-xs text-foreground">
          <input
            type="checkbox"
            className="mt-0.5 h-4 w-4 rounded border-input accent-primary"
            checked={cancelAllInRange}
            onChange={(e) => setCancelAllInRange(e.target.checked)}
          />
          <span>
            <strong>Kosongkan Pool (Agenda VIP / Darurat):</strong> Batalkan{" "}
            <strong>SEMUA</strong> booking belum check-out &amp; penugasan supir
            terjadwal di seluruh armada pada rentang waktu ini.
          </span>
        </label>

        {/* Live Preemption Preview */}
        {totalPreempt > 0 ? (
          <div className="space-y-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs">
            <p className="flex items-center gap-1.5 font-semibold text-status-overdue">
              <AlertTriangle className="h-4 w-4 shrink-0" />
              {totalPreempt} jadwal berikut akan DIBATALKAN OTOMATIS:
            </p>
            <div className="max-h-40 space-y-1.5 overflow-y-auto pr-1">
              {previewBookings.map((b) => (
                <div
                  key={b.id}
                  className="rounded border border-status-overdue/20 bg-card px-2.5 py-1.5 text-[11px]"
                >
                  <p className="font-semibold text-foreground">
                    {b.booking_code} · {vehMap.get(b.vehicle_id)?.plate_number ?? "-"}{" "}
                    <span className="font-mono text-[10px] text-status-overdue">
                      [{b.status} &rarr; CANCELLED]
                    </span>
                  </p>
                  <p className="text-muted-foreground tabular-nums">
                    {empMap.get(b.requester_id) ?? b.requester_id.slice(0, 8)} —{" "}
                    {b.destination} ({formatDateTimeID(b.start_time)})
                  </p>
                </div>
              ))}
              {previewAssignments.map((a) => (
                <div
                  key={a.id}
                  className="rounded border border-status-overdue/20 bg-card px-2.5 py-1.5 text-[11px]"
                >
                  <p className="font-semibold text-foreground">
                    {a.assignment_code} · Supir: {a.driver_name}{" "}
                    <span className="font-mono text-[10px] text-status-overdue">
                      [SCHEDULED &rarr; CANCELLED]
                    </span>
                  </p>
                  <p className="text-muted-foreground tabular-nums">
                    {a.requester_name} ({a.vehicle_note}) — {a.destination} (
                    {formatDateTimeID(a.start_time)})
                  </p>
                </div>
              ))}
            </div>
          </div>
        ) : (
          <div className="flex items-center gap-2 rounded-lg border border-status-available/30 bg-status-available-soft px-3 py-2 text-xs text-status-available">
            <CheckCircle2 className="h-4 w-4 shrink-0" />
            <span>
              Tidak ada booking atau penugasan supir bentrok yang perlu dibatalkan pada rentang ini.
            </span>
          </div>
        )}

        <div className="space-y-1.5">
          <Label htmlFor="emg-override-reason">
            Alasan Perintah Atasan / Override (Wajib)
          </Label>
          <Textarea
            id="emg-override-reason"
            placeholder="Contoh: Perintah langsung Direktur Riza untuk kunjungan darurat pabrik..."
            value={overrideReason}
            onChange={(e) => setOverrideReason(e.target.value)}
            required
          />
        </div>
      </form>
    </DrawerModal>
  );
}
