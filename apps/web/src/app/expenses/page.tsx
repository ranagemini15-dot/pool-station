"use client";

import * as React from "react";
import {
  AlertCircle,
  CarFront,
  CheckCircle2,
  ReceiptText,
  RefreshCw,
  Wrench,
} from "lucide-react";
import {
  ApiClientError,
  createBookingExpense,
  getBookings,
  getVehicles,
  getWorkOrders,
} from "@/lib/api";
import { getFleetTCO, type FleetTCOSummary } from "@/lib/fleetio-api";
import type { Booking, Vehicle, WorkOrder } from "@/lib/types";
import { formatCurrencyIDR } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard } from "@/components/domain/RoleContext";

function ExpensesContent() {
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [workOrders, setWorkOrders] = React.useState<WorkOrder[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [tco, setTco] = React.useState<FleetTCOSummary | null>(null);
  const [search, setSearch] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  const [bookingId, setBookingId] = React.useState("");
  const [expType, setExpType] = React.useState<
    "ETOLL" | "PARKING" | "WASH" | "FINE" | "OTHER"
  >("ETOLL");
  const [amount, setAmount] = React.useState("50000");
  const [billedTo, setBilledTo] = React.useState<"COMPANY" | "PERSONAL">(
    "COMPANY"
  );
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vRes, woRes, bRes, tcoRes] = await Promise.all([
        getVehicles({ limit: 100 }),
        getWorkOrders({ limit: 100 }),
        getBookings({ limit: 100 }),
        getFleetTCO(12).catch(() => null),
      ]);
      setVehicles(vRes.items);
      setWorkOrders(woRes.items);
      setBookings(bRes.items);
      setTco(tcoRes);
      if (bRes.items.length > 0) {
        setBookingId((prev) => prev || bRes.items[0].id);
      }
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat rekap biaya & TCO."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const ownedDep = vehicles
    .filter((v) => v.ownership_type === "OWNED")
    .reduce((s, v) => s + v.monthly_depreciation, 0);
  const rentedCost = vehicles
    .filter((v) => v.ownership_type === "RENTED")
    .reduce((s, v) => s + v.monthly_rental_cost, 0);
  const maintCost = workOrders.reduce(
    (s, w) => s + w.parts_cost + w.labor_cost,
    0
  );
  const grandTotal = ownedDep + rentedCost + maintCost;
  const pctOf = (value: number) =>
    grandTotal > 0 ? Math.round((value / grandTotal) * 100) : 0;

  const woCostByVehicle = React.useMemo(() => {
    const map = new Map<string, number>();
    for (const w of workOrders) {
      const cur = map.get(w.vehicle_id) ?? 0;
      map.set(w.vehicle_id, cur + w.parts_cost + w.labor_cost);
    }
    return map;
  }, [workOrders]);

  const unitRows = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return vehicles
      .filter((v) => {
        if (!q) return true;
        return (
          v.plate_number.toLowerCase().includes(q) ||
          v.brand.toLowerCase().includes(q) ||
          v.model.toLowerCase().includes(q) ||
          v.ownership_type.toLowerCase().includes(q)
        );
      })
      .map((v) => {
        const fixedMonthly =
          v.ownership_type === "RENTED"
            ? v.monthly_rental_cost
            : v.monthly_depreciation;
        const woTotal = woCostByVehicle.get(v.id) ?? 0;
        return {
          vehicle: v,
          fixedMonthly,
          woTotal,
          combined: fixedMonthly + woTotal,
        };
      })
      .sort((a, b) => b.combined - a.combined);
  }, [vehicles, woCostByVehicle, search]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!bookingId) return;
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      await createBookingExpense(bookingId, {
        expense_type: expType,
        amount: Number(amount) || 0,
        billed_to: billedTo,
      });
      setSuccessMsg(`Biaya ${expType} berhasil dicatat.`);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError ? err.message : "Gagal menyimpan biaya."
      );
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Biaya & True TCO"
        count={unitRows.length}
        countLabel="unit"
        subtitle="Perbandingan penyusutan OWNED, sewa bulanan RENTED, dan akumulasi perawatan bengkel."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari plat nomor, merk, model, atau kepemilikan..."
        extraActions={
          <Button
            variant="outline-teal"
            className="h-10"
            onClick={loadData}
            disabled={loading}
          >
            <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
        }
      />

      {/* MedServ Vital-Style KPI Strip */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <MetricStatCard
          label="Penyusutan OWNED / bln"
          value={formatCurrencyIDR(ownedDep)}
          subtitle={`${pctOf(ownedDep)}% dari total komponen TCO`}
          icon={CarFront}
          tone="available"
          loading={loading}
        />
        <MetricStatCard
          label="Sewa RENTED / bln"
          value={formatCurrencyIDR(rentedCost)}
          subtitle={`${pctOf(rentedCost)}% dari total komponen TCO`}
          icon={ReceiptText}
          tone="booked"
          loading={loading}
        />
        <MetricStatCard
          label="Akumulasi Work Order"
          value={formatCurrencyIDR(maintCost)}
          subtitle={`${pctOf(maintCost)}% dari total komponen TCO`}
          icon={Wrench}
          tone="maintenance"
          loading={loading}
        />
      </div>

      {tco && (
        <Card>
          <CardHeader className="pb-3">
            <div className="flex flex-wrap items-baseline justify-between gap-2">
              <div>
                <CardTitle>True TCO per KM ({tco.months} Bulan Terakhir)</CardTitle>
                <CardDescription>
                  Agregasi penuh penyusutan/sewa + Work Order + BBM + tol/parkir + ban + tilang E-TLE dibagi KM aktual.
                </CardDescription>
              </div>
              <span className="font-heading text-lg font-bold text-primary tabular-nums">
                {formatCurrencyIDR(tco.avg_tco_per_km)} / km
              </span>
            </div>
          </CardHeader>
          <CardContent className="space-y-3">
            <div className="grid grid-cols-2 gap-3 text-xs sm:grid-cols-4">
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-muted-foreground">Total True TCO</p>
                <p className="font-mono text-sm font-bold text-foreground tabular-nums">{formatCurrencyIDR(tco.fleet_total_tco)}</p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-muted-foreground">Total KM Terlacak</p>
                <p className="font-mono text-sm font-bold text-foreground tabular-nums">{tco.total_tracked_km.toLocaleString("id-ID")} km</p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-muted-foreground">Total BBM + Ban</p>
                <p className="font-mono text-sm font-bold text-foreground tabular-nums">{formatCurrencyIDR(tco.total_fuel_cost + tco.total_tire_cost)}</p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-muted-foreground">Efisiensi Rata-rata</p>
                <p className="font-mono text-sm font-bold text-primary tabular-nums">{tco.fleet_avg_km_per_liter.toFixed(1)} km/L</p>
              </div>
            </div>
          </CardContent>
        </Card>
      )}

      {/* Komposisi Biaya Proporsional */}
      <Card>
        <CardHeader className="pb-3">
          <div className="flex flex-wrap items-baseline justify-between gap-2">
            <div>
              <CardTitle>Komposisi Biaya Armada</CardTitle>
              <CardDescription>
                Proporsi penyusutan bulanan, biaya sewa vendor, dan Work Order aktif/riwayat.
              </CardDescription>
            </div>
            <span className="font-heading text-lg font-bold text-primary tabular-nums">
              {formatCurrencyIDR(grandTotal)}
            </span>
          </div>
        </CardHeader>
        <CardContent className="space-y-3">
          <div className="flex h-3 w-full overflow-hidden rounded-full bg-secondary">
            {grandTotal > 0 && (
              <>
                <div
                  style={{ width: `${(ownedDep / grandTotal) * 100}%` }}
                  className="bg-status-available transition-all"
                  title={`Penyusutan OWNED: ${formatCurrencyIDR(ownedDep)}`}
                />
                <div
                  style={{ width: `${(rentedCost / grandTotal) * 100}%` }}
                  className="bg-status-booked transition-all"
                  title={`Sewa RENTED: ${formatCurrencyIDR(rentedCost)}`}
                />
                <div
                  style={{ width: `${(maintCost / grandTotal) * 100}%` }}
                  className="bg-status-maintenance transition-all"
                  title={`Work Order: ${formatCurrencyIDR(maintCost)}`}
                />
              </>
            )}
          </div>
          <div className="flex flex-wrap items-center gap-5 text-xs text-muted-foreground tabular-nums">
            <span className="inline-flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-full bg-status-available" />
              Penyusutan OWNED ({pctOf(ownedDep)}%)
            </span>
            <span className="inline-flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-full bg-status-booked" />
              Sewa RENTED ({pctOf(rentedCost)}%)
            </span>
            <span className="inline-flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-full bg-status-maintenance" />
              Work Order ({pctOf(maintCost)}%)
            </span>
          </div>
        </CardContent>
      </Card>

      {successMsg && (
        <div className="flex items-center gap-2 rounded-xl border border-status-available/30 bg-status-available-soft px-4 py-3 text-sm text-status-available">
          <CheckCircle2 className="h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}
      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* Split 7:5 — Rekap Biaya Per Unit + Form Catat Biaya */}
      <div className="grid grid-cols-1 gap-5 lg:grid-cols-12 items-start">
        <Card className="overflow-hidden lg:col-span-7">
          <CardHeader className="border-b border-border pb-3">
            <CardTitle>Rincian Beban per Kendaraan</CardTitle>
            <CardDescription>
              Diurutkan dari total beban tetap bulanan + akumulasi Work Order tertinggi.
            </CardDescription>
          </CardHeader>
          <CardContent className="p-0">
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                  <tr>
                    <th className="px-4 py-3 text-left">Unit</th>
                    <th className="px-4 py-3 text-left">Tipe</th>
                    <th className="px-4 py-3 text-right">Tetap / bln</th>
                    <th className="px-4 py-3 text-right">Work Order</th>
                    <th className="px-4 py-3 text-right">Total</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {loading ? (
                    Array.from({ length: 4 }).map((_, i) => (
                      <tr key={i}>
                        <td colSpan={5} className="px-4 py-3">
                          <div className="h-4 w-full animate-pulse rounded bg-secondary" />
                        </td>
                      </tr>
                    ))
                  ) : unitRows.length === 0 ? (
                    <tr>
                      <td
                        colSpan={5}
                        className="px-4 py-10 text-center text-xs text-muted-foreground"
                      >
                        Tidak ada unit kendaraan sesuai pencarian.
                      </td>
                    </tr>
                  ) : (
                    unitRows.map(({ vehicle, fixedMonthly, woTotal, combined }) => (
                      <tr
                        key={vehicle.id}
                        className="transition-all hover:relative hover:z-10 hover:bg-card hover:shadow-row-hover"
                      >
                        <td className="px-4 py-3">
                          <p className="font-mono text-xs font-bold text-primary tabular-nums">
                            {vehicle.plate_number}
                          </p>
                          <p className="text-[11px] text-muted-foreground">
                            {vehicle.brand} {vehicle.model}
                          </p>
                        </td>
                        <td className="px-4 py-3">
                          <StatusBadge
                            status={vehicle.ownership_type}
                            showDot={false}
                          />
                        </td>
                        <td className="px-4 py-3 text-right font-mono text-xs text-foreground tabular-nums whitespace-nowrap">
                          {formatCurrencyIDR(fixedMonthly)}
                        </td>
                        <td className="px-4 py-3 text-right font-mono text-xs text-status-maintenance tabular-nums whitespace-nowrap">
                          {formatCurrencyIDR(woTotal)}
                        </td>
                        <td className="px-4 py-3 text-right font-mono text-xs font-bold text-foreground tabular-nums whitespace-nowrap">
                          {formatCurrencyIDR(combined)}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </CardContent>
        </Card>

        <Card className="overflow-hidden lg:col-span-5">
          <div className="bg-primary px-5 py-4 text-primary-foreground">
            <h2 className="font-heading text-base font-bold">
              Catat Biaya Perjalanan
            </h2>
            <p className="mt-0.5 text-xs text-primary-foreground/85">
              E-Toll, parkir, cuci kendaraan, denda, atau biaya operasional lain.
            </p>
          </div>
          <CardContent className="p-5">
            <form onSubmit={handleSubmit} className="space-y-3.5">
              <div className="space-y-1.5">
                <Label htmlFor="exp-booking">Booking</Label>
                <Select
                  id="exp-booking"
                  value={bookingId}
                  onChange={(e) => setBookingId(e.target.value)}
                  required
                >
                  {bookings.map((b) => (
                    <option key={b.id} value={b.id}>
                      {b.booking_code} — {b.destination}
                    </option>
                  ))}
                </Select>
              </div>
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <Label htmlFor="exp-type">Jenis Biaya</Label>
                  <Select
                    id="exp-type"
                    value={expType}
                    onChange={(e) =>
                      setExpType(
                        e.target.value as
                          | "ETOLL"
                          | "PARKING"
                          | "WASH"
                          | "FINE"
                          | "OTHER"
                      )
                    }
                  >
                    <option value="ETOLL">ETOLL</option>
                    <option value="PARKING">PARKING</option>
                    <option value="WASH">WASH</option>
                    <option value="FINE">FINE</option>
                    <option value="OTHER">OTHER</option>
                  </Select>
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="exp-billed">Beban Biaya</Label>
                  <Select
                    id="exp-billed"
                    value={billedTo}
                    onChange={(e) =>
                      setBilledTo(e.target.value as "COMPANY" | "PERSONAL")
                    }
                  >
                    <option value="COMPANY">COMPANY</option>
                    <option value="PERSONAL">PERSONAL</option>
                  </Select>
                </div>
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="exp-amount">Nominal (Rp)</Label>
                <Input
                  id="exp-amount"
                  type="number"
                  value={amount}
                  onChange={(e) => setAmount(e.target.value)}
                  className="font-mono tabular-nums"
                  required
                />
              </div>
              <Button
                type="submit"
                variant="accent"
                className="w-full h-10"
                disabled={saving || !bookingId}
              >
                {saving ? "Menyimpan..." : "Simpan Biaya Perjalanan"}
              </Button>
            </form>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}

export default function ExpensesPage() {
  return (
    <RouteGuard permission="view:expenses">
      <ExpensesContent />
    </RouteGuard>
  );
}
