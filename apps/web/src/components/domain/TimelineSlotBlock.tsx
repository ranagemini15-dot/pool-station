"use client";

import { Car, Shield, UserCheck, Wrench } from "lucide-react";
import type { Booking, WorkOrder } from "@/lib/types";
import { cn, formatTimeID } from "@/lib/utils";
import { getStatusMeta } from "@/theme/tokens";

interface TimelineSlotBlockProps {
  booking: Booking;
  leftPercent: number;
  widthPercent: number;
  bufferWidthPercent?: number;
  requesterName?: string;
  onClick?: (booking: Booking) => void;
}

function DriverIcon({ mode }: { mode: string }) {
  if (mode === "INTERNAL_DRIVER") return <UserCheck className="h-3 w-3 shrink-0" />;
  if (mode === "EXTERNAL_DRIVER") return <Shield className="h-3 w-3 shrink-0" />;
  return <Car className="h-3 w-3 shrink-0" />;
}

export function TimelineSlotBlock({
  booking,
  leftPercent,
  widthPercent,
  bufferWidthPercent = 3,
  requesterName,
  onClick,
}: TimelineSlotBlockProps) {
  const meta = getStatusMeta(booking.status);
  const safeWidth = Math.max(widthPercent, 5);
  const showBuffer =
    ["APPROVED", "CHECKED_OUT", "PENDING_APPROVAL"].includes(booking.status) &&
    leftPercent + safeWidth < 99;
  const clampedBuffer = Math.min(
    bufferWidthPercent,
    Math.max(0, 100 - (leftPercent + safeWidth))
  );

  return (
    <div
      style={{
        left: `${leftPercent}%`,
        width: `${safeWidth + (showBuffer ? clampedBuffer : 0)}%`,
      }}
      className="absolute top-1.5 bottom-1.5 flex items-stretch"
    >
      <button
        type="button"
        onClick={() => onClick?.(booking)}
        title={`${booking.booking_code} — ${booking.destination} (${formatTimeID(booking.start_time)}–${formatTimeID(booking.end_time)})`}
        style={{
          width: showBuffer
            ? `${(safeWidth / (safeWidth + clampedBuffer)) * 100}%`
            : "100%",
        }}
        className={cn(
          "flex h-full flex-col justify-center overflow-hidden border px-2 text-left transition-opacity hover:opacity-90",
          showBuffer ? "rounded-l-md border-r-0" : "rounded-md",
          meta.barClass
        )}
      >
        <div className="flex items-center gap-1 min-w-0">
          <DriverIcon mode={booking.driver_mode} />
          <span className="truncate text-[11px] font-semibold leading-tight">
            {requesterName || booking.destination}
          </span>
        </div>
        <span className="truncate text-[10px] leading-tight tabular-nums opacity-85">
          {formatTimeID(booking.start_time)}–{formatTimeID(booking.end_time)} ·{" "}
          {booking.destination}
        </span>
      </button>

      {showBuffer && clampedBuffer > 0 && (
        <div
          title="Buffer 30 menit (terkunci otomatis)"
          style={{
            width: `${(clampedBuffer / (safeWidth + clampedBuffer)) * 100}%`,
          }}
          className="bg-buffer-hatch h-full rounded-r-md border border-l-0 border-dashed border-status-booked/40"
        />
      )}
    </div>
  );
}

interface WorkOrderTimelineBlockProps {
  workOrder: WorkOrder;
  leftPercent: number;
  widthPercent: number;
}

export function WorkOrderTimelineBlock({
  workOrder,
  leftPercent,
  widthPercent,
}: WorkOrderTimelineBlockProps) {
  return (
    <div
      style={{
        left: `${leftPercent}%`,
        width: `${Math.max(widthPercent, 6)}%`,
      }}
      title={`Work Order: ${workOrder.issue_summary}`}
      className="absolute top-1.5 bottom-1.5 flex items-center gap-1.5 overflow-hidden rounded-md border border-status-maintenance/40 bg-status-maintenance-soft px-2 text-status-maintenance"
    >
      <Wrench className="h-3.5 w-3.5 shrink-0" />
      <span className="truncate text-[11px] font-semibold">
        {workOrder.issue_summary}
      </span>
    </div>
  );
}
