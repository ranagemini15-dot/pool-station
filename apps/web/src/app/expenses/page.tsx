"use client";

import * as React from "react";
import { AlertCircle, CheckCircle2, ReceiptText, RefreshCw, Wrench } from "lucide-react";
import {
  ApiClientError,
  createBookingExpense,
  getBookings,
  getVehicles,
  getWorkOrders,
} from "@/lib/api";
import type { Booking, Vehicle, WorkOrder } from "@/lib/types";
import { formatCurrencyIDR } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { RouteGuard } from "@/components/domain/RoleContext";

function ExpensesContent() {
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [workOrders, setWorkOrders] = React.useState<WorkOrder[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  const [bookingId, setBookingId] = React.useState("");
  const [expType, setExpType] = React.useState<"ETOLL" | "PARKING" | "WASH" | "FINE" | "OTHER">("ETOLL");
  const [amount, setAmount] = React.useState("50000");
  const [billedTo, setBilledTo] = React.useState<"COMPANY" | "PERSONAL">("COMPANY");
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    try {
      const [vRes, woRes, bRes] = await Promise.all([
        getVehicles({ limit: 100 }),
        getWorkOrders({ limit: 100 }),
        getBookings({ limit: 100 }),
      ]);
      setVehicles(vRes.items);
      setWorkOrders(woRes.items);
      setBookings(bRes.items);
      if (bRes.items.length > 0 && !bookingId) setBookingId(bRes.items[0].id);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat rekap biaya & TCO.");
    } finally {
      setLoading(false);
    }
  }, [bookingId]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const ownedDep = vehicles
    .filter((v) => v.ownership_type === "OWNED")
    .reduce((s, v) => s + v.monthly_depreciation, 0);
  const rentedCost = vehicles
    .filter((v) => v.ownership_type === "RENTED")
    .reduce((s, v) => s + v.monthly_rental_cost, 0);
  const maintCost = workOrders.reduce((s, w) => s + w.parts_cost + w.labor_cost, 0);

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
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal menyimpan biaya.");
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Biaya Operasional & True TCO
          </h1>
          <p className="text-sm text-muted-foreground">
            Perbandingan biaya penyusutan unit OWNED, biaya sewa bulanan RENTED, dan perawatan bengkel.
          </p>
        </div>
        <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
          <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          Muat Ulang
        </Button>
      </div>

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <MetricStatCard label="Penyusutan OWNED / bln" value={formatCurrencyIDR(ownedDep)} icon={ReceiptText} tone="available" loading={loading} />
        <MetricStatCard label="Sewa RENTED / bln" value={formatCurrencyIDR(rentedCost)} icon={ReceiptText} tone="booked" loading={loading} />
        <MetricStatCard label="Akumulasi Work Order" value={formatCurrencyIDR(maintCost)} icon={Wrench} tone="maintenance" loading={loading} />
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

      <Card className="max-w-xl">
        <CardHeader>
          <CardTitle>Catat Biaya Perjalanan</CardTitle>
          <CardDescription>E-Toll, parkir, cuci kendaraan, atau biaya operasional lain.</CardDescription>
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
            <div className="grid grid-cols-3 gap-3">
              <div className="space-y-1">
                <Label>Jenis Biaya</Label>
                <Select value={expType} onChange={(e) => setExpType(e.target.value as "ETOLL" | "PARKING" | "WASH" | "FINE" | "OTHER")}>
                  <option value="ETOLL">ETOLL</option>
                  <option value="PARKING">PARKING</option>
                  <option value="WASH">WASH</option>
                  <option value="FINE">FINE</option>
                  <option value="OTHER">OTHER</option>
                </Select>
              </div>
              <div className="space-y-1">
                <Label>Nominal (Rp)</Label>
                <Input type="number" value={amount} onChange={(e) => setAmount(e.target.value)} className="tabular-nums" required />
              </div>
              <div className="space-y-1">
                <Label>Beban</Label>
                <Select value={billedTo} onChange={(e) => setBilledTo(e.target.value as "COMPANY" | "PERSONAL")}>
                  <option value="COMPANY">COMPANY</option>
                  <option value="PERSONAL">PERSONAL</option>
                </Select>
              </div>
            </div>
            <Button type="submit" variant="accent" disabled={saving || !bookingId}>
              {saving ? "Menyimpan..." : "Simpan Biaya"}
            </Button>
          </form>
        </CardContent>
      </Card>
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
