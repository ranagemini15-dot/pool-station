"use client";

import * as React from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import {
  AlertCircle,
  Ban,
  CalendarDays,
  CalendarPlus,
  Camera,
  Car,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Clock,
  GanttChart,
  Gavel,
  History,
  Lock,
  Phone,
  Play,
  RefreshCw,
  UserCheck,
  UserRound,
  Users,
  XCircle,
  Zap,
} from "lucide-react";
import {
  ApiClientError,
  createDriverAssignment,
  getAvailableDrivers,
  getBookings,
  getDriverAppeals,
  getDriverAssignments,
  getDriverJobHistory,
  getDriverSchedules,
  getDrivers,
  getDriversFatigueSummary,
  getEmployees,
  getVehicles,
  rescheduleBooking,
  rescheduleDriverAssignment,
  updateDriverAssignmentStatus,
} from "@/lib/api";
import { formatSlotRangeLabel } from "@/lib/board-timeline";
import type {
  AvailableDriver,
  Booking,
  DriverAppealItem,
  DriverAssignment,
  DriverFatigueItem,
  DriverJobHistoryItem,
  DriverJobHistorySummary,
  DriverScheduleView,
  Employee,
  Vehicle,
} from "@/lib/types";
import {
  formatDateTimeID,
  formatNumberID,
  toLocalDateTimeInputValue,
  toRFC3339WithOffset,
} from "@/lib/utils";
import { Button, buttonVariants } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DateTimeRangePicker } from "@/components/ui/DateTimeRangePicker";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { BookingCreateDialog } from "@/components/domain/BookingCreateDialog";
import { DriverAppealsTab } from "@/components/domain/DriverAppealsTab";
import { DriverAvailabilityPill } from "@/components/domain/DriverAvailabilityPill";
import { DriverJobHistoryTab } from "@/components/domain/DriverJobHistoryTab";
import {
  type DriverCalendarItem,
  DriverInteractiveCalendar,
} from "@/components/domain/DriverInteractiveCalendar";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { TripFlightDossierDrawer } from "@/components/domain/TripFlightDossierDrawer";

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

function isBeforeToday(d: Date): boolean {
  const now = new Date();
  const todayStart = new Date(
    now.getFullYear(),
    now.getMonth(),
    now.getDate(),
    0,
    0,
    0,
    0
  );
  return d.getTime() < todayStart.getTime();
}

function defaultRange(daysOffset: number, startH: number, endH: number) {
  const start = new Date();
  start.setDate(start.getDate() + daysOffset);
  start.setHours(startH, 0, 0, 0);
  const end = new Date(start);
  end.setHours(endH, 0, 0, 0);
  return {
    start: toLocalDateTimeInputValue(start),
    end: toLocalDateTimeInputValue(end),
  };
}

async function fetchAllSchedules(): Promise<DriverScheduleView[]> {
  const fromDate = new Date();
  fromDate.setDate(fromDate.getDate() - 30);
  fromDate.setHours(0, 0, 0, 0);
  const toDate = new Date();
  toDate.setDate(toDate.getDate() + 60);
  toDate.setHours(23, 59, 59, 999);

  const all: DriverScheduleView[] = [];
  let page = 1;
  const limit = 100;
  for (let i = 0; i < 5; i++) {
    const res = await getDriverSchedules({
      from: fromDate.toISOString(),
      to: toDate.toISOString(),
      page,
      limit,
    });
    const batch = res.items ?? [];
    all.push(...batch);
    const total = res.meta?.total ?? all.length;
    if (batch.length < limit || all.length >= total) break;
    page++;
  }
  return all;
}

type UnifiedAgendaItem = DriverCalendarItem;

function DriverScheduleContent() {
  const { role, isDriverOnly, authUser } = useRole();
  const searchParams = useSearchParams();
  const canAssignDriver =
    !isDriverOnly && (role === "SUPER_ADMIN" || role === "ADMIN_GA");
  const initialTabParam = searchParams.get("tab");
  const initialTab:
    | "timeline"
    | "calendar"
    | "agenda"
    | "history"
    | "appeals"
    | "hris" =
    (initialTabParam === "appeals" && !isDriverOnly) ||
    initialTabParam === "history" ||
    initialTabParam === "calendar" ||
    initialTabParam === "agenda" ||
    initialTabParam === "hris"
      ? initialTabParam
      : "timeline";

  const [drivers, setDrivers] = React.useState<AvailableDriver[]>([]);
  const [assignments, setAssignments] = React.useState<DriverAssignment[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [schedules, setSchedules] = React.useState<DriverScheduleView[]>([]);
  const [appeals, setAppeals] = React.useState<DriverAppealItem[]>([]);
  const [pendingAppealsCount, setPendingAppealsCount] = React.useState(0);
  const [historyItems, setHistoryItems] = React.useState<
    DriverJobHistoryItem[]
  >([]);
  const [historySummary, setHistorySummary] =
    React.useState<DriverJobHistorySummary>({
      total_completed: 0,
      total_cancelled: 0,
      pool_trips: 0,
      non_pool_trips: 0,
      total_distance_km: 0,
      total_duration_minutes: 0,
    });
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [infoMsg, setInfoMsg] = React.useState<string | null>(null);

  // Selected Traveloka/Agoda Range (drives KPI cards + visual roster grid!)
  const [rangeStart, setRangeStart] = React.useState(
    () => defaultRange(1, 8, 17).start
  );
  const [rangeEnd, setRangeEnd] = React.useState(
    () => defaultRange(1, 8, 17).end
  );
  const [checkingAvail, setCheckingAvail] = React.useState(false);
  const [availableDrivers, setAvailableDrivers] = React.useState<
    AvailableDriver[]
  >([]);

  // Bottom tabs
  const [activeTab, setActiveTab] = React.useState<
    "timeline" | "calendar" | "agenda" | "history" | "appeals" | "hris"
  >(initialTab);
  const [driverFilter, setDriverFilter] = React.useState("");
  const [typeFilter, setTypeFilter] = React.useState("");
  const [page, setPage] = React.useState(1);
  const [pageSize, setPageSize] = React.useState(25);
  const [savingReschedule, setSavingReschedule] = React.useState(false);
  const [detailItem, setDetailItem] = React.useState<UnifiedAgendaItem | null>(
    null
  );
  const [fatigueMap, setFatigueMap] = React.useState<
    Map<string, DriverFatigueItem>
  >(() => new Map());
  const [dossierTarget, setDossierTarget] = React.useState<{
    kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
    id: string;
  } | null>(null);
  const [bookingDialogOpen, setBookingDialogOpen] = React.useState(false);
  const [bookingDialogDefaults, setBookingDialogDefaults] = React.useState<{
    driverId?: string;
    start?: string;
    end?: string;
  } | null>(null);

  // Drawer: Tugaskan Supir Saja (Non-Pool / Mobil Pribadi)
  const [assignOpen, setAssignOpen] = React.useState(false);
  const [asgStart, setAsgStart] = React.useState("");
  const [asgEnd, setAsgEnd] = React.useState("");
  const [asgDriverId, setAsgDriverId] = React.useState("");
  const [asgRequesterId, setAsgRequesterId] = React.useState("");
  const [asgVehicleNote, setAsgVehicleNote] = React.useState("");
  const [asgDest, setAsgDest] = React.useState("");
  const [asgNotes, setAsgNotes] = React.useState("");
  const [asgAvailDrivers, setAsgAvailDrivers] = React.useState<AvailableDriver[]>([]);
  const [asgLoadingDrivers, setAsgLoadingDrivers] = React.useState(false);
  const [asgSubmitting, setAsgSubmitting] = React.useState(false);
  const [asgError, setAsgError] = React.useState<string | null>(null);

  const [cancelTarget, setCancelTarget] = React.useState<DriverAssignment | null>(
    null
  );
  const [cancelReason, setCancelReason] = React.useState("");
  const [acting, setActing] = React.useState(false);

  const loadData = React.useCallback(async (silent = false) => {
    if (!silent) {
      setLoading(true);
      setErrorMsg(null);
    }
    try {
      const [
        drvList,
        asgRes,
        bkgRes,
        empRes,
        vehRes,
        schedItems,
        appealRes,
        historyRes,
        fatigueRes,
      ] = await Promise.all([
        getDrivers().catch(() => [] as AvailableDriver[]),
        getDriverAssignments({ limit: 200 }).catch(() => ({
          items: [] as DriverAssignment[],
        })),
        getBookings({ limit: 200 }).catch(() => ({ items: [] as Booking[] })),
        isDriverOnly
          ? Promise.resolve({ items: [] as Employee[] })
          : getEmployees({ status: "ACTIVE", limit: 100 }).catch(() => ({
              items: [] as Employee[],
            })),
        getVehicles({ limit: 100 }).catch(() => ({ items: [] as Vehicle[] })),
        fetchAllSchedules(),
        isDriverOnly
          ? Promise.resolve({
              pending_count: 0,
              total: 0,
              items: [] as DriverAppealItem[],
            })
          : getDriverAppeals("ALL").catch(() => ({
              pending_count: 0,
              total: 0,
              items: [] as DriverAppealItem[],
            })),
        getDriverJobHistory({ status: "ALL", limit: 100 }).catch(() => ({
          summary: {
            total_completed: 0,
            total_cancelled: 0,
            pool_trips: 0,
            non_pool_trips: 0,
            total_distance_km: 0,
            total_duration_minutes: 0,
          },
          items: [] as DriverJobHistoryItem[],
        })),
        getDriversFatigueSummary().catch(() => ({
          server_now: "",
          items: [] as DriverFatigueItem[],
        })),
      ]);

      const nextFatigueMap = new Map<string, DriverFatigueItem>();
      for (const fi of fatigueRes.items ?? []) {
        nextFatigueMap.set(fi.driver_id, fi);
      }
      setFatigueMap(nextFatigueMap);

      if (isDriverOnly && authUser?.id) {
        const myDrivers = drvList.filter((d) => d.user_id === authUser.id);
        const myDriverIds = new Set(myDrivers.map((d) => d.driver_id));
        const myAssignments = asgRes.items.filter(
          (a) => a.driver_user_id === authUser.id || myDriverIds.has(a.driver_id)
        );
        const myBookings = bkgRes.items.filter(
          (b) =>
            b.requester_id === authUser.id ||
            (b.internal_driver_id != null &&
              myDriverIds.has(b.internal_driver_id))
        );
        const mySchedules = schedItems.filter((s) =>
          myDriverIds.has(s.driver_id)
        );
        const myHistory = historyRes.items.filter((it) =>
          myDriverIds.has(it.driver_id)
        );
        const mySummary: DriverJobHistorySummary = {
          total_completed: 0,
          total_cancelled: 0,
          pool_trips: 0,
          non_pool_trips: 0,
          total_distance_km: 0,
          total_duration_minutes: 0,
        };
        for (const it of myHistory) {
          if (it.status === "COMPLETED" || it.status === "CHECKED_IN") {
            mySummary.total_completed++;
            if (it.task_kind === "POOL_BOOKING") mySummary.pool_trips++;
            else mySummary.non_pool_trips++;
            if (it.distance_km != null)
              mySummary.total_distance_km += it.distance_km;
            if (it.duration_minutes != null)
              mySummary.total_duration_minutes += it.duration_minutes;
          } else {
            mySummary.total_cancelled++;
          }
        }
        setDrivers(myDrivers);
        setAssignments(myAssignments);
        setBookings(myBookings);
        setEmployees([]);
        setVehicles(vehRes.items);
        setSchedules(mySchedules);
        setAppeals([]);
        setPendingAppealsCount(0);
        setHistoryItems(myHistory);
        setHistorySummary(mySummary);
      } else {
        setDrivers(drvList);
        setAssignments(asgRes.items);
        setBookings(bkgRes.items);
        setEmployees(empRes.items);
        setVehicles(vehRes.items);
        setSchedules(schedItems);
        setAppeals(appealRes.items);
        setPendingAppealsCount(appealRes.pending_count ?? 0);
        setHistoryItems(historyRes.items);
        setHistorySummary(historyRes.summary);
      }
    } catch (err) {
      if (!silent) {
        setErrorMsg(
          err instanceof ApiClientError
            ? err.message
            : "Gagal memuat dashboard jadwal supir."
        );
      }
    } finally {
      if (!silent) setLoading(false);
    }
  }, [isDriverOnly, authUser?.id]);

  React.useEffect(() => {
    loadData(false);
    const onRefresh = (ev: Event) => {
      const detail = (ev as CustomEvent<{ silent?: boolean }>).detail;
      void loadData(Boolean(detail?.silent));
    };
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () =>
      window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [loadData]);

  // Auto-check availability for the selected dashboard range
  React.useEffect(() => {
    if (isDriverOnly) return;
    if (!rangeStart || !rangeEnd) return;
    if (new Date(rangeEnd) <= new Date(rangeStart)) return;
    setCheckingAvail(true);
    getAvailableDrivers(
      toRFC3339WithOffset(rangeStart),
      toRFC3339WithOffset(rangeEnd)
    )
      .then((list) => setAvailableDrivers(list))
      .catch(() => setAvailableDrivers([]))
      .finally(() => setCheckingAvail(false));
  }, [isDriverOnly, rangeStart, rangeEnd, assignments, bookings]);

  // Auto-fetch available drivers inside the assignment drawer
  React.useEffect(() => {
    if (!assignOpen || !asgStart || !asgEnd) return;
    if (new Date(asgEnd) <= new Date(asgStart)) {
      setAsgAvailDrivers([]);
      return;
    }
    setAsgLoadingDrivers(true);
    getAvailableDrivers(
      toRFC3339WithOffset(asgStart),
      toRFC3339WithOffset(asgEnd)
    )
      .then((list) => {
        setAsgAvailDrivers(list);
        setAsgDriverId((prev) =>
          prev && list.some((d) => d.driver_id === prev)
            ? prev
            : list[0]?.driver_id || ""
        );
      })
      .catch(() => setAsgAvailDrivers([]))
      .finally(() => setAsgLoadingDrivers(false));
  }, [assignOpen, asgStart, asgEnd]);

  React.useEffect(() => {
    setPage(1);
  }, [driverFilter, typeFilter, pageSize]);

  const driverNameMap = React.useMemo(
    () => new Map(drivers.map((d) => [d.driver_id, d.full_name])),
    [drivers]
  );
  const employeeMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e.full_name])),
    [employees]
  );
  const vehicleMap = React.useMemo(
    () => new Map(vehicles.map((v) => [v.id, v])),
    [vehicles]
  );
  const availableMap = React.useMemo(
    () => new Map(availableDrivers.map((d) => [d.driver_id, d])),
    [availableDrivers]
  );

  // Compute live per-driver status for the selected range
  const driverCards = React.useMemo(() => {
    const startMs = new Date(rangeStart).getTime();
    const endMs = new Date(rangeEnd).getTime();
    const overlaps = (sISO: string, eISO: string) => {
      const s = new Date(sISO).getTime();
      const e = new Date(eISO).getTime();
      return s < endMs && e > startMs;
    };

    return drivers.map((drv) => {
      const availInfo = availableMap.get(drv.driver_id);

      const blockingAbsence = schedules.find(
        (s) =>
          s.driver_id === drv.driver_id &&
          isBlockingAbsence(s) &&
          overlaps(s.start_time, s.end_time)
      );

      const conflictAssignment = assignments.find(
        (a) =>
          a.driver_id === drv.driver_id &&
          (a.status === "SCHEDULED" || a.status === "IN_PROGRESS") &&
          overlaps(a.start_time, a.end_time)
      );

      const conflictBooking = bookings.find(
        (b) =>
          b.driver_mode === "INTERNAL_DRIVER" &&
          b.internal_driver_id === drv.driver_id &&
          (b.status === "APPROVED" || b.status === "CHECKED_OUT") &&
          overlaps(b.start_time, b.end_time)
      );

      const holidayRow = schedules.find(
        (s) =>
          s.driver_id === drv.driver_id &&
          s.schedule_type === "OFF" &&
          !ALPA_REGEX.test(s.notes || "") &&
          overlaps(s.start_time, s.end_time)
      );

      if (blockingAbsence) {
        return {
          driver: drv,
          state: "ABSENT" as const,
          badge:
            blockingAbsence.schedule_type === "LEAVE"
              ? "Cuti"
              : blockingAbsence.schedule_type === "SICK"
                ? "Sakit"
                : blockingAbsence.schedule_type === "PERMIT"
                  ? "Izin"
                  : "Alpa",
          detail:
            blockingAbsence.notes ||
            `${formatDateTimeID(blockingAbsence.start_time)} – ${formatDateTimeID(blockingAbsence.end_time)}`,
          holidayNote: undefined,
        };
      }

      if (conflictAssignment) {
        return {
          driver: drv,
          state: "BUSY" as const,
          badge: "Bertugas (Non-Pool)",
          detail: `${conflictAssignment.requester_name} · ${conflictAssignment.destination} (${conflictAssignment.vehicle_note})`,
          holidayNote: undefined,
        };
      }

      if (conflictBooking) {
        const v = vehicleMap.get(conflictBooking.vehicle_id);
        return {
          driver: drv,
          state: "BUSY" as const,
          badge: "Bertugas (Pool)",
          detail: `${v?.plate_number ?? "Mobil Pool"} · ${conflictBooking.destination}`,
          holidayNote: undefined,
        };
      }

      const isHoliday = Boolean(availInfo?.is_holiday_overtime || holidayRow);
      const hNote =
        availInfo?.holiday_note ||
        holidayRow?.notes?.split("\n")[0]?.trim() ||
        undefined;

      return {
        driver: drv,
        state: "AVAILABLE" as const,
        badge: isHoliday ? "Tersedia · Libur/Lembur" : "Tersedia",
        detail: isHoliday
          ? hNote || "Akhir pekan / hari libur (bisa lembur dinas)"
          : "Siap ditugaskan (24 jam / lintas hari)",
        holidayNote: hNote,
      };
    });
  }, [
    drivers,
    availableMap,
    schedules,
    assignments,
    bookings,
    vehicleMap,
    rangeStart,
    rangeEnd,
  ]);

  const kpis = React.useMemo(() => {
    const avail = driverCards.filter((c) => c.state === "AVAILABLE").length;
    const busy = driverCards.filter((c) => c.state === "BUSY").length;
    const absent = driverCards.filter((c) => c.state === "ABSENT").length;
    return { total: drivers.length, avail, busy, absent };
  }, [drivers.length, driverCards]);

  const openAssignDrawer = (
    preselectedDriverId?: string,
    useDashboardRange = false,
    customRange?: { startLocal: string; endLocal: string }
  ) => {
    const fallback = defaultRange(1, 21, 18);
    const sVal =
      customRange?.startLocal ||
      (useDashboardRange ? rangeStart : fallback.start);
    const eVal =
      customRange?.endLocal ||
      (useDashboardRange
        ? rangeEnd
        : (() => {
            const d = new Date(fallback.start);
            d.setDate(d.getDate() + 2);
            d.setHours(18, 0, 0, 0);
            return toLocalDateTimeInputValue(d);
          })());
    setAsgStart(sVal);
    setAsgEnd(eVal);
    setAsgDriverId(preselectedDriverId || "");
    setAsgRequesterId(employees[0]?.id || "");
    setAsgVehicleNote("Mobil Pribadi Direksi");
    setAsgDest("");
    setAsgNotes("");
    setAsgError(null);
    setAssignOpen(true);
  };

  // Unified Agenda
  const agendaItems = React.useMemo<UnifiedAgendaItem[]>(() => {
    const out: UnifiedAgendaItem[] = [];
    for (const a of assignments) {
      if (driverFilter && a.driver_id !== driverFilter) continue;
      out.push({
        kind: "assignment",
        id: a.id,
        driverId: a.driver_id,
        driverName: a.driver_name,
        requesterName: a.requester_name,
        vehicleLabel: a.vehicle_note,
        destination: a.destination,
        startTime: a.start_time,
        endTime: a.end_time,
        status: a.status,
        raw: a,
      });
    }
    for (const b of bookings) {
      if (
        b.driver_mode !== "INTERNAL_DRIVER" ||
        !b.internal_driver_id ||
        b.status === "CANCELLED" ||
        b.status === "REJECTED"
      ) {
        continue;
      }
      if (driverFilter && b.internal_driver_id !== driverFilter) continue;
      const v = vehicleMap.get(b.vehicle_id);
      out.push({
        kind: "booking",
        id: b.id,
        driverId: b.internal_driver_id,
        driverName:
          driverNameMap.get(b.internal_driver_id) ||
          b.internal_driver_id.slice(0, 8),
        requesterName:
          employeeMap.get(b.requester_id) || b.requester_id.slice(0, 8),
        vehicleLabel: v ? `${v.plate_number} — ${v.model}` : "Mobil Pool",
        destination: b.destination,
        startTime: b.start_time,
        endTime: b.end_time,
        status: b.status,
        raw: b,
      });
    }
    out.sort(
      (a, b) =>
        new Date(b.startTime).getTime() - new Date(a.startTime).getTime()
    );
    return out;
  }, [assignments, bookings, driverFilter, driverNameMap, employeeMap, vehicleMap]);

  const filteredSchedules = React.useMemo(() => {
    return schedules.filter((s) => {
      if (driverFilter && s.driver_id !== driverFilter) return false;
      if (typeFilter && s.schedule_type !== typeFilter) return false;
      return true;
    });
  }, [schedules, driverFilter, typeFilter]);

  const totalPages = Math.max(1, Math.ceil(filteredSchedules.length / pageSize));
  const safePage = Math.min(page, totalPages);
  const paged = React.useMemo(() => {
    const start = (safePage - 1) * pageSize;
    return filteredSchedules.slice(start, start + pageSize);
  }, [filteredSchedules, safePage, pageSize]);

  const handleCreateAssignment = async (e: React.FormEvent) => {
    e.preventDefault();
    setAsgError(null);
    if (!asgDriverId) {
      setAsgError("Pilih supir internal yang tersedia pada rentang waktu ini.");
      return;
    }
    if (!asgRequesterId) {
      setAsgError("Pilih pejabat/karyawan yang didampingi.");
      return;
    }
    if (!asgDest.trim()) {
      setAsgError("Tujuan perjalanan dinas wajib diisi.");
      return;
    }
    if (isBeforeToday(new Date(asgStart))) {
      setAsgError(
        "Tanggal yang sudah lewat tidak dapat ditambahkan penugasan baru."
      );
      return;
    }
    if (new Date(asgEnd) <= new Date(asgStart)) {
      setAsgError("Waktu selesai harus lebih besar dari waktu mulai.");
      return;
    }

    setAsgSubmitting(true);
    try {
      const created = await createDriverAssignment({
        driver_id: asgDriverId,
        requester_id: asgRequesterId,
        assignment_type: "DRIVER_ONLY",
        vehicle_note: asgVehicleNote.trim() || "Kendaraan Pribadi / Non-Pool",
        destination: asgDest.trim(),
        start_time: toRFC3339WithOffset(asgStart),
        end_time: toRFC3339WithOffset(asgEnd),
        notes: asgNotes.trim() || undefined,
      });
      setAssignOpen(false);
      setInfoMsg(
        `Penugasan supir ${created.assignment_code} untuk ${created.driver_name} (${created.requester_name}) berhasil dijadwalkan.`
      );
      await loadData();
    } catch (err) {
      setAsgError(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal membuat penugasan supir terpisah."
      );
    } finally {
      setAsgSubmitting(false);
    }
  };

  const filteredDrivers = React.useMemo(() => {
    if (!driverFilter) return drivers;
    return drivers.filter((d) => d.driver_id === driverFilter);
  }, [drivers, driverFilter]);

  const handleRescheduleAssignment = React.useCallback(
    async (
      assignment: DriverAssignment,
      nextStart: Date,
      nextEnd: Date,
      nextDriverId?: string
    ) => {
      const origStart = new Date(assignment.start_time);
      if (
        (!isBeforeToday(origStart) && isBeforeToday(nextStart)) ||
        isBeforeToday(nextEnd)
      ) {
        setErrorMsg(
          "Tidak dapat menjadwal ulang penugasan ke tanggal yang sudah lewat."
        );
        return;
      }
      setSavingReschedule(true);
      setErrorMsg(null);
      setInfoMsg(null);
      try {
        await rescheduleDriverAssignment(assignment.id, {
          start_time: nextStart.toISOString(),
          end_time: nextEnd.toISOString(),
          driver_id: nextDriverId,
        });
        setInfoMsg(
          `Penugasan ${assignment.assignment_code} diperbarui ke ${formatSlotRangeLabel(
            nextStart,
            nextEnd
          )}.`
        );
        await loadData();
      } catch (err) {
        setErrorMsg(
          err instanceof ApiClientError
            ? `[${err.code}] ${err.message}`
            : "Gagal menjadwal ulang penugasan supir. Pastikan tidak bentrok jadwal."
        );
      } finally {
        setSavingReschedule(false);
      }
    },
    [loadData]
  );

  const handleRescheduleBooking = React.useCallback(
    async (booking: Booking, nextStart: Date, nextEnd: Date) => {
      const origStart = new Date(booking.start_time);
      if (
        (!isBeforeToday(origStart) && isBeforeToday(nextStart)) ||
        isBeforeToday(nextEnd)
      ) {
        setErrorMsg(
          "Tidak dapat menjadwal ulang booking pool ke tanggal yang sudah lewat."
        );
        return;
      }
      setSavingReschedule(true);
      setErrorMsg(null);
      setInfoMsg(null);
      try {
        await rescheduleBooking(booking.id, {
          start_time: nextStart.toISOString(),
          end_time: nextEnd.toISOString(),
        });
        setInfoMsg(
          `Booking pool ${booking.booking_code} diperbarui ke ${formatSlotRangeLabel(
            nextStart,
            nextEnd
          )}.`
        );
        await loadData();
      } catch (err) {
        setErrorMsg(
          err instanceof ApiClientError
            ? `[${err.code}] ${err.message}`
            : "Gagal menjadwal ulang booking pool. Pastikan tidak bentrok jadwal."
        );
      } finally {
        setSavingReschedule(false);
      }
    },
    [loadData]
  );

  const handleQuickStatus = async (
    item: DriverAssignment,
    next: "IN_PROGRESS" | "COMPLETED"
  ) => {
    setActing(true);
    setErrorMsg(null);
    setInfoMsg(null);
    try {
      await updateDriverAssignmentStatus(item.id, next);
      setInfoMsg(
        `Status penugasan ${item.assignment_code} diperbarui menjadi ${next}.`
      );
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal memperbarui status penugasan."
      );
    } finally {
      setActing(false);
    }
  };

  const handleCancelAssignment = async () => {
    if (!cancelTarget || !cancelReason.trim()) return;
    setActing(true);
    setErrorMsg(null);
    setInfoMsg(null);
    try {
      await updateDriverAssignmentStatus(
        cancelTarget.id,
        "CANCELLED",
        cancelReason.trim()
      );
      setInfoMsg(`Penugasan ${cancelTarget.assignment_code} dibatalkan.`);
      setCancelTarget(null);
      setCancelReason("");
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal membatalkan penugasan."
      );
    } finally {
      setActing(false);
    }
  };

  const personalKpis = React.useMemo(() => {
    const activeCount = agendaItems.filter(
      (it) =>
        it.status === "APPROVED" ||
        it.status === "CHECKED_OUT" ||
        it.status === "SCHEDULED" ||
        it.status === "IN_PROGRESS"
    ).length;
    const pendingAckCount = agendaItems.filter(
      (it) =>
        (it.status === "APPROVED" || it.status === "SCHEDULED") &&
        it.raw.driver_ack_status === "PENDING"
    ).length;
    return {
      activeCount,
      pendingAckCount,
      completedCount: historySummary.total_completed,
      distanceKm: historySummary.total_distance_km,
    };
  }, [agendaItems, historySummary]);

  const startIdx =
    filteredSchedules.length === 0 ? 0 : (safePage - 1) * pageSize + 1;
  const endIdx = Math.min(safePage * pageSize, filteredSchedules.length);

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <div className="flex flex-wrap items-center gap-2">
            <h1 className="font-heading text-xl font-semibold text-foreground">
              {isDriverOnly
                ? "Jadwal & Penugasan Saya"
                : "Dashboard Jadwal & Penugasan Supir"}
            </h1>
            {isDriverOnly && (
              <span className="inline-flex items-center gap-1 rounded-full border border-status-available/35 bg-status-available-soft px-2.5 py-0.5 text-[11px] font-semibold text-status-available">
                <Lock className="h-3 w-3" />
                Mode Supir Pribadi · Hanya Data Anda
              </span>
            )}
          </div>
          <p className="text-sm text-muted-foreground">
            {isDriverOnly
              ? "Lihat jadwal penugasan, riwayat perjalanan selesai, dan jadwal HRIS milik Anda sendiri."
              : "Pantau ketersediaan 24 jam lintas hari dan tugaskan supir (mobil pool maupun mobil pribadi Direksi)."}
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <Button
            variant="outline"
            size="sm"
            onClick={() => void loadData()}
            disabled={loading}
          >
            <RefreshCw
              className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
            />
            Muat Ulang
          </Button>
          {canAssignDriver && (
            <Button
              variant="accent"
              size="sm"
              onClick={() => openAssignDrawer(undefined, true)}
            >
              <CalendarPlus className="h-3.5 w-3.5" />
              Tugaskan Supir Saja (Non-Pool)
            </Button>
          )}
        </div>
      </div>

      {infoMsg && (
        <div className="flex items-start gap-2 rounded-lg border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-sm text-status-available">
          <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{infoMsg}</span>
        </div>
      )}
      {errorMsg && (
        <div className="flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* 4 KPI Summary Cards */}
      {isDriverOnly ? (
        <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
          <Card className="p-4 border-l-4 border-l-primary">
            <div className="flex items-center justify-between text-xs text-muted-foreground">
              <span>Tugas Aktif &amp; Terjadwal</span>
              <CalendarDays className="h-4 w-4 text-primary" />
            </div>
            <p className="mt-1 font-heading text-2xl font-bold text-foreground tabular-nums">
              {personalKpis.activeCount}
            </p>
            <p className="text-[11px] text-muted-foreground">
              Mobil pool &amp; tugas non-pool Anda
            </p>
          </Card>

          <Card className="p-4 border-l-4 border-l-status-due-soon">
            <div className="flex items-center justify-between text-xs text-muted-foreground">
              <span>Menunggu Konfirmasi</span>
              <Clock className="h-4 w-4 text-status-due-soon" />
            </div>
            <p className="mt-1 font-heading text-2xl font-bold text-status-due-soon tabular-nums">
              {personalKpis.pendingAckCount}
            </p>
            <p className="text-[11px] text-muted-foreground">
              Konfirmasi lewat aplikasi mobile
            </p>
          </Card>

          <Card className="p-4 border-l-4 border-l-status-available">
            <div className="flex items-center justify-between text-xs text-muted-foreground">
              <span>Pekerjaan Selesai</span>
              <CheckCircle2 className="h-4 w-4 text-status-available" />
            </div>
            <p className="mt-1 font-heading text-2xl font-bold text-status-available tabular-nums">
              {formatNumberID(personalKpis.completedCount)}
            </p>
            <p className="text-[11px] text-muted-foreground">
              Riwayat penugasan Anda
            </p>
          </Card>

          <Card className="p-4 border-l-4 border-l-status-booked">
            <div className="flex items-center justify-between text-xs text-muted-foreground">
              <span>Total Jarak Tercatat</span>
              <Car className="h-4 w-4 text-status-booked" />
            </div>
            <p className="mt-1 font-heading text-2xl font-bold text-status-booked tabular-nums">
              {formatNumberID(personalKpis.distanceKm)} km
            </p>
            <p className="text-[11px] text-muted-foreground">
              Dari odometer tercatat
            </p>
          </Card>
        </div>
      ) : (
        <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
          <Card className="p-4">
            <div className="flex items-center justify-between text-xs text-muted-foreground">
              <span>Total Supir Internal</span>
              <Users className="h-4 w-4 text-primary" />
            </div>
            <p className="mt-1 font-heading text-2xl font-bold text-foreground tabular-nums">
              {kpis.total}
            </p>
            <p className="text-[11px] text-muted-foreground">
              Aktif &amp; memiliki User Scope DRIVER (Mobile)
            </p>
          </Card>

          <Card className="p-4 border-l-4 border-l-status-available">
            <div className="flex items-center justify-between text-xs text-muted-foreground">
              <span>Tersedia di Rentang Ini</span>
              <CheckCircle2 className="h-4 w-4 text-status-available" />
            </div>
            <p className="mt-1 font-heading text-2xl font-bold text-status-available tabular-nums">
              {kpis.avail}
            </p>
            <p className="text-[11px] text-muted-foreground">
              Termasuk siap lembur akhir pekan
            </p>
          </Card>

          <Card className="p-4 border-l-4 border-l-status-booked">
            <div className="flex items-center justify-between text-xs text-muted-foreground">
              <span>Sedang Bertugas / Bentrok</span>
              <Car className="h-4 w-4 text-status-booked" />
            </div>
            <p className="mt-1 font-heading text-2xl font-bold text-status-booked tabular-nums">
              {kpis.busy}
            </p>
            <p className="text-[11px] text-muted-foreground">
              Booking pool atau mobil pribadi
            </p>
          </Card>

          <Card className="p-4 border-l-4 border-l-status-overdue">
            <div className="flex items-center justify-between text-xs text-muted-foreground">
              <span>Tidak Masuk</span>
              <Ban className="h-4 w-4 text-status-overdue" />
            </div>
            <p className="mt-1 font-heading text-2xl font-bold text-status-overdue tabular-nums">
              {kpis.absent}
            </p>
            <p className="text-[11px] text-muted-foreground">
              Hanya Cuti / Sakit / Izin / Alpa
            </p>
          </Card>
        </div>
      )}

      {/* Hero Card: Traveloka/Agoda Date Picker + Visual Roster Grid (Admin/GA/Approver only) */}
      {!isDriverOnly && (
      <Card>
        <CardHeader className="pb-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <CardTitle className="text-base">
                Cek Ketersediaan &amp; Pilih Jadwal Supir
              </CardTitle>
              <p className="text-xs text-muted-foreground mt-0.5">
                Tanggal yang sudah lewat dinonaktifkan otomatis. Shift reguler &amp; libur akhir pekan tetap dapat ditugaskan sebagai lembur dinas.
              </p>
            </div>
            {checkingAvail && (
              <span className="inline-flex items-center gap-1.5 text-xs text-muted-foreground">
                <RefreshCw className="h-3.5 w-3.5 animate-spin" />
                Memeriksa...
              </span>
            )}
          </div>
        </CardHeader>
        <CardContent className="space-y-4">
          <DateTimeRangePicker
            startValue={rangeStart}
            endValue={rangeEnd}
            onChange={(s, e) => {
              setRangeStart(s);
              setRangeEnd(e);
            }}
            startLabel="Tanggal & Jam Berangkat"
            endLabel="Tanggal & Jam Selesai"
            disablePast
          />

          {loading ? (
            <div className="grid grid-cols-1 gap-3 md:grid-cols-2 xl:grid-cols-3">
              {[1, 2, 3].map((i) => (
                <div key={i} className="h-28 animate-pulse rounded-xl bg-secondary" />
              ))}
            </div>
          ) : (
            <div className="grid grid-cols-1 gap-3 md:grid-cols-2 xl:grid-cols-3">
              {driverCards.map(({ driver, state, badge, detail }) => {
                const isHoliday = badge.includes("Libur");
                const cardBorder =
                  state === "AVAILABLE"
                    ? isHoliday
                      ? "border-status-due-soon/40 bg-status-due-soon-soft/30"
                      : "border-status-available/30 bg-card"
                    : state === "BUSY"
                      ? "border-status-booked/30 bg-status-booked-soft/30"
                      : "border-status-overdue/30 bg-status-overdue-soft/30";
                const badgeCls =
                  state === "AVAILABLE"
                    ? isHoliday
                      ? "bg-status-due-soon-soft text-status-due-soon"
                      : "bg-status-available-soft text-status-available"
                    : state === "BUSY"
                      ? "bg-status-booked-soft text-status-booked"
                      : "bg-status-overdue-soft text-status-overdue";

                return (
                  <div
                    key={driver.driver_id}
                    className={`flex flex-col justify-between gap-3 rounded-xl border p-3.5 transition-shadow hover:shadow-row-hover ${cardBorder}`}
                  >
                    <div className="flex items-start justify-between gap-2">
                      <div className="flex min-w-0 items-center gap-2.5">
                        <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-secondary text-primary">
                          <UserRound className="h-4 w-4" />
                        </span>
                        <div className="min-w-0">
                          <p className="truncate text-sm font-semibold text-foreground">
                            {driver.full_name}
                          </p>
                          <p className="truncate font-mono text-[11px] text-muted-foreground tabular-nums">
                            {driver.employee_id} · SIM {driver.sim_type || "A"}
                          </p>
                        </div>
                      </div>
                      <span
                        className={`inline-flex shrink-0 items-center gap-1 rounded-full px-2 py-0.5 text-[10px] font-semibold ${badgeCls}`}
                      >
                        {state === "AVAILABLE" && isHoliday && (
                          <Clock className="h-2.5 w-2.5" />
                        )}
                        {badge}
                      </span>
                    </div>

                    <div className="space-y-1 text-xs">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2 py-0.5 text-[10px] font-semibold text-status-available">
                          <UserCheck className="h-3 w-3" />
                          Mobile Driver Aktif
                        </span>
                        {(() => {
                          const f = fatigueMap.get(driver.driver_id);
                          if (!f?.fatigue_warning) return null;
                          return (
                            <span
                              title={
                                f.fatigue_reason ||
                                "Akumulasi jam kerja tinggi atau jeda istirahat kurang dari 8 jam."
                              }
                              className="inline-flex items-center gap-1 rounded-full bg-status-overdue-soft px-2 py-0.5 text-[10px] font-semibold text-status-overdue tabular-nums"
                            >
                              <Zap className="h-3 w-3" />
                              Fatigue · {f.work_hours_24h.toFixed(1)}j/24j
                            </span>
                          );
                        })()}
                      </div>
                      <p className="line-clamp-2 text-muted-foreground">
                        {detail}
                      </p>
                      {driver.phone && (
                        <p className="inline-flex items-center gap-1 font-mono text-[11px] text-muted-foreground tabular-nums">
                          <Phone className="h-3 w-3" />
                          {driver.phone}
                        </p>
                      )}
                    </div>

                    <div className="flex items-center justify-between gap-2 border-t border-border/70 pt-2.5">
                      <button
                        type="button"
                        onClick={() => {
                          setDriverFilter(driver.driver_id);
                          setActiveTab("agenda");
                        }}
                        className="text-[11px] font-medium text-primary hover:underline"
                      >
                        Lihat Agenda
                      </button>
                      {canAssignDriver && state === "AVAILABLE" && (
                        <Button
                          size="sm"
                          variant="outline-teal"
                          className="h-7 px-2.5 text-xs"
                          onClick={() =>
                            openAssignDrawer(driver.driver_id, true)
                          }
                        >
                          <CalendarPlus className="h-3 w-3" />
                          Tugaskan Supir Ini
                        </Button>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </CardContent>
      </Card>
      )}

      {/* Interactive Calendar, Timeline, Agenda & HRIS Tabs */}
      <Card className="overflow-hidden">
        <div className="flex flex-wrap items-center justify-between gap-3 border-b border-border bg-muted/50 px-4 py-2.5">
          <div className="inline-flex flex-wrap rounded-lg border border-border bg-card p-0.5">
            <button
              type="button"
              onClick={() => setActiveTab("timeline")}
              className={`inline-flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
                activeTab === "timeline"
                  ? "bg-primary text-primary-foreground"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              <GanttChart className="h-3.5 w-3.5" />
              {isDriverOnly ? "Timeline Saya" : "Timeline Supir"}
            </button>
            <button
              type="button"
              onClick={() => setActiveTab("calendar")}
              className={`inline-flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
                activeTab === "calendar"
                  ? "bg-primary text-primary-foreground"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              <CalendarDays className="h-3.5 w-3.5" />
              Kalender Bulanan
            </button>
            <button
              type="button"
              onClick={() => setActiveTab("agenda")}
              className={`rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
                activeTab === "agenda"
                  ? "bg-primary text-primary-foreground"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              {isDriverOnly
                ? `Daftar Tugas (${agendaItems.length})`
                : `Agenda Tabel (${agendaItems.length})`}
            </button>
            <button
              type="button"
              onClick={() => setActiveTab("history")}
              className={`inline-flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
                activeTab === "history"
                  ? "bg-primary text-primary-foreground"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              <History className="h-3.5 w-3.5" />
              Riwayat Selesai ({historySummary.total_completed})
            </button>
            {!isDriverOnly && (
              <button
                type="button"
                onClick={() => setActiveTab("appeals")}
                className={`inline-flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
                  activeTab === "appeals"
                    ? "bg-primary text-primary-foreground"
                    : "text-muted-foreground hover:text-foreground"
                }`}
              >
                <Gavel className="h-3.5 w-3.5" />
                Banding Supir
                {pendingAppealsCount > 0 && (
                  <span
                    className={`rounded-full px-1.5 py-0 text-[10px] font-bold tabular-nums ${
                      activeTab === "appeals"
                        ? "bg-card text-status-maintenance"
                        : "bg-status-maintenance-soft text-status-maintenance"
                    }`}
                  >
                    {pendingAppealsCount}
                  </span>
                )}
              </button>
            )}
            <button
              type="button"
              onClick={() => setActiveTab("hris")}
              className={`rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
                activeTab === "hris"
                  ? "bg-primary text-primary-foreground"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              {isDriverOnly
                ? `Jadwal HRIS Saya (${filteredSchedules.length})`
                : `Log Jadwal HRIS (${filteredSchedules.length})`}
            </button>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            {!isDriverOnly && (
              <Select
                value={driverFilter}
                onChange={(e) => setDriverFilter(e.target.value)}
                className="h-8 w-52 text-xs"
              >
                <option value="">Semua Supir ({drivers.length})</option>
                {drivers.map((d) => (
                  <option key={d.driver_id} value={d.driver_id}>
                    {d.full_name} ({d.employee_id})
                  </option>
                ))}
              </Select>
            )}
            {activeTab === "hris" && (
              <Select
                value={typeFilter}
                onChange={(e) => setTypeFilter(e.target.value)}
                className="h-8 w-56 text-xs"
              >
                <option value="">Semua Tipe Jadwal</option>
                <option value="SHIFT">SHIFT (Info Jam Kerja)</option>
                <option value="OFF">OFF / Libur (Bisa Lembur)</option>
                <option value="LEAVE">CUTI (Memblokir)</option>
                <option value="SICK">SAKIT (Memblokir)</option>
                <option value="PERMIT">IZIN (Memblokir)</option>
              </Select>
            )}
          </div>
        </div>

        {activeTab === "timeline" || activeTab === "calendar" ? (
          <DriverInteractiveCalendar
            mode={activeTab}
            drivers={filteredDrivers}
            items={agendaItems}
            schedules={schedules}
            canEdit={canAssignDriver && !isDriverOnly}
            saving={savingReschedule}
            isBlockingAbsence={isBlockingAbsence}
            onCreateAtSlot={({ driverId, startLocal, endLocal }) =>
              openAssignDrawer(driverId, false, { startLocal, endLocal })
            }
            onSelectItem={(item) => setDetailItem(item)}
            onRescheduleAssignment={handleRescheduleAssignment}
            onRescheduleBooking={handleRescheduleBooking}
          />
        ) : activeTab === "history" ? (
          <DriverJobHistoryTab
            items={historyItems}
            summary={historySummary}
            loading={loading}
            driverFilter={driverFilter}
            hideDriverColumn={isDriverOnly}
          />
        ) : activeTab === "appeals" && !isDriverOnly ? (
          <DriverAppealsTab
            appeals={appeals}
            loading={loading}
            canReview={canAssignDriver}
            onReviewed={async (message) => {
              setInfoMsg(message);
              await loadData();
            }}
          />
        ) : activeTab === "agenda" ? (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                <tr>
                  {!isDriverOnly && <th className="px-4 py-2.5">Supir</th>}
                  <th className="px-4 py-2.5">Jenis &amp; Kendaraan</th>
                  <th className="px-4 py-2.5">Pejabat / Pemohon &amp; Tujuan</th>
                  <th className="px-4 py-2.5">Jadwal</th>
                  <th className="px-4 py-2.5">Status</th>
                  <th className="px-4 py-2.5 text-right">
                    {canAssignDriver ? "Aksi" : "Detail"}
                  </th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {agendaItems.length === 0 ? (
                  <tr>
                    <td
                      colSpan={isDriverOnly ? 5 : 6}
                      className="px-4 py-8 text-center text-xs text-muted-foreground"
                    >
                      {isDriverOnly
                        ? "Belum ada penugasan aktif untuk Anda saat ini."
                        : "Belum ada penugasan supir. Klik “Tugaskan Supir Ini” pada kartu supir di atas untuk menjadwalkan."}
                    </td>
                  </tr>
                ) : (
                  agendaItems.map((it) => (
                    <tr
                      key={`${it.kind}-${it.id}`}
                      onClick={() => setDetailItem(it)}
                      className="cursor-pointer transition-colors hover:bg-secondary/40"
                    >
                      {!isDriverOnly && (
                        <td className="px-4 py-3 text-xs font-semibold text-foreground">
                          {it.driverName}
                        </td>
                      )}
                      <td className="px-4 py-3 text-xs">
                        <div className="flex flex-col gap-0.5">
                          <span
                            className={`inline-flex w-fit items-center gap-1 rounded border px-1.5 py-0 text-[10px] font-semibold ${
                              it.kind === "assignment"
                                ? "border-status-due-soon/30 bg-status-due-soon-soft text-status-due-soon"
                                : "border-status-booked/30 bg-status-booked-soft text-status-booked"
                            }`}
                          >
                            {it.kind === "assignment" ? (
                              <>
                                <UserCheck className="h-3 w-3" />
                                Supir Saja · Non-Pool
                              </>
                            ) : (
                              <>
                                <Car className="h-3 w-3" />
                                Booking Pool
                              </>
                            )}
                          </span>
                          <span className="font-medium text-foreground">
                            {it.vehicleLabel}
                          </span>
                        </div>
                      </td>
                      <td className="px-4 py-3 text-xs">
                        <p className="font-semibold text-foreground">
                          {it.requesterName}
                        </p>
                        <p className="text-muted-foreground">{it.destination}</p>
                      </td>
                      <td className="whitespace-nowrap px-4 py-3 font-mono text-xs tabular-nums">
                        {formatDateTimeID(it.startTime)} &ndash;{" "}
                        {formatDateTimeID(it.endTime)}
                      </td>
                      <td className="px-4 py-3">
                        <div className="flex flex-col items-start gap-1">
                          <StatusBadge status={it.status} />
                          {it.raw.driver_ack_status === "CONFIRMED" &&
                            (it.status === "SCHEDULED" ||
                              it.status === "APPROVED") && (
                              <span className="inline-flex items-center gap-1 rounded-full border border-status-available/35 bg-status-available-soft px-2 py-0.5 text-[10px] font-semibold text-status-available">
                                <Lock className="h-2.5 w-2.5" />
                                Terjadwal · Terkunci
                              </span>
                            )}
                        </div>
                      </td>
                      <td className="px-4 py-3 text-right">
                        <div className="inline-flex items-center gap-1.5">
                          <Button
                            size="sm"
                            variant="outline"
                            className="h-7 px-2 text-xs"
                            onClick={(e) => {
                              e.stopPropagation();
                              setDetailItem(it);
                            }}
                          >
                            Detail
                          </Button>
                          {canAssignDriver &&
                            it.kind === "assignment" &&
                            (it.status === "SCHEDULED" ||
                              it.status === "IN_PROGRESS") && (
                              <>
                                {it.status === "SCHEDULED" && (
                                  <Button
                                    size="sm"
                                    variant="outline"
                                    className="h-7 px-2 text-xs"
                                    disabled={acting}
                                    onClick={(e) => {
                                      e.stopPropagation();
                                      void handleQuickStatus(
                                        it.raw,
                                        "IN_PROGRESS"
                                      );
                                    }}
                                  >
                                    <Play className="h-3 w-3" />
                                    Mulai
                                  </Button>
                                )}
                                <Button
                                  size="sm"
                                  variant="outline-teal"
                                  className="h-7 px-2 text-xs"
                                  disabled={acting}
                                  onClick={(e) => {
                                    e.stopPropagation();
                                    void handleQuickStatus(it.raw, "COMPLETED");
                                  }}
                                >
                                  <CheckCircle2 className="h-3 w-3" />
                                  Selesai
                                </Button>
                                <Button
                                  size="sm"
                                  variant="decline"
                                  className="h-7 px-2 text-xs"
                                  disabled={acting}
                                  onClick={(e) => {
                                    e.stopPropagation();
                                    setCancelReason("");
                                    setCancelTarget(it.raw);
                                  }}
                                >
                                  <XCircle className="h-3 w-3" />
                                </Button>
                              </>
                            )}
                        </div>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                  <tr>
                    {!isDriverOnly && <th className="px-4 py-2.5">Supir</th>}
                    <th className="px-4 py-2.5">Tipe</th>
                    <th className="px-4 py-2.5">Dampak Penjadwalan</th>
                    <th className="px-4 py-2.5">Rentang Waktu</th>
                    <th className="px-4 py-2.5">Catatan HRIS</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {paged.length === 0 ? (
                    <tr>
                      <td
                        colSpan={isDriverOnly ? 4 : 5}
                        className="px-4 py-8 text-center text-xs text-muted-foreground"
                      >
                        Tidak ada baris jadwal HRIS untuk filter ini.
                      </td>
                    </tr>
                  ) : (
                    paged.map((s) => {
                      const blocking = isBlockingAbsence(s);
                      return (
                        <tr
                          key={s.id}
                          className="transition-colors hover:bg-secondary/30"
                        >
                          {!isDriverOnly && (
                            <td className="px-4 py-3">
                              <p className="text-xs font-semibold text-foreground">
                                {s.driver_name}
                              </p>
                              <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                                {s.employee_id}
                              </p>
                            </td>
                          )}
                          <td className="px-4 py-3">
                            <StatusBadge status={s.schedule_type} />
                          </td>
                          <td className="px-4 py-3 text-xs">
                            {blocking ? (
                              <span className="font-semibold text-status-overdue">
                                Memblokir Penugasan
                              </span>
                            ) : s.schedule_type === "OFF" ? (
                              <span className="font-medium text-status-due-soon">
                                Libur (Bisa Lembur)
                              </span>
                            ) : (
                              <span className="text-muted-foreground">
                                Info Jam Kerja (Tidak Memblokir)
                              </span>
                            )}
                          </td>
                          <td className="whitespace-nowrap px-4 py-3 font-mono text-xs tabular-nums">
                            {formatDateTimeID(s.start_time)} &ndash;{" "}
                            {formatDateTimeID(s.end_time)}
                          </td>
                          <td className="max-w-xs truncate px-4 py-3 text-xs text-muted-foreground">
                            {s.notes || "-"}
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
            <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border bg-muted/40 px-4 py-3 text-xs text-muted-foreground">
              <div className="tabular-nums">
                Menampilkan{" "}
                <span className="font-semibold text-foreground">
                  {startIdx}-{endIdx}
                </span>{" "}
                dari{" "}
                <span className="font-semibold text-foreground">
                  {filteredSchedules.length.toLocaleString("id-ID")}
                </span>{" "}
                baris HRIS
              </div>
              <div className="flex items-center gap-2">
                <Select
                  value={String(pageSize)}
                  onChange={(e) => setPageSize(Number(e.target.value))}
                  className="h-8 w-24 text-xs"
                >
                  <option value="25">25 / hal</option>
                  <option value="50">50 / hal</option>
                  <option value="100">100 / hal</option>
                </Select>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safePage <= 1}
                  onClick={() => setPage((p) => Math.max(1, p - 1))}
                  className="h-8 px-2"
                >
                  <ChevronLeft className="h-4 w-4" />
                </Button>
                <span className="font-medium text-foreground tabular-nums">
                  Hal {safePage} / {totalPages}
                </span>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safePage >= totalPages}
                  onClick={() => setPage((p) => Math.min(totalPages, p + 1))}
                  className="h-8 px-2"
                >
                  <ChevronRight className="h-4 w-4" />
                </Button>
              </div>
            </div>
          </>
        )}
      </Card>

      {/* Drawer: Tugaskan Supir Saja (Non-Pool / Mobil Pribadi Direksi) */}
      <DrawerModal
        open={assignOpen}
        onClose={() => setAssignOpen(false)}
        title="Tugaskan Supir Saja (Non-Pool / Mobil Pribadi)"
        description="Untuk dinas luar kota / Direksi yang memakai kendaraan pribadi tetapi membutuhkan supir kantor."
        size="md"
        footer={
          <>
            <Button
              variant="outline"
              onClick={() => setAssignOpen(false)}
              disabled={asgSubmitting}
            >
              Batal
            </Button>
            <Button
              type="submit"
              form="driver-assignment-form"
              variant="accent"
              disabled={asgSubmitting}
            >
              {asgSubmitting ? "Menyimpan..." : "Simpan Penugasan Supir"}
            </Button>
          </>
        }
      >
        <form
          id="driver-assignment-form"
          onSubmit={handleCreateAssignment}
          className="space-y-4"
        >
          {asgError && (
            <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue">
              <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{asgError}</span>
            </div>
          )}

          <div className="space-y-1.5">
            <Label>Periode Penugasan (Tanggal &amp; Jam)</Label>
            <DateTimeRangePicker
              startValue={asgStart}
              endValue={asgEnd}
              onChange={(s, e) => {
                setAsgStart(s);
                setAsgEnd(e);
              }}
              startLabel="Berangkat"
              endLabel="Estimasi Selesai"
              disablePast
              compact
            />
          </div>

          <div className="space-y-2 rounded-md border border-border bg-secondary/30 p-3">
            <div className="flex items-center justify-between">
              <Label>Pilih Supir Internal Tersedia (24 Jam)</Label>
              {asgLoadingDrivers && (
                <span className="text-[11px] text-muted-foreground">
                  Memeriksa...
                </span>
              )}
            </div>
            {asgAvailDrivers.length === 0 ? (
              <p className="text-xs text-status-due-soon">
                Tidak ada supir yang bebas absensi (CUTI/SAKIT/IZIN/ALPA) dan bebas bentrok pada jadwal ini.
              </p>
            ) : (
              <div className="grid grid-cols-1 gap-2">
                {asgAvailDrivers.map((drv) => (
                  <DriverAvailabilityPill
                    key={drv.driver_id}
                    driver={drv}
                    selected={asgDriverId === drv.driver_id}
                    onSelect={(d) => setAsgDriverId(d.driver_id)}
                  />
                ))}
              </div>
            )}
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="asg-requester">Pejabat / Karyawan Didampingi</Label>
            <Select
              id="asg-requester"
              value={asgRequesterId}
              onChange={(e) => setAsgRequesterId(e.target.value)}
              required
            >
              <option value="">-- Pilih karyawan / Direksi --</option>
              {employees.map((emp) => (
                <option key={emp.id} value={emp.id}>
                  {emp.full_name} —{" "}
                  {emp.department || emp.job_title || emp.role} (
                  {emp.employee_id})
                </option>
              ))}
            </Select>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="asg-veh-note">Kendaraan yang Digunakan</Label>
            <Input
              id="asg-veh-note"
              placeholder="Contoh: Mobil Pribadi Direktur Riza"
              value={asgVehicleNote}
              onChange={(e) => setAsgVehicleNote(e.target.value)}
              required
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="asg-dest">Tujuan / Destinasi Perjalanan Dinas</Label>
            <Input
              id="asg-dest"
              placeholder="Contoh: Solo — Perjalanan Dinas"
              value={asgDest}
              onChange={(e) => setAsgDest(e.target.value)}
              required
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="asg-notes">Catatan Tambahan (Opsional)</Label>
            <Textarea
              id="asg-notes"
              placeholder="Contoh: Berangkat pukul 21.00 WIB dari kediaman Direksi..."
              value={asgNotes}
              onChange={(e) => setAsgNotes(e.target.value)}
            />
          </div>

          <div className="rounded-md border border-dashed border-primary/40 bg-accent/35 p-3 text-xs">
            <p className="font-medium text-foreground">
              Butuh kendaraan mobil pool sekaligus supir ini?
            </p>
            <button
              type="button"
              onClick={() => {
                setBookingDialogDefaults({
                  driverId: asgDriverId || undefined,
                  start: asgStart || undefined,
                  end: asgEnd || undefined,
                });
                setAssignOpen(false);
                setBookingDialogOpen(true);
              }}
              className="mt-1 font-semibold text-primary hover:underline"
            >
              Buka Formulir Booking Mobil Pool + Supir →
            </button>
          </div>
        </form>
      </DrawerModal>

      {/* Quick Detail Drawer from Timeline / Calendar */}
      <DrawerModal
        open={Boolean(detailItem)}
        onClose={() => setDetailItem(null)}
        title={
          detailItem
            ? detailItem.kind === "assignment"
              ? `Penugasan ${detailItem.raw.assignment_code}`
              : `Booking Pool ${detailItem.raw.booking_code}`
            : ""
        }
        description={detailItem?.destination}
        size="md"
        footer={
          detailItem && (
            <div className="flex w-full flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap items-center gap-2">
                {detailItem.kind === "assignment" &&
                canAssignDriver &&
                (detailItem.status === "SCHEDULED" ||
                  detailItem.status === "IN_PROGRESS") ? (
                  <>
                    {detailItem.status === "SCHEDULED" && (
                      <Button
                        size="sm"
                        variant="outline"
                        disabled={acting}
                        onClick={async () => {
                          const raw = detailItem.raw;
                          setDetailItem(null);
                          await handleQuickStatus(raw, "IN_PROGRESS");
                        }}
                      >
                        <Play className="h-3.5 w-3.5" />
                        Mulai Tugas
                      </Button>
                    )}
                    <Button
                      size="sm"
                      variant="outline-teal"
                      disabled={acting}
                      onClick={async () => {
                        const raw = detailItem.raw;
                        setDetailItem(null);
                        await handleQuickStatus(raw, "COMPLETED");
                      }}
                    >
                      <CheckCircle2 className="h-3.5 w-3.5" />
                      Selesaikan
                    </Button>
                    <Button
                      size="sm"
                      variant="decline"
                      disabled={acting}
                      onClick={() => {
                        const raw = detailItem.raw;
                        setDetailItem(null);
                        setCancelReason("");
                        setCancelTarget(raw);
                      }}
                    >
                      <XCircle className="h-3.5 w-3.5" />
                      Batalkan
                    </Button>
                  </>
                ) : detailItem.kind === "booking" && !isDriverOnly ? (
                  <Link
                    href="/board"
                    className={buttonVariants({ variant: "outline-teal", size: "sm" })}
                  >
                    Kelola di Pool Board
                  </Link>
                ) : detailItem.kind === "booking" && isDriverOnly ? (
                  <Link
                    href={`/bookings/${detailItem.id}/print`}
                    className={buttonVariants({ variant: "outline-teal", size: "sm" })}
                  >
                    Surat Jalan
                  </Link>
                ) : null}
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() => {
                    const nextTarget = {
                      kind:
                        detailItem.kind === "assignment"
                          ? ("DRIVER_ASSIGNMENT" as const)
                          : ("POOL_BOOKING" as const),
                      id: detailItem.id,
                    };
                    setDetailItem(null);
                    setDossierTarget(nextTarget);
                  }}
                >
                  <Camera className="h-3.5 w-3.5" />
                  Laporan Pre/Post-Flight
                </Button>
              </div>
              <Button
                variant="outline"
                size="sm"
                onClick={() => setDetailItem(null)}
              >
                Tutup
              </Button>
            </div>
          )
        }
      >
        {detailItem && (
          <div className="space-y-3 text-xs">
            <div className="flex items-center justify-between">
              <span className="font-semibold text-foreground">
                {detailItem.kind === "assignment"
                  ? "Supir Saja · Non-Pool"
                  : "Booking Mobil Pool"}
              </span>
              <StatusBadge status={detailItem.status} />
            </div>
            {(() => {
              const drvId =
                detailItem.kind === "assignment"
                  ? detailItem.raw.driver_id
                  : detailItem.raw.internal_driver_id;
              const f = drvId ? fatigueMap.get(drvId) : undefined;
              if (!f?.fatigue_warning) return null;
              return (
                <div className="flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft px-3 py-2 text-[11px] text-status-overdue">
                  <Zap className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                  <div className="min-w-0">
                    <p className="font-bold tabular-nums">
                      Peringatan Kelelahan Supir (Fatigue Guard) ·{" "}
                      {f.work_hours_24h.toFixed(1)} jam / 24 jam
                      {f.rest_hours_since_last != null
                        ? ` · Istirahat ${f.rest_hours_since_last.toFixed(1)} jam`
                        : ""}
                    </p>
                    {f.fatigue_reason && (
                      <p className="mt-0.5 font-medium">{f.fatigue_reason}</p>
                    )}
                  </div>
                </div>
              );
            })()}
            {detailItem.raw.driver_ack_status === "CONFIRMED" &&
              (detailItem.status === "SCHEDULED" ||
                detailItem.status === "APPROVED") && (
                <div className="flex items-center gap-2 rounded-lg border border-status-available/35 bg-status-available-soft px-3 py-2 text-[11px] font-semibold text-status-available">
                  <Lock className="h-3.5 w-3.5 shrink-0" />
                  <span>
                    Terjadwal · Terkunci (Supir Sudah Konfirmasi)
                    {detailItem.raw.driver_ack_at
                      ? ` · ${formatDateTimeID(detailItem.raw.driver_ack_at)}`
                      : ""}
                  </span>
                </div>
              )}
            {detailItem.raw.notes && (
              <div className="rounded-lg border border-primary/25 bg-primary/5 p-3">
                <p className="mb-1 text-[11px] font-bold text-primary">
                  Instruksi / Catatan dari Admin
                </p>
                <p className="whitespace-pre-wrap leading-relaxed text-foreground">
                  {detailItem.raw.notes}
                </p>
              </div>
            )}
            {detailItem.kind === "booking" && detailItem.raw.override_reason && (
              <div className="rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3">
                <p className="mb-1 text-[11px] font-bold text-status-overdue">
                  Alasan Override / Darurat
                </p>
                <p className="whitespace-pre-wrap leading-relaxed text-foreground">
                  {detailItem.raw.override_reason}
                </p>
              </div>
            )}
            {detailItem.kind === "assignment" &&
              detailItem.raw.driver_appeal_reason && (
                <div className="rounded-lg border border-status-maintenance/30 bg-status-maintenance-soft p-3">
                  <p className="mb-1 text-[11px] font-bold text-status-maintenance">
                    Alasan Banding Supir
                    {detailItem.raw.driver_appeal_category
                      ? ` (${detailItem.raw.driver_appeal_category})`
                      : ""}
                  </p>
                  <p className="whitespace-pre-wrap leading-relaxed text-foreground">
                    {detailItem.raw.driver_appeal_reason}
                  </p>
                </div>
              )}
            <div className="grid grid-cols-2 gap-3 rounded-lg bg-muted/60 p-3">
              <div>
                <p className="text-muted-foreground">Supir</p>
                <p className="font-semibold text-foreground">
                  {detailItem.driverName}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Pejabat / Pemohon</p>
                <p className="font-semibold text-foreground">
                  {detailItem.requesterName}
                </p>
                {detailItem.kind === "assignment" &&
                  detailItem.raw.requester_department && (
                    <p className="text-[11px] text-muted-foreground">
                      {detailItem.raw.requester_department}
                    </p>
                  )}
                {detailItem.kind === "assignment" &&
                  detailItem.raw.requester_phone && (
                    <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                      {detailItem.raw.requester_phone}
                    </p>
                  )}
              </div>
              {detailItem.kind === "assignment" &&
                detailItem.raw.assigned_by_name && (
                  <div>
                    <p className="text-muted-foreground">Ditugaskan Oleh</p>
                    <p className="font-medium text-foreground">
                      {detailItem.raw.assigned_by_name}
                    </p>
                  </div>
                )}
              <div>
                <p className="text-muted-foreground">Keperluan</p>
                <p className="font-medium text-foreground">
                  {detailItem.raw.trip_purpose || "OPERASIONAL"}
                </p>
              </div>
              {detailItem.kind === "assignment" && (
                <div>
                  <p className="text-muted-foreground">Tipe Penugasan</p>
                  <p className="font-medium text-foreground">
                    {detailItem.raw.assignment_type === "STANDBY_EVENT"
                      ? "Standby Event"
                      : "Supir Saja · Non-Pool"}
                  </p>
                </div>
              )}
              {detailItem.kind === "booking" && (
                <div>
                  <p className="text-muted-foreground">Jumlah Penumpang</p>
                  <p className="font-mono font-medium text-foreground tabular-nums">
                    {detailItem.raw.passenger_count || 1} orang
                  </p>
                </div>
              )}
              <div>
                <p className="text-muted-foreground">Kendaraan</p>
                <p className="font-medium text-foreground">
                  {detailItem.vehicleLabel}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Tujuan</p>
                <p className="font-medium text-foreground">
                  {detailItem.destination}
                </p>
              </div>
              <div className="col-span-2">
                <p className="text-muted-foreground">Rentang Waktu</p>
                <p className="font-mono font-semibold text-foreground tabular-nums">
                  {formatDateTimeID(detailItem.startTime)} &ndash;{" "}
                  {formatDateTimeID(detailItem.endTime)}
                </p>
              </div>
              {detailItem.kind === "assignment" &&
                (detailItem.raw.gate_pass_qr ||
                  detailItem.raw.gate_checkout_at ||
                  detailItem.status === "IN_PROGRESS") && (
                  <div className="col-span-2 rounded-lg border border-border bg-secondary/40 p-3">
                    <div className="flex flex-wrap items-center justify-between gap-2">
                      <div>
                        <p className="text-[11px] font-semibold text-muted-foreground">
                          QR Gate Pass &amp; Jam Keluar Pool
                        </p>
                        <p className="font-mono text-xs font-bold text-primary tabular-nums">
                          {detailItem.raw.gate_pass_qr ||
                            `GP-${detailItem.raw.assignment_code}`}
                        </p>
                        <p className="mt-0.5 text-xs font-semibold text-foreground tabular-nums">
                          {detailItem.raw.gate_checkout_at
                            ? `Sah Keluar Pool: ${formatDateTimeID(detailItem.raw.gate_checkout_at)} WIB${
                                detailItem.raw.gate_checkout_by_name
                                  ? ` · ${detailItem.raw.gate_checkout_by_name}`
                                  : ""
                              }`
                            : "Menunggu Scan Pos Security"}
                        </p>
                      </div>
                      {detailItem.raw.qr_image_data_url && (
                        <img
                          src={detailItem.raw.qr_image_data_url}
                          alt={`QR ${detailItem.raw.gate_pass_qr || detailItem.raw.assignment_code}`}
                          className="h-16 w-16 rounded border border-border bg-card p-1"
                        />
                      )}
                    </div>
                  </div>
                )}
            </div>
            {!isDriverOnly && (
              <p className="text-[11px] text-muted-foreground">
                Untuk mengubah waktu/hari, Anda dapat langsung men-drag blok jadwal
                atau menggeser tepi kiri/kanannya pada Timeline Supir atau Kalender
                Bulanan.
              </p>
            )}
          </div>
        )}
      </DrawerModal>

      <BookingCreateDialog
        open={bookingDialogOpen}
        onClose={() => {
          setBookingDialogOpen(false);
          setBookingDialogDefaults(null);
        }}
        defaultDriverMode="INTERNAL_DRIVER"
        defaultInternalDriverId={bookingDialogDefaults?.driverId}
        defaultStartTime={bookingDialogDefaults?.start}
        defaultEndTime={bookingDialogDefaults?.end}
        onSuccess={loadData}
      />

      <TripFlightDossierDrawer
        open={Boolean(dossierTarget)}
        onClose={() => setDossierTarget(null)}
        taskKind={dossierTarget?.kind ?? null}
        taskId={dossierTarget?.id ?? null}
      />

      <ConfirmDialog
        open={Boolean(cancelTarget)}
        onClose={() => setCancelTarget(null)}
        onConfirm={handleCancelAssignment}
        loading={acting}
        title="Batalkan Penugasan Supir"
        description={`Batalkan penugasan ${cancelTarget?.assignment_code} (${cancelTarget?.driver_name})?`}
        confirmLabel="Ya, Batalkan"
        destructive
      >
        <div className="space-y-1.5">
          <Label htmlFor="asg-cancel-reason">Alasan Pembatalan (Wajib)</Label>
          <Textarea
            id="asg-cancel-reason"
            value={cancelReason}
            onChange={(e) => setCancelReason(e.target.value)}
            required
          />
        </div>
      </ConfirmDialog>
    </div>
  );
}

export default function DriverSchedulePage() {
  return (
    <RouteGuard permission="view:drivers">
      <React.Suspense
        fallback={
          <div className="rounded-xl border border-border bg-card p-8 text-center text-sm text-muted-foreground">
            Memuat Jadwal &amp; Banding Supir...
          </div>
        }
      >
        <DriverScheduleContent />
      </React.Suspense>
    </RouteGuard>
  );
}
