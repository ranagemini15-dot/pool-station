"use client";

import * as React from "react";
import {
  AlertCircle,
  Check,
  MapPin,
  MapPinOff,
  Navigation,
  Plus,
  RefreshCw,
} from "lucide-react";
import {
  ApiClientError,
  createGeofence,
  getGeofenceAlerts,
  getGeofences,
  getPools,
  getVehicleLocation,
  getVehicles,
} from "@/lib/api";
import { acknowledgeGeofenceAlert } from "@/lib/fleetio-api";
import { InteractiveFleetMap } from "@/components/domain/InteractiveFleetMap";
import type {
  Geofence,
  GeofenceAlert,
  Pool,
  Vehicle,
  VehicleLocationResponse,
} from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function MapContent() {
  const { can } = useRole();
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [geofences, setGeofences] = React.useState<Geofence[]>([]);
  const [alerts, setAlerts] = React.useState<GeofenceAlert[]>([]);
  const [locations, setLocations] = React.useState<Record<string, VehicleLocationResponse>>({});
  const [selectedVeh, setSelectedVeh] = React.useState<Vehicle | null>(null);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [geoOpen, setGeoOpen] = React.useState(false);
  const [geoName, setGeoName] = React.useState("");
  const [geoType, setGeoType] = React.useState<"POOL" | "OPERATIONAL_ZONE" | "WORKSHOP">("OPERATIONAL_ZONE");
  const [centerLat, setCenterLat] = React.useState("-6.9175");
  const [centerLng, setCenterLng] = React.useState("107.6191");
  const [delta, setDelta] = React.useState("0.01");
  const [saving, setSaving] = React.useState(false);

  const loadAll = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vehRes, poolList, geoList, alertList] = await Promise.all([
        getVehicles({ limit: 50 }),
        getPools(),
        getGeofences().catch(() => []),
        getGeofenceAlerts().catch(() => []),
      ]);
      setVehicles(vehRes.items);
      setPools(poolList);
      setGeofences(geoList);
      setAlerts(alertList);

      const locs = await Promise.all(
        vehRes.items.slice(0, 12).map((v) =>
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
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat data peta armada.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadAll();
  }, [loadAll]);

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
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal menyimpan geofence.");
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Live Fleet Map & Geofence
          </h1>
          <p className="text-sm text-muted-foreground">
            Pemantauan koordinat SRID 4326 unit armada, zona geofence, dan alert keluar zona.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadAll} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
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

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-12">
        <div className="space-y-4 lg:col-span-8">
          <InteractiveFleetMap
            vehicles={vehicles}
            pools={pools}
            geofences={geofences}
            locations={locations}
            selectedVehicleId={selectedVeh?.id}
            onSelectVehicle={(v) => setSelectedVeh(v)}
          />
          <Card>
            <CardHeader className="pb-3">
              <CardTitle>Peta Posisi Unit (Telemetri Terakhir)</CardTitle>
              <CardDescription>
                Menampilkan koordinat terakhir dari PostGIS geo_telemetry_locations.
              </CardDescription>
            </CardHeader>
            <CardContent className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              {loading ? (
                [1, 2, 3, 4].map((i) => (
                  <div key={i} className="h-24 animate-pulse rounded-md bg-secondary" />
                ))
              ) : vehicles.length === 0 ? (
                <p className="col-span-2 py-8 text-center text-sm text-muted-foreground">
                  Belum ada unit kendaraan.
                </p>
              ) : (
                vehicles.map((v) => {
                  const loc = locations[v.id]?.latest;
                  return (
                    <button
                      key={v.id}
                      type="button"
                      onClick={() => setSelectedVeh(v)}
                      className="rounded-lg border border-border bg-card p-3.5 text-left hover:bg-secondary/50 transition-colors space-y-2"
                    >
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-mono text-sm font-bold text-foreground tabular-nums">
                          {v.plate_number}
                        </span>
                        <StatusBadge status={v.status} />
                      </div>
                      <p className="text-xs text-muted-foreground">
                        {v.brand} {v.model}
                      </p>
                      {loc ? (
                        <div className="flex items-center gap-1.5 text-xs font-mono text-status-booked tabular-nums">
                          <Navigation className="h-3.5 w-3.5 shrink-0" />
                          <span>
                            {loc.latitude.toFixed(5)}, {loc.longitude.toFixed(5)}
                          </span>
                        </div>
                      ) : (
                        <div className="flex items-center gap-1.5 text-xs text-muted-subtle">
                          <MapPin className="h-3.5 w-3.5 shrink-0" />
                          <span>Belum ada telemetri GPS</span>
                        </div>
                      )}
                    </button>
                  );
                })
              )}
            </CardContent>
          </Card>

          <Card>
            <CardHeader className="pb-3">
              <CardTitle>Zona Geofence Aktif ({geofences.length})</CardTitle>
              <CardDescription>Poligon pengawasan operasional dan workshop.</CardDescription>
            </CardHeader>
            <CardContent className="p-0">
              {geofences.length === 0 ? (
                <p className="p-6 text-center text-sm text-muted-foreground">
                  Belum ada zona geofence terdaftar.
                </p>
              ) : (
                <div className="divide-y divide-border">
                  {geofences.map((g) => (
                    <div
                      key={g.id}
                      className="flex items-center justify-between px-5 py-3 text-sm"
                    >
                      <div>
                        <p className="font-medium text-foreground">{g.name}</p>
                        <p className="font-mono text-xs text-muted-foreground">
                          {g.fence_type}
                        </p>
                      </div>
                      <StatusBadge status={g.is_active ? "ACTIVE" : "INACTIVE"} />
                    </div>
                  ))}
                </div>
              )}
            </CardContent>
          </Card>
        </div>

        <div className="space-y-4 lg:col-span-4">
          <Card>
            <CardHeader className="pb-3">
              <CardTitle>Pool Referensi ({pools.length})</CardTitle>
            </CardHeader>
            <CardContent className="space-y-2.5 text-xs">
              {pools.map((p) => (
                <div
                  key={p.id}
                  className="rounded-md border border-border bg-secondary/40 p-3 space-y-0.5"
                >
                  <p className="font-semibold text-foreground">
                    {p.code} — {p.name}
                  </p>
                  <p className="font-mono text-muted-foreground tabular-nums">
                    {p.latitude.toFixed(5)}, {p.longitude.toFixed(5)} · R={p.radius_meters}m
                  </p>
                </div>
              ))}
            </CardContent>
          </Card>

          <Card>
            <CardHeader className="pb-3">
              <CardTitle>Geofence Alerts ({alerts.length})</CardTitle>
            </CardHeader>
            <CardContent className="space-y-2.5 text-xs">
              {alerts.length === 0 ? (
                <p className="text-muted-foreground">Tidak ada pelanggaran geofence.</p>
              ) : (
                alerts.map((a) => (
                  <div
                    key={a.id}
                    className="rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 space-y-1"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="inline-flex items-center gap-1 font-semibold text-status-overdue">
                        <MapPinOff className="h-3.5 w-3.5" />
                        {a.alert_type}
                      </span>
                      <span className="tabular-nums text-muted-foreground">
                        {formatDateTimeID(a.created_at)}
                      </span>
                    </div>
                    <p className="text-foreground">{a.message || "-"}</p>
                    <div className="flex items-center justify-between pt-1">
                      {a.acknowledged_at ? (
                        <span className="inline-flex items-center gap-1 text-[10px] font-semibold text-status-available">
                          <Check className="h-3 w-3" />
                          Dikonfirmasi
                        </span>
                      ) : (
                        <Button
                          variant="outline"
                          size="sm"
                          className="h-6 px-2 text-[10px]"
                          onClick={async () => {
                            try {
                              await acknowledgeGeofenceAlert(a.id);
                              await loadAll();
                            } catch (err) {
                              setErrorMsg(err instanceof Error ? err.message : "Gagal konfirmasi alert.");
                            }
                          }}
                        >
                          Acknowledge
                        </Button>
                      )}
                    </div>
                  </div>
                ))
              )}
            </CardContent>
          </Card>
        </div>
      </div>

      <DrawerModal
        open={Boolean(selectedVeh)}
        onClose={() => setSelectedVeh(null)}
        title={selectedVeh ? `Lokasi ${selectedVeh.plate_number}` : ""}
        description={selectedVeh ? `${selectedVeh.brand} ${selectedVeh.model}` : ""}
        size="md"
      >
        {selectedVeh && (
          <div className="space-y-3 text-sm">
            {locations[selectedVeh.id]?.latest ? (
              <div className="rounded-md border border-border bg-secondary/40 p-3 space-y-1 font-mono text-xs tabular-nums">
                <p>Lat: {locations[selectedVeh.id].latest?.latitude}</p>
                <p>Lng: {locations[selectedVeh.id].latest?.longitude}</p>
                <p>Speed: {locations[selectedVeh.id].latest?.speed_kmh ?? 0} km/j</p>
                <p>Source: {locations[selectedVeh.id].latest?.source}</p>
              </div>
            ) : (
              <p className="text-muted-foreground">Belum ada data telemetri untuk unit ini.</p>
            )}
            {(locations[selectedVeh.id]?.history?.length ?? 0) > 0 && (
              <div className="space-y-2">
                <p className="text-xs font-semibold uppercase text-muted-foreground">
                  Riwayat Jejak Terbaru
                </p>
                <div className="max-h-60 divide-y divide-border overflow-y-auto rounded-md border border-border">
                  {locations[selectedVeh.id].history.slice(0, 15).map((h, i) => (
                    <div
                      key={i}
                      className="flex items-center justify-between px-3 py-2 font-mono text-[11px] tabular-nums"
                    >
                      <span>
                        {h.latitude.toFixed(5)}, {h.longitude.toFixed(5)}
                      </span>
                      <span className="text-muted-foreground">
                        {formatDateTimeID(h.recorded_at)}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        )}
      </DrawerModal>

      <DrawerModal
        open={geoOpen}
        onClose={() => setGeoOpen(false)}
        title="Tambah Zona Geofence (SRID 4326)"
        description="Membuat poligon bounding box sederhana dari titik tengah koordinat."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setGeoOpen(false)}>
              Batal
            </Button>
            <Button variant="accent" form="geo-form" type="submit" disabled={saving}>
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
              placeholder="Mis. Area Operasional Bandung"
              value={geoName}
              onChange={(e) => setGeoName(e.target.value)}
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="geo-type">Tipe Zona</Label>
            <Select
              id="geo-type"
              value={geoType}
              onChange={(e) =>
                setGeoType(e.target.value as "POOL" | "OPERATIONAL_ZONE" | "WORKSHOP")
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
                type="number"
                step="0.000001"
                className="tabular-nums"
                value={centerLat}
                onChange={(e) => setCenterLat(e.target.value)}
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="geo-lng">Longitude</Label>
              <Input
                id="geo-lng"
                type="number"
                step="0.000001"
                className="tabular-nums"
                value={centerLng}
                onChange={(e) => setCenterLng(e.target.value)}
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="geo-delta">Radius Deg</Label>
              <Input
                id="geo-delta"
                type="number"
                step="0.001"
                className="tabular-nums"
                value={delta}
                onChange={(e) => setDelta(e.target.value)}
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
