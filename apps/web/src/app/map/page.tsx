"use client";

import * as React from "react";
import Link from "next/link";
import {
  AlertCircle,
  Check,
  Gauge,
  MapPin,
  MapPinOff,
  Navigation,
  Plus,
  Radio,
  RefreshCw,
  Search,
  Settings2,
} from "lucide-react";
import {
  ApiClientError,
  createGeofence,
  getGeofenceAlerts,
  getGeofences,
  getPools,
  getTenantPolicies,
  getVehicleLocation,
  getVehicles,
} from "@/lib/api";
import { acknowledgeGeofenceAlert } from "@/lib/fleetio-api";
import { InteractiveFleetMap } from "@/components/domain/InteractiveFleetMap";
import type {
  Geofence,
  GeofenceAlert,
  Pool,
  TenantPolicy,
  Vehicle,
  VehicleLocationResponse,
} from "@/lib/types";
import { cn, formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

type StatusPill = "ALL" | "IN_USE" | "AVAILABLE" | "OVERDUE" | "MAINTENANCE";

function MapContent() {
  const { can } = useRole();
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [geofences, setGeofences] = React.useState<Geofence[]>([]);
  const [alerts, setAlerts] = React.useState<GeofenceAlert[]>([]);
  const [policy, setPolicy] = React.useState<TenantPolicy | null>(null);
  const [locations, setLocations] = React.useState<
    Record<string, VehicleLocationResponse>
  >({});
  const [selectedVeh, setSelectedVeh] = React.useState<Vehicle | null>(null);
  const [search, setSearch] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState<StatusPill>("ALL");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [geoOpen, setGeoOpen] = React.useState(false);
  const [geoName, setGeoName] = React.useState("");
  const [geoType, setGeoType] = React.useState<
    "POOL" | "OPERATIONAL_ZONE" | "WORKSHOP"
  >("OPERATIONAL_ZONE");
  const [centerLat, setCenterLat] = React.useState("-6.9175");
  const [centerLng, setCenterLng] = React.useState("107.6191");
  const [delta, setDelta] = React.useState("0.01");
  const [saving, setSaving] = React.useState(false);
  const [ackingId, setAckingId] = React.useState<string | null>(null);

  const loadAll = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vehRes, poolList, geoList, alertList, pol] = await Promise.all([
        getVehicles({ limit: 100 }),
        getPools(),
        getGeofences().catch(() => []),
        getGeofenceAlerts().catch(() => []),
        getTenantPolicies().catch(() => null),
      ]);
      setVehicles(vehRes.items);
      setPools(poolList);
      setGeofences(geoList);
      setAlerts(alertList);
      setPolicy(pol);

      const locs = await Promise.all(
        vehRes.items.slice(0, 30).map((v) =>
          getVehicleLocation(v.id)
            .then((l) => [v.id, l] as const)
            .catch(() => null)
        )
      );
      const map: Record<string, VehicleLocationResponse> = {};
      for (const pair of locs) {
        if (pair) map[pair[0]] = pair[1];
      }
      setLocations(map);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat data peta armada."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadAll();
  }, [loadAll]);

  const filteredVehicles = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return vehicles.filter((v) => {
      if (statusFilter === "IN_USE" && v.status !== "IN_USE" && v.status !== "BOOKED") {
        return false;
      }
      if (
        statusFilter !== "ALL" &&
        statusFilter !== "IN_USE" &&
        v.status !== statusFilter
      ) {
        return false;
      }
      if (!q) return true;
      return (
        v.plate_number.toLowerCase().includes(q) ||
        v.brand.toLowerCase().includes(q) ||
        v.model.toLowerCase().includes(q)
      );
    });
  }, [vehicles, search, statusFilter]);

  const handleCreateGeofence = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!geoName.trim()) return;
    const lat = Number(centerLat);
    const lng = Number(centerLng);
    const d = Number(delta) || 0.01;
    setSaving(true);
    setErrorMsg(null);
    try {
      await createGeofence({
        name: geoName.trim(),
        fence_type: geoType,
        area: {
          type: "Polygon",
          coordinates: [
            [
              [lng - d, lat - d],
              [lng + d, lat - d],
              [lng + d, lat + d],
              [lng - d, lat + d],
              [lng - d, lat - d],
            ],
          ],
        },
      });
      setGeoOpen(false);
      setGeoName("");
      await loadAll();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError ? err.message : "Gagal menyimpan geofence."
      );
    } finally {
      setSaving(false);
    }
  };

  const handleAckAlert = async (alertId: string) => {
    setAckingId(alertId);
    try {
      await acknowledgeGeofenceAlert(alertId);
      await loadAll();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal mengonfirmasi alert geofence."
      );
    } finally {
      setAckingId(null);
    }
  };

  const selectedLoc = selectedVeh ? locations[selectedVeh.id]?.latest : null;
  const trackingActiveGlobal = policy?.live_tracking_enabled ?? true;
  const watchdogMode = policy?.gps_watchdog_mode ?? "SHADOW_LOG_ONLY";

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Live Fleet Map &amp; Geofence (OpenStreetMap)
          </h1>
          <p className="text-xs text-muted-foreground">
            Pelacakan posisi armada real-time, rute perjalanan GPS, dan zona geofence PostGIS di atas peta jalan Indonesia.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadAll} disabled={loading}>
            <RefreshCw className={cn("h-3.5 w-3.5", loading && "animate-spin")} />
            Muat Ulang
          </Button>
          {can("action:edit_master") && (
            <Button variant="accent" size="sm" onClick={() => setGeoOpen(true)}>
              <Plus className="h-3.5 w-3.5" />
              Tambah Geofence
            </Button>
          )}
        </div>
      </div>

      {/* Global Live Tracking Status Banner */}
      <div
        className={cn(
          "flex flex-wrap items-center justify-between gap-2 rounded-xl border px-4 py-2.5 text-xs",
          !trackingActiveGlobal
            ? "border-border bg-muted text-muted-foreground"
            : watchdogMode === "STRICT_ALERT"
              ? "border-status-available/30 bg-status-available-soft text-status-available"
              : "border-status-due-soon/30 bg-status-due-soon-soft text-status-due-soon"
        )}
      >
        <div className="flex items-center gap-2">
          <Radio className="h-4 w-4 shrink-0" />
          <span>
            <strong>Live Tracking Global:</strong>{" "}
            {!trackingActiveGlobal
              ? "Nonaktif sesuai kebijakan Admin"
              : watchdogMode === "STRICT_ALERT"
                ? "Aktif · Penalti & Alert Penuh (STRICT_ALERT)"
                : watchdogMode === "SHADOW_LOG_ONLY"
                  ? "Aktif · Mode Uji Coba Tanpa Penalti (SHADOW_LOG_ONLY)"
                  : "Aktif · Watchdog Dimatikan (OFF)"}
          </span>
        </div>
        <Link
          href="/master/policies"
          className="inline-flex items-center gap-1 font-semibold underline-offset-2 hover:underline"
        >
          <Settings2 className="h-3.5 w-3.5" />
          Atur Kebijakan
        </Link>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* Split-View: Fleet List (Left) + OpenStreetMap & Telemetry Strip (Right) */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
        {/* Left Fleet Panel */}
        <Card className="flex flex-col lg:col-span-4 lg:max-h-[600px]">
          <CardHeader className="space-y-2.5 pb-3">
            <div className="flex items-center justify-between">
              <CardTitle className="text-sm">
                Armada ({filteredVehicles.length})
              </CardTitle>
              <span className="text-[11px] text-muted-foreground tabular-nums">
                {Object.values(locations).filter((l) => l.latest).length} ber-GPS
              </span>
            </div>
            <div className="relative">
              <Search className="pointer-events-none absolute left-2.5 top-2 h-3.5 w-3.5 text-muted-foreground" />
              <Input
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder="Cari plat, merek, model..."
                className="h-8 pl-8 text-xs"
              />
            </div>
            <div className="flex flex-wrap gap-1">
              {(
                [
                  { key: "ALL", label: "Semua" },
                  { key: "IN_USE", label: "Digunakan" },
                  { key: "AVAILABLE", label: "Tersedia" },
                  { key: "OVERDUE", label: "Overdue" },
                  { key: "MAINTENANCE", label: "Servis" },
                ] as const
              ).map((pill) => (
                <button
                  key={pill.key}
                  type="button"
                  onClick={() => setStatusFilter(pill.key)}
                  className={cn(
                    "rounded-full border px-2 py-0.5 text-[10px] font-semibold transition-colors",
                    statusFilter === pill.key
                      ? "border-primary bg-primary text-primary-foreground"
                      : "border-border bg-card text-muted-foreground hover:bg-muted"
                  )}
                >
                  {pill.label}
                </button>
              ))}
            </div>
          </CardHeader>
          <CardContent className="flex-1 space-y-2 overflow-y-auto pt-0">
            {loading ? (
              [1, 2, 3, 4].map((i) => (
                <div key={i} className="h-16 animate-pulse rounded-lg bg-secondary/60" />
              ))
            ) : filteredVehicles.length === 0 ? (
              <p className="py-8 text-center text-xs text-muted-foreground">
                Tidak ada kendaraan cocok dengan filter.
              </p>
            ) : (
              filteredVehicles.map((v) => {
                const loc = locations[v.id]?.latest;
                const isSelected = selectedVeh?.id === v.id;
                return (
                  <button
                    key={v.id}
                    type="button"
                    onClick={() => setSelectedVeh(v)}
                    className={cn(
                      "w-full rounded-lg border p-3 text-left transition-colors space-y-1",
                      isSelected
                        ? "border-primary bg-accent/60"
                        : "border-border bg-card hover:bg-muted/50"
                    )}
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="font-mono text-xs font-bold text-foreground tabular-nums">
                        {v.plate_number}
                      </span>
                      <StatusBadge status={v.status} />
                    </div>
                    <p className="text-[11px] text-muted-foreground">
                      {v.brand} {v.model}
                    </p>
                    <div className="flex items-center justify-between text-[10px] font-mono tabular-nums">
                      {loc ? (
                        <span className="inline-flex items-center gap-1 text-status-booked">
                          <Navigation className="h-3 w-3" />
                          {loc.latitude.toFixed(4)}, {loc.longitude.toFixed(4)}
                        </span>
                      ) : (
                        <span className="inline-flex items-center gap-1 text-muted-subtle">
                          <MapPin className="h-3 w-3" />
                          Belum ada GPS
                        </span>
                      )}
                      {v.tracking_override && v.tracking_override !== "DEFAULT" && (
                        <span className="rounded bg-secondary px-1.5 py-0.5 text-[9px] font-bold text-foreground">
                          {v.tracking_override}
                        </span>
                      )}
                    </div>
                  </button>
                );
              })
            )}
          </CardContent>
        </Card>

        {/* Right Map & Selected Vehicle Strip */}
        <div className="space-y-4 lg:col-span-8">
          <InteractiveFleetMap
            vehicles={vehicles}
            pools={pools}
            geofences={geofences}
            locations={locations}
            selectedVehicleId={selectedVeh?.id}
            onSelectVehicle={(v) => setSelectedVeh(v)}
            pickMode={geoOpen}
            onPickCoordinate={(lat, lng) => {
              setCenterLat(String(lat));
              setCenterLng(String(lng));
            }}
          />

          {/* Selected Vehicle Telemetry Strip */}
          {selectedVeh && (
            <Card>
              <CardContent className="grid grid-cols-2 gap-3 p-4 text-xs sm:grid-cols-5">
                <div className="col-span-2 sm:col-span-1">
                  <p className="text-[10px] text-muted-foreground">Unit Terpilih</p>
                  <p className="font-mono text-sm font-bold text-foreground tabular-nums">
                    {selectedVeh.plate_number}
                  </p>
                  <p className="text-[11px] text-muted-foreground">
                    {selectedVeh.brand} {selectedVeh.model}
                  </p>
                </div>
                <div>
                  <p className="flex items-center gap-1 text-[10px] text-muted-foreground">
                    <Gauge className="h-3 w-3" /> Kecepatan
                  </p>
                  <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                    {selectedLoc?.speed_kmh != null
                      ? `${Math.round(selectedLoc.speed_kmh)} km/j`
                      : "-"}
                  </p>
                </div>
                <div>
                  <p className="text-[10px] text-muted-foreground">Koordinat</p>
                  <p className="mt-0.5 font-mono text-[11px] font-semibold text-foreground tabular-nums">
                    {selectedLoc
                      ? `${selectedLoc.latitude.toFixed(5)}, ${selectedLoc.longitude.toFixed(5)}`
                      : "Belum ada sinyal"}
                  </p>
                </div>
                <div>
                  <p className="text-[10px] text-muted-foreground">Kebijakan Unit</p>
                  <p className="mt-0.5 font-mono text-[11px] font-bold text-primary">
                    {selectedVeh.tracking_override || "DEFAULT"}
                  </p>
                </div>
                <div>
                  <p className="text-[10px] text-muted-foreground">Ping Terakhir</p>
                  <p className="mt-0.5 font-mono text-[11px] text-foreground tabular-nums">
                    {selectedLoc?.recorded_at
                      ? formatDateTimeID(selectedLoc.recorded_at)
                      : "-"}
                  </p>
                </div>
              </CardContent>
            </Card>
          )}
        </div>
      </div>

      {/* Geofence & Alerts Row */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <Card>
          <CardHeader className="pb-2">
            <CardTitle className="text-sm">Pool Referensi ({pools.length})</CardTitle>
          </CardHeader>
          <CardContent className="space-y-2 text-xs">
            {pools.map((p) => (
              <div
                key={p.id}
                className="rounded-md border border-border bg-secondary/40 p-2.5"
              >
                <p className="font-semibold text-foreground">
                  {p.code} — {p.name}
                </p>
                <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                  {p.latitude.toFixed(5)}, {p.longitude.toFixed(5)} · R={p.radius_meters}m
                </p>
              </div>
            ))}
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="pb-2">
            <CardTitle className="text-sm">Zona Geofence ({geofences.length})</CardTitle>
            <CardDescription className="text-[11px]">
              Poligon pengawasan operasional &amp; workshop.
            </CardDescription>
          </CardHeader>
          <CardContent className="divide-y divide-border p-0">
            {geofences.length === 0 ? (
              <p className="p-5 text-center text-xs text-muted-foreground">
                Belum ada zona geofence terdaftar.
              </p>
            ) : (
              geofences.map((g) => (
                <div
                  key={g.id}
                  className="flex items-center justify-between px-4 py-2.5 text-xs"
                >
                  <div>
                    <p className="font-medium text-foreground">{g.name}</p>
                    <p className="font-mono text-[10px] text-muted-foreground">
                      {g.fence_type}
                    </p>
                  </div>
                  <StatusBadge status={g.is_active ? "ACTIVE" : "INACTIVE"} />
                </div>
              ))
            )}
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="pb-2">
            <CardTitle className="text-sm">Geofence Alerts ({alerts.length})</CardTitle>
          </CardHeader>
          <CardContent className="space-y-2 text-xs">
            {alerts.length === 0 ? (
              <p className="text-muted-foreground">Tidak ada pelanggaran geofence.</p>
            ) : (
              alerts.map((a) => (
                <div
                  key={a.id}
                  className="rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 space-y-1.5"
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="inline-flex items-center gap-1 font-semibold text-status-overdue">
                      <MapPinOff className="h-3.5 w-3.5" />
                      {a.alert_type}
                    </span>
                    {!a.acknowledged_at && (
                      <Button
                        size="sm"
                        variant="outline"
                        className="h-6 px-2 text-[10px]"
                        disabled={ackingId === a.id}
                        onClick={() => handleAckAlert(a.id)}
                      >
                        <Check className="h-3 w-3" />
                        Ack
                      </Button>
                    )}
                  </div>
                  <p className="text-foreground/90">{a.message}</p>
                  <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                    {formatDateTimeID(a.created_at)}
                  </p>
                </div>
              ))
            )}
          </CardContent>
        </Card>
      </div>

      {/* Add Geofence Modal */}
      <DrawerModal
        open={geoOpen}
        onClose={() => setGeoOpen(false)}
        title="Tambah Zona Geofence"
        description="Klik langsung pada peta OpenStreetMap di belakang modal untuk mengisi koordinat titik tengah."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setGeoOpen(false)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="geo-form"
              type="submit"
              disabled={saving}
            >
              {saving ? "Menyimpan..." : "Simpan Geofence"}
            </Button>
          </>
        }
      >
        <form id="geo-form" onSubmit={handleCreateGeofence} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="geo-name">Nama Zona</Label>
            <Input
              id="geo-name"
              value={geoName}
              onChange={(e) => setGeoName(e.target.value)}
              placeholder="Contoh: Zona Operasional Bandung Raya"
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="geo-type">Tipe Geofence</Label>
            <Select
              id="geo-type"
              value={geoType}
              onChange={(e) =>
                setGeoType(
                  e.target.value as "POOL" | "OPERATIONAL_ZONE" | "WORKSHOP"
                )
              }
            >
              <option value="OPERATIONAL_ZONE">OPERATIONAL_ZONE</option>
              <option value="POOL">POOL</option>
              <option value="WORKSHOP">WORKSHOP</option>
            </Select>
          </div>
          <div className="grid grid-cols-3 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="geo-lat">Latitude</Label>
              <Input
                id="geo-lat"
                value={centerLat}
                onChange={(e) => setCenterLat(e.target.value)}
                className="font-mono text-xs tabular-nums"
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="geo-lng">Longitude</Label>
              <Input
                id="geo-lng"
                value={centerLng}
                onChange={(e) => setCenterLng(e.target.value)}
                className="font-mono text-xs tabular-nums"
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="geo-delta">Radius (°)</Label>
              <Input
                id="geo-delta"
                value={delta}
                onChange={(e) => setDelta(e.target.value)}
                className="font-mono text-xs tabular-nums"
                required
              />
            </div>
          </div>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function MapPage() {
  return (
    <RouteGuard permission="view:map">
      <MapContent />
    </RouteGuard>
  );
}
