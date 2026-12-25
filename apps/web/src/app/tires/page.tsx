"use client";

import * as React from "react";
import {
  AlertCircle,
  CheckCircle2,
  CircleDot,
  Plus,
  RefreshCw,
  ShieldCheck,
  TrendingUp,
} from "lucide-react";
import { getVehicles } from "@/lib/api";
import {
  createLifecyclePolicy,
  createTire,
  createTireLog,
  createWarranty,
  getLifecycleEvaluation,
  getLifecyclePolicies,
  getTireLogs,
  getTires,
  getWarranties,
  type LifecyclePolicy,
  type Tire,
  type TireLog,
  type VehicleLifecycleEval,
  type Warranty,
} from "@/lib/fleetio-api";
import type { Vehicle } from "@/lib/types";
import { formatCurrencyIDR, formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { cn } from "@/lib/utils";

type TabKey = "tires" | "warranties" | "lifecycle";

const WHEEL_POSITIONS = ["FL", "FR", "RL", "RR", "SPARE"] as const;

function TiresContent() {
  const { can } = useRole();
  const canManage = can("action:edit_master") || can("action:manage_wo");

  const [tab, setTab] = React.useState<TabKey>("tires");
  const [search, setSearch] = React.useState("");
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [tires, setTires] = React.useState<Tire[]>([]);
  const [warranties, setWarranties] = React.useState<Warranty[]>([]);
  const [policies, setPolicies] = React.useState<LifecyclePolicy[]>([]);
  const [evaluations, setEvaluations] = React.useState<VehicleLifecycleEval[]>([]);
  const [selectedVehId, setSelectedVehId] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // Add tire drawer
  const [tireDrawer, setTireDrawer] = React.useState(false);
  const [tPos, setTPos] = React.useState("FL");
  const [tBrand, setTBrand] = React.useState("");
  const [tSize, setTSize] = React.useState("205/65 R16");
  const [tTread, setTTread] = React.useState("8");
  const [tCost, setTCost] = React.useState("1200000");

  // Log tire drawer
  const [activeTire, setActiveTire] = React.useState<Tire | null>(null);
  const [tireLogs, setTireLogs] = React.useState<TireLog[]>([]);
  const [logAction, setLogAction] = React.useState<TireLog["action_type"]>("INSPECT");
  const [logToPos, setLogToPos] = React.useState("");
  const [logTread, setLogTread] = React.useState("");
  const [logCost, setLogCost] = React.useState("0");

  // Warranty drawer
  const [warDrawer, setWarDrawer] = React.useState(false);
  const [wVehId, setWVehId] = React.useState("");
  const [wType, setWType] = React.useState<Warranty["coverage_type"]>("VEHICLE");
  const [wComp, setWComp] = React.useState("Mesin & Transmisi");
  const [wProv, setWProv] = React.useState("");
  const [wFrom, setWFrom] = React.useState("2026-01-01");
  const [wUntil, setWUntil] = React.useState("2028-01-01");

  // Lifecycle policy drawer
  const [lcDrawer, setLcDrawer] = React.useState(false);
  const [lcName, setLcName] = React.useState("");
  const [lcCat, setLcCat] = React.useState("MPV");
  const [lcOwn, setLcOwn] = React.useState<LifecyclePolicy["ownership_type"]>("OWNED");
  const [lcMaxAge, setLcMaxAge] = React.useState("60");
  const [lcMaxKm, setLcMaxKm] = React.useState("150000");
  const [saving, setSaving] = React.useState(false);

  const loadAll = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vRes, tRes, wRes, pRes, eRes] = await Promise.all([
        getVehicles({ limit: 100 }),
        getTires().catch(() => []),
        getWarranties().catch(() => []),
        getLifecyclePolicies().catch(() => []),
        getLifecycleEvaluation().catch(() => []),
      ]);
      setVehicles(vRes.items);
      setTires(tRes);
      setWarranties(wRes);
      setPolicies(pRes);
      setEvaluations(eRes);
      if (vRes.items.length > 0) {
        setSelectedVehId((prev) => prev || vRes.items[0].id);
        setWVehId((prev) => prev || vRes.items[0].id);
      }
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal memuat data ban, garansi & lifecycle.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadAll();
  }, [loadAll]);

  const openTireDetail = async (tire: Tire) => {
    setActiveTire(tire);
    setLogToPos(tire.position_code);
    setLogTread(String(tire.current_tread_mm));
    const logs = await getTireLogs(tire.id).catch(() => []);
    setTireLogs(logs);
  };

  const handleSaveTire = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!tBrand.trim()) return;
    setSaving(true);
    try {
      await createTire({
        vehicle_id: selectedVehId || undefined,
        position_code: tPos,
        brand: tBrand.trim(),
        size_spec: tSize.trim(),
        initial_tread_mm: Number(tTread) || 8,
        current_tread_mm: Number(tTread) || 8,
        min_tread_mm: 2,
        purchase_cost: Number(tCost) || 0,
        status: selectedVehId ? "MOUNTED" : "IN_STOCK",
      });
      setTireDrawer(false);
      setTBrand("");
      await loadAll();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal menambah ban.");
    } finally {
      setSaving(false);
    }
  };

  const handleSaveTireLog = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!activeTire) return;
    setSaving(true);
    try {
      await createTireLog(activeTire.id, {
        vehicle_id: activeTire.vehicle_id || undefined,
        action_type: logAction,
        from_position: activeTire.position_code,
        to_position: logToPos || undefined,
        tread_depth_mm: logTread ? Number(logTread) : undefined,
        cost: Number(logCost) || 0,
      });
      setActiveTire(null);
      await loadAll();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal mencatat log ban.");
    } finally {
      setSaving(false);
    }
  };

  const handleSaveWarranty = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!wVehId || !wProv.trim()) return;
    setSaving(true);
    try {
      await createWarranty({
        vehicle_id: wVehId,
        coverage_type: wType,
        component_category: wComp.trim(),
        provider_name: wProv.trim(),
        valid_from_date: wFrom,
        valid_until_date: wUntil,
      });
      setWarDrawer(false);
      setWProv("");
      await loadAll();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal menyimpan garansi.");
    } finally {
      setSaving(false);
    }
  };

  const handleSavePolicy = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!lcName.trim()) return;
    setSaving(true);
    try {
      await createLifecyclePolicy({
        name: lcName.trim(),
        vehicle_category: lcCat,
        ownership_type: lcOwn,
        max_age_months: Number(lcMaxAge) || 60,
        max_odometer_km: Number(lcMaxKm) || 150000,
      });
      setLcDrawer(false);
      setLcName("");
      await loadAll();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal menyimpan kebijakan lifecycle.");
    } finally {
      setSaving(false);
    }
  };

  const criticalTires = tires.filter((t) => t.is_critical).length;
  const expiringWarranties = warranties.filter((w) => w.is_active && w.days_remaining <= 30).length;
  const replaceCount = evaluations.filter((e) => e.recommendation === "EVALUATE_REPLACEMENT").length;

  const selectedVehicleTires = tires.filter((t) => t.vehicle_id === selectedVehId && t.status === "MOUNTED");
  const q = search.trim().toLowerCase();

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Ban, Garansi & Lifecycle"
        count={tires.length}
        countLabel="ban"
        subtitle="Pemantauan ketebalan alur ban, masa berlaku garansi komponen, dan evaluasi peremajaan unit."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari plat nomor, merk ban, penyedia garansi..."
        extraActions={
          <div className="flex items-center gap-2">
            <Button variant="outline-teal" size="sm" onClick={loadAll} disabled={loading}>
              <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
            {canManage && tab === "tires" && (
              <Button variant="accent" size="sm" onClick={() => setTireDrawer(true)}>
                <Plus className="h-3.5 w-3.5" />
                Tambah Ban
              </Button>
            )}
            {canManage && tab === "warranties" && (
              <Button variant="accent" size="sm" onClick={() => setWarDrawer(true)}>
                <Plus className="h-3.5 w-3.5" />
                Tambah Garansi
              </Button>
            )}
            {canManage && tab === "lifecycle" && (
              <Button variant="accent" size="sm" onClick={() => setLcDrawer(true)}>
                <Plus className="h-3.5 w-3.5" />
                Kebijakan Lifecycle
              </Button>
            )}
          </div>
        }
      />

      {errorMsg && (
        <div className="flex items-center gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-xs text-status-overdue">
          <AlertCircle className="h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <MetricStatCard
          label="Ban Alur Kritis"
          value={criticalTires}
          icon={CircleDot}
          tone={criticalTires > 0 ? "overdue" : "available"}
        />
        <MetricStatCard
          label="Garansi Jatuh Tempo ≤30 Hari"
          value={expiringWarranties}
          icon={ShieldCheck}
          tone={expiringWarranties > 0 ? "due-soon" : "available"}
        />
        <MetricStatCard
          label="Unit Evaluasi Peremajaan"
          value={replaceCount}
          icon={TrendingUp}
          tone={replaceCount > 0 ? "maintenance" : "available"}
        />
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-2 border-b border-border pb-2">
        {[
          { key: "tires" as TabKey, label: `Manajemen Ban (${tires.length})` },
          { key: "warranties" as TabKey, label: `Garansi (${warranties.length})` },
          { key: "lifecycle" as TabKey, label: `Lifecycle & Peremajaan (${evaluations.length})` },
        ].map((item) => (
          <button
            key={item.key}
            type="button"
            onClick={() => setTab(item.key)}
            className={cn(
              "rounded-lg border px-3 py-1.5 text-xs font-semibold transition-colors",
              tab === item.key
                ? "border-primary bg-primary text-primary-foreground"
                : "border-border bg-card text-muted-foreground hover:bg-accent hover:text-primary"
            )}
          >
            {item.label}
          </button>
        ))}
      </div>

      {tab === "tires" && (
        <div className="grid gap-5 lg:grid-cols-12">
          <Card className="lg:col-span-4">
            <CardHeader className="pb-3">
              <CardTitle className="text-sm">Denah Posisi Ban Unit</CardTitle>
              <CardDescription>Pilih unit untuk melihat kondisi tiap posisi roda.</CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <Select value={selectedVehId} onChange={(e) => setSelectedVehId(e.target.value)}>
                {vehicles.map((v) => (
                  <option key={v.id} value={v.id}>
                    {v.plate_number} — {v.brand} {v.model}
                  </option>
                ))}
              </Select>
              <div className="grid grid-cols-2 gap-3 rounded-xl border border-border bg-background p-4">
                {WHEEL_POSITIONS.map((pos) => {
                  const found = selectedVehicleTires.find((t) => t.position_code === pos);
                  return (
                    <button
                      key={pos}
                      type="button"
                      onClick={() => found && openTireDetail(found)}
                      className={cn(
                        "rounded-lg border p-3 text-left transition-colors",
                        pos === "SPARE" && "col-span-2",
                        found?.is_critical
                          ? "border-status-overdue/40 bg-status-overdue-soft"
                          : found
                            ? "border-primary/30 bg-accent/50 hover:bg-accent"
                            : "border-dashed border-border bg-card"
                      )}
                    >
                      <p className="text-[10px] font-bold uppercase text-muted-subtle">{pos}</p>
                      {found ? (
                        <>
                          <p className="text-xs font-bold text-foreground">{found.brand}</p>
                          <p className="text-[11px] font-semibold text-primary tabular-nums">
                            {found.current_tread_mm} mm
                          </p>
                        </>
                      ) : (
                        <p className="text-[11px] text-muted-subtle">Belum tercatat</p>
                      )}
                    </button>
                  );
                })}
              </div>
            </CardContent>
          </Card>

          <Card className="lg:col-span-8">
            <CardHeader className="pb-3">
              <CardTitle className="text-sm">Daftar Ban Terpasang & Stok</CardTitle>
            </CardHeader>
            <CardContent className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-border bg-muted/60 text-muted-foreground">
                  <tr>
                    <th className="px-3 py-2 font-semibold">Unit / Posisi</th>
                    <th className="px-3 py-2 font-semibold">Merk & Ukuran</th>
                    <th className="px-3 py-2 font-semibold text-right">Alur (mm)</th>
                    <th className="px-3 py-2 font-semibold">Status</th>
                    <th className="px-3 py-2 font-semibold text-right">Aksi</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {tires
                    .filter((t) => !q || `${t.plate_number} ${t.brand} ${t.size_spec}`.toLowerCase().includes(q))
                    .map((t) => (
                      <tr key={t.id} className="hover:bg-accent/30">
                        <td className="px-3 py-2.5">
                          <p className="font-mono font-bold text-foreground tabular-nums">{t.plate_number || "STOK"}</p>
                          <p className="text-[11px] text-muted-muted">{t.position_code}</p>
                        </td>
                        <td className="px-3 py-2.5">
                          <p className="font-semibold text-foreground">{t.brand}</p>
                          <p className="text-[11px] text-muted-foreground tabular-nums">{t.size_spec}</p>
                        </td>
                        <td className="px-3 py-2.5 text-right font-mono tabular-nums">
                          <span className={t.is_critical ? "font-bold text-status-overdue" : "text-foreground"}>
                            {t.current_tread_mm} / {t.min_tread_mm}
                          </span>
                        </td>
                        <td className="px-3 py-2.5">
                          <StatusBadge status={t.is_critical ? "CRITICAL" : t.status === "MOUNTED" ? "AVAILABLE" : "OUT_OF_SERVICE"} label={t.is_critical ? "Alur Kritis" : t.status} />
                        </td>
                        <td className="px-3 py-2.5 text-right">
                          <Button variant="outline" size="sm" onClick={() => openTireDetail(t)}>
                            Log / Rotasi
                          </Button>
                        </td>
                      </tr>
                    ))}
                  {tires.length === 0 && (
                    <tr>
                      <td colSpan={5} className="py-8 text-center text-muted-foreground">
                        Belum ada data ban tercatat.
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </CardContent>
          </Card>
        </div>
      )}

      {tab === "warranties" && (
        <Card>
          <CardContent className="overflow-x-auto pt-4">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-border bg-muted/60 text-muted-foreground">
                <tr>
                  <th className="px-3 py-2 font-semibold">Plat Nomor</th>
                  <th className="px-3 py-2 font-semibold">Jenis & Komponen</th>
                  <th className="px-3 py-2 font-semibold">Penyedia</th>
                  <th className="px-3 py-2 font-semibold">Berlaku s.d.</th>
                  <th className="px-3 py-2 font-semibold text-right">Sisa Hari</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {warranties
                  .filter((w) => !q || `${w.plate_number} ${w.component_category} ${w.provider_name}`.toLowerCase().includes(q))
                  .map((w) => (
                    <tr key={w.id} className="hover:bg-accent/30">
                      <td className="px-3 py-2.5 font-mono font-bold tabular-nums">{w.plate_number}</td>
                      <td className="px-3 py-2.5">
                        <p className="font-semibold text-foreground">{w.component_category}</p>
                        <p className="text-[11px] text-muted-foreground">{w.coverage_type}</p>
                      </td>
                      <td className="px-3 py-2.5 text-foreground">{w.provider_name}</td>
                      <td className="px-3 py-2.5 font-mono tabular-nums">{w.valid_until_date}</td>
                      <td className="px-3 py-2.5 text-right">
                        <StatusBadge
                          status={w.days_remaining < 0 ? "OVERDUE" : w.days_remaining <= 30 ? "DUE_SOON" : "AVAILABLE"}
                          label={w.days_remaining < 0 ? `Lewat ${Math.abs(w.days_remaining)}h` : `H-${w.days_remaining}`}
                        />
                      </td>
                    </tr>
                  ))}
                {warranties.length === 0 && (
                  <tr>
                    <td colSpan={5} className="py-8 text-center text-muted-foreground">
                      Belum ada data garansi tercatat.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </CardContent>
        </Card>
      )}

      {tab === "lifecycle" && (
        <div className="space-y-4">
          <Card>
            <CardHeader className="pb-3">
              <CardTitle className="text-sm">Evaluasi Kesehatan Umur & Peremajaan Unit</CardTitle>
              <CardDescription>{policies.length} kebijakan lifecycle aktif.</CardDescription>
            </CardHeader>
            <CardContent className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="border-b border-border bg-muted/60 text-muted-foreground">
                  <tr>
                    <th className="px-3 py-2 font-semibold">Unit</th>
                    <th className="px-3 py-2 font-semibold text-right">Umur (bln)</th>
                    <th className="px-3 py-2 font-semibold text-right">Odometer</th>
                    <th className="px-3 py-2 font-semibold text-right">Servis 12 Bln</th>
                    <th className="px-3 py-2 font-semibold">Rekomendasi</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {evaluations
                    .filter((ev) => !q || `${ev.plate_number} ${ev.brand_model}`.toLowerCase().includes(q))
                    .map((ev) => (
                      <tr key={ev.vehicle_id} className="hover:bg-accent/30">
                        <td className="px-3 py-2.5">
                          <p className="font-mono font-bold tabular-nums">{ev.plate_number}</p>
                          <p className="text-[11px] text-muted-foreground">{ev.brand_model} · {ev.ownership_type}</p>
                        </td>
                        <td className="px-3 py-2.5 text-right font-mono tabular-nums">{ev.age_months} ({ev.age_pct}%)</td>
                        <td className="px-3 py-2.5 text-right font-mono tabular-nums">{formatNumberID(ev.current_odometer_km)} km ({ev.odometer_pct}%)</td>
                        <td className="px-3 py-2.5 text-right font-mono tabular-nums">{formatCurrencyIDR(ev.annual_maint_cost)}</td>
                        <td className="px-3 py-2.5">
                          <StatusBadge
                            status={
                              ev.recommendation === "EVALUATE_REPLACEMENT"
                                ? "OVERDUE"
                                : ev.recommendation === "WARNING"
                                  ? "DUE_SOON"
                                  : "AVAILABLE"
                            }
                            label={
                              ev.recommendation === "EVALUATE_REPLACEMENT"
                                ? "Evaluasi Ganti"
                                : ev.recommendation === "WARNING"
                                  ? "Peringatan"
                                  : "Sehat"
                            }
                          />
                        </td>
                      </tr>
                    ))}
                </tbody>
              </table>
            </CardContent>
          </Card>
        </div>
      )}

      {/* Drawer Tambah Ban */}
      <DrawerModal
        open={tireDrawer}
        onClose={() => setTireDrawer(false)}
        title="Tambah Data Ban"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setTireDrawer(false)}>Batal</Button>
            <Button variant="accent" form="tire-form" type="submit" disabled={saving}>Simpan Ban</Button>
          </>
        }
      >
        <form id="tire-form" onSubmit={handleSaveTire} className="space-y-4">
          <div className="space-y-1.5">
            <Label>Posisi</Label>
            <Select value={tPos} onChange={(e) => setTPos(e.target.value)}>
              {WHEEL_POSITIONS.map((p) => <option key={p} value={p}>{p}</option>)}
              <option value="STOCK">STOCK</option>
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label>Merk Ban</Label>
            <Input value={tBrand} onChange={(e) => setTBrand(e.target.value)} required placeholder="Contoh: Bridgestone" />
          </div>
          <div className="space-y-1.5">
            <Label>Ukuran</Label>
            <Input value={tSize} onChange={(e) => setTSize(e.target.value)} required />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label>Alur Awal (mm)</Label>
              <Input type="number" step="0.1" value={tTread} onChange={(e) => setTTread(e.target.value)} />
            </div>
            <div className="space-y-1.5">
              <Label>Harga Beli (Rp)</Label>
              <Input type="number" value={tCost} onChange={(e) => setTCost(e.target.value)} />
            </div>
          </div>
        </form>
      </DrawerModal>

      {/* Drawer Log / Rotasi Ban */}
      <DrawerModal
        open={Boolean(activeTire)}
        onClose={() => setActiveTire(null)}
        title={activeTire ? `Riwayat Ban · ${activeTire.brand} (${activeTire.position_code})` : "Riwayat Ban"}
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setActiveTire(null)}>Tutup</Button>
            {canManage && <Button variant="accent" form="tire-log-form" type="submit" disabled={saving}>Catat Log</Button>}
          </>
        }
      >
        <div className="space-y-5">
          {canManage && (
            <form id="tire-log-form" onSubmit={handleSaveTireLog} className="space-y-3 rounded-xl border border-border bg-muted/40 p-4">
              <p className="text-xs font-bold text-foreground">Catat Rotasi / Inspeksi / Tambal</p>
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1">
                  <Label>Aksi</Label>
                  <Select value={logAction} onChange={(e) => setLogAction(e.target.value as TireLog["action_type"])}>
                    <option value="INSPECT">INSPECT</option>
                    <option value="ROTATE">ROTATE</option>
                    <option value="PATCH">PATCH</option>
                    <option value="ALIGNMENT">ALIGNMENT</option>
                    <option value="RETIRE">RETIRE</option>
                  </Select>
                </div>
                <div className="space-y-1">
                  <Label>Ke Posisi</Label>
                  <Input value={logToPos} onChange={(e) => setLogToPos(e.target.value)} />
                </div>
                <div className="space-y-1">
                  <Label>Tebal Alur (mm)</Label>
                  <Input type="number" step="0.1" value={logTread} onChange={(e) => setLogTread(e.target.value)} />
                </div>
                <div className="space-y-1">
                  <Label>Biaya (Rp)</Label>
                  <Input type="number" value={logCost} onChange={(e) => setLogCost(e.target.value)} />
                </div>
              </div>
            </form>
          )}
          <div className="space-y-2">
            <p className="text-xs font-bold text-foreground">Riwayat Tercatat ({tireLogs.length})</p>
            {tireLogs.map((l) => (
              <div key={l.id} className="rounded-lg border border-border p-3 text-xs">
                <p className="font-bold text-foreground">{l.action_type} · {l.from_position} → {l.to_position || l.from_position}</p>
                <p className="text-muted-foreground tabular-nums">Alur: {l.tread_depth_mm ?? "-"} mm · Biaya: {formatCurrencyIDR(l.cost)}</p>
              </div>
            ))}
          </div>
        </div>
      </DrawerModal>

      {/* Drawer Garansi */}
      <DrawerModal
        open={warDrawer}
        onClose={() => setWarDrawer(false)}
        title="Tambah Garansi Unit / Komponen"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setWarDrawer(false)}>Batal</Button>
            <Button variant="accent" form="war-form" type="submit" disabled={saving}>Simpan</Button>
          </>
        }
      >
        <form id="war-form" onSubmit={handleSaveWarranty} className="space-y-3">
          <div className="space-y-1">
            <Label>Kendaraan</Label>
            <Select value={wVehId} onChange={(e) => setWVehId(e.target.value)}>
              {vehicles.map((v) => <option key={v.id} value={v.id}>{v.plate_number} — {v.brand} {v.model}</option>)}
            </Select>
          </div>
          <div className="space-y-1">
            <Label>Jenis Cakupan</Label>
            <Select value={wType} onChange={(e) => setWType(e.target.value as Warranty["coverage_type"])}>
              <option value="VEHICLE">VEHICLE</option>
              <option value="POWERTRAIN">POWERTRAIN</option>
              <option value="PART">PART</option>
              <option value="BATTERY">BATTERY</option>
              <option value="TIRE">TIRE</option>
            </Select>
          </div>
          <div className="space-y-1">
            <Label>Kategori Komponen</Label>
            <Input value={wComp} onChange={(e) => setWComp(e.target.value)} required />
          </div>
          <div className="space-y-1">
            <Label>Penyedia Garansi</Label>
            <Input value={wProv} onChange={(e) => setWProv(e.target.value)} required />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1">
              <Label>Mulai</Label>
              <Input type="date" value={wFrom} onChange={(e) => setWFrom(e.target.value)} required />
            </div>
            <div className="space-y-1">
              <Label>Berakhir</Label>
              <Input type="date" value={wUntil} onChange={(e) => setWUntil(e.target.value)} required />
            </div>
          </div>
        </form>
      </DrawerModal>

      {/* Drawer Kebijakan Lifecycle */}
      <DrawerModal
        open={lcDrawer}
        onClose={() => setLcDrawer(false)}
        title="Simpan Kebijakan Lifecycle"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setLcDrawer(false)}>Batal</Button>
            <Button variant="accent" form="lc-form" type="submit" disabled={saving}>Simpan</Button>
          </>
        }
      >
        <form id="lc-form" onSubmit={handleSavePolicy} className="space-y-3">
          <div className="space-y-1">
            <Label>Nama Kebijakan</Label>
            <Input value={lcName} onChange={(e) => setLcName(e.target.value)} required placeholder="Contoh: Standar MPV Milik Sendiri" />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1">
              <Label>Kategori Unit</Label>
              <Input value={lcCat} onChange={(e) => setLcCat(e.target.value)} required />
            </div>
            <div className="space-y-1">
              <Label>Kepemilikan</Label>
              <Select value={lcOwn} onChange={(e) => setLcOwn(e.target.value as LifecyclePolicy["ownership_type"])}>
                <option value="OWNED">OWNED</option>
                <option value="RENTED">RENTED</option>
                <option value="ALL">ALL</option>
              </Select>
            </div>
            <div className="space-y-1">
              <Label>Maks Umur (bln)</Label>
              <Input type="number" value={lcMaxAge} onChange={(e) => setLcMaxAge(e.target.value)} />
            </div>
            <div className="space-y-1">
              <Label>Maks Odometer (km)</Label>
              <Input type="number" value={lcMaxKm} onChange={(e) => setLcMaxKm(e.target.value)} />
            </div>
          </div>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function TiresPage() {
  return (
    <RouteGuard permission="view:fleet">
      <TiresContent />
    </RouteGuard>
  );
}
