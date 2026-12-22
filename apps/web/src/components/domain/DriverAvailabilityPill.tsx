"use client";

import { CheckCircle2, UserRound } from "lucide-react";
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
      className={cn(
        "flex items-center justify-between gap-3 rounded-lg border px-3 py-2 text-left text-xs transition-colors",
        selected
          ? "border-primary bg-accent text-foreground ring-1 ring-primary"
          : "border-border bg-card hover:bg-muted/60"
      )}
    >
      <div className="flex items-center gap-2">
        <span className="flex h-7 w-7 items-center justify-center rounded-full bg-status-available-soft text-status-available">
          <UserRound className="h-3.5 w-3.5" />
        </span>
        <div>
          <p className="font-semibold text-foreground">{driver.full_name}</p>
          <p className="text-[11px] text-muted-foreground">
            {driver.employee_id} · {driver.sim_type || "SIM A"}
          </p>
        </div>
      </div>
      <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2 py-0.5 text-[11px] font-medium text-status-available">
        <CheckCircle2 className="h-3 w-3" />
        {selected ? "Dipilih" : "Tersedia"}
      </span>
    </button>
  );
}
