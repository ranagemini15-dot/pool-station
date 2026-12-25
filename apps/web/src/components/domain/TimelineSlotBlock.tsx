"use client";

import * as React from "react";
import {
  AlertTriangle,
  Car,
  ChevronLeft,
  ChevronRight,
  Clock,
  Lock,
  MapPin,
  Shield,
  User,
  UserCheck,
  Wrench,
} from "lucide-react";
import type { Booking, Vehicle, WorkOrder } from "@/lib/types";
import { cn, formatDateTimeID } from "@/lib/utils";
import {
  type BoardViewMode,
  type PositionedSlot,
  type TimelineDragMode,
  computeDurationLabel,
  formatReturnETA,
  formatSlotRangeLabel,
  formatTimeHM,
  isCrossDay,
} from "@/lib/board-timeline";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { getStatusMeta } from "@/theme/tokens";

export type TimelineHoverState =
  | {
      kind: "booking";
      slot: PositionedSlot<Booking>;
      anchorRect: DOMRect;
      vehicle?: Vehicle;
      requesterName?: string;
      driverName?: string;
      returnPoolName?: string;
      bufferMinutes: number;
      now: Date;
    }
  | {
      kind: "workOrder";
      slot: PositionedSlot<WorkOrder>;
      anchorRect: DOMRect;
      vehicle?: Vehicle;
    };

function DriverIcon({ mode }: { mode: string }) {
  if (mode === "INTERNAL_DRIVER") return <UserCheck className="h-3 w-3 shrink-0" />;
  if (mode === "EXTERNAL_DRIVER") return <Shield className="h-3 w-3 shrink-0" />;
  return <Car className="h-3 w-3 shrink-0" />;
}

interface TimelineSlotBlockProps {
  slot: PositionedSlot<Booking>;
  viewMode: BoardViewMode;
  laneTopPx: number;
  laneHeightPx: number;
  requesterName?: string;
  driverName?: string;
  vehicle?: Vehicle;
  returnPoolName?: string;
  bufferMinutes: number;
  now: Date;
  draggable?: boolean;
  resizableStart?: boolean;
  resizableEnd?: boolean;
  isDragging?: boolean;
  onDragHandlePointerDown?: (
    e: React.PointerEvent,
    mode: TimelineDragMode,
    slot: PositionedSlot<Booking>
  ) => void;
  onClick?: (booking: Booking) => void;
  onHoverStart?: (state: TimelineHoverState) => void;
  onHoverEnd?: () => void;
}

export const TimelineSlotBlock = React.memo(function TimelineSlotBlock({
  slot,
  viewMode,
  laneTopPx,
  laneHeightPx,
  requesterName,
  driverName,
  vehicle,
  returnPoolName,
  bufferMinutes,
  now,
  draggable,
  resizableStart,
  resizableEnd,
  isDragging,
  onDragHandlePointerDown,
  onClick,
  onHoverStart,
  onHoverEnd,
}: TimelineSlotBlockProps) {
  const {
    item: booking,
    leftPercent,
    widthPercent,
    bufferWidthPercent,
    continuesBefore,
    continuesAfter,
    start,
    end,
  } = slot;

  const meta = getStatusMeta(booking.status);
  const isCheckedOut = booking.status === "CHECKED_OUT";
  const isOverdue = isCheckedOut && now > end;
  const isPending = booking.status === "PENDING_APPROVAL";
  const isApproved = booking.status === "APPROVED";
  const isDone = booking.status === "CHECKED_IN" || booking.status === "COMPLETED";
  const isLocked = Boolean(
    booking.is_schedule_locked || booking.driver_ack_status === "CONFIRMED"
  );
  const crossDay = isCrossDay(start, end);

  const showBuffer = bufferWidthPercent > 0;
  const totalWidth = widthPercent + bufferWidthPercent;
  const barShare = totalWidth > 0 ? (widthPercent / totalWidth) * 100 : 100;
  const bufShare = totalWidth > 0 ? (bufferWidthPercent / totalWidth) * 100 : 0;

  let barStyleClass = meta.barClass;
  if (isOverdue) {
    barStyleClass =
      "bg-status-overdue text-destructive-foreground border-status-overdue";
  } else if (isCheckedOut) {
    barStyleClass =
      "bg-status-booked text-primary-foreground border-status-booked";
  } else if (isApproved) {
    barStyleClass =
      "bg-status-booked-soft text-status-booked border-status-booked/60";
  } else if (isPending) {
    barStyleClass =
      "bg-status-due-soon-soft text-status-due-soon border-dashed border-status-due-soon";
  } else if (isDone) {
    barStyleClass =
      "bg-status-available-soft text-status-available border-status-available/40";
  }

  const triggerHover = (el: HTMLElement | null) => {
    if (!el || !onHoverStart) return;
    onHoverStart({
      kind: "booking",
      slot,
      anchorRect: el.getBoundingClientRect(),
      vehicle,
      requesterName,
      driverName,
      returnPoolName,
      bufferMinutes,
      now,
    });
  };

  const compact = widthPercent < (viewMode === "month" ? 8 : 9);
  const primaryText = requesterName || booking.destination;
  const secondaryText = crossDay
    ? `${formatSlotRangeLabel(start, end)} · ${booking.destination}`
    : `${formatTimeHM(start)}–${formatTimeHM(end)} · ${booking.destination}`;

  return (
    <div
      style={{
        left: `${leftPercent}%`,
        width: `${totalWidth}%`,
        top: `${laneTopPx}px`,
        height: `${laneHeightPx}px`,
      }}
      className={cn(
        "group/slot absolute z-10 flex items-stretch transition-opacity",
        isDragging && "opacity-40"
      )}
    >
      {resizableStart && !continuesBefore && (
        <div
          role="separator"
          aria-label="Geser sisi kiri untuk ubah waktu mulai"
          title="Geser sisi kiri untuk ubah waktu/hari mulai"
          onPointerDown={(e) => {
            if (e.button !== 0) return;
            e.stopPropagation();
            onDragHandlePointerDown?.(e, "resize-start", slot);
          }}
          className="absolute inset-y-0 left-0 z-20 flex w-2.5 cursor-ew-resize items-center justify-center rounded-l-md transition-colors hover:bg-primary/25"
        >
          <span className="h-5 w-0.5 rounded-full bg-current opacity-0 transition-opacity group-hover/slot:opacity-70" />
        </div>
      )}

      <button
        type="button"
        onClick={() => onClick?.(booking)}
        onPointerDown={(e) => {
          if (!draggable || e.button !== 0) return;
          onDragHandlePointerDown?.(e, "move", slot);
        }}
        onMouseEnter={(e) => {
          if (!isDragging) triggerHover(e.currentTarget);
        }}
        onFocus={(e) => {
          if (!isDragging) triggerHover(e.currentTarget);
        }}
        onMouseLeave={() => onHoverEnd?.()}
        onBlur={() => onHoverEnd?.()}
        aria-label={`${booking.booking_code} — ${primaryText} (${formatSlotRangeLabel(start, end)})`}
        style={{ width: `${barShare}%` }}
        className={cn(
          "group flex h-full flex-col justify-center overflow-hidden border px-1.5 text-left transition-all hover:brightness-95 hover:shadow-row-hover focus:outline-none focus:ring-2 focus:ring-ring",
          draggable && "cursor-grab select-none active:cursor-grabbing",
          resizableStart && !continuesBefore && "pl-2.5",
          resizableEnd && !continuesAfter && !showBuffer && "pr-2.5",
          continuesBefore ? "rounded-l-none border-l-2" : "rounded-l-md",
          showBuffer || continuesAfter
            ? "rounded-r-none border-r-0"
            : "rounded-r-md",
          barStyleClass
        )}
      >
        <div className="flex items-center gap-1 min-w-0">
          {continuesBefore && (
            <ChevronLeft className="h-3 w-3 shrink-0 opacity-80" />
          )}
          {isCheckedOut && (
            <span
              className={cn(
                "h-1.5 w-1.5 rounded-full shrink-0 animate-pulse",
                isOverdue ? "bg-card" : "bg-card"
              )}
            />
          )}
          <DriverIcon mode={booking.driver_mode} />
          {isLocked && (
            <Lock
              className="h-3 w-3 shrink-0 opacity-90"
              aria-label="Booking terkunci (supir telah konfirmasi)"
            />
          )}
          {!compact && isOverdue && (
            <span className="shrink-0 rounded bg-card/20 px-1 py-0 text-[9px] font-bold tracking-wide">
              TELAT
            </span>
          )}
          {!compact && isCheckedOut && !isOverdue && (
            <span className="shrink-0 rounded bg-card/20 px-1 py-0 text-[9px] font-bold tracking-wide">
              DIPAKAI
            </span>
          )}
          {!compact && isApproved && isLocked && (
            <span className="shrink-0 rounded bg-status-available-soft px-1 py-0 text-[9px] font-bold tracking-wide text-status-available">
              TERKUNCI
            </span>
          )}
          {!compact && booking.driver_ack_status === "APPEALED" && (
            <span className="shrink-0 rounded bg-status-maintenance-soft px-1 py-0 text-[9px] font-bold tracking-wide text-status-maintenance">
              BANDING
            </span>
          )}
          <span className="truncate text-[11px] font-semibold leading-tight">
            {primaryText}
          </span>
          {continuesAfter && (
            <ChevronRight className="ml-auto h-3 w-3 shrink-0 opacity-80" />
          )}
        </div>
        {!compact && (
          <span className="truncate text-[10px] leading-tight tabular-nums opacity-90">
            {secondaryText}
          </span>
        )}
      </button>

      {showBuffer && (
        <div
          title={`Buffer ${bufferMinutes} menit (siap dipakai lagi setelah unit kembali)`}
          style={{ width: `${bufShare}%` }}
          className="bg-buffer-hatch h-full rounded-r-md border border-l-0 border-dashed border-status-booked/45"
        />
      )}

      {resizableEnd && !continuesAfter && (
        <div
          role="separator"
          aria-label="Geser sisi kanan untuk ubah waktu selesai"
          title="Geser sisi kanan untuk menambah/mengurangi hari atau waktu"
          onPointerDown={(e) => {
            if (e.button !== 0) return;
            e.stopPropagation();
            onDragHandlePointerDown?.(e, "resize-end", slot);
          }}
          style={{
            left: `calc(${barShare}% - 10px)`,
          }}
          className="absolute inset-y-0 z-20 flex w-2.5 cursor-ew-resize items-center justify-center rounded-r-md transition-colors hover:bg-primary/25"
        >
          <span className="h-5 w-0.5 rounded-full bg-current opacity-0 transition-opacity group-hover/slot:opacity-70" />
        </div>
      )}
    </div>
  );
});

interface WorkOrderTimelineBlockProps {
  slot: PositionedSlot<WorkOrder>;
  vehicle?: Vehicle;
  onHoverStart?: (state: TimelineHoverState) => void;
  onHoverEnd?: () => void;
}

export function WorkOrderTimelineBlock({
  slot,
  vehicle,
  onHoverStart,
  onHoverEnd,
}: WorkOrderTimelineBlockProps) {
  const { item: workOrder, leftPercent, widthPercent, continuesBefore, continuesAfter } =
    slot;

  const triggerHover = (el: HTMLElement | null) => {
    if (!el || !onHoverStart) return;
    onHoverStart({
      kind: "workOrder",
      slot,
      anchorRect: el.getBoundingClientRect(),
      vehicle,
    });
  };

  return (
    <button
      type="button"
      onMouseEnter={(e) => triggerHover(e.currentTarget)}
      onFocus={(e) => triggerHover(e.currentTarget)}
      onMouseLeave={() => onHoverEnd?.()}
      onBlur={() => onHoverEnd?.()}
      style={{
        left: `${leftPercent}%`,
        width: `${widthPercent}%`,
      }}
      className={cn(
        "absolute inset-y-1.5 z-0 flex items-center gap-1.5 overflow-hidden border border-status-maintenance/45 bg-status-maintenance-soft/90 px-2 text-left text-status-maintenance transition-opacity hover:opacity-95 focus:outline-none focus:ring-2 focus:ring-ring",
        continuesBefore ? "rounded-l-none border-l-2" : "rounded-l-md",
        continuesAfter ? "rounded-r-none border-r-2" : "rounded-r-md"
      )}
    >
      {continuesBefore && <ChevronLeft className="h-3.5 w-3.5 shrink-0" />}
      <Wrench className="h-3.5 w-3.5 shrink-0" />
      <span className="truncate text-[11px] font-semibold">
        {workOrder.issue_summary}
      </span>
      {continuesAfter && (
        <ChevronRight className="ml-auto h-3.5 w-3.5 shrink-0" />
      )}
    </button>
  );
}

interface TimelineHoverCardProps {
  state: TimelineHoverState | null;
}

export function TimelineHoverCard({ state }: TimelineHoverCardProps) {
  const [viewport, setViewport] = React.useState<{ w: number; h: number }>({
    w: 1440,
    h: 900,
  });

  React.useEffect(() => {
    const sync = () =>
      setViewport({ w: window.innerWidth, h: window.innerHeight });
    sync();
    window.addEventListener("resize", sync);
    return () => window.removeEventListener("resize", sync);
  }, []);

  if (!state) return null;

  const cardWidth = 320;
  const estHeight = state.kind === "booking" ? 285 : 210;
  const { anchorRect } = state;

  let left = anchorRect.left + anchorRect.width / 2 - cardWidth / 2;
  left = Math.max(12, Math.min(left, viewport.w - cardWidth - 12));

  let top = anchorRect.bottom + 8;
  if (top + estHeight > viewport.h - 12 && anchorRect.top - estHeight - 8 > 12) {
    top = anchorRect.top - estHeight - 8;
  }

  if (state.kind === "workOrder") {
    const { item: wo, start, end } = state.slot;
    return (
      <div
        role="tooltip"
        style={{ left: `${left}px`, top: `${top}px`, width: `${cardWidth}px` }}
        className="pointer-events-none fixed z-50 overflow-hidden rounded-xl border border-border bg-card shadow-card-overlap"
      >
        <div className="flex items-center justify-between gap-2 bg-tooltip-dark px-3.5 py-2.5 text-primary-foreground">
          <div className="flex items-center gap-1.5 min-w-0">
            <Wrench className="h-3.5 w-3.5 text-status-maintenance shrink-0" />
            <span className="truncate font-heading text-xs font-semibold">
              Work Order Bengkel
            </span>
          </div>
          <span className="rounded-full bg-card px-1 py-0.5 shrink-0">
            <StatusBadge status={wo.status} />
          </span>
        </div>
        <div className="space-y-2.5 p-3.5 text-xs">
          <p className="font-semibold text-foreground leading-snug">
            {wo.issue_summary}
          </p>
          <div className="grid grid-cols-2 gap-2 text-[11px]">
            <div>
              <p className="text-muted-foreground">Unit</p>
              <p className="font-mono font-semibold text-foreground tabular-nums">
                {state.vehicle?.plate_number ?? "-"}
              </p>
            </div>
            <div>
              <p className="text-muted-foreground">Bengkel / Tipe</p>
              <p className="truncate font-medium text-foreground">
                {wo.workshop_name || wo.order_type}
              </p>
            </div>
          </div>
          <div className="grid grid-cols-2 gap-2 rounded-lg bg-muted p-2 text-[11px]">
            <div>
              <p className="text-muted-foreground">Mulai Blokir</p>
              <p className="font-medium text-foreground tabular-nums">
                {formatDateTimeID(start.toISOString())}
              </p>
            </div>
            <div>
              <p className="text-muted-foreground">Est. Selesai</p>
              <p className="font-semibold text-status-maintenance tabular-nums">
                {formatDateTimeID(end.toISOString())}
              </p>
            </div>
          </div>
          {wo.is_unsafe_to_drive && (
            <div className="flex items-center gap-1.5 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-2 py-1 text-[11px] font-medium text-status-overdue">
              <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
              Unit terkunci (tidak aman dikemudikan)
            </div>
          )}
        </div>
      </div>
    );
  }

  const { item: b, start, end } = state.slot;
  const crossDay = isCrossDay(start, end);
  const durationLabel = computeDurationLabel(start, end);
  const readyAt = new Date(end.getTime() + state.bufferMinutes * 60000);
  const isOverdue = b.status === "CHECKED_OUT" && state.now > end;

  return (
    <div
      role="tooltip"
      style={{ left: `${left}px`, top: `${top}px`, width: `${cardWidth}px` }}
      className="pointer-events-none fixed z-50 overflow-hidden rounded-xl border border-border bg-card shadow-card-overlap"
    >
      <div className="flex items-center justify-between gap-2 bg-tooltip-dark px-3.5 py-2.5 text-primary-foreground">
        <div className="min-w-0">
          <div className="flex items-center gap-1.5">
            <span className="font-mono text-xs font-bold tabular-nums">
              {b.booking_code}
            </span>
            {crossDay && (
              <span className="rounded bg-card/15 px-1.5 py-0 text-[10px] font-semibold">
                Lintas Hari
              </span>
            )}
          </div>
          <p className="text-[10px] text-primary-foreground/80 tabular-nums">
            Durasi {durationLabel} · {b.trip_purpose}
          </p>
        </div>
        <span className="rounded-full bg-card px-1 py-0.5 shrink-0">
          <StatusBadge
            status={isOverdue ? "OVERDUE" : b.status}
            label={isOverdue ? "Terlambat" : undefined}
          />
        </span>
      </div>

      <div className="space-y-2.5 p-3.5 text-xs">
        <div className="space-y-1">
          <div className="flex items-center gap-1.5 font-semibold text-foreground">
            <MapPin className="h-3.5 w-3.5 text-primary shrink-0" />
            <span className="truncate">{b.destination}</span>
          </div>
          <div className="flex items-center justify-between gap-2 text-[11px] text-muted-foreground">
            <span className="inline-flex items-center gap-1 truncate">
              <User className="h-3 w-3 shrink-0" />
              {state.requesterName || b.requester_id.slice(0, 8)}
            </span>
            <span className="font-mono font-semibold text-foreground tabular-nums shrink-0">
              {state.vehicle?.plate_number ?? "-"}
            </span>
          </div>
          <div className="flex items-center justify-between gap-2 text-[11px] text-muted-foreground">
            <span className="inline-flex items-center gap-1 truncate">
              <DriverIcon mode={b.driver_mode} />
              {b.driver_mode === "INTERNAL_DRIVER"
                ? state.driverName || "Supir Internal (HRIS)"
                : b.driver_mode === "EXTERNAL_DRIVER"
                  ? b.external_driver_name || "Supir Eksternal"
                  : b.driver_mode === "VENDOR_DRIVER"
                    ? "Supir Vendor"
                    : "Lepas Kunci (SELF)"}
            </span>
            {state.returnPoolName && (
              <span className="truncate text-[10px]">
                Kembali: {state.returnPoolName}
              </span>
            )}
          </div>
        </div>

        <div className="grid grid-cols-2 gap-2 rounded-lg border border-border bg-muted p-2 text-[11px]">
          <div>
            <p className="text-muted-foreground">Keluar / Mulai</p>
            <p className="font-semibold text-foreground tabular-nums">
              {formatDateTimeID(start.toISOString())}
            </p>
          </div>
          <div>
            <p className="text-muted-foreground">Est. Balik ke Pool</p>
            <p
              className={cn(
                "font-semibold tabular-nums",
                isOverdue ? "text-status-overdue" : "text-primary"
              )}
            >
              {formatReturnETA(end, state.now)}
            </p>
            <p className="text-[10px] text-muted-foreground tabular-nums">
              {formatDateTimeID(end.toISOString())}
            </p>
          </div>
        </div>

        {["APPROVED", "CHECKED_OUT", "PENDING_APPROVAL"].includes(b.status) && (
          <div className="flex items-center gap-1.5 text-[11px] text-muted-foreground tabular-nums">
            <Clock className="h-3.5 w-3.5 shrink-0 text-status-booked" />
            <span>
              Siap dipakai lagi (+buffer {state.bufferMinutes}m):{" "}
              <strong className="text-foreground">
                {formatDateTimeID(readyAt.toISOString())}
              </strong>
            </span>
          </div>
        )}

        {b.status === "PENDING_APPROVAL" && b.pending_step && (
          <div className="rounded-md border border-status-due-soon/30 bg-status-due-soon-soft px-2 py-1 text-[11px] text-status-due-soon">
            Menunggu:{" "}
            <strong>
              {b.pending_step.step_label || b.pending_step.stage_type}
            </strong>
          </div>
        )}

        {(b.is_schedule_locked || b.driver_ack_status === "CONFIRMED") && (
          <div className="flex items-center gap-1.5 rounded-md border border-status-available/35 bg-status-available-soft px-2 py-1 text-[11px] font-medium text-status-available">
            <Lock className="h-3 w-3 shrink-0" />
            <span>Terkunci · Supir Sudah Konfirmasi (Terjadwalkan)</span>
          </div>
        )}

        {b.driver_ack_status === "APPEALED" && (
          <div className="flex items-center gap-1.5 rounded-md border border-status-maintenance/35 bg-status-maintenance-soft px-2 py-1 text-[11px] font-semibold text-status-maintenance">
            <AlertTriangle className="h-3 w-3 shrink-0" />
            <span>Supir Mengajukan Banding — Tinjau di Jadwal Supir</span>
          </div>
        )}

        <p className="border-t border-border pt-1.5 text-[10px] text-muted-subtle">
          Klik untuk detail lengkap, dispatch unit/supir, atau approval.
        </p>
      </div>
    </div>
  );
}
