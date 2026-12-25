import type { Booking, Vehicle, WorkOrder } from "@/lib/types";
import { toLocalDateInputValue } from "@/lib/utils";

export type BoardViewMode = "day" | "week" | "month";

export interface BoardWeekGroup {
  label: string;
  weekStart: Date;
  spanDays: number;
}

export interface BoardWindow {
  mode: BoardViewMode;
  start: Date;
  end: Date;
  totalMs: number;
  label: string;
  days: Date[];
  weekGroups?: BoardWeekGroup[];
}

export interface PositionedSlot<T> {
  item: T;
  leftPercent: number;
  widthPercent: number;
  bufferWidthPercent: number;
  continuesBefore: boolean;
  continuesAfter: boolean;
  start: Date;
  end: Date;
  lane: number;
}

export interface VehicleReturnStatus {
  state: "IN_POOL" | "IN_USE" | "OVERDUE" | "MAINTENANCE" | "OUT_OF_SERVICE";
  label: string;
  sublabel?: string;
  tone:
    | "available"
    | "booked"
    | "overdue"
    | "maintenance"
    | "out-of-service"
    | "due-soon";
}

const DAY_MS = 24 * 60 * 60 * 1000;

export function parseLocalDate(dateStr: string): Date {
  const parts = dateStr.split("-").map((n) => Number(n));
  if (parts.length !== 3 || parts.some((n) => Number.isNaN(n))) {
    const now = new Date();
    return new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0);
  }
  return new Date(parts[0], parts[1] - 1, parts[2], 0, 0, 0, 0);
}

export function addDays(date: Date, days: number): Date {
  const d = new Date(date.getFullYear(), date.getMonth(), date.getDate() + days, 0, 0, 0, 0);
  return d;
}

export function formatShortDayID(date: Date): string {
  return new Intl.DateTimeFormat("id-ID", { weekday: "short" }).format(date);
}

export function formatShortDay2ID(date: Date): string {
  const map = ["Mg", "Sn", "Sl", "Rb", "Km", "Jm", "Sb"];
  return map[date.getDay()] ?? "";
}

export function formatDayMonthID(date: Date): string {
  return new Intl.DateTimeFormat("id-ID", {
    day: "2-digit",
    month: "short",
  }).format(date);
}

export function formatTimeHM(date: Date): string {
  return new Intl.DateTimeFormat("id-ID", {
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  })
    .format(date)
    .replace(".", ":");
}

export function isWeekendDay(date: Date): boolean {
  const day = date.getDay();
  return day === 0 || day === 6;
}

export function isSameLocalDay(a: Date, b: Date): boolean {
  return (
    a.getFullYear() === b.getFullYear() &&
    a.getMonth() === b.getMonth() &&
    a.getDate() === b.getDate()
  );
}

export function isCrossDay(start: Date, end: Date): boolean {
  const effectiveEnd = new Date(Math.max(start.getTime(), end.getTime() - 1000));
  return !isSameLocalDay(start, effectiveEnd);
}

export function computeDurationLabel(start: Date, end: Date): string {
  const totalMin = Math.max(0, Math.round((end.getTime() - start.getTime()) / 60000));
  if (totalMin < 60) return `${totalMin} mnt`;
  const days = Math.floor(totalMin / 1440);
  const remMinAfterDays = totalMin % 1440;
  const hours = Math.floor(remMinAfterDays / 60);
  const mins = remMinAfterDays % 60;

  const parts: string[] = [];
  if (days > 0) parts.push(`${days} hari`);
  if (hours > 0) parts.push(`${hours} jam`);
  if (mins > 0 && days === 0) parts.push(`${mins} mnt`);
  return parts.join(" ");
}

export function formatReturnETA(
  isoOrDate: string | Date,
  refNow: Date = new Date()
): string {
  const date = typeof isoOrDate === "string" ? new Date(isoOrDate) : isoOrDate;
  if (Number.isNaN(date.getTime())) return "-";
  const timeStr = formatTimeHM(date);

  if (isSameLocalDay(date, refNow)) {
    return `Hari ini, ${timeStr}`;
  }
  const tomorrow = addDays(refNow, 1);
  if (isSameLocalDay(date, tomorrow)) {
    return `Besok, ${timeStr}`;
  }
  const dayStr = formatShortDayID(date);
  const dmStr = formatDayMonthID(date);
  return `${dayStr}, ${dmStr} · ${timeStr}`;
}

export function formatSlotRangeLabel(start: Date, end: Date): string {
  if (!isCrossDay(start, end)) {
    return `${formatTimeHM(start)}–${formatTimeHM(end)}`;
  }
  return `${formatShortDayID(start)} ${formatTimeHM(start)} → ${formatShortDayID(end)} ${formatTimeHM(end)}`;
}

export function getBoardWindow(
  mode: BoardViewMode,
  anchorDateStr: string
): BoardWindow {
  const anchor = parseLocalDate(anchorDateStr);

  if (mode === "day") {
    const start = anchor;
    const end = addDays(start, 1);
    const label = new Intl.DateTimeFormat("id-ID", {
      weekday: "long",
      day: "2-digit",
      month: "short",
      year: "numeric",
    }).format(start);
    return {
      mode,
      start,
      end,
      totalMs: end.getTime() - start.getTime(),
      label,
      days: [start],
    };
  }

  if (mode === "week") {
    const offsetFromMon = (anchor.getDay() + 6) % 7;
    const start = addDays(anchor, -offsetFromMon);
    const end = addDays(start, 7);
    const lastDay = addDays(start, 6);
    const days = Array.from({ length: 7 }, (_, i) => addDays(start, i));
    const label = `${formatDayMonthID(start)} – ${new Intl.DateTimeFormat(
      "id-ID",
      { day: "2-digit", month: "short", year: "numeric" }
    ).format(lastDay)}`;
    return {
      mode,
      start,
      end,
      totalMs: end.getTime() - start.getTime(),
      label,
      days,
    };
  }

  // Month view
  const start = new Date(anchor.getFullYear(), anchor.getMonth(), 1, 0, 0, 0, 0);
  const end = new Date(anchor.getFullYear(), anchor.getMonth() + 1, 1, 0, 0, 0, 0);
  const daysInMonth = Math.round((end.getTime() - start.getTime()) / DAY_MS);
  const days = Array.from({ length: daysInMonth }, (_, i) => addDays(start, i));

  // Build clickable week groups (split on Mondays)
  const weekGroups: BoardWeekGroup[] = [];
  let idx = 0;
  let weekNum = 1;
  while (idx < days.length) {
    const groupStart = days[idx];
    let span = 1;
    while (idx + span < days.length && days[idx + span].getDay() !== 1) {
      span += 1;
    }
    const groupEnd = days[idx + span - 1];
    weekGroups.push({
      label: `Pekan ${weekNum} (${groupStart.getDate()}–${groupEnd.getDate()})`,
      weekStart: groupStart,
      spanDays: span,
    });
    idx += span;
    weekNum += 1;
  }

  const label = new Intl.DateTimeFormat("id-ID", {
    month: "long",
    year: "numeric",
  }).format(start);

  return {
    mode,
    start,
    end,
    totalMs: end.getTime() - start.getTime(),
    label,
    days,
    weekGroups,
  };
}

export function shiftAnchorDate(
  mode: BoardViewMode,
  anchorDateStr: string,
  delta: -1 | 1
): string {
  const anchor = parseLocalDate(anchorDateStr);
  if (mode === "day") {
    return toLocalDateInputValue(addDays(anchor, delta));
  }
  if (mode === "week") {
    return toLocalDateInputValue(addDays(anchor, delta * 7));
  }
  const shifted = new Date(anchor.getFullYear(), anchor.getMonth() + delta, 1, 0, 0, 0, 0);
  return toLocalDateInputValue(shifted);
}

export function parseWorkOrderRange(
  wo: WorkOrder
): { start: Date; end: Date } | null {
  if (wo.blocked_range) {
    const match = wo.blocked_range.match(/["']([^"',]+)["']\s*,\s*["']([^"',]+)["']/);
    if (match) {
      const s = new Date(match[1]);
      const e = new Date(match[2]);
      if (!Number.isNaN(s.getTime()) && !Number.isNaN(e.getTime()) && e > s) {
        return { start: s, end: e };
      }
    }
  }
  const fallbackStart = new Date(wo.created_at);
  if (Number.isNaN(fallbackStart.getTime())) return null;
  if (wo.estimated_finish_at) {
    const estEnd = new Date(wo.estimated_finish_at);
    if (!Number.isNaN(estEnd.getTime()) && estEnd > fallbackStart) {
      return { start: fallbackStart, end: estEnd };
    }
  }
  return {
    start: fallbackStart,
    end: new Date(fallbackStart.getTime() + DAY_MS),
  };
}

export function projectBookingsToLanes(
  bookings: Booking[],
  window: BoardWindow,
  bufferMinutes: number
): { slots: PositionedSlot<Booking>[]; laneCount: number } {
  const minWidth =
    window.mode === "day" ? 2.4 : window.mode === "week" ? 2.2 : 1.7;

  const raw: Omit<PositionedSlot<Booking>, "lane">[] = [];
  for (const b of bookings) {
    if (b.status === "CANCELLED" || b.status === "REJECTED") continue;
    const start = new Date(b.start_time);
    const end = new Date(b.end_time);
    if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime())) continue;
    if (end <= window.start || start >= window.end) continue;

    const continuesBefore = start < window.start;
    const continuesAfter = end > window.end;
    const clampedStart = continuesBefore ? window.start : start;
    const clampedEnd = continuesAfter ? window.end : end;

    const leftPercent =
      ((clampedStart.getTime() - window.start.getTime()) / window.totalMs) * 100;
    const rawWidthPercent =
      ((clampedEnd.getTime() - clampedStart.getTime()) / window.totalMs) * 100;
    const widthPercent = Math.min(
      Math.max(rawWidthPercent, minWidth),
      Math.max(0.5, 100 - leftPercent)
    );

    let bufferWidthPercent = 0;
    if (
      !continuesAfter &&
      window.mode !== "month" &&
      bufferMinutes > 0 &&
      ["APPROVED", "CHECKED_OUT", "PENDING_APPROVAL"].includes(b.status)
    ) {
      const rawBuf = ((bufferMinutes * 60000) / window.totalMs) * 100;
      bufferWidthPercent = Math.min(
        rawBuf,
        Math.max(0, 100 - (leftPercent + widthPercent))
      );
    }

    raw.push({
      item: b,
      leftPercent,
      widthPercent,
      bufferWidthPercent,
      continuesBefore,
      continuesAfter,
      start,
      end,
    });
  }

  raw.sort((a, b) => a.leftPercent - b.leftPercent || b.widthPercent - a.widthPercent);

  const laneEnds: number[] = [];
  const slots: PositionedSlot<Booking>[] = raw.map((r) => {
    const rightEdge = r.leftPercent + r.widthPercent + r.bufferWidthPercent;
    let lane = laneEnds.findIndex((endPct) => endPct <= r.leftPercent + 0.15);
    if (lane === -1) {
      lane = laneEnds.length;
      laneEnds.push(rightEdge);
    } else {
      laneEnds[lane] = rightEdge;
    }
    return { ...r, lane };
  });

  return { slots, laneCount: Math.max(1, laneEnds.length) };
}

export function projectWorkOrders(
  workOrders: WorkOrder[],
  window: BoardWindow
): PositionedSlot<WorkOrder>[] {
  const minWidth =
    window.mode === "day" ? 3.5 : window.mode === "week" ? 2.5 : 1.8;

  const result: PositionedSlot<WorkOrder>[] = [];
  for (const wo of workOrders) {
    if (!["OPEN", "IN_PROGRESS", "WAITING_PARTS"].includes(wo.status)) continue;
    const range = parseWorkOrderRange(wo);
    if (!range) continue;
    if (range.end <= window.start || range.start >= window.end) continue;

    const continuesBefore = range.start < window.start;
    const continuesAfter = range.end > window.end;
    const clampedStart = continuesBefore ? window.start : range.start;
    const clampedEnd = continuesAfter ? window.end : range.end;

    const leftPercent =
      ((clampedStart.getTime() - window.start.getTime()) / window.totalMs) * 100;
    const rawWidthPercent =
      ((clampedEnd.getTime() - clampedStart.getTime()) / window.totalMs) * 100;
    const widthPercent = Math.min(
      Math.max(rawWidthPercent, minWidth),
      Math.max(0.5, 100 - leftPercent)
    );

    result.push({
      item: wo,
      leftPercent,
      widthPercent,
      bufferWidthPercent: 0,
      continuesBefore,
      continuesAfter,
      start: range.start,
      end: range.end,
      lane: 0,
    });
  }
  return result;
}

export function computeVehicleReturnStatus(
  vehicle: Vehicle,
  vehicleBookings: Booking[],
  vehicleWOs: WorkOrder[],
  now: Date
): VehicleReturnStatus {
  // 1. Checked-out / actively used booking
  const checkedOut = vehicleBookings
    .filter((b) => b.status === "CHECKED_OUT")
    .sort((a, b) => new Date(a.end_time).getTime() - new Date(b.end_time).getTime())[0];

  if (checkedOut) {
    const end = new Date(checkedOut.end_time);
    if (now > end || vehicle.status === "OVERDUE") {
      return {
        state: "OVERDUE",
        label: "Terlambat Kembali",
        sublabel: `Jadwal balik ${formatReturnETA(end, now)}`,
        tone: "overdue",
      };
    }
    return {
      state: "IN_USE",
      label: "Sedang Dipakai",
      sublabel: `Balik ${formatReturnETA(end, now)}`,
      tone: "booked",
    };
  }

  if (vehicle.status === "OVERDUE") {
    return {
      state: "OVERDUE",
      label: "Terlambat Kembali",
      sublabel: "Cek posisi / hubungi peminjam",
      tone: "overdue",
    };
  }

  if (vehicle.status === "IN_USE") {
    return {
      state: "IN_USE",
      label: "Sedang Dipakai",
      sublabel: "Menunggu check-in",
      tone: "booked",
    };
  }

  // 2. Maintenance / Work Order
  const activeWO = vehicleWOs.find((w) =>
    ["OPEN", "IN_PROGRESS", "WAITING_PARTS"].includes(w.status)
  );
  if (activeWO || vehicle.status === "MAINTENANCE") {
    const woRange = activeWO ? parseWorkOrderRange(activeWO) : null;
    return {
      state: "MAINTENANCE",
      label: "Di Bengkel",
      sublabel: woRange
        ? `Est. selesai ${formatReturnETA(woRange.end, now)}`
        : "Dalam perawatan",
      tone: "maintenance",
    };
  }

  // 3. Out of service
  if (vehicle.status === "OUT_OF_SERVICE" || !vehicle.is_active) {
    return {
      state: "OUT_OF_SERVICE",
      label: "Nonaktif",
      sublabel: "Tidak dapat dibooking",
      tone: "out-of-service",
    };
  }

  // 4. In Pool — check upcoming/overlapping reservation
  const upcoming = vehicleBookings
    .filter(
      (b) =>
        ["APPROVED", "PENDING_APPROVAL"].includes(b.status) &&
        new Date(b.end_time) > now
    )
    .sort((a, b) => new Date(a.start_time).getTime() - new Date(b.start_time).getTime())[0];

  if (upcoming) {
    const s = new Date(upcoming.start_time);
    const e = new Date(upcoming.end_time);
    if (s <= now && e > now) {
      return {
        state: "IN_POOL",
        label: "Terjadwal (Belum Check-Out)",
        sublabel: `Est. balik ${formatReturnETA(e, now)}`,
        tone: "due-soon",
      };
    }
    return {
      state: "IN_POOL",
      label: "Di Pool · Tersedia",
      sublabel: `Berikutnya ${formatReturnETA(s, now)}`,
      tone: "available",
    };
  }

  return {
    state: "IN_POOL",
    label: "Di Pool · Tersedia",
    sublabel: "Kosong (bebas jadwal)",
    tone: "available",
  };
}

export type TimelineDragMode = "move" | "resize-start" | "resize-end";

export function snapDeltaMs(rawDeltaMs: number, viewMode: BoardViewMode): number {
  const stepMs =
    viewMode === "day"
      ? 30 * 60 * 1000
      : viewMode === "week"
        ? 60 * 60 * 1000
        : DAY_MS;
  return Math.round(rawDeltaMs / stepMs) * stepMs;
}

export function computeDraggedRange(
  origStart: Date,
  origEnd: Date,
  mode: TimelineDragMode,
  rawDeltaMs: number,
  viewMode: BoardViewMode
): { start: Date; end: Date } {
  const snapped = snapDeltaMs(rawDeltaMs, viewMode);
  const minDurationMs = viewMode === "day" ? 30 * 60 * 1000 : 60 * 60 * 1000;

  if (mode === "move") {
    return {
      start: new Date(origStart.getTime() + snapped),
      end: new Date(origEnd.getTime() + snapped),
    };
  }
  if (mode === "resize-start") {
    const nextStartMs = Math.min(
      origStart.getTime() + snapped,
      origEnd.getTime() - minDurationMs
    );
    return {
      start: new Date(nextStartMs),
      end: new Date(origEnd.getTime()),
    };
  }
  const nextEndMs = Math.max(
    origEnd.getTime() + snapped,
    origStart.getTime() + minDurationMs
  );
  return {
    start: new Date(origStart.getTime()),
    end: new Date(nextEndMs),
  };
}

export function projectIntervalToTrack(
  start: Date,
  end: Date,
  window: BoardWindow,
  minWidthPercent = 1.6
): {
  leftPercent: number;
  widthPercent: number;
  continuesBefore: boolean;
  continuesAfter: boolean;
} | null {
  if (
    Number.isNaN(start.getTime()) ||
    Number.isNaN(end.getTime()) ||
    end <= window.start ||
    start >= window.end
  ) {
    return null;
  }
  const continuesBefore = start < window.start;
  const continuesAfter = end > window.end;
  const clampedStart = continuesBefore ? window.start : start;
  const clampedEnd = continuesAfter ? window.end : end;
  const leftPercent =
    ((clampedStart.getTime() - window.start.getTime()) / window.totalMs) * 100;
  const rawWidthPercent =
    ((clampedEnd.getTime() - clampedStart.getTime()) / window.totalMs) * 100;
  const widthPercent = Math.min(
    Math.max(rawWidthPercent, minWidthPercent),
    Math.max(0.5, 100 - leftPercent)
  );
  return { leftPercent, widthPercent, continuesBefore, continuesAfter };
}

export function projectGenericIntervalsToLanes<T>(
  items: Array<{ item: T; start: Date; end: Date; bufferMinutes?: number }>,
  window: BoardWindow
): { slots: PositionedSlot<T>[]; laneCount: number } {
  const minWidth =
    window.mode === "day" ? 2.6 : window.mode === "week" ? 2.4 : 1.8;

  const raw: Omit<PositionedSlot<T>, "lane">[] = [];
  for (const entry of items) {
    const projected = projectIntervalToTrack(
      entry.start,
      entry.end,
      window,
      minWidth
    );
    if (!projected) continue;
    let bufferWidthPercent = 0;
    const bufMin = entry.bufferMinutes ?? 0;
    if (!projected.continuesAfter && window.mode !== "month" && bufMin > 0) {
      const rawBuf = ((bufMin * 60000) / window.totalMs) * 100;
      bufferWidthPercent = Math.min(
        rawBuf,
        Math.max(0, 100 - (projected.leftPercent + projected.widthPercent))
      );
    }
    raw.push({
      item: entry.item,
      leftPercent: projected.leftPercent,
      widthPercent: projected.widthPercent,
      bufferWidthPercent,
      continuesBefore: projected.continuesBefore,
      continuesAfter: projected.continuesAfter,
      start: entry.start,
      end: entry.end,
    });
  }

  raw.sort(
    (a, b) => a.leftPercent - b.leftPercent || b.widthPercent - a.widthPercent
  );

  const laneEnds: number[] = [];
  const slots: PositionedSlot<T>[] = raw.map((r) => {
    const rightEdge = r.leftPercent + r.widthPercent + r.bufferWidthPercent;
    let lane = laneEnds.findIndex((endPct) => endPct <= r.leftPercent + 0.15);
    if (lane === -1) {
      lane = laneEnds.length;
      laneEnds.push(rightEdge);
    } else {
      laneEnds[lane] = rightEdge;
    }
    return { ...r, lane };
  });

  return { slots, laneCount: Math.max(1, laneEnds.length) };
}

function pad2(n: number): string {
  return String(n).padStart(2, "0");
}

function toLocalDateTimeStr(d: Date): string {
  return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}T${pad2(d.getHours())}:${pad2(d.getMinutes())}`;
}

export function buildSlotDefaultRange(
  date: Date,
  viewMode: BoardViewMode,
  hour?: number
): { startLocal: string; endLocal: string } {
  if (viewMode === "day" && typeof hour === "number") {
    const start = new Date(
      date.getFullYear(),
      date.getMonth(),
      date.getDate(),
      hour,
      0,
      0,
      0
    );
    const end = new Date(start.getTime() + 2 * 60 * 60 * 1000);
    return {
      startLocal: toLocalDateTimeStr(start),
      endLocal: toLocalDateTimeStr(end),
    };
  }
  const start = new Date(
    date.getFullYear(),
    date.getMonth(),
    date.getDate(),
    8,
    0,
    0,
    0
  );
  const end = new Date(
    date.getFullYear(),
    date.getMonth(),
    date.getDate(),
    17,
    0,
    0,
    0
  );
  return {
    startLocal: toLocalDateTimeStr(start),
    endLocal: toLocalDateTimeStr(end),
  };
}

export function getMonthCalendarGrid(anchorDate: Date): {
  monthStart: Date;
  monthEnd: Date;
  gridDays: Date[];
} {
  const monthStart = new Date(
    anchorDate.getFullYear(),
    anchorDate.getMonth(),
    1,
    0,
    0,
    0,
    0
  );
  const monthEnd = new Date(
    anchorDate.getFullYear(),
    anchorDate.getMonth() + 1,
    0,
    23,
    59,
    59,
    999
  );
  const startDayOfWeek = (monthStart.getDay() + 6) % 7; // Monday = 0
  const gridStart = addDays(monthStart, -startDayOfWeek);
  const daysInMonth = monthEnd.getDate();
  const totalCells = Math.ceil((startDayOfWeek + daysInMonth) / 7) * 7;
  const gridDays: Date[] = [];
  for (let i = 0; i < totalCells; i++) {
    gridDays.push(addDays(gridStart, i));
  }
  return { monthStart, monthEnd, gridDays };
}
