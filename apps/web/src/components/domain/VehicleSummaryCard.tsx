"use client";

import { Car, Gauge, Users } from "lucide-react";
import type { Vehicle } from "@/lib/types";
import { formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { StatusBadge } from "@/components/ui/StatusBadge";

interface VehicleSummaryCardProps {
  vehicle: Vehicle;
  poolName?: string;
  onBook?: (vehicle: Vehicle) => void;
  onSelect?: (vehicle: Vehicle) => void;
}

export function VehicleSummaryCard({
  vehicle,
  poolName,
  onBook,
  onSelect,
}: VehicleSummaryCardProps) {
  const unavailable =
    !vehicle.is_active ||
    vehicle.status === "MAINTENANCE" ||
    vehicle.status === "OUT_OF_SERVICE";

  return (
    <Card className="flex flex-col justify-between p-4 transition-shadow hover:shadow-md">
      <div className="space-y-3">
        <div className="flex items-start justify-between gap-2">
          <div className="flex items-center gap-2.5">
            <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-accent text-primary">
              <Car className="h-4.5 w-4.5" />
            </div>
            <div>
              <button
                type="button"
                onClick={() => onSelect?.(vehicle)}
                className="text-left text-sm font-bold text-foreground hover:text-primary"
              >
                {vehicle.plate_number}
              </button>
              <p className="text-xs text-muted-foreground">
                {vehicle.brand} {vehicle.model}
              </p>
            </div>
          </div>
          <StatusBadge status={vehicle.status} />
        </div>

        <div className="flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
          <StatusBadge
            status={vehicle.ownership_type}
            showDot={false}
            className="px-2 py-0 text-[11px]"
          />
          <span className="rounded bg-muted px-2 py-0.5 text-[11px] font-medium text-foreground">
            {vehicle.category}
          </span>
          {poolName && (
            <span className="truncate text-[11px]">{poolName}</span>
          )}
        </div>

        <div className="flex items-center gap-4 border-t pt-2.5 text-xs text-muted-foreground">
          <span className="inline-flex items-center gap-1">
            <Gauge className="h-3.5 w-3.5" />
            {formatNumberID(vehicle.current_odometer_km)} km
          </span>
          <span className="inline-flex items-center gap-1">
            <Users className="h-3.5 w-3.5" />
            {vehicle.seat_capacity} kursi
          </span>
        </div>
      </div>

      {onBook && (
        <div className="mt-3 pt-1">
          <Button
            size="sm"
            variant={unavailable ? "outline" : "default"}
            className="w-full"
            disabled={unavailable}
            onClick={() => onBook(vehicle)}
          >
            {unavailable ? "Tidak Tersedia" : "Ajukan Booking"}
          </Button>
        </div>
      )}
    </Card>
  );
}
