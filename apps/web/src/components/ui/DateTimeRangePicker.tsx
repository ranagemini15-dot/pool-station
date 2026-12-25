"use client";

import * as React from "react";
import {
  ArrowRight,
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  Clock,
} from "lucide-react";
import { cn, toLocalDateInputValue } from "@/lib/utils";
import { computeDurationLabel } from "@/lib/board-timeline";
import { Button } from "@/components/ui/button";
import { Select } from "@/components/ui/select";

export interface DateTimeRangePickerProps {
  startValue: string; // "YYYY-MM-DDTHH:mm"
  endValue: string;   // "YYYY-MM-DDTHH:mm"
  onChange: (nextStart: string, nextEnd: string) => void;
  startLabel?: string;
  endLabel?: string;
  disablePast?: boolean;
  compact?: boolean;
  disabled?: boolean;
  className?: string;
}

const WEEKDAYS_MON = ["Sn", "Sl", "Rb", "Km", "Jm", "Sb", "Mg"];

const TIME_SLOTS_30 = Array.from({ length: 48 }, (_, i) => {
  const h = String(Math.floor(i / 2)).padStart(2, "0");
  const m = i % 2 === 0 ? "00" : "30";
  return `${h}:${m}`;
});

function splitLocalDateTime(value: string): { date: string; time: string } {
  if (!value || !value.includes("T")) {
    const now = new Date();
    const d = toLocalDateInputValue(now);
    return { date: d, time: "08:00" };
  }
  const [d, rest] = value.split("T");
  return { date: d, time: (rest || "08:00").slice(0, 5) };
}

function parseYMD(ymd: string): Date {
  const [y, m, d] = ymd.split("-").map(Number);
  if (!y || !m || !d) {
    const now = new Date();
    return new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0);
  }
  return new Date(y, m - 1, d, 0, 0, 0, 0);
}

function parseDateTimeLocal(value: string): Date | null {
  if (!value) return null;
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? null : d;
}

function formatDisplayDate(ymd: string): string {
  const d = parseYMD(ymd);
  return new Intl.DateTimeFormat("id-ID", {
    weekday: "short",
    day: "2-digit",
    month: "short",
    year: "numeric",
  }).format(d);
}

function formatMonthTitle(year: number, monthIdx: number): string {
  return new Intl.DateTimeFormat("id-ID", {
    month: "long",
    year: "numeric",
  }).format(new Date(year, monthIdx, 1));
}

function buildMonthCells(year: number, monthIdx: number): (Date | null)[] {
  const firstDay = new Date(year, monthIdx, 1);
  const startOffset = (firstDay.getDay() + 6) % 7; // Monday = 0
  const daysInMonth = new Date(year, monthIdx + 1, 0).getDate();
  const cells: (Date | null)[] = [];
  for (let i = 0; i < startOffset; i++) cells.push(null);
  for (let day = 1; day <= daysInMonth; day++) {
    cells.push(new Date(year, monthIdx, day, 0, 0, 0, 0));
  }
  while (cells.length % 7 !== 0) cells.push(null);
  return cells;
}

function timeToMinutes(hhmm: string): number {
  const [h, m] = hhmm.split(":").map(Number);
  return (h || 0) * 60 + (m || 0);
}

function minutesToTime(total: number): string {
  const clamped = Math.max(0, Math.min(23 * 60 + 30, total));
  const h = String(Math.floor(clamped / 60)).padStart(2, "0");
  const m = String(clamped % 60).padStart(2, "0");
  return `${h}:${m}`;
}

function nextSlotToday(): string {
  const now = new Date();
  const totalMin = now.getHours() * 60 + now.getMinutes();
  const rounded = Math.ceil((totalMin + 5) / 30) * 30;
  return minutesToTime(Math.min(rounded, 23 * 60));
}

export function DateTimeRangePicker({
  startValue,
  endValue,
  onChange,
  startLabel = "Tanggal & Jam Mulai",
  endLabel = "Tanggal & Jam Selesai",
  disablePast = true,
  compact = false,
  disabled = false,
  className,
}: DateTimeRangePickerProps) {
  const [open, setOpen] = React.useState(false);
  const [phase, setPhase] = React.useState<"start" | "end">("start");
  const [hoveredDate, setHoveredDate] = React.useState<string | null>(null);

  const todayDate = React.useMemo(() => {
    const n = new Date();
    return new Date(n.getFullYear(), n.getMonth(), n.getDate(), 0, 0, 0, 0);
  }, []);
  const todayStr = React.useMemo(
    () => toLocalDateInputValue(todayDate),
    [todayDate]
  );

  const startParts = splitLocalDateTime(startValue);
  const endParts = splitLocalDateTime(endValue);

  const [viewMonth, setViewMonth] = React.useState<{ year: number; month: number }>(
    () => {
      const base = parseYMD(startParts.date);
      if (disablePast && base < todayDate) {
        return { year: todayDate.getFullYear(), month: todayDate.getMonth() };
      }
      return { year: base.getFullYear(), month: base.getMonth() };
    }
  );

  React.useEffect(() => {
    if (!open) return;
    const base = parseYMD(startParts.date);
    if (!disablePast || base >= todayDate) {
      setViewMonth({ year: base.getFullYear(), month: base.getMonth() });
    }
  }, [open, startParts.date, disablePast, todayDate]);

  const startObj = parseDateTimeLocal(startValue);
  const endObj = parseDateTimeLocal(endValue);
  const durationLabel =
    startObj && endObj && endObj > startObj
      ? computeDurationLabel(startObj, endObj)
      : "Pilih jadwal";

  const canGoPrev =
    !disablePast ||
    viewMonth.year > todayDate.getFullYear() ||
    (viewMonth.year === todayDate.getFullYear() &&
      viewMonth.month > todayDate.getMonth());

  const shiftMonth = (delta: -1 | 1) => {
    const d = new Date(viewMonth.year, viewMonth.month + delta, 1);
    setViewMonth({ year: d.getFullYear(), month: d.getMonth() });
  };

  const emit = (sDate: string, sTime: string, eDate: string, eTime: string) => {
    let nextEDate = eDate;
    let nextETime = eTime;
    if (nextEDate < sDate) {
      nextEDate = sDate;
    }
    if (nextEDate === sDate && timeToMinutes(nextETime) <= timeToMinutes(sTime)) {
      const bumped = timeToMinutes(sTime) + 120;
      if (bumped <= 23 * 60 + 30) {
        nextETime = minutesToTime(bumped);
      } else {
        const nextDay = new Date(parseYMD(sDate).getTime() + 86400000);
        nextEDate = toLocalDateInputValue(nextDay);
        nextETime = "08:00";
      }
    }
    onChange(`${sDate}T${sTime}`, `${nextEDate}T${nextETime}`);
  };

  const handleDayClick = (dateStr: string) => {
    if (phase === "start") {
      const safeSTime =
        disablePast &&
        dateStr === todayStr &&
        timeToMinutes(startParts.time) < timeToMinutes(nextSlotToday())
          ? nextSlotToday()
          : startParts.time;
      // Keep start as selected, shift end if before new start
      const nextEndDate = endParts.date < dateStr ? dateStr : endParts.date;
      emit(dateStr, safeSTime, nextEndDate, endParts.time);
      setPhase("end");
    } else {
      if (dateStr < startParts.date) {
        // User clicked earlier date: restart selection from that date
        const safeSTime =
          disablePast &&
          dateStr === todayStr &&
          timeToMinutes(startParts.time) < timeToMinutes(nextSlotToday())
            ? nextSlotToday()
            : startParts.time;
        emit(dateStr, safeSTime, dateStr, endParts.time);
        setPhase("end");
      } else {
        emit(startParts.date, startParts.time, dateStr, endParts.time);
        setPhase("start");
        setHoveredDate(null);
      }
    }
  };

  const applyPreset = (preset: "today3h" | "tomorrow" | "weekend" | "dinas3d") => {
    const now = new Date();
    if (preset === "today3h") {
      const st = nextSlotToday();
      const sMin = timeToMinutes(st);
      const eMin = sMin + 180;
      if (eMin <= 23 * 60 + 30) {
        emit(todayStr, st, todayStr, minutesToTime(eMin));
      } else {
        const tmr = toLocalDateInputValue(new Date(todayDate.getTime() + 86400000));
        emit(todayStr, st, tmr, "08:00");
      }
    } else if (preset === "tomorrow") {
      const tmr = toLocalDateInputValue(new Date(todayDate.getTime() + 86400000));
      emit(tmr, "08:00", tmr, "17:00");
    } else if (preset === "weekend") {
      // Next Friday (or today if Friday before 17:00)
      const dow = now.getDay(); // 0=Sun..5=Fri..6=Sat
      let daysToFri = (5 - dow + 7) % 7;
      if (daysToFri === 0 && now.getHours() >= 17) daysToFri = 7;
      const fri = new Date(todayDate.getTime() + daysToFri * 86400000);
      const mon = new Date(fri.getTime() + 3 * 86400000);
      emit(toLocalDateInputValue(fri), "17:00", toLocalDateInputValue(mon), "08:00");
    } else {
      const startD = new Date(todayDate.getTime() + 86400000);
      const endD = new Date(startD.getTime() + 2 * 86400000);
      emit(toLocalDateInputValue(startD), "08:00", toLocalDateInputValue(endD), "18:00");
    }
    setPhase("start");
    setHoveredDate(null);
  };

  const startTimeOptions = React.useMemo(() => {
    const opts = TIME_SLOTS_30.includes(startParts.time)
      ? TIME_SLOTS_30
      : [...TIME_SLOTS_30, startParts.time].sort();
    return opts;
  }, [startParts.time]);

  const endTimeOptions = React.useMemo(() => {
    const opts = TIME_SLOTS_30.includes(endParts.time)
      ? TIME_SLOTS_30
      : [...TIME_SLOTS_30, endParts.time].sort();
    return opts;
  }, [endParts.time]);

  const nowSlotToday = nextSlotToday();
  const monthsToShow = compact
    ? [viewMonth]
    : [
        viewMonth,
        (() => {
          const nxt = new Date(viewMonth.year, viewMonth.month + 1, 1);
          return { year: nxt.getFullYear(), month: nxt.getMonth() };
        })(),
      ];

  const previewEndDate =
    phase === "end" && hoveredDate && hoveredDate >= startParts.date
      ? hoveredDate
      : endParts.date;

  return (
    <div className={cn("space-y-2", className)}>
      {/* Traveloka / Agoda Connected Trigger */}
      <button
        type="button"
        disabled={disabled}
        onClick={() => {
          if (disabled) return;
          setOpen((o) => !o);
          setPhase("start");
        }}
        className={cn(
          "grid w-full grid-cols-[1fr_auto_1fr] items-center gap-2 rounded-xl border bg-card px-3.5 py-2.5 text-left transition-all",
          open
            ? "border-primary ring-2 ring-ring/30"
            : "border-border hover:border-primary/60",
          disabled && "cursor-not-allowed opacity-60"
        )}
      >
        <div className="min-w-0">
          <p className="flex items-center gap-1 text-[10px] font-semibold uppercase tracking-wide text-muted-foreground">
            <CalendarDays className="h-3 w-3 text-primary shrink-0" />
            <span className="truncate">{startLabel}</span>
          </p>
          <p className="truncate font-heading text-sm font-bold text-foreground tabular-nums">
            {formatDisplayDate(startParts.date)}
          </p>
          <p className="inline-flex items-center gap-1 rounded bg-secondary px-1.5 py-0.5 font-mono text-[11px] font-semibold text-primary tabular-nums mt-0.5">
            <Clock className="h-2.5 w-2.5" />
            {startParts.time} WIB
          </p>
        </div>

        <div className="flex flex-col items-center gap-1 px-1">
          <span className="rounded-full bg-accent px-2.5 py-0.5 text-[10px] font-bold text-primary tabular-nums whitespace-nowrap">
            {durationLabel}
          </span>
          <ArrowRight className="h-3.5 w-3.5 text-muted-subtle" />
        </div>

        <div className="min-w-0 text-right">
          <p className="flex items-center justify-end gap-1 text-[10px] font-semibold uppercase tracking-wide text-muted-foreground">
            <span className="truncate">{endLabel}</span>
            <CalendarDays className="h-3 w-3 text-primary shrink-0" />
          </p>
          <p className="truncate font-heading text-sm font-bold text-foreground tabular-nums">
            {formatDisplayDate(endParts.date)}
          </p>
          <p className="inline-flex items-center gap-1 rounded bg-secondary px-1.5 py-0.5 font-mono text-[11px] font-semibold text-primary tabular-nums mt-0.5">
            <Clock className="h-2.5 w-2.5" />
            {endParts.time} WIB
          </p>
        </div>
      </button>

      {/* Inline Expandable Calendar & Time Panel */}
      {open && (
        <div className="rounded-xl border border-border bg-card p-3.5 shadow-card-overlap space-y-3.5">
          {/* Quick Presets */}
          <div className="flex flex-wrap items-center gap-1.5">
            <span className="mr-1 text-[11px] font-semibold text-muted-foreground">
              Pilih cepat:
            </span>
            <button
              type="button"
              onClick={() => applyPreset("today3h")}
              className="rounded-full border border-border bg-muted px-2.5 py-1 text-[11px] font-medium text-foreground transition-colors hover:border-primary hover:bg-accent hover:text-primary"
            >
              Hari Ini (+3 Jam)
            </button>
            <button
              type="button"
              onClick={() => applyPreset("tomorrow")}
              className="rounded-full border border-border bg-muted px-2.5 py-1 text-[11px] font-medium text-foreground transition-colors hover:border-primary hover:bg-accent hover:text-primary"
            >
              Besok (08:00–17:00)
            </button>
            <button
              type="button"
              onClick={() => applyPreset("weekend")}
              className="rounded-full border border-border bg-muted px-2.5 py-1 text-[11px] font-medium text-foreground transition-colors hover:border-primary hover:bg-accent hover:text-primary"
            >
              Akhir Pekan (Jum–Sen)
            </button>
            <button
              type="button"
              onClick={() => applyPreset("dinas3d")}
              className="rounded-full border border-border bg-muted px-2.5 py-1 text-[11px] font-medium text-foreground transition-colors hover:border-primary hover:bg-accent hover:text-primary"
            >
              Dinas 3 Hari
            </button>
          </div>

          {/* Selection Phase Hint */}
          <div className="rounded-lg bg-accent px-3 py-1.5 text-[11px] font-medium text-primary">
            {phase === "start"
              ? "Langkah 1 dari 2: Klik tanggal berangkat pada kalender."
              : "Langkah 2 dari 2: Klik tanggal kembali (klik tanggal yang sama untuk peminjaman jam-jaman)."}
          </div>

          {/* Calendar Month Grids */}
          <div className={cn("grid gap-4", !compact && "md:grid-cols-2")}>
            {monthsToShow.map((mObj, idx) => {
              const cells = buildMonthCells(mObj.year, mObj.month);
              const isFirst = idx === 0;
              const isLast = idx === monthsToShow.length - 1;
              return (
                <div key={`${mObj.year}-${mObj.month}`} className="space-y-2">
                  <div className="flex items-center justify-between">
                    {isFirst ? (
                      <button
                        type="button"
                        disabled={!canGoPrev}
                        onClick={() => shiftMonth(-1)}
                        aria-label="Bulan sebelumnya"
                        className="flex h-7 w-7 items-center justify-center rounded-lg border border-border text-foreground transition-colors hover:bg-muted disabled:cursor-not-allowed disabled:opacity-35"
                      >
                        <ChevronLeft className="h-4 w-4" />
                      </button>
                    ) : (
                      <span className="h-7 w-7" />
                    )}
                    <p className="font-heading text-xs font-bold capitalize text-foreground">
                      {formatMonthTitle(mObj.year, mObj.month)}
                    </p>
                    {isLast ? (
                      <button
                        type="button"
                        onClick={() => shiftMonth(1)}
                        aria-label="Bulan berikutnya"
                        className="flex h-7 w-7 items-center justify-center rounded-lg border border-border text-foreground transition-colors hover:bg-muted"
                      >
                        <ChevronRight className="h-4 w-4" />
                      </button>
                    ) : (
                      <span className="h-7 w-7" />
                    )}
                  </div>

                  <div className="grid grid-cols-7 text-center text-[10px] font-semibold text-muted-foreground">
                    {WEEKDAYS_MON.map((wd) => (
                      <div key={wd} className="py-1">
                        {wd}
                      </div>
                    ))}
                  </div>

                  <div
                    className="grid grid-cols-7 gap-y-1 text-center text-xs"
                    onMouseLeave={() => setHoveredDate(null)}
                  >
                    {cells.map((cell, ci) => {
                      if (!cell) return <div key={`empty-${ci}`} className="h-8" />;
                      const cellStr = toLocalDateInputValue(cell);
                      const isPast = disablePast && cell < todayDate;
                      const isToday = cellStr === todayStr;
                      const isStart = cellStr === startParts.date;
                      const isEnd =
                        phase === "start"
                          ? cellStr === endParts.date
                          : cellStr === previewEndDate;
                      const inRange =
                        cellStr > startParts.date && cellStr < previewEndDate;
                      const isSingleDay =
                        isStart && isEnd && startParts.date === previewEndDate;

                      return (
                        <button
                          key={cellStr}
                          type="button"
                          disabled={isPast}
                          onMouseEnter={() => {
                            if (!isPast && phase === "end") setHoveredDate(cellStr);
                          }}
                          onClick={() => handleDayClick(cellStr)}
                          className={cn(
                            "h-8 w-full text-xs tabular-nums transition-colors",
                            isPast &&
                              "cursor-not-allowed text-muted-subtle/45 line-through",
                            !isPast &&
                              !isStart &&
                              !isEnd &&
                              !inRange &&
                              "rounded-lg text-foreground hover:bg-accent hover:text-primary",
                            inRange && "bg-accent font-semibold text-primary",
                            isToday &&
                              !isStart &&
                              !isEnd &&
                              "font-bold ring-1 ring-inset ring-primary/40",
                            isSingleDay &&
                              "rounded-lg bg-primary font-bold text-primary-foreground",
                            isStart &&
                              !isSingleDay &&
                              "rounded-l-lg bg-primary font-bold text-primary-foreground",
                            isEnd &&
                              !isSingleDay &&
                              "rounded-r-lg bg-primary font-bold text-primary-foreground"
                          )}
                        >
                          {cell.getDate()}
                        </button>
                      );
                    })}
                  </div>
                </div>
              );
            })}
          </div>

          {/* Paired Time Selectors */}
          <div className="grid grid-cols-1 gap-3 border-t border-border pt-3 sm:grid-cols-2">
            <div className="space-y-1">
              <label className="text-[11px] font-semibold text-muted-foreground">
                Jam Berangkat ({formatDisplayDate(startParts.date)})
              </label>
              <Select
                value={startParts.time}
                onChange={(e) =>
                  emit(startParts.date, e.target.value, endParts.date, endParts.time)
                }
                className="font-mono text-xs tabular-nums"
              >
                {startTimeOptions.map((t) => {
                  const pastTime =
                    disablePast &&
                    startParts.date === todayStr &&
                    timeToMinutes(t) < timeToMinutes(nowSlotToday);
                  return (
                    <option key={t} value={t} disabled={pastTime}>
                      {t} WIB{pastTime ? " (lewat)" : ""}
                    </option>
                  );
                })}
              </Select>
            </div>
            <div className="space-y-1">
              <label className="text-[11px] font-semibold text-muted-foreground">
                Jam Kembali ({formatDisplayDate(endParts.date)})
              </label>
              <Select
                value={endParts.time}
                onChange={(e) =>
                  emit(startParts.date, startParts.time, endParts.date, e.target.value)
                }
                className="font-mono text-xs tabular-nums"
              >
                {endTimeOptions.map((t) => {
                  const invalidSameDay =
                    endParts.date === startParts.date &&
                    timeToMinutes(t) <= timeToMinutes(startParts.time);
                  return (
                    <option key={t} value={t} disabled={invalidSameDay}>
                      {t} WIB{invalidSameDay ? " (≤ jam mulai)" : ""}
                    </option>
                  );
                })}
              </Select>
            </div>
          </div>

          {/* Footer Apply Bar */}
          <div className="flex flex-wrap items-center justify-between gap-2 border-t border-border pt-3">
            <p className="text-[11px] text-muted-foreground tabular-nums">
              <strong className="text-foreground">
                {formatDisplayDate(startParts.date)} {startParts.time}
              </strong>{" "}
              &rarr;{" "}
              <strong className="text-foreground">
                {formatDisplayDate(endParts.date)} {endParts.time}
              </strong>{" "}
              <span className="font-semibold text-primary">
                ({durationLabel})
              </span>
            </p>
            <Button
              type="button"
              size="sm"
              variant="accent"
              onClick={() => setOpen(false)}
            >
              Selesai / Terapkan
            </Button>
          </div>
        </div>
      )}
    </div>
  );
}
