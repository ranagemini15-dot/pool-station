"use client";

import * as React from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import {
  AlertCircle,
  AlertTriangle,
  ArrowLeftRight,
  CalendarClock,
  Check,
  CheckCircle2,
  ChevronLeft,
  ChevronRight,
  Clock,
  Eye,
  History,
  Lock,
  Maximize2,
  Minimize2,
  Plus,
  RefreshCw,
  ShieldAlert,
  XCircle,
} from "lucide-react";
import {
  ApiClientError,
  approveBooking,
  cancelBooking,
  getAllEmployees,
  getBookingPII,
  getBookings,
  getDriverSchedules,
  getPools,
  getTenantPolicies,
  getVehicles,
  getWorkOrders,
  rescheduleBooking,
  resolveMediaUrl,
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
  type BoardViewMode,
  type PositionedSlot,
  type TimelineDragMode,
  type VehicleReturnStatus,
  buildSlotDefaultRange,
  computeDraggedRange,
  computeDurationLabel,
  computeVehicleReturnStatus,
  formatReturnETA,
  formatShortDay2ID,
  formatShortDayID,
  formatSlotRangeLabel,
  getBoardWindow,
  isSameLocalDay,
  isWeekendDay,
  parseLocalDate,
  projectBookingsToLanes,
  projectIntervalToTrack,
  projectWorkOrders,
  shiftAnchorDate,
} from "@/lib/board-timeline";
import {
  cn,
  formatDateTimeID,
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
import { DispatchBookingDrawer } from "@/components/domain/DispatchBookingDrawer";
import { EmergencyOverrideDrawer } from "@/components/domain/EmergencyOverrideDrawer";
import { useRole } from "@/components/domain/RoleContext";
import { SwapVehicleModal } from "@/components/domain/SwapVehicleModal";
import { VehicleUsageHistoryDrawer } from "@/components/domain/VehicleUsageHistoryDrawer";
import {
  TimelineHoverCard,
  type TimelineHoverState,
  TimelineSlotBlock,
  WorkOrderTimelineBlock,
} from "@/components/domain/TimelineSlotBlock";

const DAY_HOURS = Array.from({ length: 24 }, (_, i) => i);
const LANE_HEIGHT_PX = 44;
const LANE_GAP_PX = 6;
const TRACK_PAD_Y_PX = 10;

const TONE_TEXT_CLASS: Record<VehicleReturnStatus["tone"], string> = {
  available: "text-status-available",
  booked: "text-status-booked",
  "due-soon": "text-status-due-soon",
  maintenance: "text-status-maintenance",
  overdue: "text-status-overdue",
  "out-of-service": "text-status-out-of-service",
};

const TONE_DOT_CLASS: Record<VehicleReturnStatus["tone"], string> = {
  available: "bg-status-available",
  booked: "bg-status-booked",
  "due-soon": "bg-status-due-soon",
  maintenance: "bg-status-maintenance",
  overdue: "bg-status-overdue",
  "out-of-service": "bg-status-out-of-service",
};

type LiveStateFilter = "" | VehicleReturnStatus["state"];

function BoardContent() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const isKiosk = searchParams.get("kiosk") === "true";
  const { can, activePoolId, role, persona, activeDelegations } = useRole();

  const initialViewParam = searchParams.get("view");
  const initialView: BoardViewMode =
    initialViewParam === "week" || initialViewParam === "month"
      ? initialViewParam
      : "day";
  const initialDateParam = searchParams.get("date");
  const validInitialDate =
    initialDateParam && /^\d{4}-\d{2}-\d{2}$/.test(initialDateParam)
      ? initialDateParam
      : toLocalDateInputValue();

  const [viewMode, setViewMode] = React.useState<BoardViewMode>(initialView);
  const [selectedDate, setSelectedDate] = React.useState(validInitialDate);
  const [poolFilter, setPoolFilter] = React.useState(activePoolId);
  const [ownershipFilter, setOwnershipFilter] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState("");
  const [liveFilter, setLiveFilter] = React.useState<LiveStateFilter>("");
  const [filtersOpen, setFiltersOpen] = React.useState(true);

  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [workOrders, setWorkOrders] = React.useState<WorkOrder[]>([]);
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [driverNameMap, setDriverNameMap] = React.useState<Map<string, string>>(
    () => new Map()
  );
  const [bufferMinutes, setBufferMinutes] = React.useState(30);
  const [loading, setLoading] = React.useState(true);
  const [lastSyncedAt, setLastSyncedAt] = React.useState<string>("-");
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [nowTick, setNowTick] = React.useState<Date>(() => new Date());

  const [hoverState, setHoverState] = React.useState<TimelineHoverState | null>(
    null
  );

  const [selectedBooking, setSelectedBooking] = React.useState<Booking | null>(
    null
  );
  const [piiData, setPiiData] = React.useState<BookingPIIRecord | null>(null);
  const [piiError, setPiiError] = React.useState<string | null>(null);
  const [swapOpen, setSwapOpen] = React.useState(false);
  const [dispatchOpen, setDispatchOpen] = React.useState(false);
  const [usageHistoryVehicleId, setUsageHistoryVehicleId] = React.useState<
    string | null
  >(null);

  const [actionLoading, setActionLoading] = React.useState(false);
  const [actionError, setActionError] = React.useState<string | null>(null);
  const [confirmState, setConfirmState] = React.useState<{
    type: "APPROVED" | "REJECTED" | "CANCELLED";
    booking: Booking;
  } | null>(null);
  const [actionReason, setActionReason] = React.useState("");
  const [overrideReason, setOverrideReason] = React.useState("");

  const [createOpen, setCreateOpen] = React.useState(false);
  const [createVehicleId, setCreateVehicleId] = React.useState<
    string | undefined
  >();
  const [createDefaultRange, setCreateDefaultRange] = React.useState<{
    start: string;
    end: string;
  } | null>(null);
  const [emgOpen, setEmgOpen] = React.useState(false);
  const [infoMsg, setInfoMsg] = React.useState<string | null>(null);

  const [dragState, setDragState] = React.useState<{
    booking: Booking;
    mode: TimelineDragMode;
    origStart: Date;
    origEnd: Date;
    origVehicleId: string;
    targetVehicleId: string;
    pointerStartX: number;
    pointerStartY: number;
    trackWidth: number;
    hasMoved: boolean;
    previewStart: Date;
    previewEnd: Date;
    clientX: number;
    clientY: number;
  } | null>(null);
  const [savingReschedule, setSavingReschedule] = React.useState(false);
  const suppressNextClickRef = React.useRef(false);
  const pendingRefreshRef = React.useRef(false);
  const dragStateRef = React.useRef(dragState);
  dragStateRef.current = dragState;

  const isAdminGA = role === "SUPER_ADMIN" || role === "ADMIN_GA";
  const canCreateBooking = !isKiosk && can("action:create_booking");

  const getBookingDragCaps = React.useCallback(
    (b: Booking) => {
      if (isKiosk || savingReschedule) {
        return { move: false, resizeStart: false, resizeEnd: false };
      }
      const isLocked = Boolean(
        b.is_schedule_locked || b.driver_ack_status === "CONFIRMED"
      );
      const isOwnerPending =
        b.requester_id === persona.id && b.status === "PENDING_APPROVAL";
      if (isAdminGA) {
        if (b.status === "CHECKED_OUT") {
          return { move: false, resizeStart: false, resizeEnd: true };
        }
        if (isLocked) {
          return { move: false, resizeStart: false, resizeEnd: false };
        }
        if (b.status === "PENDING_APPROVAL" || b.status === "APPROVED") {
          return { move: true, resizeStart: true, resizeEnd: true };
        }
      } else if (isOwnerPending && !isLocked) {
        return { move: true, resizeStart: true, resizeEnd: true };
      }
      return { move: false, resizeStart: false, resizeEnd: false };
    },
    [isKiosk, savingReschedule, isAdminGA, persona.id]
  );

  const openCreateAtSlot = React.useCallback(
    (vehicleId: string, date: Date, hour?: number) => {
      const range = buildSlotDefaultRange(date, viewMode, hour);
      setCreateVehicleId(vehicleId);
      setCreateDefaultRange({ start: range.startLocal, end: range.endLocal });
      setCreateOpen(true);
    },
    [viewMode]
  );

  const handleDragHandlePointerDown = React.useCallback(
    (
      e: React.PointerEvent,
      mode: TimelineDragMode,
      slot: PositionedSlot<Booking>
    ) => {
      const trackEl = (e.currentTarget as HTMLElement).closest(
        "[data-vehicle-row-id]"
      ) as HTMLElement | null;
      const trackWidth = trackEl?.getBoundingClientRect().width || 800;
      const origStart = new Date(slot.item.start_time);
      const origEnd = new Date(slot.item.end_time);
      setDragState({
        booking: slot.item,
        mode,
        origStart,
        origEnd,
        origVehicleId: slot.item.vehicle_id,
        targetVehicleId: slot.item.vehicle_id,
        pointerStartX: e.clientX,
        pointerStartY: e.clientY,
        trackWidth,
        hasMoved: false,
        previewStart: origStart,
        previewEnd: origEnd,
        clientX: e.clientX,
        clientY: e.clientY,
      });
    },
    []
  );

  React.useEffect(() => {
    setPoolFilter(activePoolId);
  }, [activePoolId]);

  // Keep "now" line fresh every 60s
  React.useEffect(() => {
    const id = window.setInterval(() => setNowTick(new Date()), 60000);
    return () => window.clearInterval(id);
  }, []);

  // Dismiss floating hover card on scroll so it never gets detached
  React.useEffect(() => {
    if (!hoverState) return;
    const hide = () => setHoverState(null);
    window.addEventListener("scroll", hide, true);
    return () => window.removeEventListener("scroll", hide, true);
  }, [hoverState]);

  const boardWindow = React.useMemo(
    () => getBoardWindow(viewMode, selectedDate),
    [viewMode, selectedDate]
  );

  const loadBoard = React.useCallback(async (silent = false) => {
    if (!silent) {
      setLoading(true);
      setErrorMsg(null);
    }
    try {
      const [
        vehRes,
        poolList,
        windowBkgRes,
        outBkgRes,
        woRes,
        empRes,
        schedRes,
        policy,
      ] = await Promise.all([
        getVehicles({ limit: 100 }),
        getPools(),
        getBookings({
          from: boardWindow.start.toISOString(),
          to: boardWindow.end.toISOString(),
          limit: 200,
        }),
        getBookings({ status: "CHECKED_OUT", limit: 100 }).catch(() => ({
          items: [] as Booking[],
        })),
        getWorkOrders({ limit: 100 }),
        getAllEmployees().catch(() => [] as Employee[]),
        getDriverSchedules({ limit: 100 }).catch(() => ({ items: [] })),
        getTenantPolicies().catch(() => null),
      ]);

      // Merge bookings from active window + all CHECKED_OUT so live return ETA is always accurate
      const mergedMap = new Map<string, Booking>();
      for (const b of windowBkgRes.items) mergedMap.set(b.id, b);
      for (const b of outBkgRes.items) mergedMap.set(b.id, b);

      const drvMap = new Map<string, string>();
      for (const s of schedRes.items) {
        if (s.driver_id && s.driver_name) {
          drvMap.set(s.driver_id, s.driver_name);
        }
      }

      setVehicles(vehRes.items);
      setPools(poolList);
      setBookings(Array.from(mergedMap.values()));
      setWorkOrders(woRes.items);
      setEmployees(empRes);
      setDriverNameMap(drvMap);
      if (policy?.default_buffer_minutes != null) {
        setBufferMinutes(policy.default_buffer_minutes);
      }
      setNowTick(new Date());
      setLastSyncedAt(
        new Intl.DateTimeFormat("id-ID", {
          hour: "2-digit",
          minute: "2-digit",
          second: "2-digit",
        }).format(new Date())
      );
    } catch (err) {
      if (!silent) {
        setErrorMsg(
          err instanceof ApiClientError
            ? err.message
            : "Gagal memuat data Pool Station Board."
        );
      }
    } finally {
      if (!silent) setLoading(false);
    }
  }, [boardWindow.start, boardWindow.end]);

  React.useEffect(() => {
    loadBoard(false);
    const onRefresh = (ev: Event) => {
      if (dragStateRef.current?.hasMoved) {
        pendingRefreshRef.current = true;
        return;
      }
      const detail = (ev as CustomEvent<{ silent?: boolean }>).detail;
      void loadBoard(Boolean(detail?.silent));
    };
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () =>
      window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [loadBoard]);

  React.useEffect(() => {
    if (!isKiosk) return;
    const timer = window.setInterval(() => {
      void loadBoard(true);
    }, 30000);
    return () => window.clearInterval(timer);
  }, [isKiosk, loadBoard]);

  const employeeMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e.full_name])),
    [employees]
  );

  // Global pointer listeners for interactive drag-to-move and drag-to-resize on the board
  const dragActive = dragState !== null;
  React.useEffect(() => {
    if (!dragActive) return;

    const handleMove = (e: PointerEvent) => {
      const curr = dragStateRef.current;
      if (!curr) return;
      const dx = e.clientX - curr.pointerStartX;
      const dy = e.clientY - curr.pointerStartY;
      const moved = curr.hasMoved || Math.hypot(dx, dy) >= 5;
      if (!moved) return;

      if (!curr.hasMoved) {
        setHoverState(null);
      }

      const rawDeltaMs = (dx / Math.max(1, curr.trackWidth)) * boardWindow.totalMs;
      const nextRange = computeDraggedRange(
        curr.origStart,
        curr.origEnd,
        curr.mode,
        rawDeltaMs,
        viewMode
      );

      let nextVehicleId = curr.origVehicleId;
      if (curr.mode === "move" && isAdminGA) {
        const els = document.elementsFromPoint(e.clientX, e.clientY);
        for (const el of els) {
          const rowId = (el as HTMLElement).getAttribute?.(
            "data-vehicle-row-id"
          );
          if (rowId) {
            const targetVeh = vehicles.find((veh) => veh.id === rowId);
            if (
              targetVeh &&
              targetVeh.is_active &&
              targetVeh.status !== "OUT_OF_SERVICE"
            ) {
              nextVehicleId = rowId;
            }
            break;
          }
        }
      }

      setDragState({
        ...curr,
        hasMoved: true,
        previewStart: nextRange.start,
        previewEnd: nextRange.end,
        targetVehicleId: nextVehicleId,
        clientX: e.clientX,
        clientY: e.clientY,
      });
    };

    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        setDragState(null);
        if (pendingRefreshRef.current) {
          pendingRefreshRef.current = false;
          void loadBoard(true);
        }
      }
    };

    const handleUp = async () => {
      const curr = dragStateRef.current;
      setDragState(null);
      if (!curr || !curr.hasMoved) {
        if (pendingRefreshRef.current) {
          pendingRefreshRef.current = false;
          void loadBoard(true);
        }
        return;
      }

      suppressNextClickRef.current = true;
      window.setTimeout(() => {
        suppressNextClickRef.current = false;
      }, 150);

      const timeChanged =
        Math.abs(curr.previewStart.getTime() - curr.origStart.getTime()) >=
          60_000 ||
        Math.abs(curr.previewEnd.getTime() - curr.origEnd.getTime()) >= 60_000;
      const vehChanged = curr.targetVehicleId !== curr.origVehicleId;
      if (!timeChanged && !vehChanged) {
        if (pendingRefreshRef.current) {
          pendingRefreshRef.current = false;
          void loadBoard(true);
        }
        return;
      }

      setSavingReschedule(true);
      setErrorMsg(null);
      setInfoMsg(null);
      try {
        await rescheduleBooking(curr.booking.id, {
          start_time: curr.previewStart.toISOString(),
          end_time: curr.previewEnd.toISOString(),
          vehicle_id: vehChanged ? curr.targetVehicleId : undefined,
        });
        const newVeh = vehicles.find((x) => x.id === curr.targetVehicleId);
        setInfoMsg(
          `Jadwal ${curr.booking.booking_code} diperbarui ke ${formatSlotRangeLabel(
            curr.previewStart,
            curr.previewEnd
          )}${vehChanged && newVeh ? ` · Unit ${newVeh.plate_number}` : ""}.`
        );
        await loadBoard();
      } catch (err) {
        setErrorMsg(
          err instanceof ApiClientError
            ? err.message
            : "Gagal memperbarui jadwal booking. Pastikan tidak bentrok dengan jadwal lain atau bengkel."
        );
      } finally {
        setSavingReschedule(false);
      }
    };

    window.addEventListener("pointermove", handleMove);
    window.addEventListener("pointerup", handleUp);
    window.addEventListener("keydown", handleKeyDown);
    return () => {
      window.removeEventListener("pointermove", handleMove);
      window.removeEventListener("pointerup", handleUp);
      window.removeEventListener("keydown", handleKeyDown);
    };
  }, [dragActive, boardWindow.totalMs, viewMode, isAdminGA, vehicles, loadBoard]);

  const poolMap = React.useMemo(
    () => new Map(pools.map((p) => [p.id, p])),
    [pools]
  );

  const baseVehicles = React.useMemo(() => {
    return vehicles.filter((v) => {
      if (poolFilter && v.current_pool_id !== poolFilter) return false;
      if (ownershipFilter && v.ownership_type !== ownershipFilter) return false;
      if (statusFilter && v.status !== statusFilter) return false;
      return true;
    });
  }, [vehicles, poolFilter, ownershipFilter, statusFilter]);

  const bookingsByVehicle = React.useMemo(() => {
    const map = new Map<string, Booking[]>();
    for (const b of bookings) {
      const list = map.get(b.vehicle_id);
      if (list) list.push(b);
      else map.set(b.vehicle_id, [b]);
    }
    return map;
  }, [bookings]);

  const workOrdersByVehicle = React.useMemo(() => {
    const map = new Map<string, WorkOrder[]>();
    for (const w of workOrders) {
      const list = map.get(w.vehicle_id);
      if (list) list.push(w);
      else map.set(w.vehicle_id, [w]);
    }
    return map;
  }, [workOrders]);

  const vehicleReturnMap = React.useMemo(() => {
    const map = new Map<string, VehicleReturnStatus>();
    for (const v of baseVehicles) {
      map.set(
        v.id,
        computeVehicleReturnStatus(
          v,
          bookingsByVehicle.get(v.id) ?? [],
          workOrdersByVehicle.get(v.id) ?? [],
          nowTick
        )
      );
    }
    return map;
  }, [baseVehicles, bookingsByVehicle, workOrdersByVehicle, nowTick]);

  const summaryCounts = React.useMemo(() => {
    const counts = {
      inPool: 0,
      inUse: 0,
      overdue: 0,
      workshop: 0,
    };
    for (const v of baseVehicles) {
      const rs = vehicleReturnMap.get(v.id);
      if (!rs) continue;
      if (rs.state === "IN_POOL") counts.inPool += 1;
      else if (rs.state === "IN_USE") counts.inUse += 1;
      else if (rs.state === "OVERDUE") counts.overdue += 1;
      else counts.workshop += 1;
    }
    return counts;
  }, [baseVehicles, vehicleReturnMap]);

  const filteredVehicles = React.useMemo(() => {
    if (!liveFilter) return baseVehicles;
    return baseVehicles.filter((v) => {
      const rs = vehicleReturnMap.get(v.id);
      if (!rs) return false;
      if (liveFilter === "MAINTENANCE") {
        return rs.state === "MAINTENANCE" || rs.state === "OUT_OF_SERVICE";
      }
      return rs.state === liveFilter;
    });
  }, [baseVehicles, vehicleReturnMap, liveFilter]);

  const activeFilterCount =
    (poolFilter ? 1 : 0) +
    (ownershipFilter ? 1 : 0) +
    (statusFilter ? 1 : 0) +
    (liveFilter ? 1 : 0);

  const nowPercent = React.useMemo(() => {
    if (nowTick < boardWindow.start || nowTick > boardWindow.end) return null;
    return (
      ((nowTick.getTime() - boardWindow.start.getTime()) /
        boardWindow.totalMs) *
      100
    );
  }, [nowTick, boardWindow]);

  const handleDrillToWeek = (weekStart: Date) => {
    setHoverState(null);
    setSelectedDate(toLocalDateInputValue(weekStart));
    setViewMode("week");
  };

  const handleDrillToDay = (day: Date) => {
    setHoverState(null);
    setSelectedDate(toLocalDateInputValue(day));
    setViewMode("day");
  };

  const needsOverrideFor = (b: Booking) => {
    const ps = b.pending_step;
    if (!ps) return false;
    if (role !== "SUPER_ADMIN" && role !== "ADMIN_GA") return false;
    if (ps.stage_type === "GA_DISPATCH") return false;
    if (ps.approver_id === persona.id) return false;
    if (
      activeDelegations.some(
        (d) =>
          d.delegate_user_id === persona.id &&
          d.delegator_user_id === ps.approver_id
      )
    ) {
      return false;
    }
    return true;
  };

  const handleConfirmAction = async () => {
    if (!confirmState) return;
    if (confirmState.type === "CANCELLED" && !actionReason.trim()) {
      setActionError("Alasan pembatalan wajib diisi.");
      return;
    }
    const requireOvr =
      confirmState.type !== "CANCELLED" &&
      needsOverrideFor(confirmState.booking);
    if (requireOvr && !overrideReason.trim()) {
      setActionError("Alasan override GA wajib diisi untuk tahap milik user lain.");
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
          actionReason.trim(),
          requireOvr ? overrideReason.trim() : undefined
        );
      }
      setConfirmState(null);
      setSelectedBooking(null);
      setActionReason("");
      setOverrideReason("");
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
      const data = await getBookingPII(
        bookingId,
        "Verifikasi dokumen via Pool Board"
      );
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
              {inPool.map((v) => {
                const rs = vehicleReturnMap.get(v.id);
                return (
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
                    {rs?.sublabel && (
                      <p className="text-sm font-medium text-status-available tabular-nums">
                        {rs.sublabel}
                      </p>
                    )}
                  </div>
                );
              })}
              {inPool.length === 0 && (
                <p className="text-base text-muted-foreground">
                  Tidak ada unit di pool.
                </p>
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
                        {active.destination} · Balik{" "}
                        {formatReturnETA(active.end_time, nowTick)}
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
              {inWorkshop.map((v) => {
                const rs = vehicleReturnMap.get(v.id);
                return (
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
                    {rs?.sublabel && (
                      <p className="text-sm font-medium text-status-maintenance tabular-nums">
                        {rs.sublabel}
                      </p>
                    )}
                  </div>
                );
              })}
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
  // STANDARD GANTT TIMELINE VIEW (/board — 24h Day / Week / Month Drill-down)
  // =========================================================================
  const timelineMinWidth =
    viewMode === "day"
      ? "min-w-[1160px]"
      : viewMode === "week"
        ? "min-w-[1060px]"
        : "min-w-[1260px]";

  const selectedVehicle = selectedBooking
    ? vehicles.find((v) => v.id === selectedBooking.vehicle_id)
    : undefined;
  const selectedReadyAt = selectedBooking
    ? new Date(
        new Date(selectedBooking.end_time).getTime() + bufferMinutes * 60000
      )
    : null;

  return (
    <div className="space-y-4">
      <FilterToolbar
        title="Pool Station Board"
        count={filteredVehicles.length}
        countLabel="unit"
        subtitle="Timeline 24 jam lintas hari (Harian, Pekanan & Bulanan) dengan status pemakaian, estimasi balik ke pool, dan hover detail."
        onFiltersClick={() => setFiltersOpen((o) => !o)}
        activeFilterCount={activeFilterCount}
        extraActions={
          <div className="flex items-center gap-2">
            <Button
              variant="outline"
              className="h-10"
              onClick={() => void loadBoard()}
              disabled={loading}
            >
              <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
            {can("action:emergency_override") && (
              <Button
                variant="destructive"
                className="h-10"
                onClick={() => setEmgOpen(true)}
              >
                <AlertTriangle className="h-4 w-4" />
                Emergency Override
              </Button>
            )}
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
              <Label htmlFor="board-date">
                {viewMode === "month" ? "Bulan" : "Tanggal Acuan"}
              </Label>
              {viewMode === "month" ? (
                <Input
                  id="board-date"
                  type="month"
                  value={selectedDate.slice(0, 7)}
                  onChange={(e) => {
                    if (e.target.value) {
                      setSelectedDate(`${e.target.value}-01`);
                    }
                  }}
                />
              ) : (
                <Input
                  id="board-date"
                  type="date"
                  value={selectedDate}
                  onChange={(e) => {
                    if (e.target.value) setSelectedDate(e.target.value);
                  }}
                />
              )}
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
              <Label htmlFor="board-status">Status Master Unit</Label>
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

      {/* Schedule Control Bar + Live Return-to-Pool Summary Strip */}
      <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-border bg-card px-4 py-3 shadow-sm">
        <div className="flex flex-wrap items-center gap-3">
          {/* Segmented View Mode */}
          <div className="inline-flex rounded-lg border border-border bg-muted p-0.5">
            {(
              [
                { id: "day", label: "Harian (24 Jam)" },
                { id: "week", label: "Pekanan (7 Hari)" },
                { id: "month", label: "Bulanan" },
              ] as const
            ).map((opt) => (
              <button
                key={opt.id}
                type="button"
                onClick={() => {
                  setHoverState(null);
                  setViewMode(opt.id);
                }}
                className={cn(
                  "rounded-md px-3 py-1.5 text-xs font-semibold transition-colors",
                  viewMode === opt.id
                    ? "bg-primary text-primary-foreground shadow-sm"
                    : "text-muted-foreground hover:text-foreground"
                )}
              >
                {opt.label}
              </button>
            ))}
          </div>

          {/* Period Navigator */}
          <div className="flex items-center gap-1.5">
            <Button
              variant="outline"
              size="sm"
              className="h-8 w-8 p-0"
              aria-label="Periode sebelumnya"
              onClick={() =>
                setSelectedDate((d) => shiftAnchorDate(viewMode, d, -1))
              }
            >
              <ChevronLeft className="h-4 w-4" />
            </Button>
            <Button
              variant="outline"
              size="sm"
              className="h-8 px-2.5 text-xs"
              onClick={() => setSelectedDate(toLocalDateInputValue())}
            >
              Hari Ini
            </Button>
            <Button
              variant="outline"
              size="sm"
              className="h-8 w-8 p-0"
              aria-label="Periode berikutnya"
              onClick={() =>
                setSelectedDate((d) => shiftAnchorDate(viewMode, d, 1))
              }
            >
              <ChevronRight className="h-4 w-4" />
            </Button>
            <div className="ml-1.5">
              <p className="font-heading text-sm font-bold text-foreground capitalize">
                {boardWindow.label}
              </p>
              {viewMode !== "day" && (
                <p className="text-[11px] text-muted-foreground">
                  {viewMode === "month"
                    ? "Klik pekan untuk Pekanan, atau klik tanggal untuk detail 24 jam."
                    : "Klik header tanggal untuk drill-down ke jadwal Harian (24 jam)."}
                </p>
              )}
            </div>
          </div>
        </div>

        {/* Live Pool Summary Quick Filters */}
        <div className="flex flex-wrap items-center gap-1.5">
          {(
            [
              {
                key: "IN_POOL",
                label: "Di Pool",
                count: summaryCounts.inPool,
                activeCls:
                  "border-status-available bg-status-available text-primary-foreground",
                idleCls:
                  "border-status-available/30 bg-status-available-soft text-status-available",
              },
              {
                key: "IN_USE",
                label: "Sedang Dipakai",
                count: summaryCounts.inUse,
                activeCls:
                  "border-status-booked bg-status-booked text-primary-foreground",
                idleCls:
                  "border-status-booked/30 bg-status-booked-soft text-status-booked",
              },
              {
                key: "OVERDUE",
                label: "Terlambat",
                count: summaryCounts.overdue,
                activeCls:
                  "border-status-overdue bg-status-overdue text-destructive-foreground",
                idleCls:
                  "border-status-overdue/30 bg-status-overdue-soft text-status-overdue",
              },
              {
                key: "MAINTENANCE",
                label: "Bengkel / Off",
                count: summaryCounts.workshop,
                activeCls:
                  "border-status-maintenance bg-status-maintenance text-primary-foreground",
                idleCls:
                  "border-status-maintenance/30 bg-status-maintenance-soft text-status-maintenance",
              },
            ] as const
          ).map((item) => {
            const isActive = liveFilter === item.key;
            return (
              <button
                key={item.key}
                type="button"
                onClick={() =>
                  setLiveFilter((prev) => (prev === item.key ? "" : item.key))
                }
                className={cn(
                  "inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-xs font-semibold transition-colors tabular-nums",
                  isActive ? item.activeCls : item.idleCls
                )}
              >
                <span>{item.label}</span>
                <span className="rounded-full bg-card/25 px-1.5 text-[11px] font-bold">
                  {item.count}
                </span>
              </button>
            );
          })}
        </div>
      </div>

      {infoMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-available/30 bg-status-available-soft px-4 py-3 text-sm text-status-available">
          <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{infoMsg}</span>
        </div>
      )}

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* Timeline Gantt */}
      <Card className="overflow-hidden">
        <div className="overflow-x-auto">
          <div className={timelineMinWidth}>
            {/* X-Axis Header */}
            <div className="grid grid-cols-[180px_1fr] sm:grid-cols-[252px_1fr] border-b border-border bg-muted text-xs font-semibold text-muted-foreground">
              <div className="sticky left-0 z-20 flex flex-col justify-center border-r border-border bg-muted px-3 py-2.5 sm:px-4">
                <span className="text-foreground">
                  Kendaraan ({filteredVehicles.length})
                </span>
                <span className="text-[10px] font-normal text-muted-foreground">
                  Status & estimasi balik ke pool
                </span>
              </div>

              {viewMode === "day" && (
                <div className="grid grid-cols-24" style={{ gridTemplateColumns: "repeat(24, minmax(0, 1fr))" }}>
                  {DAY_HOURS.map((hour) => {
                    const isOffHours = hour < 6 || hour >= 20;
                    return (
                      <div
                        key={hour}
                        className={cn(
                          "flex items-center justify-center border-r border-border/60 py-3 font-mono text-[10px] tabular-nums last:border-r-0",
                          isOffHours && "bg-secondary/70 text-muted-subtle"
                        )}
                      >
                        {String(hour).padStart(2, "0")}:00
                      </div>
                    );
                  })}
                </div>
              )}

              {viewMode === "week" && (
                <div className="grid grid-cols-7">
                  {boardWindow.days.map((day) => {
                    const isToday = isSameLocalDay(day, nowTick);
                    const weekend = isWeekendDay(day);
                    return (
                      <button
                        key={toLocalDateInputValue(day)}
                        type="button"
                        onClick={() => handleDrillToDay(day)}
                        title="Klik untuk melihat detail jam (24 jam)"
                        className={cn(
                          "flex flex-col items-center justify-center border-r border-border/70 py-2 transition-colors last:border-r-0 hover:bg-accent hover:text-primary",
                          isToday
                            ? "bg-accent text-primary font-bold"
                            : weekend
                              ? "bg-secondary/70"
                              : ""
                        )}
                      >
                        <span className="text-[10px] uppercase tracking-wide">
                          {formatShortDayID(day)}
                        </span>
                        <span className="font-heading text-xs font-bold tabular-nums">
                          {day.getDate()}{" "}
                          {new Intl.DateTimeFormat("id-ID", {
                            month: "short",
                          }).format(day)}
                        </span>
                      </button>
                    );
                  })}
                </div>
              )}

              {viewMode === "month" && (
                <div className="flex flex-col">
                  {/* Week drill-down tier */}
                  <div
                    className="grid border-b border-border/70"
                    style={{
                      gridTemplateColumns: `repeat(${boardWindow.days.length}, minmax(0, 1fr))`,
                    }}
                  >
                    {boardWindow.weekGroups?.map((wg) => (
                      <button
                        key={wg.label}
                        type="button"
                        onClick={() => handleDrillToWeek(wg.weekStart)}
                        style={{ gridColumn: `span ${wg.spanDays} / span ${wg.spanDays}` }}
                        title="Klik untuk drill-down ke tampilan Pekanan"
                        className="truncate border-r border-border/70 py-1 text-[10px] font-semibold text-primary transition-colors last:border-r-0 hover:bg-accent"
                      >
                        {wg.label}
                      </button>
                    ))}
                  </div>
                  {/* Day drill-down tier */}
                  <div
                    className="grid"
                    style={{
                      gridTemplateColumns: `repeat(${boardWindow.days.length}, minmax(0, 1fr))`,
                    }}
                  >
                    {boardWindow.days.map((day) => {
                      const isToday = isSameLocalDay(day, nowTick);
                      const weekend = isWeekendDay(day);
                      return (
                        <button
                          key={toLocalDateInputValue(day)}
                          type="button"
                          onClick={() => handleDrillToDay(day)}
                          title={`Drill-down ke Harian ${toLocalDateInputValue(day)}`}
                          className={cn(
                            "flex flex-col items-center justify-center border-r border-border/60 py-1 transition-colors last:border-r-0 hover:bg-accent hover:text-primary",
                            isToday
                              ? "bg-accent text-primary font-bold"
                              : weekend
                                ? "bg-secondary/70"
                                : ""
                          )}
                        >
                          <span className="text-[9px] leading-tight">
                            {formatShortDay2ID(day)}
                          </span>
                          <span className="font-mono text-[10px] font-bold leading-tight tabular-nums">
                            {day.getDate()}
                          </span>
                        </button>
                      );
                    })}
                  </div>
                </div>
              )}
            </div>

            {/* Body Rows */}
            {loading ? (
              <div className="divide-y divide-border">
                {[1, 2, 3].map((i) => (
                  <div
                    key={i}
                    className="grid h-20 grid-cols-[180px_1fr] sm:grid-cols-[252px_1fr]"
                  >
                    <div className="space-y-1.5 border-r border-border px-4 py-3">
                      <div className="h-4 w-24 animate-pulse rounded bg-secondary" />
                      <div className="h-3 w-36 animate-pulse rounded bg-secondary" />
                      <div className="h-3 w-28 animate-pulse rounded bg-secondary" />
                    </div>
                    <div className="px-4 py-5">
                      <div className="h-9 w-2/5 animate-pulse rounded bg-secondary" />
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
                  const vehBookings = bookingsByVehicle.get(v.id) ?? [];
                  const vehWOs = workOrdersByVehicle.get(v.id) ?? [];
                  const returnStatus = vehicleReturnMap.get(v.id);

                  const { slots, laneCount } = projectBookingsToLanes(
                    vehBookings,
                    boardWindow,
                    bufferMinutes
                  );
                  const woSlots = projectWorkOrders(vehWOs, boardWindow);
                  const rowHeightPx = Math.max(
                    72,
                    laneCount * LANE_HEIGHT_PX +
                      (laneCount - 1) * LANE_GAP_PX +
                      TRACK_PAD_Y_PX * 2
                  );

                  return (
                    <div
                      key={v.id}
                      style={{ minHeight: `${rowHeightPx}px` }}
                      className="grid grid-cols-[180px_1fr] sm:grid-cols-[252px_1fr] items-stretch"
                    >
                      {/* Sticky Y-Axis with Return-to-Pool Status */}
                      <div className="sticky left-0 z-10 flex flex-col justify-center gap-0.5 border-r border-border bg-card px-3 py-2 sm:px-4">
                        <div className="flex items-center justify-between gap-2">
                          <span className="font-mono text-sm font-bold text-primary tabular-nums">
                            {v.plate_number}
                          </span>
                          <span
                            title={returnStatus?.label || v.status}
                            className={cn(
                              "h-2.5 w-2.5 rounded-full shrink-0",
                              returnStatus
                                ? TONE_DOT_CLASS[returnStatus.tone]
                                : "bg-status-out-of-service"
                            )}
                          />
                        </div>
                        <div className="flex items-center gap-1.5 min-w-0">
                          <span className="truncate text-[11px] text-muted-foreground">
                            {v.brand} {v.model}
                          </span>
                          <StatusBadge
                            status={v.ownership_type}
                            showDot={false}
                            className="px-1.5 py-0 text-[9px]"
                          />
                        </div>
                        {returnStatus && (
                          <div className="mt-0.5 flex flex-col leading-tight">
                            <span
                              className={cn(
                                "text-[10px] font-semibold",
                                TONE_TEXT_CLASS[returnStatus.tone]
                              )}
                            >
                              {returnStatus.label}
                            </span>
                            {returnStatus.sublabel && (
                              <span className="truncate text-[10px] text-muted-foreground tabular-nums">
                                {returnStatus.sublabel}
                              </span>
                            )}
                          </div>
                        )}
                      </div>

                      {/* Timeline Track */}
                      <div
                        data-vehicle-row-id={v.id}
                        style={{ minHeight: `${rowHeightPx}px` }}
                        className={cn(
                          "relative bg-card transition-colors",
                          dragState?.hasMoved &&
                            dragState.targetVehicleId === v.id &&
                            dragState.targetVehicleId !==
                              dragState.origVehicleId &&
                            "bg-accent/30 ring-2 ring-inset ring-primary/60"
                        )}
                      >
                        {/* Background vertical grid (interactive click-to-book cells) */}
                        {viewMode === "day" && (
                          <div
                            style={{
                              gridTemplateColumns: "repeat(24, minmax(0, 1fr))",
                            }}
                            className="absolute inset-0 grid"
                          >
                            {DAY_HOURS.map((hour) => {
                              const rowBookable =
                                canCreateBooking &&
                                v.is_active &&
                                v.status !== "OUT_OF_SERVICE";
                              const dayDate = parseLocalDate(selectedDate);
                              const cellLabel = `${String(hour).padStart(2, "0")}:00`;
                              return rowBookable ? (
                                <button
                                  key={hour}
                                  type="button"
                                  title={`Klik untuk buat booking ${v.plate_number} · ${selectedDate} pukul ${cellLabel}`}
                                  aria-label={`Buat booking ${v.plate_number} jam ${cellLabel}`}
                                  onClick={() =>
                                    openCreateAtSlot(v.id, dayDate, hour)
                                  }
                                  className={cn(
                                    "group/cell flex items-start justify-center border-r border-border/50 pt-1 transition-colors last:border-r-0 hover:bg-accent/65 focus:outline-none focus:ring-1 focus:ring-inset focus:ring-primary/50",
                                    (hour < 6 || hour >= 20) && "bg-muted/45"
                                  )}
                                >
                                  <Plus className="h-3 w-3 text-primary opacity-0 transition-opacity group-hover/cell:opacity-80" />
                                </button>
                              ) : (
                                <div
                                  key={hour}
                                  className={cn(
                                    "pointer-events-none border-r border-border/50 last:border-r-0",
                                    (hour < 6 || hour >= 20) && "bg-muted/45"
                                  )}
                                />
                              );
                            })}
                          </div>
                        )}

                        {viewMode === "week" && (
                          <div className="absolute inset-0 grid grid-cols-7">
                            {boardWindow.days.map((day) => {
                              const dateKey = toLocalDateInputValue(day);
                              const rowBookable =
                                canCreateBooking &&
                                v.is_active &&
                                v.status !== "OUT_OF_SERVICE";
                              return rowBookable ? (
                                <button
                                  key={dateKey}
                                  type="button"
                                  title={`Klik untuk buat booking ${v.plate_number} · ${formatShortDayID(day)} (08:00–17:00)`}
                                  aria-label={`Buat booking ${v.plate_number} tanggal ${formatShortDayID(day)}`}
                                  onClick={() => openCreateAtSlot(v.id, day)}
                                  className={cn(
                                    "group/cell relative flex items-start justify-end border-r border-border/60 p-1 transition-colors last:border-r-0 hover:bg-accent/60 focus:outline-none focus:ring-1 focus:ring-inset focus:ring-primary/50",
                                    isSameLocalDay(day, nowTick)
                                      ? "bg-accent/35"
                                      : isWeekendDay(day)
                                        ? "bg-muted/55"
                                        : ""
                                  )}
                                >
                                  {/* Faint 12:00 noon divider */}
                                  <div className="pointer-events-none absolute inset-y-0 left-1/2 border-l border-dashed border-border/50" />
                                  <span className="inline-flex items-center gap-0.5 rounded bg-card/90 px-1 py-0.5 text-[10px] font-medium text-primary opacity-0 shadow-sm transition-opacity group-hover/cell:opacity-100">
                                    <Plus className="h-2.5 w-2.5" />
                                    Booking
                                  </span>
                                </button>
                              ) : (
                                <div
                                  key={dateKey}
                                  className={cn(
                                    "pointer-events-none relative border-r border-border/60 last:border-r-0",
                                    isSameLocalDay(day, nowTick)
                                      ? "bg-accent/35"
                                      : isWeekendDay(day)
                                        ? "bg-muted/55"
                                        : ""
                                  )}
                                >
                                  {/* Faint 12:00 noon divider */}
                                  <div className="absolute inset-y-0 left-1/2 border-l border-dashed border-border/50" />
                                </div>
                              );
                            })}
                          </div>
                        )}

                        {viewMode === "month" && (
                          <div
                            style={{
                              gridTemplateColumns: `repeat(${boardWindow.days.length}, minmax(0, 1fr))`,
                            }}
                            className="absolute inset-0 grid"
                          >
                            {boardWindow.days.map((day) => {
                              const dateKey = toLocalDateInputValue(day);
                              const rowBookable =
                                canCreateBooking &&
                                v.is_active &&
                                v.status !== "OUT_OF_SERVICE";
                              return rowBookable ? (
                                <button
                                  key={dateKey}
                                  type="button"
                                  title={`Klik untuk buat booking ${v.plate_number} · ${formatShortDay2ID(day)} (08:00–17:00)`}
                                  aria-label={`Buat booking ${v.plate_number} tanggal ${formatShortDay2ID(day)}`}
                                  onClick={() => openCreateAtSlot(v.id, day)}
                                  className={cn(
                                    "group/cell flex items-start justify-center border-r border-border/50 pt-1 transition-colors last:border-r-0 hover:bg-accent/65 focus:outline-none focus:ring-1 focus:ring-inset focus:ring-primary/50",
                                    isSameLocalDay(day, nowTick)
                                      ? "bg-accent/35"
                                      : isWeekendDay(day)
                                        ? "bg-muted/55"
                                        : ""
                                  )}
                                >
                                  <Plus className="h-3 w-3 text-primary opacity-0 transition-opacity group-hover/cell:opacity-80" />
                                </button>
                              ) : (
                                <div
                                  key={dateKey}
                                  className={cn(
                                    "pointer-events-none border-r border-border/50 last:border-r-0",
                                    isSameLocalDay(day, nowTick)
                                      ? "bg-accent/35"
                                      : isWeekendDay(day)
                                        ? "bg-muted/55"
                                        : ""
                                  )}
                                />
                              );
                            })}
                          </div>
                        )}

                        {/* Current Time Line */}
                        {nowPercent !== null && (
                          <div
                            style={{ left: `${nowPercent}%` }}
                            title={`Waktu sekarang: ${formatDateTimeID(nowTick.toISOString())}`}
                            className="pointer-events-none absolute inset-y-0 z-20 w-[2px] bg-status-overdue"
                          >
                            <span className="absolute -top-1 -left-[3px] h-2 w-2 rounded-full bg-status-overdue" />
                          </div>
                        )}

                        {/* Work Order Blocks */}
                        {woSlots.map((slot) => (
                          <WorkOrderTimelineBlock
                            key={slot.item.id}
                            slot={slot}
                            vehicle={v}
                            onHoverStart={setHoverState}
                            onHoverEnd={() => setHoverState(null)}
                          />
                        ))}

                        {/* Booking & Active Usage Blocks */}
                        {slots.map((slot) => {
                          const returnPool = slot.item.return_pool_id
                            ? poolMap.get(slot.item.return_pool_id)
                            : undefined;
                          const drvName = slot.item.internal_driver_id
                            ? driverNameMap.get(slot.item.internal_driver_id)
                            : undefined;
                          const laneTopPx =
                            TRACK_PAD_Y_PX +
                            slot.lane * (LANE_HEIGHT_PX + LANE_GAP_PX);
                          const caps = getBookingDragCaps(slot.item);
                          const isBeingDragged =
                            Boolean(dragState?.hasMoved) &&
                            dragState?.booking.id === slot.item.id;

                          return (
                            <TimelineSlotBlock
                              key={slot.item.id}
                              slot={slot}
                              viewMode={viewMode}
                              laneTopPx={laneTopPx}
                              laneHeightPx={LANE_HEIGHT_PX}
                              requesterName={employeeMap.get(
                                slot.item.requester_id
                              )}
                              driverName={drvName}
                              vehicle={v}
                              returnPoolName={returnPool?.name}
                              bufferMinutes={bufferMinutes}
                              now={nowTick}
                              draggable={caps.move}
                              resizableStart={caps.resizeStart}
                              resizableEnd={caps.resizeEnd}
                              isDragging={isBeingDragged}
                              onDragHandlePointerDown={
                                handleDragHandlePointerDown
                              }
                              onHoverStart={setHoverState}
                              onHoverEnd={() => setHoverState(null)}
                              onClick={(b) => {
                                if (suppressNextClickRef.current) return;
                                setHoverState(null);
                                setActionError(null);
                                setPiiData(null);
                                setPiiError(null);
                                setSelectedBooking(b);
                              }}
                            />
                          );
                        })}

                        {/* Live Drag / Resize Preview Bar */}
                        {dragState?.hasMoved &&
                          dragState.targetVehicleId === v.id &&
                          (() => {
                            const preview = projectIntervalToTrack(
                              dragState.previewStart,
                              dragState.previewEnd,
                              boardWindow
                            );
                            if (!preview) return null;
                            return (
                              <div
                                style={{
                                  left: `${preview.leftPercent}%`,
                                  width: `${preview.widthPercent}%`,
                                  top: `${TRACK_PAD_Y_PX}px`,
                                  height: `${LANE_HEIGHT_PX}px`,
                                }}
                                className="pointer-events-none absolute z-30 flex flex-col justify-center overflow-hidden rounded-md border-2 border-primary bg-primary/20 px-2 text-primary shadow-md"
                              >
                                <span className="truncate text-[11px] font-bold leading-tight">
                                  {dragState.booking.booking_code}
                                </span>
                                <span className="truncate text-[10px] font-medium tabular-nums leading-tight">
                                  {formatSlotRangeLabel(
                                    dragState.previewStart,
                                    dragState.previewEnd
                                  )}
                                </span>
                              </div>
                            );
                          })()}

                        {slots.length === 0 && woSlots.length === 0 && (
                          <div className="pointer-events-none absolute inset-0 flex items-center justify-center">
                            {canCreateBooking &&
                              v.is_active &&
                              v.status !== "OUT_OF_SERVICE" && (
                                <span className="rounded-lg bg-card/85 px-2.5 py-0.5 text-[11px] font-medium text-muted-subtle">
                                  Bebas jadwal — klik kolom tanggal untuk buat booking
                                </span>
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
      <div className="flex flex-wrap items-center gap-x-4 gap-y-2 text-xs text-muted-foreground">
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-5 rounded border border-status-booked bg-status-booked" />
          Sedang Dipakai (Di Luar)
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-5 rounded border border-status-booked/60 bg-status-booked-soft" />
          Booking Disetujui
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-5 rounded border border-dashed border-status-due-soon bg-status-due-soon-soft" />
          Menunggu Approval
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-5 rounded border border-status-available/40 bg-status-available-soft" />
          Selesai / Kembali
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-5 rounded border border-status-overdue bg-status-overdue" />
          Terlambat Kembali
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="bg-buffer-hatch h-3 w-5 rounded border border-dashed border-status-booked/50" />
          Buffer +{bufferMinutes} mnt
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-5 rounded border border-status-maintenance/45 bg-status-maintenance-soft" />
          Work Order Bengkel
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="inline-flex items-center text-[10px] font-bold text-foreground">
            <ChevronLeft className="h-3 w-3" />
            <ChevronRight className="h-3 w-3" />
          </span>
          Lintas Hari / Periode
        </span>
        <span className="inline-flex items-center gap-1.5">
          <span className="h-3 w-0.5 bg-status-overdue" />
          Waktu Sekarang
        </span>
      </div>

      {!isKiosk && (
        <p className="text-[11px] text-muted-foreground">
          Tip interaktif: klik kolom tanggal/jam kosong untuk membuat booking baru ·
          drag blok jadwal untuk memindahkan (reschedule) · geser tepi kiri/kanan blok untuk menambah atau mengurangi durasi/hari.
        </p>
      )}

      {/* Floating Drag Preview Badge */}
      {dragState?.hasMoved && (
        <div
          style={{
            left: `${Math.min(dragState.clientX + 14, 1280)}px`,
            top: `${Math.max(12, dragState.clientY - 56)}px`,
          }}
          className="pointer-events-none fixed z-50 rounded-lg bg-tooltip-dark px-3 py-2 text-[11px] text-primary-foreground shadow-card-overlap"
        >
          <p className="font-semibold">
            {dragState.mode === "move"
              ? "Pindahkan Jadwal"
              : dragState.mode === "resize-start"
                ? "Ubah Waktu Mulai"
                : "Ubah Waktu Selesai"}{" "}
            · {dragState.booking.booking_code}
          </p>
          <p className="tabular-nums opacity-90">
            {formatSlotRangeLabel(dragState.previewStart, dragState.previewEnd)}{" "}
            ({computeDurationLabel(dragState.previewStart, dragState.previewEnd)})
          </p>
          {dragState.targetVehicleId !== dragState.origVehicleId && (
            <p className="font-medium text-accent">
              → Pindah ke unit{" "}
              {vehicles.find((x) => x.id === dragState.targetVehicleId)
                ?.plate_number || "-"}
            </p>
          )}
        </div>
      )}

      {/* Floating Hover Detail Card */}
      <TimelineHoverCard state={hoverState} />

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
              <div className="flex flex-wrap items-center gap-2">
                {can("action:swap_vehicle") &&
                  ["PENDING_APPROVAL", "APPROVED"].includes(
                    selectedBooking.status
                  ) && (
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() => setDispatchOpen(true)}
                    >
                      <CalendarClock className="h-3.5 w-3.5" />
                      Atur Unit & Supir
                    </Button>
                  )}
                {can("action:swap_vehicle") &&
                  ![
                    "COMPLETED",
                    "CANCELLED",
                    "REJECTED",
                    "AUTO_RELEASED",
                  ].includes(selectedBooking.status) && (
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
                        setOverrideReason("");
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
                        setOverrideReason("");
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
            <div className="space-y-1.5 rounded-xl bg-primary p-4 text-primary-foreground">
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
              <p className="text-[11px] text-primary-foreground/85 tabular-nums">
                {selectedVehicle
                  ? `${selectedVehicle.plate_number} — ${selectedVehicle.brand} ${selectedVehicle.model}`
                  : "-"}
                {" · "}Durasi{" "}
                {computeDurationLabel(
                  new Date(selectedBooking.start_time),
                  new Date(selectedBooking.end_time)
                )}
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
                  {selectedBooking.internal_driver_id &&
                  driverNameMap.get(selectedBooking.internal_driver_id)
                    ? ` · ${driverNameMap.get(selectedBooking.internal_driver_id)}`
                    : ""}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Mulai / Keluar</p>
                <p className="font-semibold text-foreground tabular-nums">
                  {formatDateTimeID(selectedBooking.start_time)}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Est. Balik ke Pool</p>
                <p className="font-semibold text-primary tabular-nums">
                  {formatReturnETA(selectedBooking.end_time, nowTick)}
                </p>
                <p className="text-[10px] text-muted-foreground tabular-nums">
                  {formatDateTimeID(selectedBooking.end_time)}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Pool Kembali</p>
                <p className="font-semibold text-foreground">
                  {selectedBooking.return_pool_id
                    ? poolMap.get(selectedBooking.return_pool_id)?.name ?? "-"
                    : "-"}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">QR Gate Pass</p>
                <p className="font-mono font-semibold text-foreground tabular-nums">
                  {selectedBooking.gate_pass_qr || "-"}
                </p>
              </div>
              <div className="col-span-2">
                <button
                  type="button"
                  onClick={() =>
                    setUsageHistoryVehicleId(selectedBooking.vehicle_id)
                  }
                  className="inline-flex items-center gap-1.5 text-[11px] font-semibold text-primary hover:underline"
                >
                  <History className="h-3.5 w-3.5" />
                  Lihat Riwayat Penggunaan Unit Ini →
                </button>
              </div>
              {(selectedBooking.is_schedule_locked ||
                selectedBooking.driver_ack_status === "CONFIRMED") && (
                <div className="col-span-2 flex items-center gap-2 rounded-lg border border-status-available/35 bg-status-available-soft px-3 py-2 text-[11px] font-semibold text-status-available">
                  <Lock className="h-3.5 w-3.5 shrink-0" />
                  <span>
                    Booking Terkunci · Supir Sudah Konfirmasi (Terjadwalkan)
                    {selectedBooking.driver_ack_at
                      ? ` · ${formatDateTimeID(selectedBooking.driver_ack_at)}`
                      : ""}
                  </span>
                </div>
              )}
              {selectedBooking.driver_ack_status === "APPEALED" && (
                <div className="col-span-2 flex flex-wrap items-center justify-between gap-2 rounded-lg border border-status-maintenance/40 bg-status-maintenance-soft px-3 py-2 text-[11px] font-semibold text-status-maintenance">
                  <span className="inline-flex items-center gap-1.5">
                    <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
                    Supir mengajukan banding atas penugasan ini
                  </span>
                  <Link
                    href="/drivers/schedule?tab=appeals"
                    className="underline hover:opacity-80"
                  >
                    Tinjau Banding →
                  </Link>
                </div>
              )}
              {selectedReadyAt && (
                <div className="col-span-2 flex items-center gap-1.5 border-t border-border pt-2 text-[11px] text-muted-foreground tabular-nums">
                  <Clock className="h-3.5 w-3.5 text-status-booked shrink-0" />
                  <span>
                    Unit siap dibooking lagi (+buffer {bufferMinutes} mnt):{" "}
                    <strong className="text-foreground">
                      {formatDateTimeID(selectedReadyAt.toISOString())}
                    </strong>
                  </span>
                </div>
              )}
            </div>

            {selectedBooking.approvals &&
              selectedBooking.approvals.length > 0 && (
                <div className="space-y-2 rounded-xl border border-border p-3.5">
                  <p className="font-semibold text-foreground">
                    Alur Persetujuan
                  </p>
                  <div className="space-y-1.5">
                    {selectedBooking.approvals.map((st) => (
                      <div
                        key={st.id}
                        className="flex items-center justify-between gap-2 rounded-lg bg-muted px-2.5 py-2"
                      >
                        <div className="min-w-0">
                          <p className="font-semibold text-foreground">
                            Tahap {st.step_order}:{" "}
                            {st.step_label || st.stage_type}
                          </p>
                          <p className="truncate text-[11px] text-muted-foreground">
                            {st.approver_name || st.approver_id}
                          </p>
                        </div>
                        <StatusBadge
                          status={
                            st.decision === "APPROVED"
                              ? "AVAILABLE"
                              : st.decision === "REJECTED"
                                ? "OVERDUE"
                                : "DUE_SOON"
                          }
                          label={st.decision}
                        />
                      </div>
                    ))}
                  </div>
                </div>
              )}

            {selectedBooking.driver_mode === "EXTERNAL_DRIVER" && (
              <div className="space-y-2 rounded-xl border border-status-due-soon/30 bg-status-due-soon-soft p-3.5">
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
                {piiError && <p className="text-status-overdue">{piiError}</p>}
                {piiData && (
                  <div className="space-y-2.5 rounded-lg border border-border bg-card p-3 text-[11px]">
                    <div className="space-y-0.5">
                      <p>
                        <strong>{piiData.external_driver_name}</strong> (
                        {piiData.external_driver_relation}) ·{" "}
                        <span className="tabular-nums">
                          {piiData.external_driver_phone}
                        </span>
                      </p>
                      <p className="font-mono">
                        SIM: {piiData.external_driver_license_no} (exp:{" "}
                        {piiData.external_driver_license_expiry || "-"})
                      </p>
                    </div>
                    <div className="grid grid-cols-2 gap-2">
                      {([
                        { label: "Foto KTP", url: piiData.external_driver_ktp_url },
                        { label: "Foto SIM", url: piiData.external_driver_sim_url },
                      ] as const).map((doc) => {
                        const raw = (doc.url || "").trim();
                        const canPreview =
                          raw.startsWith("/") ||
                          /^https?:\/\//i.test(raw);
                        return (
                          <div key={doc.label} className="space-y-1">
                            <p className="font-semibold text-foreground">{doc.label}</p>
                            {canPreview ? (
                              <a
                                href={resolveMediaUrl(raw)}
                                target="_blank"
                                rel="noopener noreferrer"
                                className="group block overflow-hidden rounded-lg border border-border bg-muted/40"
                              >
                                <img
                                  src={resolveMediaUrl(raw)}
                                  alt={doc.label}
                                  className="h-24 w-full object-cover transition-transform group-hover:scale-105"
                                />
                                <span className="block border-t border-border bg-card px-2 py-1 text-center text-[10px] font-medium text-primary">
                                  Klik untuk perbesar
                                </span>
                              </a>
                            ) : (
                              <p className="break-all rounded border border-border bg-muted/40 p-2 font-mono text-[10px] text-muted-foreground">
                                {raw || "-"}
                              </p>
                            )}
                          </div>
                        );
                      })}
                    </div>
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

      <DispatchBookingDrawer
        open={dispatchOpen}
        onClose={() => setDispatchOpen(false)}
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
        <div className="space-y-3">
          {confirmState &&
            confirmState.type !== "CANCELLED" &&
            needsOverrideFor(confirmState.booking) && (
              <div className="space-y-1.5 rounded-md border border-status-due-soon/40 bg-status-due-soon-soft p-3 text-xs">
                <Label htmlFor="board-override-reason">
                  Alasan Override GA (Wajib)
                </Label>
                <Textarea
                  id="board-override-reason"
                  placeholder="Contoh: Disetujui lisan/WA oleh atasan atau Direktur..."
                  value={overrideReason}
                  onChange={(e) => setOverrideReason(e.target.value)}
                  required
                />
              </div>
            )}
          <div className="space-y-1.5">
            <Label htmlFor="board-action-reason">
              Alasan{" "}
              {confirmState?.type === "CANCELLED" ? "(Wajib)" : "(Opsional)"}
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
        </div>
      </ConfirmDialog>

      <BookingCreateDialog
        open={createOpen}
        onClose={() => {
          setCreateOpen(false);
          setCreateDefaultRange(null);
        }}
        defaultVehicleId={createVehicleId}
        defaultStartTime={createDefaultRange?.start}
        defaultEndTime={createDefaultRange?.end}
        onSuccess={loadBoard}
      />

      <VehicleUsageHistoryDrawer
        vehicleId={usageHistoryVehicleId}
        onClose={() => setUsageHistoryVehicleId(null)}
      />

      <EmergencyOverrideDrawer
        open={emgOpen}
        onClose={() => setEmgOpen(false)}
        onSuccess={(created) => {
          const bCount = created.preempted_bookings?.length ?? 0;
          const aCount = created.preempted_driver_assignments?.length ?? 0;
          setInfoMsg(
            `Emergency Override ${created.booking_code} aktif (QR: ${
              created.gate_pass_qr || "-"
            }). ${
              bCount + aCount > 0
                ? `${bCount} booking & ${aCount} penugasan supir bentrok dibatalkan otomatis.`
                : "Tidak ada jadwal bentrok yang perlu dibatalkan."
            }`
          );
          loadBoard();
        }}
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
