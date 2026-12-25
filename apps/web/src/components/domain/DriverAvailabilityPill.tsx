"use client";

import { CheckCircle2, Clock, UserRound } from "lucide-react";
import type { AvailableDriver } from "@/lib/types";
import { cn } from "@/lib/utils";

interface DriverAvailabilityPillProps {
  driver: AvailableDriver;
  selected?: boolean;
  onSelect?: (driver: AvailableDriver) => void;
}

export function DriverAvailabilityPill({
  driver,
  selected = false,
  onSelect,
}: DriverAvailabilityPillProps) {
  return (
    <button
      type="button"
      onClick={() => onSelect?.(driver)}
      title={
        driver.is_holiday_overtime
          ? `Lembur hari libur: ${driver.holiday_note || "Akhir Pekan / Libur Nasional"}`
          : undefined
      }
      className={cn(
        "flex items-center justify-between gap-2 rounded-lg border px-3 py-2 text-left text-xs transition-colors",
        selected
          ? "border-primary bg-accent text-foreground ring-1 ring-primary"
          : "border-border bg-card hover:bg-muted/60"
      )}
    >
      <div className="flex min-w-0 items-center gap-2">
        <span
          className={cn(
            "flex h-7 w-7 shrink-0 items-center justify-center rounded-full",
            driver.is_holiday_overtime
              ? "bg-status-due-soon-soft text-status-due-soon"
              : "bg-status-available-soft text-status-available"
          )}
        >
          <UserRound className="h-3.5 w-3.5" />
        </span>
        <div className="min-w-0">
          <p className="truncate font-semibold text-foreground">
            {driver.full_name}
          </p>
          <p className="truncate text-[11px] text-muted-foreground">
            {driver.employee_id} · {driver.sim_type || "SIM A"}
          </p>
        </div>
      </div>
      <div className="flex shrink-0 flex-col items-end gap-0.5">
        <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2 py-0.5 text-[10px] font-medium text-status-available">
          <CheckCircle2 className="h-3 w-3" />
          {selected ? "Dipilih" : "Tersedia"}
        </span>
        {driver.is_holiday_overtime && (
          <span className="inline-flex items-center gap-0.5 rounded-full bg-status-due-soon-soft px-1.5 py-0 text-[9px] font-semibold text-status-due-soon">
            <Clock className="h-2.5 w-2.5" />
            Libur / Lembur
          </span>
        )}
      </div>
    </button>
  );
}
