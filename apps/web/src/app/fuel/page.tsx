"use client";

import * as React from "react";
import { AlertCircle, CheckCircle2, CreditCard, Fuel, RefreshCw } from "lucide-react";
import {
  ApiClientError,
  createBookingExpense,
  getBookings,
  getFleetCards,
  getVehicles,
} from "@/lib/api";
import type { Booking, FleetCard, Vehicle } from "@/lib/types";
import { formatCurrencyIDR } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { RouteGuard } from "@/components/domain/RoleContext";

function FuelContent() {
  const [cards, setCards] = React.useState<FleetCard[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  const [bookingId, setBookingId] = React.useState("");
  const [cardId, setCardId] = React.useState("");
  const [liters, setLiters] = React.useState("20");
  const [amount, setAmount] = React.useState("250000");
  const [billedTo, setBilledTo] = React.useState<"COMPANY" | "PERSONAL">("COMPANY");
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    try {
      const [cList, bRes, vRes] = await Promise.all([
        getFleetCards(),
        getBookings({ limit: 100 }),
        getVehicles({ limit: 100 }),
      ]);
      setCards(cList);
      setBookings(bRes.items);
      setVehicles(vRes.items);
      if (bRes.items.length > 0 && !bookingId) setBookingId(bRes.items[0].id);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat data BBM & kartu.");
    } finally {
      setLoading(false);
    }
  }, [bookingId]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const vehMap = React.useMemo(() => new Map(vehicles.map((v) => [v.id, v.plate_number])), [vehicles]);
  const totalBalance = cards.reduce((sum, c) => sum + c.last_balance, 0);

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
      setSuccessMsg("Transaksi pengisian BBM berhasil dicatat ke ops_trip_expenses.");
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal mencatat pengisian BBM.");
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            BBM, E-Toll & Fleet Cards
          </h1>
          <p className="text-sm text-muted-foreground">
            Ringkasan saldo kartu inventaris dan pencatatan pengisian BBM perjalanan.
          </p>
        </div>
        <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
          <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          Muat Ulang
        </Button>
      </div>

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <MetricStatCard label="Total Kartu Aktif" value={cards.filter((c) => c.is_active).length} icon={CreditCard} tone="booked" loading={loading} />
        <MetricStatCard label="Saldo Gabungan" value={formatCurrencyIDR(totalBalance)} icon={Fuel} tone="available" loading={loading} />
        <MetricStatCard label="Kartu BBM" value={cards.filter((c) => c.card_type === "FUEL_CARD").length} icon={Fuel} tone="primary" loading={loading} />
      </div>

      {successMsg && (
        <div className="flex items-center gap-2 rounded-md border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-sm text-status-available">
          <CheckCircle2 className="h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}
      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-12">
        <Card className="lg:col-span-7">
          <CardHeader><CardTitle>Daftar Kartu E-Toll & BBM</CardTitle></CardHeader>
          <CardContent className="p-0">
            <div className="divide-y divide-border">
              {cards.length === 0 ? (
                <p className="p-6 text-center text-sm text-muted-foreground">Belum ada kartu inventaris.</p>
              ) : (
                cards.map((c) => (
                  <div key={c.id} className="flex items-center justify-between px-5 py-3 text-sm">
                    <div>
                      <p className="font-mono font-semibold tabular-nums">{c.card_number}</p>
                      <p className="text-xs text-muted-foreground">
                        {c.card_type} · {c.provider || "-"} · Unit: {c.vehicle_id ? vehMap.get(c.vehicle_id) ?? "-" : "Umum"}
                      </p>
                    </div>
                    <span className="font-mono text-sm font-bold text-foreground tabular-nums">
                      {formatCurrencyIDR(c.last_balance)}
                    </span>
                  </div>
                ))
              )}
            </div>
          </CardContent>
        </Card>

        <Card className="lg:col-span-5">
          <CardHeader>
            <CardTitle>Catat Pengisian BBM</CardTitle>
            <CardDescription>Tercatat langsung pada booking terkait.</CardDescription>
          </CardHeader>
          <CardContent>
            <form onSubmit={handleSubmit} className="space-y-3">
              <div className="space-y-1">
                <Label>Booking</Label>
                <Select value={bookingId} onChange={(e) => setBookingId(e.target.value)} required>
                  {bookings.map((b) => (
                    <option key={b.id} value={b.id}>{b.booking_code} — {b.destination}</option>
                  ))}
                </Select>
              </div>
              <div className="space-y-1">
                <Label>Kartu (Opsional)</Label>
                <Select value={cardId} onChange={(e) => setCardId(e.target.value)}>
                  <option value="">-- Non-Kartu / Tunai --</option>
                  {cards.map((c) => (
                    <option key={c.id} value={c.id}>{c.card_type} · {c.card_number}</option>
                  ))}
                </Select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1"><Label>Volume (Liter)</Label><Input type="number" step="0.1" value={liters} onChange={(e) => setLiters(e.target.value)} className="tabular-nums" required /></div>
                <div className="space-y-1"><Label>Biaya (Rp)</Label><Input type="number" value={amount} onChange={(e) => setAmount(e.target.value)} className="tabular-nums" required /></div>
              </div>
              <div className="space-y-1">
                <Label>Dibebankan Ke</Label>
                <Select value={billedTo} onChange={(e) => setBilledTo(e.target.value as "COMPANY" | "PERSONAL")}>
                  <option value="COMPANY">COMPANY</option>
                  <option value="PERSONAL">PERSONAL</option>
                </Select>
              </div>
              <Button type="submit" variant="accent" className="w-full" disabled={saving || !bookingId}>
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
