"use client";

import * as React from "react";
import {
  AlertCircle,
  AlertTriangle,
  CheckCircle2,
  CreditCard,
  Fuel,
  RefreshCw,
} from "lucide-react";
import {
  ApiClientError,
  createBookingExpense,
  getBookings,
  getFleetCards,
  getVehicles,
} from "@/lib/api";
import { getFuelAnomalies, type FuelAnalyticsResponse } from "@/lib/fleetio-api";
import type { Booking, FleetCard, Vehicle } from "@/lib/types";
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

function FuelContent() {
  const [cards, setCards] = React.useState<FleetCard[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [analytics, setAnalytics] = React.useState<FuelAnalyticsResponse | null>(null);
  const [search, setSearch] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  const [bookingId, setBookingId] = React.useState("");
  const [cardId, setCardId] = React.useState("");
  const [liters, setLiters] = React.useState("20");
  const [amount, setAmount] = React.useState("250000");
  const [billedTo, setBilledTo] = React.useState<"COMPANY" | "PERSONAL">(
    "COMPANY"
  );
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [cList, bRes, vRes, anRes] = await Promise.all([
        getFleetCards(),
        getBookings({ limit: 100 }),
        getVehicles({ limit: 100 }),
        getFuelAnomalies().catch(() => null),
      ]);
      setCards(cList);
      setBookings(bRes.items);
      setVehicles(vRes.items);
      setAnalytics(anRes);
      if (bRes.items.length > 0) {
        setBookingId((prev) => prev || bRes.items[0].id);
      }
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat data BBM & kartu."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const vehMap = React.useMemo(
    () => new Map(vehicles.map((v) => [v.id, v.plate_number])),
    [vehicles]
  );

  const filteredCards = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return cards;
    return cards.filter((c) => {
      const plate = c.vehicle_id
        ? (vehMap.get(c.vehicle_id) ?? "").toLowerCase()
        : "umum";
      return (
        c.card_number.toLowerCase().includes(q) ||
        c.card_type.toLowerCase().includes(q) ||
        (c.provider?.toLowerCase().includes(q) ?? false) ||
        plate.includes(q)
      );
    });
  }, [cards, search, vehMap]);

  const totalBalance = cards.reduce((sum, c) => sum + c.last_balance, 0);
  const activeCardsCount = cards.filter((c) => c.is_active).length;
  const fuelCardsCount = cards.filter((c) => c.card_type === "FUEL_CARD").length;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!bookingId) return;
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      await createBookingExpense(bookingId, {
        expense_type: "FUEL",
        amount: Number(amount) || 0,
        liters: Number(liters) || 0,
        fleet_card_id: cardId || undefined,
        billed_to: billedTo,
      });
      setSuccessMsg(
        "Transaksi pengisian BBM berhasil dicatat ke ops_trip_expenses."
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal mencatat pengisian BBM."
      );
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="BBM, E-Toll & Fleet Cards"
        count={filteredCards.length}
        countLabel="kartu"
        subtitle="Ringkasan saldo kartu inventaris armada dan pencatatan pengisian BBM perjalanan."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari nomor kartu, provider, tipe, atau plat nomor unit..."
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
          label="Total Kartu Aktif"
          value={activeCardsCount}
          subtitle={`Dari ${cards.length} kartu terdaftar`}
          icon={CreditCard}
          tone="booked"
          loading={loading}
        />
        <MetricStatCard
          label="Saldo Gabungan"
          value={formatCurrencyIDR(totalBalance)}
          subtitle="Total saldo terakhir seluruh kartu"
          icon={Fuel}
          tone="available"
          loading={loading}
        />
        <MetricStatCard
          label="Kartu BBM"
          value={fuelCardsCount}
          subtitle="Khusus transaksi FUEL_CARD"
          icon={Fuel}
          tone="primary"
          loading={loading}
        />
      </div>

      {analytics && (
        <Card>
          <CardHeader className="pb-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div>
                <CardTitle className="flex items-center gap-2 text-sm">
                  <AlertTriangle className="h-4 w-4 text-status-due-soon" />
                  Efisiensi BBM & Deteksi Anomali
                </CardTitle>
                <CardDescription>
                  Rata-rata armada: <strong className="tabular-nums text-foreground">{analytics.fleet_avg_km_per_liter.toFixed(1)} km/L</strong> · Total BBM:{" "}
                  <strong className="tabular-nums text-foreground">{formatCurrencyIDR(analytics.total_fuel_cost)}</strong>
                </CardDescription>
              </div>
              <StatusBadge
                status={analytics.anomaly_count > 0 ? "OVERDUE" : "AVAILABLE"}
                label={analytics.anomaly_count > 0 ? `${analytics.anomaly_count} Anomali` : "Normal"}
              />
            </div>
          </CardHeader>
          {analytics.anomalies.length > 0 && (
            <CardContent className="grid gap-2 sm:grid-cols-2">
              {analytics.anomalies.slice(0, 6).map((an) => (
                <div key={an.id} className="rounded-lg border border-status-overdue/25 bg-status-overdue-soft p-3 text-xs space-y-1">
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-mono font-bold text-foreground tabular-nums">{an.plate_number}</span>
                    <StatusBadge status={an.severity === "HIGH" ? "CRITICAL" : "DUE_SOON"} label={an.anomaly_type} />
                  </div>
                  <p className="text-foreground/90">{an.description}</p>
                </div>
              ))}
            </CardContent>
          )}
        </Card>
      )}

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

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-12 items-start">
        <Card className="overflow-hidden lg:col-span-7">
          <CardHeader className="border-b border-border pb-3">
            <CardTitle>Daftar Kartu E-Toll & BBM</CardTitle>
            <CardDescription>
              Kartu inventaris yang terikat pada kendaraan atau pool umum.
            </CardDescription>
          </CardHeader>
          <CardContent className="p-0">
            <div className="divide-y divide-border">
              {loading ? (
                Array.from({ length: 4 }).map((_, i) => (
                  <div key={i} className="px-5 py-4">
                    <div className="h-4 w-56 animate-pulse rounded bg-secondary" />
                  </div>
                ))
              ) : filteredCards.length === 0 ? (
                <p className="p-10 text-center text-xs text-muted-foreground">
                  Belum ada kartu inventaris sesuai pencarian.
                </p>
              ) : (
                filteredCards.map((c) => (
                  <div
                    key={c.id}
                    className="flex flex-wrap items-center justify-between gap-3 px-5 py-3.5 transition-all hover:bg-muted/60"
                  >
                    <div className="flex items-center gap-3 min-w-0">
                      <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-accent text-primary">
                        {c.card_type === "FUEL_CARD" ? (
                          <Fuel className="h-4 w-4" />
                        ) : (
                          <CreditCard className="h-4 w-4" />
                        )}
                      </div>
                      <div className="min-w-0">
                        <div className="flex flex-wrap items-center gap-2">
                          <p className="font-mono text-sm font-bold text-primary tabular-nums">
                            {c.card_number}
                          </p>
                          <StatusBadge
                            status={c.is_active ? "ACTIVE" : "INACTIVE"}
                          />
                        </div>
                        <p className="text-xs text-muted-foreground">
                          {c.card_type} · {c.provider || "-"} · Unit:{" "}
                          <span className="font-medium text-foreground">
                            {c.vehicle_id
                              ? (vehMap.get(c.vehicle_id) ?? "-")
                              : "Umum"}
                          </span>
                        </p>
                      </div>
                    </div>

                    <div className="text-right">
                      <p className="text-[11px] text-muted-subtle">
                        Saldo Terakhir
                      </p>
                      <p className="font-heading text-base font-bold text-foreground tabular-nums">
                        {formatCurrencyIDR(c.last_balance)}
                      </p>
                    </div>
                  </div>
                ))
              )}
            </div>
          </CardContent>
        </Card>

        <Card className="overflow-hidden lg:col-span-5">
          <div className="bg-primary px-5 py-4 text-primary-foreground">
            <h2 className="font-heading text-base font-bold">
              Catat Pengisian BBM
            </h2>
            <p className="mt-0.5 text-xs text-primary-foreground/85">
              Otomatis tercatat pada transaksi booking dan ops_trip_expenses.
            </p>
          </div>
          <CardContent className="p-5">
            <form onSubmit={handleSubmit} className="space-y-3.5">
              <div className="space-y-1.5">
                <Label htmlFor="fuel-booking">Booking</Label>
                <Select
                  id="fuel-booking"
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
              <div className="space-y-1.5">
                <Label htmlFor="fuel-card">Kartu (Opsional)</Label>
                <Select
                  id="fuel-card"
                  value={cardId}
                  onChange={(e) => setCardId(e.target.value)}
                >
                  <option value="">-- Non-Kartu / Tunai --</option>
                  {cards.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.card_type} · {c.card_number}
                    </option>
                  ))}
                </Select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1.5">
                  <Label htmlFor="fuel-liters">Volume (Liter)</Label>
                  <Input
                    id="fuel-liters"
                    type="number"
                    step="0.1"
                    value={liters}
                    onChange={(e) => setLiters(e.target.value)}
                    className="font-mono tabular-nums"
                    required
                  />
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="fuel-amount">Biaya (Rp)</Label>
                  <Input
                    id="fuel-amount"
                    type="number"
                    value={amount}
                    onChange={(e) => setAmount(e.target.value)}
                    className="font-mono tabular-nums"
                    required
                  />
                </div>
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="fuel-billed">Dibebankan Ke</Label>
                <Select
                  id="fuel-billed"
                  value={billedTo}
                  onChange={(e) =>
                    setBilledTo(e.target.value as "COMPANY" | "PERSONAL")
                  }
                >
                  <option value="COMPANY">COMPANY</option>
                  <option value="PERSONAL">PERSONAL</option>
                </Select>
              </div>
              <Button
                type="submit"
                variant="accent"
                className="w-full h-10"
                disabled={saving || !bookingId}
              >
                {saving ? "Menyimpan..." : "Simpan Log BBM"}
              </Button>
            </form>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}

export default function FuelPage() {
  return (
    <RouteGuard permission="view:fuel">
      <FuelContent />
    </RouteGuard>
  );
}
