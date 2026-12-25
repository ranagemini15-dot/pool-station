"use client";

import * as React from "react";
import {
  Calendar as CalendarIcon,
  Car,
  ChevronLeft,
  ChevronRight,
  GripHorizontal,
  Lock,
  Plus,
  UserCheck,
  UserRound,
} from "lucide-react";
import type {
  AvailableDriver,
  Booking,
  DriverAssignment,
  DriverScheduleView,
} from "@/lib/types";
import {
  type BoardViewMode,
  type PositionedSlot,
  type TimelineDragMode,
  buildSlotDefaultRange,
  computeDraggedRange,
  computeDurationLabel,
  formatShortDay2ID,
  formatShortDayID,
  formatSlotRangeLabel,
  formatTimeHM,
  getBoardWindow,
  getMonthCalendarGrid,
  isSameLocalDay,
  isWeekendDay,
  parseLocalDate,
  projectGenericIntervalsToLanes,
  projectIntervalToTrack,
  shiftAnchorDate,
} from "@/lib/board-timeline";
import { cn, toLocalDateInputValue } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { StatusBadge } from "@/components/ui/StatusBadge";

export type DriverCalendarItem =
  | {
      kind: "assignment";
      id: string;
      driverId: string;
      driverName: string;
      requesterName: string;
      vehicleLabel: string;
      destination: string;
      startTime: string;
      endTime: string;
      status: DriverAssignment["status"];
      raw: DriverAssignment;
    }
  | {
      kind: "booking";
      id: string;
      driverId: string;
      driverName: string;
      requesterName: string;
      vehicleLabel: string;
      destination: string;
      startTime: string;
      endTime: string;
      status: Booking["status"];
      raw: Booking;
    };

interface DriverInteractiveCalendarProps {
  mode: "timeline" | "calendar";
  drivers: AvailableDriver[];
  items: DriverCalendarItem[];
  schedules: DriverScheduleView[];
  canEdit: boolean;
  saving: boolean;
  isBlockingAbsence: (s: DriverScheduleView) => boolean;
  onCreateAtSlot: (params: {
    driverId?: string;
    startLocal: string;
    endLocal: string;
  }) => void;
  onSelectItem: (item: DriverCalendarItem) => void;
  onRescheduleAssignment: (
    assignment: DriverAssignment,
    nextStart: Date,
    nextEnd: Date,
    nextDriverId?: string
  ) => Promise<void>;
  onRescheduleBooking: (
    booking: Booking,
    nextStart: Date,
    nextEnd: Date
  ) => Promise<void>;
}

const DAY_HOURS = Array.from({ length: 24 }, (_, i) => i);
const WEEKDAY_LABELS = ["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"];
const LANE_HEIGHT_PX = 42;
const LANE_GAP_PX = 6;
const TRACK_PAD_Y_PX = 8;

const MONTH_FORMATTER = new Intl.DateTimeFormat("id-ID", {
  month: "long",
  year: "numeric",
});

function isItemLocked(item: DriverCalendarItem): boolean {
  if (item.status === "IN_PROGRESS" || item.status === "CHECKED_OUT") {
    return true;
  }
  return item.raw.driver_ack_status === "CONFIRMED";
}

function getItemDragCaps(
  item: DriverCalendarItem,
  canEdit: boolean,
  saving: boolean
) {
  if (!canEdit || saving) {
    return { move: false, resizeStart: false, resizeEnd: false, allowDriverSwap: false };
  }
  const locked = isItemLocked(item);
  if (item.kind === "assignment") {
    if (item.status === "SCHEDULED" && !locked) {
      return { move: true, resizeStart: true, resizeEnd: true, allowDriverSwap: true };
    }
    if (item.status === "IN_PROGRESS") {
      return { move: false, resizeStart: false, resizeEnd: true, allowDriverSwap: false };
    }
    return { move: false, resizeStart: false, resizeEnd: false, allowDriverSwap: false };
  }
  // Pool booking assigned to internal driver
  if ((item.status === "PENDING_APPROVAL" || item.status === "APPROVED") && !locked) {
    return { move: true, resizeStart: true, resizeEnd: true, allowDriverSwap: false };
  }
  if (item.status === "CHECKED_OUT") {
    return { move: false, resizeStart: false, resizeEnd: true, allowDriverSwap: false };
  }
  return { move: false, resizeStart: false, resizeEnd: false, allowDriverSwap: false };
}

function getItemStyleClass(item: DriverCalendarItem): string {
  if (item.kind === "assignment") {
    if (item.status === "IN_PROGRESS") {
      return "bg-status-due-soon text-foreground border-status-due-soon";
    }
    if (item.status === "COMPLETED") {
      return "bg-status-available-soft text-status-available border-status-available/40";
    }
    if (item.status === "CANCELLED") {
      return "bg-muted text-muted-foreground border-border line-through opacity-60";
    }
    return "bg-status-due-soon-soft text-status-due-soon border-status-due-soon/60";
  }
  if (item.status === "CHECKED_OUT") {
    return "bg-status-booked text-primary-foreground border-status-booked";
  }
  if (item.status === "PENDING_APPROVAL") {
    return "bg-status-maintenance-soft text-status-maintenance border-dashed border-status-maintenance/70";
  }
  if (item.status === "COMPLETED" || item.status === "CHECKED_IN") {
    return "bg-status-available-soft text-status-available border-status-available/40";
  }
  return "bg-status-booked-soft text-status-booked border-status-booked/60";
}

function getMonthChipClass(item: DriverCalendarItem): string {
  if (item.kind === "assignment") {
    if (item.status === "IN_PROGRESS") {
      return "bg-status-due-soon text-foreground border-status-due-soon";
    }
    if (item.status === "COMPLETED") {
      return "bg-status-available-soft text-status-available border-status-available/40";
    }
    return "bg-status-due-soon-soft text-status-due-soon border-status-due-soon/50";
  }
  if (item.status === "CHECKED_OUT") {
    return "bg-status-booked text-primary-foreground border-status-booked";
  }
  return "bg-status-booked-soft text-status-booked border-status-booked/50";
}

function shiftDatePreservingTime(source: Date, targetDay: Date): Date {
  return new Date(
    targetDay.getFullYear(),
    targetDay.getMonth(),
    targetDay.getDate(),
    source.getHours(),
    source.getMinutes(),
    source.getSeconds(),
    0
  );
}

function getStartOfLocalDay(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, 0, 0, 0);
}

function isPastLocalDate(day: Date, now: Date): boolean {
  return getStartOfLocalDay(day).getTime() < getStartOfLocalDay(now).getTime();
}

function isPastLocalHour(day: Date, hour: number, now: Date): boolean {
  const hourEnd = new Date(
    day.getFullYear(),
    day.getMonth(),
    day.getDate(),
    hour + 1,
    0,
    0,
    0
  );
  return hourEnd.getTime() <= now.getTime();
}

export function DriverInteractiveCalendar({
  mode,
  drivers,
  items,
  schedules,
  canEdit,
  saving,
  isBlockingAbsence,
  onCreateAtSlot,
  onSelectItem,
  onRescheduleAssignment,
  onRescheduleBooking,
}: DriverInteractiveCalendarProps) {
  const [viewMode, setViewMode] = React.useState<BoardViewMode>("week");
  const [selectedDate, setSelectedDate] = React.useState(() =>
    toLocalDateInputValue()
  );
  const [nowTick, setNowTick] = React.useState<Date>(() => new Date());

  // Pointer drag state for timeline view
  const [dragState, setDragState] = React.useState<{
    item: DriverCalendarItem;
    dragMode: TimelineDragMode;
    origStart: Date;
    origEnd: Date;
    origDriverId: string;
    targetDriverId: string;
    allowDriverSwap: boolean;
    pointerStartX: number;
    pointerStartY: number;
    trackWidth: number;
    hasMoved: boolean;
    previewStart: Date;
    previewEnd: Date;
    clientX: number;
    clientY: number;
  } | null>(null);
  const suppressNextClickRef = React.useRef(false);
  const dragStateRef = React.useRef(dragState);
  dragStateRef.current = dragState;

  // Month drag-and-drop state
  const [draggingMonthItem, setDraggingMonthItem] =
    React.useState<DriverCalendarItem | null>(null);
  const [dropTargetDateKey, setDropTargetDateKey] = React.useState<string | null>(
    null
  );
  const [dayOverflowDate, setDayOverflowDate] = React.useState<Date | null>(null);

  React.useEffect(() => {
    const id = window.setInterval(() => setNowTick(new Date()), 60000);
    return () => window.clearInterval(id);
  }, []);

  const boardWindow = React.useMemo(
    () => getBoardWindow(viewMode, selectedDate),
    [viewMode, selectedDate]
  );

  const nowPercent = React.useMemo(() => {
    if (nowTick < boardWindow.start || nowTick > boardWindow.end) return null;
    return (
      ((nowTick.getTime() - boardWindow.start.getTime()) / boardWindow.totalMs) *
      100
    );
  }, [nowTick, boardWindow]);

  const anchorDate = React.useMemo(
    () => parseLocalDate(selectedDate),
    [selectedDate]
  );

  const monthGrid = React.useMemo(
    () => getMonthCalendarGrid(anchorDate),
    [anchorDate]
  );

  const driverNameMap = React.useMemo(
    () => new Map(drivers.map((d) => [d.driver_id, d.full_name])),
    [drivers]
  );

  // Group items by driver_id
  const itemsByDriver = React.useMemo(() => {
    const map = new Map<string, DriverCalendarItem[]>();
    for (const it of items) {
      if (it.status === "CANCELLED") continue;
      const list = map.get(it.driverId) ?? [];
      list.push(it);
      map.set(it.driverId, list);
    }
    return map;
  }, [items]);

  // Group HRIS schedules by driver_id
  const schedulesByDriver = React.useMemo(() => {
    const map = new Map<string, DriverScheduleView[]>();
    for (const s of schedules) {
      if (s.schedule_type === "SHIFT") continue;
      const list = map.get(s.driver_id) ?? [];
      list.push(s);
      map.set(s.driver_id, list);
    }
    return map;
  }, [schedules]);

  // Global pointer listeners for timeline drag/resize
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

      const rawDeltaMs = (dx / Math.max(1, curr.trackWidth)) * boardWindow.totalMs;
      let nextRange = computeDraggedRange(
        curr.origStart,
        curr.origEnd,
        curr.dragMode,
        rawDeltaMs,
        viewMode
      );

      // Cegah memindahkan / menggeser waktu mulai ke tanggal yang sudah lewat
      if (
        (curr.dragMode === "move" || curr.dragMode === "resize-start") &&
        !isPastLocalDate(curr.origStart, nowTick) &&
        isPastLocalDate(nextRange.start, nowTick)
      ) {
        const todayStart = getStartOfLocalDay(nowTick);
        if (curr.dragMode === "move") {
          const durationMs = curr.origEnd.getTime() - curr.origStart.getTime();
          const clampedStart = new Date(
            todayStart.getFullYear(),
            todayStart.getMonth(),
            todayStart.getDate(),
            curr.origStart.getHours(),
            curr.origStart.getMinutes(),
            curr.origStart.getSeconds(),
            0
          );
          nextRange = {
            start: clampedStart,
            end: new Date(clampedStart.getTime() + durationMs),
          };
        } else {
          nextRange = {
            start: todayStart,
            end: nextRange.end,
          };
        }
      }

      let nextDriverId = curr.origDriverId;
      if (curr.dragMode === "move" && curr.allowDriverSwap) {
        const els = document.elementsFromPoint(e.clientX, e.clientY);
        for (const el of els) {
          const rowId = (el as HTMLElement).getAttribute?.(
            "data-driver-row-id"
          );
          if (rowId && drivers.some((d) => d.driver_id === rowId)) {
            nextDriverId = rowId;
            break;
          }
        }
      }

      setDragState({
        ...curr,
        hasMoved: true,
        previewStart: nextRange.start,
        previewEnd: nextRange.end,
        targetDriverId: nextDriverId,
        clientX: e.clientX,
        clientY: e.clientY,
      });
    };

    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") setDragState(null);
    };

    const handleUp = async () => {
      const curr = dragStateRef.current;
      setDragState(null);
      if (!curr || !curr.hasMoved) return;

      suppressNextClickRef.current = true;
      window.setTimeout(() => {
        suppressNextClickRef.current = false;
      }, 150);

      const timeChanged =
        Math.abs(curr.previewStart.getTime() - curr.origStart.getTime()) >=
          60_000 ||
        Math.abs(curr.previewEnd.getTime() - curr.origEnd.getTime()) >= 60_000;
      const driverChanged = curr.targetDriverId !== curr.origDriverId;
      if (!timeChanged && !driverChanged) return;

      if (curr.item.kind === "assignment") {
        await onRescheduleAssignment(
          curr.item.raw,
          curr.previewStart,
          curr.previewEnd,
          driverChanged ? curr.targetDriverId : undefined
        );
      } else {
        await onRescheduleBooking(
          curr.item.raw,
          curr.previewStart,
          curr.previewEnd
        );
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
  }, [
    dragActive,
    boardWindow.totalMs,
    viewMode,
    drivers,
    nowTick,
    onRescheduleAssignment,
    onRescheduleBooking,
  ]);

  const startDrag = (
    e: React.PointerEvent,
    dragMode: TimelineDragMode,
    slot: PositionedSlot<DriverCalendarItem>,
    allowDriverSwap: boolean
  ) => {
    const trackEl = (e.currentTarget as HTMLElement).closest(
      "[data-driver-row-id]"
    ) as HTMLElement | null;
    const trackWidth = trackEl?.getBoundingClientRect().width || 800;
    const origStart = new Date(slot.item.startTime);
    const origEnd = new Date(slot.item.endTime);
    setDragState({
      item: slot.item,
      dragMode,
      origStart,
      origEnd,
      origDriverId: slot.item.driverId,
      targetDriverId: slot.item.driverId,
      allowDriverSwap,
      pointerStartX: e.clientX,
      pointerStartY: e.clientY,
      trackWidth,
      hasMoved: false,
      previewStart: origStart,
      previewEnd: origEnd,
      clientX: e.clientX,
      clientY: e.clientY,
    });
  };

  const shiftMonth = (delta: number) => {
    const d = new Date(
      anchorDate.getFullYear(),
      anchorDate.getMonth() + delta,
      1,
      0,
      0,
      0,
      0
    );
    setSelectedDate(toLocalDateInputValue(d));
  };

  const handleMonthDropOnDate = async (targetDay: Date) => {
    setDropTargetDateKey(null);
    const dragged = draggingMonthItem;
    setDraggingMonthItem(null);
    if (!dragged || !canEdit || saving) return;
    if (isPastLocalDate(targetDay, nowTick)) return;

    const origStart = new Date(dragged.startTime);
    const origEnd = new Date(dragged.endTime);
    const durationMs = Math.max(15 * 60 * 1000, origEnd.getTime() - origStart.getTime());
    const nextStart = shiftDatePreservingTime(origStart, targetDay);
    const nextEnd = new Date(nextStart.getTime() + durationMs);

    if (Math.abs(nextStart.getTime() - origStart.getTime()) < 60_000) return;

    if (dragged.kind === "assignment") {
      await onRescheduleAssignment(dragged.raw, nextStart, nextEnd);
    } else {
      await onRescheduleBooking(dragged.raw, nextStart, nextEnd);
    }
  };

  // Pre-index entries per date cell for Month Calendar (avoids O(42 * N) filtering on every hover/drag render)
  const monthEntriesByDateKey = React.useMemo(() => {
    const map = new Map<
      string,
      { dayItems: DriverCalendarItem[]; dayAbsences: DriverScheduleView[] }
    >();
    const activeItems = items.filter((it) => it.status !== "CANCELLED");
    const blockingAbsences = schedules.filter((s) => isBlockingAbsence(s));

    for (const day of monthGrid.gridDays) {
      const key = toLocalDateInputValue(day);
      const dayStart = new Date(
        day.getFullYear(),
        day.getMonth(),
        day.getDate(),
        0,
        0,
        0,
        0
      );
      const dayEnd = new Date(
        day.getFullYear(),
        day.getMonth(),
        day.getDate(),
        23,
        59,
        59,
        999
      );
      const dayItems = activeItems.filter((it) => {
        const s = new Date(it.startTime);
        const e = new Date(it.endTime);
        return s <= dayEnd && e >= dayStart;
      });
      const dayAbsences = blockingAbsences.filter((s) => {
        const start = new Date(s.start_time);
        const end = new Date(s.end_time);
        return start <= dayEnd && end >= dayStart;
      });
      map.set(key, { dayItems, dayAbsences });
    }
    return map;
  }, [monthGrid.gridDays, items, schedules, isBlockingAbsence]);

  const getDayEntries = (day: Date) =>
    monthEntriesByDateKey.get(toLocalDateInputValue(day)) ?? {
      dayItems: [] as DriverCalendarItem[],
      dayAbsences: [] as DriverScheduleView[],
    };

  // ----------------------
  // MONTH CALENDAR VIEW
  // ----------------------
  if (mode === "calendar") {
    const overflowEntries = dayOverflowDate ? getDayEntries(dayOverflowDate) : null;
    return (
      <div className="space-y-3">
        <div className="flex flex-wrap items-center justify-between gap-2 px-4 pt-3">
          <div className="flex items-center gap-2">
            <Button
              size="sm"
              variant="outline"
              className="h-8 px-2"
              onClick={() => shiftMonth(-1)}
            >
              <ChevronLeft className="h-4 w-4" />
            </Button>
            <Button
              size="sm"
              variant="outline"
              className="h-8 px-3 text-xs"
              onClick={() => setSelectedDate(toLocalDateInputValue())}
            >
              Bulan Ini
            </Button>
            <Button
              size="sm"
              variant="outline"
              className="h-8 px-2"
              onClick={() => shiftMonth(1)}
            >
              <ChevronRight className="h-4 w-4" />
            </Button>
            <h3 className="ml-1 font-heading text-sm font-semibold capitalize text-foreground">
              {MONTH_FORMATTER.format(anchorDate)}
            </h3>
          </div>

          <div className="flex flex-wrap items-center gap-3 text-[11px] text-muted-foreground">
            <span className="inline-flex items-center gap-1">
              <span className="h-2.5 w-2.5 rounded-sm border border-status-due-soon/60 bg-status-due-soon-soft" />
              Non-Pool
            </span>
            <span className="inline-flex items-center gap-1">
              <span className="h-2.5 w-2.5 rounded-sm border border-status-booked/60 bg-status-booked-soft" />
              Booking Pool
            </span>
            <span className="inline-flex items-center gap-1">
              <span className="h-2.5 w-2.5 rounded-sm border border-status-overdue/50 bg-status-overdue-soft" />
              Cuti/Sakit/Izin
            </span>
          </div>
        </div>

        <div className="overflow-x-auto border-t border-border">
          <div className="min-w-[840px]">
            <div className="grid grid-cols-7 border-b border-border bg-muted/60 text-center text-[11px] font-semibold uppercase tracking-wide text-muted-foreground">
              {WEEKDAY_LABELS.map((label, idx) => (
                <div
                  key={label}
                  className={cn(
                    "border-r border-border/50 py-2 last:border-r-0",
                    idx >= 5 && "text-status-due-soon"
                  )}
                >
                  {label}
                </div>
              ))}
            </div>

            <div className="grid grid-cols-7 divide-x divide-y divide-border/70">
              {monthGrid.gridDays.map((day) => {
                const dateKey = toLocalDateInputValue(day);
                const isCurrentMonth =
                  day.getMonth() === anchorDate.getMonth();
                const isToday = isSameLocalDay(day, nowTick);
                const isPast = isPastLocalDate(day, nowTick);
                const isWeekend = isWeekendDay(day);
                const isDropTarget = !isPast && dropTargetDateKey === dateKey;
                const { dayItems, dayAbsences } = getDayEntries(day);
                const visibleItems = dayItems.slice(0, 3);
                const remainingCount = dayItems.length - visibleItems.length;

                return (
                  <div
                    key={dateKey}
                    onDragOver={(e) => {
                      if (!draggingMonthItem || isPast) return;
                      e.preventDefault();
                      if (dropTargetDateKey !== dateKey) {
                        setDropTargetDateKey(dateKey);
                      }
                    }}
                    onDragLeave={() => {
                      if (dropTargetDateKey === dateKey) {
                        setDropTargetDateKey(null);
                      }
                    }}
                    onDrop={(e) => {
                      if (isPast) return;
                      e.preventDefault();
                      handleMonthDropOnDate(day);
                    }}
                    className={cn(
                      "group/day flex min-h-[124px] flex-col gap-1 p-1.5 transition-colors",
                      !isCurrentMonth && "bg-muted/35 opacity-65",
                      isPast && "bg-muted/55 opacity-70",
                      isCurrentMonth && !isPast && isWeekend && "bg-muted/40",
                      isToday && "bg-accent/25",
                      isDropTarget && "bg-accent/60 ring-2 ring-inset ring-primary"
                    )}
                  >
                    <div className="flex items-center justify-between gap-1">
                      <span
                        className={cn(
                          "inline-flex h-6 min-w-6 items-center justify-center rounded-full px-1.5 text-xs font-semibold tabular-nums",
                          isToday
                            ? "bg-primary text-primary-foreground"
                            : isPast
                              ? "text-muted-foreground/80"
                              : isCurrentMonth
                                ? "text-foreground"
                                : "text-muted-foreground"
                        )}
                      >
                        {day.getDate()}
                      </span>
                      {canEdit && !isPast && (
                        <button
                          type="button"
                          title={`Tugaskan supir pada ${formatShortDayID(day)}`}
                          onClick={() => {
                            const r = buildSlotDefaultRange(day, "month");
                            onCreateAtSlot({
                              startLocal: r.startLocal,
                              endLocal: r.endLocal,
                            });
                          }}
                          className="inline-flex h-5 w-5 items-center justify-center rounded text-primary opacity-0 transition-opacity hover:bg-accent group-hover/day:opacity-100"
                        >
                          <Plus className="h-3.5 w-3.5" />
                        </button>
                      )}
                    </div>

                    <div className="flex flex-col gap-1">
                      {visibleItems.map((it) => {
                        const caps = getItemDragCaps(it, canEdit, saving);
                        const canDragChip =
                          caps.move &&
                          !(it.kind === "booking" && it.status === "CHECKED_OUT");
                        return (
                          <button
                            key={`${it.kind}-${it.id}`}
                            type="button"
                            draggable={canDragChip}
                            onDragStart={() => setDraggingMonthItem(it)}
                            onDragEnd={() => {
                              setDraggingMonthItem(null);
                              setDropTargetDateKey(null);
                            }}
                            onClick={() => onSelectItem(it)}
                            title={`${it.driverName} · ${it.destination} (${formatSlotRangeLabel(
                              new Date(it.startTime),
                              new Date(it.endTime)
                            )})${canDragChip ? " — drag ke tanggal lain untuk pindah jadwal" : ""}`}
                            className={cn(
                              "flex w-full items-center gap-1 truncate rounded border px-1.5 py-0.5 text-left text-[10px] font-medium transition-opacity hover:opacity-90",
                              canDragChip && "cursor-grab active:cursor-grabbing",
                              getMonthChipClass(it)
                            )}
                          >
                            {it.kind === "assignment" ? (
                              <UserCheck className="h-2.5 w-2.5 shrink-0" />
                            ) : (
                              <Car className="h-2.5 w-2.5 shrink-0" />
                            )}
                            {isItemLocked(it) && (
                              <Lock className="h-2.5 w-2.5 shrink-0 opacity-85" />
                            )}
                            <span className="truncate">
                              {formatTimeHM(new Date(it.startTime))}{" "}
                              {it.driverName}
                            </span>
                          </button>
                        );
                      })}

                      {remainingCount > 0 && (
                        <button
                          type="button"
                          onClick={() => setDayOverflowDate(day)}
                          className="rounded px-1 py-0.5 text-left text-[10px] font-semibold text-primary hover:bg-accent"
                        >
                          +{remainingCount} jadwal lainnya
                        </button>
                      )}

                      {dayAbsences.length > 0 && (
                        <div className="mt-0.5 flex flex-wrap gap-1">
                          {dayAbsences.slice(0, 2).map((abs) => (
                            <span
                              key={abs.id}
                              title={`${abs.driver_name}: ${abs.schedule_type}${abs.notes ? ` — ${abs.notes}` : ""}`}
                              className="inline-flex max-w-full items-center truncate rounded border border-status-overdue/30 bg-status-overdue-soft px-1 py-0 text-[9px] font-semibold text-status-overdue"
                            >
                              {abs.schedule_type}: {abs.driver_name.split(" ")[0]}
                            </span>
                          ))}
                          {dayAbsences.length > 2 && (
                            <span className="text-[9px] text-status-overdue">
                              +{dayAbsences.length - 2}
                            </span>
                          )}
                        </div>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </div>

        <p className="px-4 pb-3 text-[11px] text-muted-foreground">
          Tip kalender: arahkan kursor ke tanggal hari ini atau mendatang lalu klik <strong>+</strong> untuk menjadwalkan supir ·
          drag kartu jadwal ke tanggal aktif lain untuk memindahkan hari (tanggal yang sudah lewat dikunci).
        </p>

        {/* Overflow Day Summary Drawer */}
        <DrawerModal
          open={Boolean(dayOverflowDate)}
          onClose={() => setDayOverflowDate(null)}
          title={
            dayOverflowDate
              ? `Jadwal Supir — ${formatShortDayID(dayOverflowDate)}`
              : ""
          }
          size="md"
        >
          {overflowEntries && (
            <div className="space-y-4">
              <div className="space-y-2">
                {overflowEntries.dayItems.map((it) => (
                  <button
                    key={`${it.kind}-${it.id}`}
                    type="button"
                    onClick={() => {
                      setDayOverflowDate(null);
                      onSelectItem(it);
                    }}
                    className="flex w-full items-start justify-between gap-3 rounded-lg border border-border bg-card p-3 text-left transition-colors hover:bg-secondary/40"
                  >
                    <div className="min-w-0 space-y-0.5 text-xs">
                      <p className="font-semibold text-foreground">
                        {it.driverName} · {it.kind === "assignment" ? "Non-Pool" : "Booking Pool"}
                      </p>
                      <p className="truncate text-muted-foreground">
                        {it.destination} ({it.vehicleLabel})
                      </p>
                      <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                        {formatSlotRangeLabel(
                          new Date(it.startTime),
                          new Date(it.endTime)
                        )}
                      </p>
                    </div>
                    <StatusBadge status={it.status} />
                  </button>
                ))}
              </div>
              {canEdit &&
                dayOverflowDate &&
                !isPastLocalDate(dayOverflowDate, nowTick) && (
                  <Button
                    size="sm"
                    variant="accent"
                    onClick={() => {
                      const r = buildSlotDefaultRange(dayOverflowDate, "month");
                      setDayOverflowDate(null);
                      onCreateAtSlot({
                        startLocal: r.startLocal,
                        endLocal: r.endLocal,
                      });
                    }}
                  >
                    <Plus className="h-3.5 w-3.5" />
                    Tambah Penugasan di Tanggal Ini
                  </Button>
                )}
            </div>
          )}
        </DrawerModal>
      </div>
    );
  }

  // ----------------------
  // INTERACTIVE TIMELINE VIEW (DAY / WEEK / MONTH)
  // ----------------------
  return (
    <div className="space-y-2">
      {/* Toolbar */}
      <div className="flex flex-wrap items-center justify-between gap-3 px-4 pt-3">
        <div className="flex flex-wrap items-center gap-2">
          <div className="inline-flex rounded-lg border border-border bg-muted/60 p-0.5">
            {(["day", "week", "month"] as BoardViewMode[]).map((vm) => (
              <button
                key={vm}
                type="button"
                onClick={() => setViewMode(vm)}
                className={cn(
                  "rounded-md px-2.5 py-1 text-xs font-semibold transition-colors",
                  viewMode === vm
                    ? "bg-card text-primary shadow-sm"
                    : "text-muted-foreground hover:text-foreground"
                )}
              >
                {vm === "day" ? "Hari" : vm === "week" ? "Minggu" : "Bulan"}
              </button>
            ))}
          </div>

          <div className="inline-flex items-center gap-1">
            <Button
              size="sm"
              variant="outline"
              className="h-8 px-2"
              onClick={() =>
                setSelectedDate(shiftAnchorDate(viewMode, selectedDate, -1))
              }
            >
              <ChevronLeft className="h-4 w-4" />
            </Button>
            <Button
              size="sm"
              variant="outline"
              className="h-8 px-2.5 text-xs"
              onClick={() => setSelectedDate(toLocalDateInputValue())}
            >
              Hari Ini
            </Button>
            <Button
              size="sm"
              variant="outline"
              className="h-8 px-2"
              onClick={() =>
                setSelectedDate(shiftAnchorDate(viewMode, selectedDate, 1))
              }
            >
              <ChevronRight className="h-4 w-4" />
            </Button>
          </div>

          <Input
            type="date"
            value={selectedDate}
            onChange={(e) => {
              if (e.target.value) setSelectedDate(e.target.value);
            }}
            className="h-8 w-40 text-xs tabular-nums"
          />

          <span className="inline-flex items-center gap-1.5 text-xs font-semibold text-foreground">
            <CalendarIcon className="h-3.5 w-3.5 text-primary" />
            {boardWindow.label}
          </span>
        </div>

        <div className="flex flex-wrap items-center gap-3 text-[11px] text-muted-foreground">
          <span className="inline-flex items-center gap-1">
            <span className="h-2.5 w-4 rounded-sm border border-status-due-soon/60 bg-status-due-soon-soft" />
            Supir Saja (Non-Pool)
          </span>
          <span className="inline-flex items-center gap-1">
            <span className="h-2.5 w-4 rounded-sm border border-status-booked/60 bg-status-booked-soft" />
            Booking Mobil Pool
          </span>
          <span className="inline-flex items-center gap-1">
            <span className="h-2.5 w-4 rounded-sm border border-status-overdue/40 bg-status-overdue-soft" />
            Cuti/Sakit/Izin
          </span>
        </div>
      </div>

      {/* Scrollable Timeline Matrix */}
      <div className="overflow-x-auto border-t border-border">
        <div
          className={cn(
            viewMode === "day"
              ? "min-w-[1100px]"
              : viewMode === "week"
                ? "min-w-[980px]"
                : "min-w-[1260px]"
          )}
        >
          {/* Header Row */}
          <div className="sticky top-0 z-30 grid grid-cols-[220px_1fr] border-b border-border bg-muted/90 backdrop-blur-sm">
            <div className="sticky left-0 z-40 flex items-center justify-between border-r border-border bg-muted px-3 py-2.5 text-xs font-semibold text-foreground">
              <span>Supir Internal ({drivers.length})</span>
              <GripHorizontal className="h-3.5 w-3.5 text-muted-foreground" />
            </div>

            <div>
              {viewMode === "day" && (
                <div
                  style={{ gridTemplateColumns: "repeat(24, minmax(0, 1fr))" }}
                  className="grid"
                >
                  {DAY_HOURS.map((hour) => (
                    <div
                      key={hour}
                      className={cn(
                        "border-r border-border/50 py-2 text-center text-[10px] font-medium tabular-nums text-muted-foreground last:border-r-0",
                        (hour < 6 || hour >= 20) && "bg-muted/70"
                      )}
                    >
                      {String(hour).padStart(2, "0")}
                    </div>
                  ))}
                </div>
              )}

              {viewMode === "week" && (
                <div className="grid grid-cols-7">
                  {boardWindow.days.map((day) => {
                    const today = isSameLocalDay(day, nowTick);
                    return (
                      <div
                        key={toLocalDateInputValue(day)}
                        className={cn(
                          "border-r border-border/60 py-2 text-center text-xs last:border-r-0",
                          today
                            ? "bg-accent/60 font-bold text-primary"
                            : isWeekendDay(day)
                              ? "bg-muted/70 text-muted-foreground"
                              : "font-medium text-foreground"
                        )}
                      >
                        {formatShortDayID(day)}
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
                  className="grid"
                >
                  {boardWindow.days.map((day) => {
                    const today = isSameLocalDay(day, nowTick);
                    return (
                      <div
                        key={toLocalDateInputValue(day)}
                        className={cn(
                          "border-r border-border/50 py-1.5 text-center text-[10px] font-medium tabular-nums last:border-r-0",
                          today
                            ? "bg-accent/60 font-bold text-primary"
                            : isWeekendDay(day)
                              ? "bg-muted/70 text-muted-foreground"
                              : "text-foreground"
                        )}
                      >
                        {formatShortDay2ID(day)}
                      </div>
                    );
                  })}
                </div>
              )}
            </div>
          </div>

          {/* Driver Rows */}
          {drivers.length === 0 ? (
            <div className="px-4 py-10 text-center text-xs text-muted-foreground">
              Tidak ada supir internal untuk ditampilkan.
            </div>
          ) : (
            <div className="divide-y divide-border">
              {drivers.map((driver) => {
                const driverItems = itemsByDriver.get(driver.driver_id) ?? [];
                const { slots, laneCount } = projectGenericIntervalsToLanes(
                  driverItems.map((it) => ({
                    item: it,
                    start: new Date(it.startTime),
                    end: new Date(it.endTime),
                  })),
                  boardWindow
                );
                const driverScheds = schedulesByDriver.get(driver.driver_id) ?? [];
                const rowHeightPx =
                  TRACK_PAD_Y_PX * 2 +
                  laneCount * LANE_HEIGHT_PX +
                  (laneCount - 1) * LANE_GAP_PX;

                const isDropDriverRow =
                  Boolean(dragState?.hasMoved) &&
                  dragState?.targetDriverId === driver.driver_id &&
                  dragState?.targetDriverId !== dragState?.origDriverId;

                return (
                  <div
                    key={driver.driver_id}
                    className="grid grid-cols-[220px_1fr]"
                  >
                    {/* Sticky Driver Meta */}
                    <div className="sticky left-0 z-20 flex items-center gap-2.5 border-r border-border bg-card px-3 py-2">
                      <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-secondary text-primary">
                        <UserRound className="h-4 w-4" />
                      </span>
                      <div className="min-w-0">
                        <p className="truncate text-xs font-semibold text-foreground">
                          {driver.full_name}
                        </p>
                        <p className="truncate font-mono text-[10px] text-muted-foreground tabular-nums">
                          {driver.employee_id} · SIM {driver.sim_type || "A"}
                        </p>
                        <p className="text-[10px] text-muted-subtle tabular-nums">
                          {slots.length > 0
                            ? `${slots.length} jadwal aktif`
                            : "Bebas jadwal"}
                        </p>
                      </div>
                    </div>

                    {/* Interactive Track */}
                    <div
                      data-driver-row-id={driver.driver_id}
                      style={{ minHeight: `${rowHeightPx}px` }}
                      className={cn(
                        "relative bg-card transition-colors",
                        isDropDriverRow &&
                          "bg-accent/30 ring-2 ring-inset ring-primary/60"
                      )}
                    >
                      {/* Interactive background grid */}
                      {viewMode === "day" && (
                        <div
                          style={{
                            gridTemplateColumns: "repeat(24, minmax(0, 1fr))",
                          }}
                          className="absolute inset-0 grid"
                        >
                          {DAY_HOURS.map((hour) => {
                            const label = `${String(hour).padStart(2, "0")}:00`;
                            const isPastSlot =
                              isPastLocalDate(anchorDate, nowTick) ||
                              isPastLocalHour(anchorDate, hour, nowTick);
                            return canEdit && !isPastSlot ? (
                              <button
                                key={hour}
                                type="button"
                                title={`Tugaskan ${driver.full_name} pukul ${label}`}
                                onClick={() => {
                                  const r = buildSlotDefaultRange(
                                    anchorDate,
                                    "day",
                                    hour
                                  );
                                  onCreateAtSlot({
                                    driverId: driver.driver_id,
                                    startLocal: r.startLocal,
                                    endLocal: r.endLocal,
                                  });
                                }}
                                className={cn(
                                  "group/cell flex items-start justify-center border-r border-border/50 pt-1 transition-colors last:border-r-0 hover:bg-accent/65",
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
                                  isPastSlot
                                    ? "bg-muted/60"
                                    : hour < 6 || hour >= 20
                                      ? "bg-muted/45"
                                      : ""
                                )}
                              />
                            );
                          })}
                        </div>
                      )}

                      {viewMode === "week" && (
                        <div className="absolute inset-0 grid grid-cols-7">
                          {boardWindow.days.map((day) => {
                            const key = toLocalDateInputValue(day);
                            const isPast = isPastLocalDate(day, nowTick);
                            return canEdit && !isPast ? (
                              <button
                                key={key}
                                type="button"
                                title={`Tugaskan ${driver.full_name} — ${formatShortDayID(day)} (08:00–17:00)`}
                                onClick={() => {
                                  const r = buildSlotDefaultRange(day, "week");
                                  onCreateAtSlot({
                                    driverId: driver.driver_id,
                                    startLocal: r.startLocal,
                                    endLocal: r.endLocal,
                                  });
                                }}
                                className={cn(
                                  "group/cell relative flex items-start justify-end border-r border-border/60 p-1 transition-colors last:border-r-0 hover:bg-accent/60",
                                  isSameLocalDay(day, nowTick)
                                    ? "bg-accent/30"
                                    : isWeekendDay(day)
                                      ? "bg-muted/50"
                                      : ""
                                )}
                              >
                                <span className="inline-flex items-center gap-0.5 rounded bg-card/90 px-1 py-0.5 text-[10px] font-medium text-primary opacity-0 shadow-sm transition-opacity group-hover/cell:opacity-100">
                                  <Plus className="h-2.5 w-2.5" />
                                  Tugaskan
                                </span>
                              </button>
                            ) : (
                              <div
                                key={key}
                                className={cn(
                                  "pointer-events-none border-r border-border/60 last:border-r-0",
                                  isPast
                                    ? "bg-muted/60"
                                    : isSameLocalDay(day, nowTick)
                                      ? "bg-accent/30"
                                      : isWeekendDay(day)
                                        ? "bg-muted/50"
                                        : ""
                                )}
                              />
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
                            const key = toLocalDateInputValue(day);
                            const isPast = isPastLocalDate(day, nowTick);
                            return canEdit && !isPast ? (
                              <button
                                key={key}
                                type="button"
                                title={`Tugaskan ${driver.full_name} — ${formatShortDay2ID(day)}`}
                                onClick={() => {
                                  const r = buildSlotDefaultRange(day, "month");
                                  onCreateAtSlot({
                                    driverId: driver.driver_id,
                                    startLocal: r.startLocal,
                                    endLocal: r.endLocal,
                                  });
                                }}
                                className={cn(
                                  "group/cell flex items-start justify-center border-r border-border/50 pt-1 transition-colors last:border-r-0 hover:bg-accent/65",
                                  isSameLocalDay(day, nowTick)
                                    ? "bg-accent/30"
                                    : isWeekendDay(day)
                                      ? "bg-muted/50"
                                      : ""
                                )}
                              >
                                <Plus className="h-3 w-3 text-primary opacity-0 transition-opacity group-hover/cell:opacity-80" />
                              </button>
                            ) : (
                              <div
                                key={key}
                                className={cn(
                                  "pointer-events-none border-r border-border/50 last:border-r-0",
                                  isPast
                                    ? "bg-muted/60"
                                    : isSameLocalDay(day, nowTick)
                                      ? "bg-accent/30"
                                      : isWeekendDay(day)
                                        ? "bg-muted/50"
                                        : ""
                                )}
                              />
                            );
                          })}
                        </div>
                      )}

                      {/* HRIS Absence / OFF background bands */}
                      {driverScheds.map((s) => {
                        const projected = projectIntervalToTrack(
                          new Date(s.start_time),
                          new Date(s.end_time),
                          boardWindow,
                          1.2
                        );
                        if (!projected) return null;
                        const blocking = isBlockingAbsence(s);
                        return (
                          <div
                            key={s.id}
                            title={`${s.schedule_type}${s.notes ? ` — ${s.notes}` : ""}`}
                            style={{
                              left: `${projected.leftPercent}%`,
                              width: `${projected.widthPercent}%`,
                            }}
                            className={cn(
                              "pointer-events-none absolute inset-y-1 z-0 flex items-center overflow-hidden rounded border px-1.5 text-[10px] font-semibold",
                              blocking
                                ? "border-status-overdue/40 bg-status-overdue-soft/80 text-status-overdue"
                                : "border-border/70 bg-muted/70 text-muted-foreground"
                            )}
                          >
                            <span className="truncate">
                              {blocking ? s.schedule_type : "LIBUR/OFF"}
                            </span>
                          </div>
                        );
                      })}

                      {/* Current Time Line */}
                      {nowPercent !== null && (
                        <div
                          style={{ left: `${nowPercent}%` }}
                          className="pointer-events-none absolute inset-y-0 z-20 w-[2px] bg-status-overdue"
                        />
                      )}

                      {/* Driver Assignment & Booking Blocks */}
                      {slots.map((slot) => {
                        const it = slot.item;
                        const laneTopPx =
                          TRACK_PAD_Y_PX +
                          slot.lane * (LANE_HEIGHT_PX + LANE_GAP_PX);
                        const caps = getItemDragCaps(it, canEdit, saving);
                        const isDraggingThis =
                          Boolean(dragState?.hasMoved) &&
                          dragState?.item.kind === it.kind &&
                          dragState?.item.id === it.id;

                        return (
                          <div
                            key={`${it.kind}-${it.id}`}
                            style={{
                              left: `${slot.leftPercent}%`,
                              width: `${slot.widthPercent}%`,
                              top: `${laneTopPx}px`,
                              height: `${LANE_HEIGHT_PX}px`,
                            }}
                            className={cn(
                              "group/slot absolute z-10 flex items-stretch transition-opacity",
                              isDraggingThis && "opacity-40"
                            )}
                          >
                            {caps.resizeStart && !slot.continuesBefore && (
                              <div
                                role="separator"
                                title="Geser kiri untuk ubah waktu mulai"
                                onPointerDown={(e) => {
                                  if (e.button !== 0) return;
                                  e.stopPropagation();
                                  startDrag(
                                    e,
                                    "resize-start",
                                    slot,
                                    caps.allowDriverSwap
                                  );
                                }}
                                className="absolute inset-y-0 left-0 z-20 flex w-2.5 cursor-ew-resize items-center justify-center rounded-l-md hover:bg-primary/25"
                              >
                                <span className="h-4 w-0.5 rounded-full bg-current opacity-0 transition-opacity group-hover/slot:opacity-70" />
                              </div>
                            )}

                            <button
                              type="button"
                              onPointerDown={(e) => {
                                if (!caps.move || e.button !== 0) return;
                                startDrag(
                                  e,
                                  "move",
                                  slot,
                                  caps.allowDriverSwap
                                );
                              }}
                              onClick={() => {
                                if (suppressNextClickRef.current) return;
                                onSelectItem(it);
                              }}
                              title={`${it.kind === "assignment" ? "Supir Saja" : "Booking Pool"} · ${it.destination} (${formatSlotRangeLabel(
                                slot.start,
                                slot.end
                              )})`}
                              className={cn(
                                "flex h-full w-full flex-col justify-center overflow-hidden rounded-md border px-2 text-left transition-all hover:brightness-95 focus:outline-none focus:ring-2 focus:ring-ring",
                                caps.move &&
                                  "cursor-grab select-none active:cursor-grabbing",
                                caps.resizeStart && !slot.continuesBefore && "pl-2.5",
                                caps.resizeEnd && !slot.continuesAfter && "pr-2.5",
                                getItemStyleClass(it)
                              )}
                            >
                              <div className="flex items-center gap-1 min-w-0">
                                {it.kind === "assignment" ? (
                                  <UserCheck className="h-3 w-3 shrink-0" />
                                ) : (
                                  <Car className="h-3 w-3 shrink-0" />
                                )}
                                {isItemLocked(it) && (
                                  <Lock
                                    className="h-3 w-3 shrink-0 opacity-90"
                                    aria-label="Jadwal terkunci (supir konfirmasi)"
                                  />
                                )}
                                <span className="truncate text-[11px] font-semibold leading-tight">
                                  {it.requesterName} · {it.destination}
                                </span>
                              </div>
                              <span className="truncate text-[10px] tabular-nums opacity-85 leading-tight">
                                {formatSlotRangeLabel(slot.start, slot.end)} ·{" "}
                                {it.vehicleLabel}
                              </span>
                            </button>

                            {caps.resizeEnd && !slot.continuesAfter && (
                              <div
                                role="separator"
                                title="Geser kanan untuk menambah/mengurangi hari atau jam"
                                onPointerDown={(e) => {
                                  if (e.button !== 0) return;
                                  e.stopPropagation();
                                  startDrag(
                                    e,
                                    "resize-end",
                                    slot,
                                    caps.allowDriverSwap
                                  );
                                }}
                                className="absolute inset-y-0 right-0 z-20 flex w-2.5 cursor-ew-resize items-center justify-center rounded-r-md hover:bg-primary/25"
                              >
                                <span className="h-4 w-0.5 rounded-full bg-current opacity-0 transition-opacity group-hover/slot:opacity-70" />
                              </div>
                            )}
                          </div>
                        );
                      })}

                      {/* Live Ghost Preview */}
                      {dragState?.hasMoved &&
                        dragState.targetDriverId === driver.driver_id &&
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
                                {dragState.item.destination}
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

                      {slots.length === 0 && driverScheds.length === 0 && (
                        <div className="pointer-events-none absolute inset-0 flex items-center justify-center">
                          {canEdit &&
                            boardWindow.end.getTime() >
                              getStartOfLocalDay(nowTick).getTime() && (
                              <span className="rounded bg-card/85 px-2 py-0.5 text-[11px] text-muted-subtle">
                                Bebas jadwal — klik tanggal aktif untuk tugaskan supir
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

      <p className="px-4 pb-3 text-[11px] text-muted-foreground">
        Tip interaktif: klik kolom tanggal/jam hari ini atau mendatang untuk membuat penugasan supir (tanggal lampau dikunci) ·
        drag blok jadwal untuk reschedule (penugasan non-pool juga dapat digeser antar baris supir) ·
        geser tepi kiri/kanan blok untuk menambah/mengurangi hari atau jam.
      </p>

      {/* Floating Drag Badge */}
      {dragState?.hasMoved && (
        <div
          style={{
            left: `${Math.min(dragState.clientX + 14, 1280)}px`,
            top: `${Math.max(12, dragState.clientY - 56)}px`,
          }}
          className="pointer-events-none fixed z-50 rounded-lg bg-tooltip-dark px-3 py-2 text-[11px] text-primary-foreground shadow-card-overlap"
        >
          <p className="font-semibold">
            {dragState.dragMode === "move"
              ? "Pindahkan Jadwal"
              : dragState.dragMode === "resize-start"
                ? "Ubah Waktu Mulai"
                : "Ubah Waktu Selesai"}
          </p>
          <p className="tabular-nums opacity-90">
            {formatSlotRangeLabel(dragState.previewStart, dragState.previewEnd)}{" "}
            ({computeDurationLabel(dragState.previewStart, dragState.previewEnd)})
          </p>
          {dragState.targetDriverId !== dragState.origDriverId && (
            <p className="font-medium text-accent">
              → Pindah ke supir{" "}
              {driverNameMap.get(dragState.targetDriverId) || "-"}
            </p>
          )}
        </div>
      )}
    </div>
  );
}
