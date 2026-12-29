"use client";

import * as React from "react";
import {
  AlertCircle,
  AlertTriangle,
  Award,
  CarFront,
  Download,
  Printer,
  RefreshCw,
  Users,
} from "lucide-react";
import {
  getCarpoolMatches,
  getDriverScores,
  getFleetTCO,
  getFuelAnomalies,
  type CarpoolMatchSuggestion,
  type DriverSafetyScore,
  type FleetTCOSummary,
  type FuelAnalyticsResponse,
} from "@/lib/fleetio-api";
import { formatCurrencyIDR, formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard } from "@/components/domain/RoleContext";
import { FleetEfficiencyTab } from "@/components/domain/FleetEfficiencyTab";
import { TripFlightReportTab } from "@/components/domain/TripFlightReportTab";
import { cn } from "@/lib/utils";

type ReportTab = "trips" | "efficiency" | "tco" | "carpool" | "drivers" | "fuel";

function downloadCSV(filename: string, headers: string[], rows: Array<Array<string | number>>) {
  const esc = (v: string | number) => `"${String(v).replaceAll('"', '""')}"`;
  const csv = [headers.map(esc).join(","), ...rows.map((r) => r.map(esc).join(","))].join("\n");
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = filename;
  a.click();
  URL.revokeObjectURL(url);
}

function ReportsContent() {
  const [months, setMonths] = React.useState(12);
  const [tab, setTab] = React.useState<ReportTab>("trips");
  const [tco, setTco] = React.useState<FleetTCOSummary | null>(null);
  const [carpools, setCarpools] = React.useState<CarpoolMatchSuggestion[]>([]);
  const [scores, setScores] = React.useState<DriverSafetyScore[]>([]);
  const [fuel, setFuel] = React.useState<FuelAnalyticsResponse | null>(null);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const loadAll = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [tcoRes, cpRes, scRes, flRes] = await Promise.all([
        getFleetTCO(months),
        getCarpoolMatches().catch(() => []),
        getDriverScores().catch(() => []),
        getFuelAnomalies().catch(() => null),
      ]);
      setTco(tcoRes);
      setCarpools(cpRes);
      setScores(scRes);
      setFuel(flRes);
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal memuat laporan analitik.");
    } finally {
      setLoading(false);
    }
  }, [months]);

  React.useEffect(() => {
    loadAll();
  }, [loadAll]);

  const exportTCO = () => {
    if (!tco) return;
    downloadCSV(
      `pool-station-tco-${months}m.csv`,
      ["Plat", "Unit", "Tipe", "Tetap", "WorkOrder", "BBM", "Lainnya", "Ban", "Tilang", "TotalKM", "TotalTCO", "RpPerKM", "KMPerLiter"],
      tco.vehicles.map((v) => [
        v.plate_number,
        v.brand_model,
        v.ownership_type,
        v.fixed_cost,
        v.maintenance_cost,
        v.fuel_cost,
        v.other_expense_cost,
        v.tire_cost,
        v.fine_cost,
        v.total_km,
        v.total_tco,
        v.tco_per_km,
        v.km_per_liter,
      ])
    );
  };

  const exportScores = () => {
    downloadCSV(
      "pool-station-driver-scores.csv",
      ["NIK", "Nama", "Trip90h", "GPSViolations", "KeyOverdue", "Insiden", "Tilang", "Skor", "Tier"],
      scores.map((s) => [
        s.employee_id,
        s.full_name,
        s.completed_trips_90d,
        s.gps_violations_90d,
        s.key_overdue_90d,
        s.incidents_90d,
        s.fines_90d,
        s.score,
        s.tier,
      ])
    );
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-bold text-foreground">
            Laporan & Analitik Eksekutif
          </h1>
          <p className="text-xs text-muted-foreground">
            True TCO per KM (Odoo Fleet), peluang Carpool (Smartrak), Skor Kepatuhan Supir (Samsara), dan Anomali BBM.
          </p>
        </div>
        <div className="no-print flex flex-wrap items-center gap-2">
          <Select value={String(months)} onChange={(e) => setMonths(Number(e.target.value))} className="h-9 w-36">
            <option value="3">3 Bulan</option>
            <option value="6">6 Bulan</option>
            <option value="12">12 Bulan</option>
          </Select>
          <Button variant="outline" size="sm" onClick={exportTCO} disabled={!tco}>
            <Download className="h-3.5 w-3.5" />
            CSV TCO
          </Button>
          <Button variant="outline" size="sm" onClick={exportScores} disabled={scores.length === 0}>
            <Download className="h-3.5 w-3.5" />
            CSV Supir
          </Button>
          <Button variant="outline-teal" size="sm" onClick={() => window.print()}>
            <Printer className="h-3.5 w-3.5" />
            Cetak
          </Button>
          <Button variant="outline" size="sm" onClick={loadAll} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          </Button>
        </div>
      </div>

      {errorMsg && (
        <div className="flex items-center gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-xs text-status-overdue">
          <AlertCircle className="h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-2 gap-4 lg:grid-cols-4">
        <MetricStatCard label={`True TCO (${months} Bln)`} value={formatCurrencyIDR(tco?.fleet_total_tco ?? 0)} icon={CarFront} tone="primary" loading={loading} />
        <MetricStatCard label="Rata-rata Rp / KM" value={formatCurrencyIDR(tco?.avg_tco_per_km ?? 0)} icon={CarFront} tone="booked" loading={loading} />
        <MetricStatCard label="Peluang Carpool" value={carpools.length} icon={Users} tone={carpools.length > 0 ? "available" : "primary"} loading={loading} />
        <MetricStatCard label="Anomali BBM" value={fuel?.anomaly_count ?? 0} icon={AlertTriangle} tone={(fuel?.anomaly_count ?? 0) > 0 ? "overdue" : "available"} loading={loading} />
      </div>

      <div className="no-print flex flex-wrap gap-2 border-b border-border pb-2">
        {[
          { key: "trips" as ReportTab, label: "Laporan Perjalanan (Pre/Post-Flight)" },
          { key: "efficiency" as ReportTab, label: "Efisiensi Armada & True TCO" },
          { key: "tco" as ReportTab, label: "True TCO Armada (Legacy)" },
          { key: "carpool" as ReportTab, label: `Peluang Carpool (${carpools.length})` },
          { key: "drivers" as ReportTab, label: `Skor Supir (${scores.length})` },
          { key: "fuel" as ReportTab, label: `Anomali BBM (${fuel?.anomaly_count ?? 0})` },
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

      {tab === "trips" && <TripFlightReportTab />}

      {tab === "efficiency" && <FleetEfficiencyTab />}

      {tab === "tco" && (
        <Card>
          <CardHeader className="pb-3">
            <CardTitle className="text-sm">Rincian True TCO per Kendaraan</CardTitle>
            <CardDescription>Total gabungan penyusutan/sewa + WO + BBM + tol/parkir + ban + tilang E-TLE.</CardDescription>
          </CardHeader>
          <CardContent className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-border bg-muted/60 text-muted-foreground">
                <tr>
                  <th className="px-3 py-2 font-semibold">Unit</th>
                  <th className="px-3 py-2 font-semibold text-right">Tetap</th>
                  <th className="px-3 py-2 font-semibold text-right">WO + Ban</th>
                  <th className="px-3 py-2 font-semibold text-right">BBM + Tol</th>
                  <th className="px-3 py-2 font-semibold text-right">Total TCO</th>
                  <th className="px-3 py-2 font-semibold text-right">Rp/KM</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {(tco?.vehicles ?? []).map((v) => (
                  <tr key={v.vehicle_id} className="hover:bg-accent/30">
                    <td className="px-3 py-2.5">
                      <p className="font-mono font-bold tabular-nums">{v.plate_number}</p>
                      <p className="text-[11px] text-muted-foreground">{v.brand_model} · {v.ownership_type}</p>
                    </td>
                    <td className="px-3 py-2.5 text-right font-mono tabular-nums">{formatCurrencyIDR(v.fixed_cost)}</td>
                    <td className="px-3 py-2.5 text-right font-mono tabular-nums">{formatCurrencyIDR(v.maintenance_cost + v.tire_cost)}</td>
                    <td className="px-3 py-2.5 text-right font-mono tabular-nums">{formatCurrencyIDR(v.fuel_cost + v.other_expense_cost)}</td>
                    <td className="px-3 py-2.5 text-right font-mono font-bold text-foreground tabular-nums">{formatCurrencyIDR(v.total_tco)}</td>
                    <td className="px-3 py-2.5 text-right font-mono font-semibold text-primary tabular-nums">{formatCurrencyIDR(v.tco_per_km)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </CardContent>
        </Card>
      )}

      {tab === "carpool" && (
        <Card>
          <CardHeader className="pb-3">
            <CardTitle className="text-sm">Rekomendasi Carpool / Ride-Sharing</CardTitle>
            <CardDescription>Pasangan booking dinas dari pool sama, selisih ≤ 90 menit, tujuan beririsan, dan kapasitas cukup.</CardDescription>
          </CardHeader>
          <CardContent className="space-y-3">
            {carpools.length === 0 ? (
              <p className="py-8 text-center text-xs text-muted-foreground">Belum ada peluang carpool yang cocok untuk jadwal mendatang.</p>
            ) : (
              carpools.map((c) => (
                <div key={`${c.booking_a_id}-${c.booking_b_id}`} className="rounded-xl border border-primary/25 bg-accent/40 p-4 text-xs space-y-2">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <span className="font-mono font-bold text-primary">
                      {c.booking_a_code} + {c.booking_b_code}
                    </span>
                    <StatusBadge status="AVAILABLE" label={`Skor ${c.match_score}%`} />
                  </div>
                  <p className="text-foreground">
                    <strong>{c.requester_a}</strong> ({c.destination_a} · {formatDateTimeID(c.start_time_a)}) &{" "}
                    <strong>{c.requester_b}</strong> ({c.destination_b} · {formatDateTimeID(c.start_time_b)})
                  </p>
                  <p className="text-muted-foreground tabular-nums">
                    Pool: {c.pickup_pool_name} · Total {c.combined_passengers}/{c.available_capacity} kursi · {c.reason}
                  </p>
                </div>
              ))
            )}
          </CardContent>
        </Card>
      )}

      {tab === "drivers" && (
        <Card>
          <CardHeader className="pb-3">
            <CardTitle className="flex items-center gap-2 text-sm">
              <Award className="h-4 w-4 text-primary" />
              Skor Kepatuhan & Keselamatan Supir (90 Hari)
            </CardTitle>
          </CardHeader>
          <CardContent className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-border bg-muted/60 text-muted-foreground">
                <tr>
                  <th className="px-3 py-2 font-semibold">Supir</th>
                  <th className="px-3 py-2 font-semibold text-right">Trip 90h</th>
                  <th className="px-3 py-2 font-semibold text-right">GPS</th>
                  <th className="px-3 py-2 font-semibold text-right">Kunci</th>
                  <th className="px-3 py-2 font-semibold text-right">Insiden / Tilang</th>
                  <th className="px-3 py-2 font-semibold text-right">Skor</th>
                  <th className="px-3 py-2 font-semibold">Predikat</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {scores.map((s) => (
                  <tr key={s.driver_id} className="hover:bg-accent/30">
                    <td className="px-3 py-2.5">
                      <p className="font-bold text-foreground">{s.full_name}</p>
                      <p className="font-mono text-[11px] text-muted-foreground">{s.employee_id}</p>
                    </td>
                    <td className="px-3 py-2.5 text-right font-mono tabular-nums">{s.completed_trips_90d}</td>
                    <td className="px-3 py-2.5 text-right font-mono tabular-nums">{s.gps_violations_90d}</td>
                    <td className="px-3 py-2.5 text-right font-mono tabular-nums">{s.key_overdue_90d}</td>
                    <td className="px-3 py-2.5 text-right font-mono tabular-nums">{s.incidents_90d} / {s.fines_90d}</td>
                    <td className="px-3 py-2.5 text-right font-mono font-bold text-primary tabular-nums">{s.score}</td>
                    <td className="px-3 py-2.5">
                      <StatusBadge
                        status={s.tier === "EXCELLENT" ? "AVAILABLE" : s.tier === "GOOD" ? "DUE_SOON" : "OVERDUE"}
                        label={s.tier}
                      />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </CardContent>
        </Card>
      )}

      {tab === "fuel" && (
        <Card>
          <CardHeader className="pb-3">
            <CardTitle className="text-sm">Ringkasan Anomali BBM & Odometer</CardTitle>
            <CardDescription>Rata-rata efisiensi armada: {(fuel?.fleet_avg_km_per_liter ?? 0).toFixed(1)} km/L</CardDescription>
          </CardHeader>
          <CardContent className="space-y-2.5">
            {(fuel?.anomalies ?? []).length === 0 ? (
              <p className="py-8 text-center text-xs text-muted-foreground">Tidak ada anomali BBM atau odometer terdeteksi.</p>
            ) : (
              (fuel?.anomalies ?? []).map((a) => (
                <div key={a.id} className="rounded-lg border border-status-overdue/25 bg-status-overdue-soft p-3 text-xs space-y-1">
                  <div className="flex items-center justify-between">
                    <span className="font-mono font-bold text-foreground tabular-nums">{a.plate_number}</span>
                    <StatusBadge status={a.severity === "HIGH" ? "CRITICAL" : "DUE_SOON"} label={a.anomaly_type} />
                  </div>
                  <p className="text-foreground/90">{a.description}</p>
                </div>
              ))
            )}
          </CardContent>
        </Card>
      )}
    </div>
  );
}

export default function ReportsPage() {
  return (
    <RouteGuard permission="view:expenses">
      <ReportsContent />
    </RouteGuard>
  );
}
