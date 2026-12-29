"use client";

import * as React from "react";
import {
  AlertCircle,
  AlertTriangle,
  ArrowUpDown,
  Award,
  CarFront,
  Download,
  Fuel,
  Loader2,
  Printer,
  RefreshCw,
  TrendingDown,
  TrendingUp,
  Users,
} from "lucide-react";
import {
  ApiClientError,
  getFleetEfficiency,
  getPools,
  getVehicleDriverEfficiency,
} from "@/lib/api";
import type {
  DriverEfficiencyItem,
  FleetEfficiencyResponse,
  Pool,
  VehicleEfficiencyItem,
} from "@/lib/types";
import { cn, formatCurrencyIDR, formatNumberID } from "@/lib/utils";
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
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";

type DatePreset = "month" | "3m" | "year" | "custom";

function isoDate(d: Date): string {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  const day = String(d.getDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

function presetDates(preset: DatePreset): { from: string; to: string } {
  const now = new Date();
  const to = isoDate(now);
  if (preset === "month") {
    return { from: isoDate(new Date(now.getFullYear(), now.getMonth(), 1)), to };
  }
  if (preset === "3m") {
    const start = new Date(now);
    start.setDate(start.getDate() - 89);
    return { from: isoDate(start), to };
  }
  return { from: isoDate(new Date(now.getFullYear(), 0, 1)), to };
}

function gradeBadgeProps(grade: VehicleEfficiencyItem["efficiency_grade"]): {
  status: string;
  label: string;
} {
  switch (grade) {
    case "EFISIEN":
      return { status: "AVAILABLE", label: "EFISIEN" };
    case "PERLU_TUNE_UP":
      return { status: "DUE_SOON", label: "PERLU TUNE-UP" };
    case "BOROS_EVALUASI":
      return { status: "OVERDUE", label: "BOROS · EVALUASI" };
    default:
      return { status: "OUT_OF_SERVICE", label: "BELUM ADA DATA" };
  }
}

function exportEfficiencyCSV(data: FleetEfficiencyResponse) {
  const headers = [
    "Peringkat",
    "Plat",
    "Unit",
    "Kategori",
    "Kepemilikan",
    "Pool",
    "TotalTrip",
    "TotalKM",
    "AvgKMPerLiter",
    "BaselineKMPerLiter",
    "SelisihBaselinePct",
    "BBM_Total",
    "TolParkir_Total",
    "ServisWO_Total",
    "BiayaTetap_ProRata",
    "OverQuota_Penalty",
    "BBM_RpPerKM",
    "Servis_RpPerKM",
    "RunningCost_RpPerKM",
    "TrueTCO_Total",
    "TrueTCO_RpPerKM",
    "UtilisasiPct",
    "LowUtilization",
    "Rekomendasi",
  ];
  const esc = (v: unknown) => `"${String(v ?? "").replaceAll('"', '""')}"`;
  const rows = data.vehicles.map((v) => [
    v.rank,
    v.plate_number,
    v.brand_model,
    v.category,
    v.ownership_type,
    v.pool_name ?? "",
    v.total_trips,
    v.total_km,
    v.avg_km_per_liter ?? "",
    v.baseline_km_per_liter ?? "",
    v.variance_vs_baseline_pct ?? "",
    v.total_fuel_cost_idr,
    v.total_toll_parking_idr,
    v.total_maintenance_cost_idr,
    v.fixed_cost_prorated_idr,
    v.over_quota_penalty_idr,
    v.fuel_cost_per_km ?? "",
    v.maintenance_cost_per_km ?? "",
    v.running_cost_per_km ?? "",
    v.true_tco_total_idr,
    v.true_tco_per_km ?? "",
    v.utilization_pct,
    v.low_utilization_flag ? "YA" : "TIDAK",
    v.efficiency_grade,
  ]);
  const csv = [
    headers.map(esc).join(","),
    ...rows.map((r) => r.map(esc).join(",")),
  ].join("\n");
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = `efisiensi-armada-tco-${data.period_from}-sd-${data.period_to}.csv`;
  a.click();
  URL.revokeObjectURL(url);
}

export function FleetEfficiencyTab() {
  const initialRange = React.useMemo(() => presetDates("month"), []);
  const [preset, setPreset] = React.useState<DatePreset>("month");
  const [from, setFrom] = React.useState(initialRange.from);
  const [to, setTo] = React.useState(initialRange.to);
  const [category, setCategory] = React.useState("");
  const [ownership, setOwnership] = React.useState("");
  const [poolId, setPoolId] = React.useState("");
  const [sortBy, setSortBy] = React.useState("true_tco_per_km");

  const [pools, setPools] = React.useState<Pool[]>([]);
  const [data, setData] = React.useState<FleetEfficiencyResponse | null>(null);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [selectedVeh, setSelectedVeh] =
    React.useState<VehicleEfficiencyItem | null>(null);
  const [drivers, setDrivers] = React.useState<DriverEfficiencyItem[]>([]);
  const [driversLoading, setDriversLoading] = React.useState(false);
  const [driversError, setDriversError] = React.useState<string | null>(null);

  React.useEffect(() => {
    getPools()
      .then(setPools)
      .catch(() => setPools([]));
  }, []);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const res = await getFleetEfficiency({
        from,
        to,
        category: category || undefined,
        ownership: ownership || undefined,
        pool_id: poolId || undefined,
        sort_by: sortBy,
      });
      setData(res);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat laporan efisiensi armada & True TCO."
      );
    } finally {
      setLoading(false);
    }
  }, [from, to, category, ownership, poolId, sortBy]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const applyPreset = (next: DatePreset) => {
    setPreset(next);
    if (next !== "custom") {
      const r = presetDates(next);
      setFrom(r.from);
      setTo(r.to);
    }
  };

  const openVehicleDetail = async (veh: VehicleEfficiencyItem) => {
    setSelectedVeh(veh);
    setDrivers([]);
    setDriversError(null);
    setDriversLoading(true);
    try {
      const res = await getVehicleDriverEfficiency(veh.vehicle_id, { from, to });
      setDrivers(res.drivers ?? []);
    } catch (err) {
      setDriversError(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat korelasi supir."
      );
    } finally {
      setDriversLoading(false);
    }
  };

  const ownershipSummary = React.useMemo(() => {
    const comps = data?.ownership_comparison ?? [];
    const agg = (type: "OWNED" | "RENTED") => {
      const subset = comps.filter((c) => c.ownership_type === type);
      const km = subset.reduce((s, x) => s + x.total_km, 0);
      const tco = subset.reduce((s, x) => s + x.total_tco_idr, 0);
      return km > 0 ? tco / km : null;
    };
    return { owned: agg("OWNED"), rented: agg("RENTED") };
  }, [data]);

  const matchingComparison = React.useMemo(() => {
    if (!selectedVeh || !data) return [];
    return data.ownership_comparison.filter(
      (c) => c.category === selectedVeh.category
    );
  }, [selectedVeh, data]);

  const mostEff = data?.summary.most_efficient_vehicle;
  const leastEff = data?.summary.least_efficient_vehicle;

  return (
    <div className="space-y-5">
      {/* Filter Bar */}
      <Card className="no-print">
        <CardContent className="p-4 space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap items-center gap-1.5">
              {(
                [
                  { key: "month", label: "Bulan Ini" },
                  { key: "3m", label: "3 Bulan" },
                  { key: "year", label: "Tahun Ini" },
                  { key: "custom", label: "Custom" },
                ] as const
              ).map((p) => (
                <button
                  key={p.key}
                  type="button"
                  onClick={() => applyPreset(p.key)}
                  className={cn(
                    "rounded-md border px-2.5 py-1 text-xs font-semibold transition-colors",
                    preset === p.key
                      ? "border-primary bg-primary text-primary-foreground"
                      : "border-border bg-card text-muted-foreground hover:bg-muted"
                  )}
                >
                  {p.label}
                </button>
              ))}
            </div>
            <div className="flex flex-wrap items-center gap-2">
              <Button
                variant="outline"
                size="sm"
                onClick={() => data && exportEfficiencyCSV(data)}
                disabled={!data || data.vehicles.length === 0}
              >
                <Download className="h-3.5 w-3.5" />
                Export CSV
              </Button>
              <Button
                variant="outline-teal"
                size="sm"
                onClick={() => window.print()}
              >
                <Printer className="h-3.5 w-3.5" />
                Cetak PDF
              </Button>
              <Button
                variant="outline"
                size="sm"
                onClick={loadData}
                disabled={loading}
              >
                <RefreshCw
                  className={cn("h-3.5 w-3.5", loading && "animate-spin")}
                />
              </Button>
            </div>
          </div>

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-6">
            <div className="space-y-1">
              <Label className="text-[11px]">Dari Tanggal</Label>
              <Input
                type="date"
                value={from}
                onChange={(e) => {
                  setPreset("custom");
                  setFrom(e.target.value);
                }}
                className="h-8 text-xs font-mono tabular-nums"
              />
            </div>
            <div className="space-y-1">
              <Label className="text-[11px]">Sampai Tanggal</Label>
              <Input
                type="date"
                value={to}
                onChange={(e) => {
                  setPreset("custom");
                  setTo(e.target.value);
                }}
                className="h-8 text-xs font-mono tabular-nums"
              />
            </div>
            <div className="space-y-1">
              <Label className="text-[11px]">Kategori</Label>
              <Select
                value={category}
                onChange={(e) => setCategory(e.target.value)}
                className="h-8 text-xs"
              >
                <option value="">Semua Kategori</option>
                <option value="MPV">MPV</option>
                <option value="SUV">SUV</option>
                <option value="SEDAN">SEDAN</option>
                <option value="PICKUP">PICKUP</option>
                <option value="BOX">BOX</option>
                <option value="MOTORCYCLE">MOTORCYCLE</option>
                <option value="EV">EV</option>
              </Select>
            </div>
            <div className="space-y-1">
              <Label className="text-[11px]">Kepemilikan</Label>
              <Select
                value={ownership}
                onChange={(e) => setOwnership(e.target.value)}
                className="h-8 text-xs"
              >
                <option value="">Semua (OWNED &amp; RENTED)</option>
                <option value="OWNED">OWNED</option>
                <option value="RENTED">RENTED</option>
              </Select>
            </div>
            <div className="space-y-1">
              <Label className="text-[11px]">Pool</Label>
              <Select
                value={poolId}
                onChange={(e) => setPoolId(e.target.value)}
                className="h-8 text-xs"
              >
                <option value="">Semua Pool</option>
                {pools.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.code} — {p.name}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1">
              <Label className="text-[11px]">Urutkan</Label>
              <Select
                value={sortBy}
                onChange={(e) => setSortBy(e.target.value)}
                className="h-8 text-xs"
              >
                <option value="true_tco_per_km">True TCO / km (Terendah)</option>
                <option value="running_cost_per_km">Running Cost / km</option>
                <option value="avg_km_per_liter">Efisiensi km/L (Tertinggi)</option>
                <option value="total_km">Total KM (Tertinggi)</option>
                <option value="utilization_pct">Utilisasi % (Tertinggi)</option>
              </Select>
            </div>
          </div>
        </CardContent>
      </Card>

      {/* Error State */}
      {errorMsg && (
        <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-xs text-status-overdue">
          <div className="flex items-center gap-2">
            <AlertCircle className="h-4 w-4 shrink-0" />
            <span>{errorMsg}</span>
          </div>
          <Button variant="outline" size="sm" onClick={loadData}>
            Coba Lagi
          </Button>
        </div>
      )}

      {/* 4 KPI Strip */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <MetricStatCard
          label="Mobil Paling Efisien"
          value={
            mostEff?.true_tco_per_km != null
              ? `${formatCurrencyIDR(mostEff.true_tco_per_km)}/km`
              : "-"
          }
          subtitle={
            mostEff
              ? `${mostEff.plate_number} · ${mostEff.ownership_type}`
              : "Belum ada trip berdata"
          }
          icon={TrendingDown}
          tone="available"
          loading={loading}
        />
        <MetricStatCard
          label="Mobil Paling Boros"
          value={
            leastEff?.true_tco_per_km != null
              ? `${formatCurrencyIDR(leastEff.true_tco_per_km)}/km`
              : "-"
          }
          subtitle={
            leastEff
              ? `${leastEff.plate_number} · ${leastEff.ownership_type}`
              : "Belum ada trip berdata"
          }
          icon={TrendingUp}
          tone="overdue"
          loading={loading}
        />
        <MetricStatCard
          label="Rata-rata Efisiensi BBM"
          value={
            data?.summary.fleet_avg_km_per_liter != null
              ? `${data.summary.fleet_avg_km_per_liter.toFixed(2)} km/L`
              : "-"
          }
          subtitle={
            data?.summary.fleet_avg_tco_per_km != null
              ? `Avg TCO ${formatCurrencyIDR(data.summary.fleet_avg_tco_per_km)}/km`
              : `${formatNumberID(data?.summary.fleet_total_km ?? 0)} km total`
          }
          icon={Fuel}
          tone="primary"
          loading={loading}
        />
        <MetricStatCard
          label="OWNED vs RENTED (Rp/km)"
          value={
            ownershipSummary.owned != null
              ? formatCurrencyIDR(ownershipSummary.owned)
              : "-"
          }
          subtitle={`RENTED: ${
            ownershipSummary.rented != null
              ? `${formatCurrencyIDR(ownershipSummary.rented)}/km`
              : "Belum ada data"
          }`}
          icon={CarFront}
          tone="booked"
          loading={loading}
        />
      </div>

      {/* Leaderboard Table */}
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="flex items-center gap-2 text-sm">
            <Award className="h-4 w-4 text-primary" />
            Peringkat Efisiensi Armada &amp; True TCO ({data?.period_from ?? from} s.d.{" "}
            {data?.period_to ?? to})
          </CardTitle>
          <CardDescription>
            Klik baris unit untuk melihat rincian komponen biaya, komparasi OWNED vs RENTED, dan korelasi konsumsi BBM per supir.
          </CardDescription>
        </CardHeader>
        <CardContent className="overflow-x-auto p-0">
          {loading ? (
            <div className="space-y-2 p-5">
              {[1, 2, 3, 4].map((i) => (
                <div key={i} className="h-12 animate-pulse rounded-lg bg-secondary/60" />
              ))}
            </div>
          ) : !data || data.vehicles.length === 0 ? (
            <div className="flex flex-col items-center justify-center gap-2 py-12 text-center text-xs text-muted-foreground">
              <CarFront className="h-8 w-8 text-muted-subtle" />
              <p>Belum ada data unit kendaraan untuk filter periode yang dipilih.</p>
            </div>
          ) : (
            <table className="w-full text-left text-xs">
              <thead className="border-y border-border bg-muted/60 text-muted-foreground">
                <tr>
                  <th className="px-4 py-2.5 font-semibold">#</th>
                  <th className="px-4 py-2.5 font-semibold">Unit &amp; Plat</th>
                  <th className="px-4 py-2.5 text-right font-semibold">
                    <button
                      type="button"
                      onClick={() => setSortBy("total_km")}
                      className="inline-flex items-center gap-1 hover:text-primary"
                    >
                      Trip &amp; KM <ArrowUpDown className="h-3 w-3" />
                    </button>
                  </th>
                  <th className="px-4 py-2.5 text-right font-semibold">
                    <button
                      type="button"
                      onClick={() => setSortBy("avg_km_per_liter")}
                      className="inline-flex items-center gap-1 hover:text-primary"
                    >
                      Avg km/L <ArrowUpDown className="h-3 w-3" />
                    </button>
                  </th>
                  <th className="px-4 py-2.5 text-right font-semibold">BBM Rp/km</th>
                  <th className="px-4 py-2.5 text-right font-semibold">Servis Rp/km</th>
                  <th className="px-4 py-2.5 text-right font-semibold">
                    <button
                      type="button"
                      onClick={() => setSortBy("true_tco_per_km")}
                      className="inline-flex items-center gap-1 hover:text-primary"
                    >
                      True TCO Rp/km <ArrowUpDown className="h-3 w-3" />
                    </button>
                  </th>
                  <th className="px-4 py-2.5 text-right font-semibold">
                    <button
                      type="button"
                      onClick={() => setSortBy("utilization_pct")}
                      className="inline-flex items-center gap-1 hover:text-primary"
                    >
                      Utilisasi <ArrowUpDown className="h-3 w-3" />
                    </button>
                  </th>
                  <th className="px-4 py-2.5 font-semibold">Rekomendasi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {data.vehicles.map((v) => {
                  const badge = gradeBadgeProps(v.efficiency_grade);
                  return (
                    <tr
                      key={v.vehicle_id}
                      onClick={() => openVehicleDetail(v)}
                      className="cursor-pointer transition-colors hover:bg-accent/40"
                    >
                      <td className="px-4 py-3 font-mono font-bold text-muted-foreground tabular-nums">
                        {v.rank}
                      </td>
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-2">
                          <span className="font-mono font-bold text-foreground tabular-nums">
                            {v.plate_number}
                          </span>
                          <span className="rounded bg-secondary px-1.5 py-0.5 text-[10px] font-semibold text-muted-foreground">
                            {v.ownership_type}
                          </span>
                        </div>
                        <p className="text-[11px] text-muted-foreground">
                          {v.brand_model} · {v.category}
                        </p>
                      </td>
                      <td className="px-4 py-3 text-right font-mono tabular-nums">
                        <p className="font-semibold text-foreground">
                          {formatNumberID(v.total_km)} km
                        </p>
                        <p className="text-[10px] text-muted-foreground">
                          {v.total_trips} trip
                        </p>
                      </td>
                      <td className="px-4 py-3 text-right font-mono tabular-nums">
                        <p className="font-semibold text-foreground">
                          {v.avg_km_per_liter != null
                            ? `${v.avg_km_per_liter.toFixed(2)} km/L`
                            : "-"}
                        </p>
                        {v.baseline_km_per_liter != null && (
                          <p
                            className={cn(
                              "text-[10px]",
                              (v.variance_vs_baseline_pct ?? 0) < -15
                                ? "text-status-overdue"
                                : "text-muted-foreground"
                            )}
                          >
                            Acuan {v.baseline_km_per_liter.toFixed(1)} (
                            {v.variance_vs_baseline_pct != null
                              ? `${v.variance_vs_baseline_pct > 0 ? "+" : ""}${v.variance_vs_baseline_pct.toFixed(1)}%`
                              : "-"}
                            )
                          </p>
                        )}
                      </td>
                      <td className="px-4 py-3 text-right font-mono tabular-nums text-foreground">
                        {v.fuel_cost_per_km != null
                          ? formatCurrencyIDR(v.fuel_cost_per_km)
                          : "-"}
                      </td>
                      <td className="px-4 py-3 text-right font-mono tabular-nums text-foreground">
                        {v.maintenance_cost_per_km != null
                          ? formatCurrencyIDR(v.maintenance_cost_per_km)
                          : "-"}
                      </td>
                      <td className="px-4 py-3 text-right font-mono font-bold tabular-nums text-primary">
                        {v.true_tco_per_km != null
                          ? formatCurrencyIDR(v.true_tco_per_km)
                          : "-"}
                      </td>
                      <td className="px-4 py-3 text-right font-mono tabular-nums">
                        <p className="font-semibold text-foreground">
                          {v.utilization_pct.toFixed(1)}%
                        </p>
                        {v.low_utilization_flag && (
                          <span className="inline-flex items-center gap-0.5 rounded bg-status-due-soon-soft px-1.5 py-0.5 text-[9px] font-bold text-status-due-soon">
                            <AlertTriangle className="h-2.5 w-2.5" />
                            Low Util
                          </span>
                        )}
                      </td>
                      <td className="px-4 py-3">
                        <StatusBadge status={badge.status} label={badge.label} />
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          )}
        </CardContent>
      </Card>

      {/* Detail Unit Drawer + Driver Correlation */}
      <DrawerModal
        open={Boolean(selectedVeh)}
        onClose={() => setSelectedVeh(null)}
        title={
          selectedVeh
            ? `Detail True TCO — ${selectedVeh.plate_number}`
            : "Detail True TCO"
        }
        description={
          selectedVeh
            ? `${selectedVeh.brand_model} · ${selectedVeh.category} · ${selectedVeh.ownership_type}`
            : undefined
        }
        size="lg"
        footer={
          <Button variant="outline" size="sm" onClick={() => setSelectedVeh(null)}>
            Tutup
          </Button>
        }
      >
        {selectedVeh && (
          <div className="space-y-5 text-xs">
            {/* Cost Breakdown */}
            <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-[10px] text-muted-foreground">BBM ({selectedVeh.total_fuel_liters.toFixed(1)} L)</p>
                <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(selectedVeh.total_fuel_cost_idr)}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-[10px] text-muted-foreground">Tol &amp; Parkir</p>
                <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(selectedVeh.total_toll_parking_idr)}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-[10px] text-muted-foreground">Servis / Work Order</p>
                <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(selectedVeh.total_maintenance_cost_idr)}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-[10px] text-muted-foreground">
                  {selectedVeh.ownership_type === "RENTED"
                    ? "Sewa Pro-Rata"
                    : "Penyusutan & Pajak Pro-Rata"}
                </p>
                <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(selectedVeh.fixed_cost_prorated_idr)}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-[10px] text-muted-foreground">Denda Over-Quota KM</p>
                <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(selectedVeh.over_quota_penalty_idr)}
                </p>
              </div>
              <div className="rounded-lg border border-primary/25 bg-accent/50 p-3">
                <p className="text-[10px] font-semibold text-primary">Total True TCO</p>
                <p className="mt-0.5 font-mono text-sm font-bold text-primary tabular-nums">
                  {formatCurrencyIDR(selectedVeh.true_tco_total_idr)}
                </p>
              </div>
            </div>

            {/* OWNED vs RENTED Category Comparison */}
            {matchingComparison.length > 0 && (
              <div className="space-y-2">
                <h3 className="text-xs font-bold text-foreground">
                  Komparasi OWNED vs RENTED — Kategori {selectedVeh.category}
                </h3>
                <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
                  {matchingComparison.map((c) => (
                    <div
                      key={`${c.category}-${c.ownership_type}`}
                      className="rounded-lg border border-border bg-card p-3 tabular-nums"
                    >
                      <div className="flex items-center justify-between">
                        <span className="font-mono text-xs font-bold text-foreground">
                          {c.ownership_type} ({c.vehicle_count} unit)
                        </span>
                        <span className="font-mono font-bold text-primary">
                          {c.avg_tco_per_km != null
                            ? `${formatCurrencyIDR(c.avg_tco_per_km)}/km`
                            : "-"}
                        </span>
                      </div>
                      <p className="mt-1 text-[11px] text-muted-foreground">
                        {formatNumberID(c.total_km)} km · Running:{" "}
                        {c.avg_running_cost_per_km != null
                          ? `${formatCurrencyIDR(c.avg_running_cost_per_km)}/km`
                          : "-"}{" "}
                        · Avg{" "}
                        {c.avg_km_per_liter != null
                          ? `${c.avg_km_per_liter.toFixed(2)} km/L`
                          : "-"}
                      </p>
                    </div>
                  ))}
                </div>
              </div>
            )}

            {/* Driver Correlation Table */}
            <div className="space-y-2">
              <h3 className="flex items-center gap-1.5 text-xs font-bold text-foreground">
                <Users className="h-4 w-4 text-primary" />
                Korelasi Konsumsi BBM per Supir pada Unit Ini
              </h3>
              <p className="text-[11px] text-muted-foreground">
                Jika semua supir mencatatkan km/L rendah pada unit ini, indikasi kuat berasal dari kondisi mesin/ban. Jika hanya supir tertentu, evaluasi gaya berkendara.
              </p>

              {driversLoading ? (
                <div className="flex items-center justify-center gap-2 py-6 text-muted-foreground">
                  <Loader2 className="h-4 w-4 animate-spin text-primary" />
                  Memuat korelasi supir...
                </div>
              ) : driversError ? (
                <div className="rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-status-overdue">
                  {driversError}
                </div>
              ) : drivers.length === 0 ? (
                <div className="rounded-lg border border-dashed border-border py-6 text-center text-muted-foreground">
                  Belum ada catatan perjalanan supir pada unit ini di periode terpilih.
                </div>
              ) : (
                <div className="overflow-x-auto rounded-lg border border-border">
                  <table className="w-full text-left text-xs">
                    <thead className="border-b border-border bg-muted/60 text-muted-foreground">
                      <tr>
                        <th className="px-3 py-2 font-semibold">Supir</th>
                        <th className="px-3 py-2 text-right font-semibold">Trip</th>
                        <th className="px-3 py-2 text-right font-semibold">KM</th>
                        <th className="px-3 py-2 text-right font-semibold">Liter</th>
                        <th className="px-3 py-2 text-right font-semibold">Avg km/L</th>
                        <th className="px-3 py-2 text-right font-semibold">Rp/km</th>
                        <th className="px-3 py-2 text-right font-semibold">Anomali</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-border">
                      {drivers.map((d) => (
                        <tr key={d.driver_id}>
                          <td className="px-3 py-2">
                            <p className="font-semibold text-foreground">{d.driver_name}</p>
                            <p className="font-mono text-[10px] text-muted-foreground">{d.driver_type}</p>
                          </td>
                          <td className="px-3 py-2 text-right font-mono tabular-nums">{d.trip_count}</td>
                          <td className="px-3 py-2 text-right font-mono tabular-nums">{formatNumberID(d.total_km)}</td>
                          <td className="px-3 py-2 text-right font-mono tabular-nums">{d.total_liters.toFixed(1)}</td>
                          <td className="px-3 py-2 text-right font-mono font-semibold text-primary tabular-nums">
                            {d.avg_km_per_liter != null ? d.avg_km_per_liter.toFixed(2) : "-"}
                          </td>
                          <td className="px-3 py-2 text-right font-mono tabular-nums">
                            {d.fuel_cost_per_km != null ? formatCurrencyIDR(d.fuel_cost_per_km) : "-"}
                          </td>
                          <td className="px-3 py-2 text-right font-mono tabular-nums">
                            <span
                              className={cn(
                                "rounded px-1.5 py-0.5 text-[10px] font-bold",
                                d.anomaly_count > 0
                                  ? "bg-status-overdue-soft text-status-overdue"
                                  : "bg-status-available-soft text-status-available"
                              )}
                            >
                              {d.anomaly_count}
                            </span>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          </div>
        )}
      </DrawerModal>
    </div>
  );
}
