"use client";

import * as React from "react";
import { Maximize2, ZoomIn, ZoomOut } from "lucide-react";
import type { Geofence, Pool, Vehicle, VehicleLocationResponse } from "@/lib/types";
import { cn } from "@/lib/utils";

interface InteractiveFleetMapProps {
  vehicles: Vehicle[];
  pools: Pool[];
  geofences: Geofence[];
  locations: Record<string, VehicleLocationResponse>;
  selectedVehicleId?: string | null;
  onSelectVehicle: (vehicle: Vehicle) => void;
}

interface LatLng {
  lat: number;
  lng: number;
}

const VIEW_W = 800;
const VIEW_H = 380;
const PAD = 42;

function extractPolygonCoords(geo: Geofence): LatLng[] {
  try {
    const raw = (geo as Geofence & { area?: unknown }).area ?? geo.area_geojson;
    const area = raw as { type?: string; coordinates?: number[][][] } | undefined;
    if (area?.type === "Polygon" && Array.isArray(area.coordinates?.[0])) {
      return area.coordinates[0]
        .filter((pair) => Array.isArray(pair) && pair.length >= 2)
        .map(([lng, lat]) => ({ lat: Number(lat), lng: Number(lng) }));
    }
  } catch {
    // ignore malformed geojson
  }
  return [];
}

function statusPinClass(status: string): string {
  switch (status.toUpperCase()) {
    case "AVAILABLE":
      return "fill-status-available stroke-card";
    case "IN_USE":
    case "BOOKED":
      return "fill-status-booked stroke-card";
    case "MAINTENANCE":
      return "fill-status-maintenance stroke-card";
    case "OVERDUE":
      return "fill-status-overdue stroke-card";
    case "DUE_SOON":
      return "fill-status-due-soon stroke-card";
    default:
      return "fill-status-out-of-service stroke-card";
  }
}

export function InteractiveFleetMap({
  vehicles,
  pools,
  geofences,
  locations,
  selectedVehicleId,
  onSelectVehicle,
}: InteractiveFleetMapProps) {
  const [zoom, setZoom] = React.useState(1);

  const allPoints = React.useMemo(() => {
    const pts: LatLng[] = [];
    for (const p of pools) {
      if (Number.isFinite(p.latitude) && Number.isFinite(p.longitude)) {
        pts.push({ lat: p.latitude, lng: p.longitude });
      }
    }
    for (const v of vehicles) {
      const latest = locations[v.id]?.latest;
      if (latest) {
        pts.push({ lat: latest.latitude, lng: latest.longitude });
      }
    }
    for (const g of geofences) {
      pts.push(...extractPolygonCoords(g));
    }
    if (selectedVehicleId && locations[selectedVehicleId]?.history) {
      for (const h of locations[selectedVehicleId].history.slice(0, 40)) {
        pts.push({ lat: h.latitude, lng: h.longitude });
      }
    }
    if (pts.length === 0) {
      // Default Bandung/Jakarta reference box so empty map renders cleanly
      pts.push({ lat: -6.95, lng: 107.58 }, { lat: -6.88, lng: 107.68 });
    }
    return pts;
  }, [pools, vehicles, locations, geofences, selectedVehicleId]);

  const bounds = React.useMemo(() => {
    let minLat = Math.min(...allPoints.map((p) => p.lat));
    let maxLat = Math.max(...allPoints.map((p) => p.lat));
    let minLng = Math.min(...allPoints.map((p) => p.lng));
    let maxLng = Math.max(...allPoints.map((p) => p.lng));

    const latSpan = Math.max(0.015, maxLat - minLat);
    const lngSpan = Math.max(0.015, maxLng - minLng);
    const midLat = (minLat + maxLat) / 2;
    const midLng = (minLng + maxLng) / 2;

    const scaledLat = latSpan / zoom;
    const scaledLng = lngSpan / zoom;

    minLat = midLat - scaledLat / 2;
    maxLat = midLat + scaledLat / 2;
    minLng = midLng - scaledLng / 2;
    maxLng = midLng + scaledLng / 2;

    return { minLat, maxLat, minLng, maxLng, latSpan: scaledLat, lngSpan: scaledLng };
  }, [allPoints, zoom]);

  const project = (pt: LatLng): { x: number; y: number } => {
    const x = PAD + ((pt.lng - bounds.minLng) / bounds.lngSpan) * (VIEW_W - PAD * 2);
    const y = PAD + ((bounds.maxLat - pt.lat) / bounds.latSpan) * (VIEW_H - PAD * 2);
    return { x, y };
  };

  const selectedTrail = React.useMemo(() => {
    if (!selectedVehicleId) return "";
    const hist = locations[selectedVehicleId]?.history ?? [];
    if (hist.length < 2) return "";
    return hist
      .slice(0, 40)
      .reverse()
      .map((p) => {
        const x = PAD + ((p.longitude - bounds.minLng) / bounds.lngSpan) * (VIEW_W - PAD * 2);
        const y = PAD + ((bounds.maxLat - p.latitude) / bounds.latSpan) * (VIEW_H - PAD * 2);
        return `${x.toFixed(1)},${y.toFixed(1)}`;
      })
      .join(" ");
  }, [selectedVehicleId, locations, bounds]);

  const pinnedVehicles = vehicles.filter((v) => Boolean(locations[v.id]?.latest));

  return (
    <div className="overflow-hidden rounded-xl border border-border bg-card">
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-border bg-muted/50 px-4 py-2.5">
        <div className="flex flex-wrap items-center gap-3 text-[11px] font-medium text-muted-foreground">
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-full bg-status-available" />
            Tersedia
          </span>
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-full bg-status-booked" />
            Digunakan
          </span>
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-full bg-status-overdue" />
            Overdue
          </span>
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-sm border border-primary bg-accent" />
            Geofence / Pool
          </span>
        </div>

        <div className="flex items-center gap-1">
          <button
            type="button"
            onClick={() => setZoom((z) => Math.min(4, Number((z + 0.4).toFixed(1))))}
            title="Perbesar peta"
            className="flex h-7 w-7 items-center justify-center rounded-md border border-border bg-card text-foreground hover:bg-accent hover:text-primary"
          >
            <ZoomIn className="h-3.5 w-3.5" />
          </button>
          <button
            type="button"
            onClick={() => setZoom((z) => Math.max(0.6, Number((z - 0.4).toFixed(1))))}
            title="Perkecil peta"
            className="flex h-7 w-7 items-center justify-center rounded-md border border-border bg-card text-foreground hover:bg-accent hover:text-primary"
          >
            <ZoomOut className="h-3.5 w-3.5" />
          </button>
          <button
            type="button"
            onClick={() => setZoom(1)}
            title="Reset tampilan"
            className="flex h-7 items-center gap-1 rounded-md border border-border bg-card px-2 text-[11px] font-semibold text-foreground hover:bg-accent hover:text-primary"
          >
            <Maximize2 className="h-3 w-3" />
            Fit
          </button>
        </div>
      </div>

      <div className="relative bg-background">
        <svg
          viewBox={`0 0 ${VIEW_W} ${VIEW_H}`}
          className="h-[340px] w-full select-none"
          role="img"
          aria-label="Peta interaktif posisi kendaraan dan geofence"
        >
          {/* Coordinate grid */}
          {Array.from({ length: 7 }).map((_, i) => {
            const x = PAD + (i / 6) * (VIEW_W - PAD * 2);
            return (
              <line
                key={`vx-${i}`}
                x1={x}
                y1={0}
                x2={x}
                y2={VIEW_H}
                className="stroke-border/70"
                strokeWidth="1"
                strokeDasharray="3 4"
              />
            );
          })}
          {Array.from({ length: 5 }).map((_, i) => {
            const y = PAD + (i / 4) * (VIEW_H - PAD * 2);
            return (
              <line
                key={`hy-${i}`}
                x1={0}
                y1={y}
                x2={VIEW_W}
                y2={y}
                className="stroke-border/70"
                strokeWidth="1"
                strokeDasharray="3 4"
              />
            );
          })}

          {/* Geofence polygons */}
          {geofences.map((g) => {
            const poly = extractPolygonCoords(g);
            if (poly.length < 3) return null;
            const d = poly
              .map((p) => {
                const { x, y } = project(p);
                return `${x.toFixed(1)},${y.toFixed(1)}`;
              })
              .join(" ");
            return (
              <g key={g.id}>
                <polygon
                  points={d}
                  className={cn(
                    "fill-primary/10 stroke-primary/60",
                    !g.is_active && "opacity-40"
                  )}
                  strokeWidth="1.5"
                  strokeDasharray="5 3"
                />
                <text
                  x={project(poly[0]).x + 6}
                  y={project(poly[0]).y + 14}
                  className="fill-primary text-[10px] font-semibold"
                >
                  {g.name}
                </text>
              </g>
            );
          })}

          {/* Pool markers */}
          {pools.map((p) => {
            const { x, y } = project({ lat: p.latitude, lng: p.longitude });
            return (
              <g key={p.id}>
                <circle
                  cx={x}
                  cy={y}
                  r={18}
                  className="fill-primary/10 stroke-primary/40"
                  strokeWidth="1"
                />
                <rect
                  x={x - 5}
                  y={y - 5}
                  width={10}
                  height={10}
                  rx={2}
                  className="fill-primary stroke-card"
                  strokeWidth="1.5"
                />
                <text
                  x={x}
                  y={y + 28}
                  textAnchor="middle"
                  className="fill-foreground text-[10px] font-bold"
                >
                  {p.code}
                </text>
              </g>
            );
          })}

          {/* Breadcrumb trail for selected vehicle */}
          {selectedTrail && (
            <polyline
              points={selectedTrail}
              fill="none"
              className="stroke-status-booked"
              strokeWidth="2.5"
              strokeLinecap="round"
              strokeLinejoin="round"
            />
          )}

          {/* Vehicle pins */}
          {pinnedVehicles.map((v) => {
            const latest = locations[v.id]?.latest;
            if (!latest) return null;
            const { x, y } = project({ lat: latest.latitude, lng: latest.longitude });
            const isSelected = selectedVehicleId === v.id;
            return (
              <g
                key={v.id}
                onClick={() => onSelectVehicle(v)}
                className="cursor-pointer"
              >
                {isSelected && (
                  <circle
                    cx={x}
                    cy={y}
                    r={16}
                    className="fill-primary/20 stroke-primary"
                    strokeWidth="2"
                  />
                )}
                <circle
                  cx={x}
                  cy={y}
                  r={8}
                  className={statusPinClass(v.status)}
                  strokeWidth="2"
                />
                <text
                  x={x}
                  y={y - 12}
                  textAnchor="middle"
                  className="fill-foreground text-[10px] font-bold"
                >
                  {v.plate_number}
                </text>
              </g>
            );
          })}
        </svg>

        <div className="pointer-events-none flex items-center justify-between border-t border-border bg-card/90 px-4 py-1.5 text-[10px] text-muted-subtle tabular-nums">
          <span>
            Lat {bounds.minLat.toFixed(4)} .. {bounds.maxLat.toFixed(4)} · Lng{" "}
            {bounds.minLng.toFixed(4)} .. {bounds.maxLng.toFixed(4)}
          </span>
          <span>
            {pinnedVehicles.length} pin unit · {pools.length} pool · {geofences.length} zona
          </span>
        </div>
      </div>
    </div>
  );
}
