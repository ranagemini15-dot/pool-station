"use client";

import * as React from "react";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import { Layers, LocateFixed } from "lucide-react";
import type { Geofence, Pool, Vehicle, VehicleLocationResponse } from "@/lib/types";
import { cn, formatDateTimeID } from "@/lib/utils";

export interface LeafletFleetMapProps {
  vehicles: Vehicle[];
  pools: Pool[];
  geofences: Geofence[];
  locations: Record<string, VehicleLocationResponse>;
  selectedVehicleId?: string | null;
  onSelectVehicle: (vehicle: Vehicle) => void;
  pickMode?: boolean;
  onPickCoordinate?: (lat: number, lng: number) => void;
}

type TileMode = "osm" | "clean" | "satellite";

const TILE_URLS: Record<
  TileMode,
  { url: string; attr: string; label: string; maxZoom: number }
> = {
  osm: {
    url: "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
    attr: "&copy; OpenStreetMap contributors",
    label: "OSM",
    maxZoom: 19,
  },
  clean: {
    url: "https://{s}.tile.openstreetmap.fr/hot/{z}/{x}/{y}.png",
    attr: "&copy; OpenStreetMap contributors, Tiles style by Humanitarian OpenStreetMap Team",
    label: "Bersih",
    maxZoom: 19,
  },
  satellite: {
    url: "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}",
    attr: "Tiles &copy; Esri",
    label: "Satelit",
    maxZoom: 18,
  },
};

function readCssHsl(varName: string, fallback: string): string {
  if (typeof window === "undefined") return fallback;
  const val = getComputedStyle(document.documentElement)
    .getPropertyValue(varName)
    .trim();
  return val ? `hsl(${val})` : fallback;
}

function statusBgClass(status: string): string {
  switch (status.toUpperCase()) {
    case "AVAILABLE":
      return "bg-status-available";
    case "IN_USE":
    case "BOOKED":
      return "bg-status-booked";
    case "MAINTENANCE":
      return "bg-status-maintenance";
    case "OVERDUE":
      return "bg-status-overdue";
    case "DUE_SOON":
      return "bg-status-due-soon";
    default:
      return "bg-status-out-of-service";
  }
}

function extractPolygonLatLngs(geo: Geofence): L.LatLngExpression[] {
  try {
    const raw = (geo as Geofence & { area?: unknown }).area ?? geo.area_geojson;
    const area = raw as { type?: string; coordinates?: number[][][] } | undefined;
    if (area?.type === "Polygon" && Array.isArray(area.coordinates?.[0])) {
      return area.coordinates[0]
        .filter((pair) => Array.isArray(pair) && pair.length >= 2)
        .map(([lng, lat]) => [Number(lat), Number(lng)] as L.LatLngTuple);
    }
  } catch {
    // ignore malformed geojson
  }
  return [];
}

export function LeafletFleetMap({
  vehicles,
  pools,
  geofences,
  locations,
  selectedVehicleId,
  onSelectVehicle,
  pickMode = false,
  onPickCoordinate,
}: LeafletFleetMapProps) {
  const containerRef = React.useRef<HTMLDivElement | null>(null);
  const mapRef = React.useRef<L.Map | null>(null);
  const tileRef = React.useRef<L.TileLayer | null>(null);
  const overlayRef = React.useRef<L.LayerGroup | null>(null);
  const pickCbRef = React.useRef(onPickCoordinate);
  const pickModeRef = React.useRef(pickMode);
  const [tileMode, setTileMode] = React.useState<TileMode>("osm");

  React.useEffect(() => {
    pickCbRef.current = onPickCoordinate;
    pickModeRef.current = pickMode;
    if (containerRef.current) {
      containerRef.current.style.cursor = pickMode ? "crosshair" : "";
    }
  }, [onPickCoordinate, pickMode]);

  // Mount Leaflet map safely under React 19 StrictMode
  React.useEffect(() => {
    if (!containerRef.current || mapRef.current) return;
    const map = L.map(containerRef.current, {
      center: [-6.9175, 107.6191],
      zoom: 12,
      zoomControl: true,
    });
    const layer = L.tileLayer(TILE_URLS.osm.url, {
      attribution: TILE_URLS.osm.attr,
      maxZoom: TILE_URLS.osm.maxZoom,
    }).addTo(map);
    const group = L.layerGroup().addTo(map);

    map.on("click", (e: L.LeafletMouseEvent) => {
      if (pickModeRef.current && pickCbRef.current) {
        pickCbRef.current(
          Number(e.latlng.lat.toFixed(6)),
          Number(e.latlng.lng.toFixed(6))
        );
      }
    });

    mapRef.current = map;
    tileRef.current = layer;
    overlayRef.current = group;

    return () => {
      map.remove();
      mapRef.current = null;
      tileRef.current = null;
      overlayRef.current = null;
    };
  }, []);

  // Switch tile layer when tileMode toggles
  React.useEffect(() => {
    const map = mapRef.current;
    if (!map) return;
    if (tileRef.current) {
      map.removeLayer(tileRef.current);
    }
    const cfg = TILE_URLS[tileMode];
    tileRef.current = L.tileLayer(cfg.url, {
      attribution: cfg.attr,
      maxZoom: cfg.maxZoom,
    }).addTo(map);
    tileRef.current.bringToBack();
  }, [tileMode]);

  const fitAllPoints = React.useCallback(() => {
    const map = mapRef.current;
    if (!map) return;
    const pts: L.LatLngTuple[] = [];
    for (const p of pools) {
      if (Number.isFinite(p.latitude) && Number.isFinite(p.longitude)) {
        pts.push([p.latitude, p.longitude]);
      }
    }
    for (const v of vehicles) {
      const latest = locations[v.id]?.latest;
      if (latest) pts.push([latest.latitude, latest.longitude]);
    }
    for (const g of geofences) {
      const coords = extractPolygonLatLngs(g) as L.LatLngTuple[];
      pts.push(...coords);
    }
    if (pts.length === 1) {
      map.setView(pts[0], 14);
    } else if (pts.length > 1) {
      map.fitBounds(L.latLngBounds(pts), { padding: [36, 36], maxZoom: 15 });
    }
  }, [pools, vehicles, locations, geofences]);

  // Draw overlays (pools, geofences, history polyline, vehicle markers)
  React.useEffect(() => {
    const group = overlayRef.current;
    const map = mapRef.current;
    if (!group || !map) return;
    group.clearLayers();

    const primaryColor = readCssHsl("--primary", "currentColor");
    const bookedColor = readCssHsl("--status-booked", "currentColor");
    const maintColor = readCssHsl("--status-maintenance", "currentColor");
    const availColor = readCssHsl("--status-available", "currentColor");

    // 1. Geofence polygons
    for (const g of geofences) {
      const latlngs = extractPolygonLatLngs(g);
      if (latlngs.length < 3) continue;
      const stroke =
        g.fence_type === "WORKSHOP"
          ? maintColor
          : g.fence_type === "POOL"
            ? availColor
            : primaryColor;
      L.polygon(latlngs, {
        color: stroke,
        weight: 2,
        dashArray: g.fence_type === "OPERATIONAL_ZONE" ? "6 4" : undefined,
        fillColor: stroke,
        fillOpacity: 0.1,
      })
        .bindPopup(`<strong>${g.name}</strong><br/>${g.fence_type}`)
        .addTo(group);
    }

    // 2. Pools & radius circles
    for (const p of pools) {
      if (!Number.isFinite(p.latitude) || !Number.isFinite(p.longitude)) continue;
      L.circle([p.latitude, p.longitude], {
        radius: Math.max(30, p.radius_meters || 200),
        color: primaryColor,
        weight: 1.5,
        fillColor: primaryColor,
        fillOpacity: 0.12,
      }).addTo(group);

      const poolIcon = L.divIcon({
        className: "ps-pool-marker",
        html: `<div class="rounded-md border border-primary bg-card px-1.5 py-0.5 text-[10px] font-bold text-primary shadow-sm whitespace-nowrap">${p.code}</div>`,
        iconSize: [0, 0],
        iconAnchor: [18, 10],
      });
      L.marker([p.latitude, p.longitude], { icon: poolIcon })
        .bindPopup(`<strong>${p.code} — ${p.name}</strong><br/>Radius: ${p.radius_meters} m`)
        .addTo(group);
    }

    // 3. Selected vehicle route polyline
    if (selectedVehicleId && locations[selectedVehicleId]?.history) {
      const hist = locations[selectedVehicleId].history
        .slice(0, 80)
        .reverse();
      if (hist.length >= 2) {
        const lineCoords: L.LatLngTuple[] = hist.map((pt) => [
          pt.latitude,
          pt.longitude,
        ]);
        L.polyline(lineCoords, {
          color: bookedColor,
          weight: 4,
          opacity: 0.85,
        }).addTo(group);

        const startPt = lineCoords[0];
        L.circleMarker(startPt, {
          radius: 5,
          color: bookedColor,
          fillColor: availColor,
          fillOpacity: 1,
          weight: 2,
        })
          .bindPopup("Titik awal rute")
          .addTo(group);
      }
    }

    // 4. Vehicle markers
    for (const v of vehicles) {
      const latest = locations[v.id]?.latest;
      if (!latest) continue;
      const isSelected = v.id === selectedVehicleId;
      const bg = statusBgClass(v.status);
      const icon = L.divIcon({
        className: "ps-veh-marker",
        html: `<div class="flex items-center gap-1 rounded-full border-2 border-card px-2 py-0.5 text-[10px] font-bold text-primary-foreground shadow-md whitespace-nowrap ${bg} ${isSelected ? "ring-2 ring-primary scale-110" : ""}">${v.plate_number}</div>`,
        iconSize: [0, 0],
        iconAnchor: [34, 12],
      });

      const speedTxt =
        latest.speed_kmh != null ? `${Math.round(latest.speed_kmh)} km/jam` : "-";
      const timeTxt = latest.recorded_at
        ? formatDateTimeID(latest.recorded_at)
        : "-";

      const marker = L.marker([latest.latitude, latest.longitude], { icon })
        .bindPopup(
          `<div style="font-size:12px"><strong>${v.plate_number}</strong><br/>${v.brand} ${v.model}<br/>Status: <b>${v.status}</b><br/>Kecepatan: ${speedTxt}<br/>Ping: ${timeTxt}</div>`
        )
        .on("click", () => onSelectVehicle(v));
      marker.addTo(group);
    }
  }, [vehicles, pools, geofences, locations, selectedVehicleId, onSelectVehicle]);

  // Center on selected vehicle or fit bounds once on data arrival
  const hasFittedRef = React.useRef(false);
  React.useEffect(() => {
    const map = mapRef.current;
    if (!map) return;
    if (selectedVehicleId && locations[selectedVehicleId]?.latest) {
      const l = locations[selectedVehicleId].latest!;
      map.panTo([l.latitude, l.longitude], { animate: true });
      return;
    }
    if (!hasFittedRef.current && (pools.length > 0 || Object.keys(locations).length > 0)) {
      fitAllPoints();
      hasFittedRef.current = true;
    }
  }, [selectedVehicleId, locations, pools, fitAllPoints]);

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
            <span className="h-2.5 w-2.5 rounded-full bg-status-maintenance" />
            Servis
          </span>
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-sm border border-primary bg-accent" />
            Geofence / Pool
          </span>
        </div>
        <div className="flex items-center gap-1.5">
          {pickMode && (
            <span className="rounded-md border border-primary/30 bg-accent px-2 py-1 text-[10px] font-bold text-primary">
              Klik peta untuk pilih koordinat
            </span>
          )}
          <div
            className="inline-flex items-center rounded-md border border-border bg-card p-0.5"
            role="group"
            aria-label="Pilih gaya peta"
          >
            <Layers className="mx-1.5 h-3.5 w-3.5 text-primary" />
            {(["osm", "clean", "satellite"] as const).map((mode) => {
              const active = tileMode === mode;
              return (
                <button
                  key={mode}
                  type="button"
                  onClick={() => setTileMode(mode)}
                  aria-pressed={active}
                  className={cn(
                    "rounded px-2 py-0.5 text-[11px] font-semibold transition-colors",
                    active
                      ? "bg-primary text-primary-foreground"
                      : "text-muted-foreground hover:bg-muted hover:text-foreground"
                  )}
                >
                  {TILE_URLS[mode].label}
                </button>
              );
            })}
          </div>
          <button
            type="button"
            onClick={fitAllPoints}
            className="inline-flex items-center gap-1 rounded-md border border-border bg-card px-2 py-1 text-[11px] font-semibold text-foreground hover:bg-muted"
            title="Fit semua unit & pool"
          >
            <LocateFixed className="h-3.5 w-3.5 text-primary" />
            Fit
          </button>
        </div>
      </div>

      <div ref={containerRef} className="relative z-0 h-[430px] w-full bg-muted/30" />
    </div>
  );
}
