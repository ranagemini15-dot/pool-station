"use client";

import * as React from "react";
import {
  AlertCircle,
  AlertTriangle,
  Boxes,
  Info,
  PackagePlus,
  Plus,
  RefreshCw,
  Send,
  ShoppingCart,
} from "lucide-react";
import { getRentalVendors } from "@/lib/api";
import {
  adjustPartStock,
  createPart,
  createPurchaseOrder,
  enqueuePOToERP,
  getParts,
  getPurchaseOrders,
  type PartItem,
  type PurchaseOrder,
} from "@/lib/fleetio-api";
import type { RentalVendor } from "@/lib/types";
import { formatCurrencyIDR, formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { cn } from "@/lib/utils";

type TabKey = "parts" | "po";

function PartsContent() {
  const { can } = useRole();
  const canManage = can("action:manage_wo");

  const [tab, setTab] = React.useState<TabKey>("parts");
  const [search, setSearch] = React.useState("");
  const [parts, setParts] = React.useState<PartItem[]>([]);
  const [orders, setOrders] = React.useState<PurchaseOrder[]>([]);
  const [vendors, setVendors] = React.useState<RentalVendor[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [saving, setSaving] = React.useState(false);

  // Add part drawer
  const [partDrawer, setPartDrawer] = React.useState(false);
  const [pSku, setPSku] = React.useState("");
  const [pName, setPName] = React.useState("");
  const [pCat, setPCat] = React.useState("FILTERS");
  const [pQty, setPQty] = React.useState("10");
  const [pMin, setPMin] = React.useState("3");
  const [pCost, setPCost] = React.useState("100000");

  // Adjust stock drawer
  const [adjustTarget, setAdjustTarget] = React.useState<PartItem | null>(null);
  const [deltaQty, setDeltaQty] = React.useState("1");
  const [adjustReason, setAdjustReason] = React.useState("Stok masuk bengkel");

  // PO drawer
  const [poDrawer, setPoDrawer] = React.useState(false);
  const [poVendorId, setPoVendorId] = React.useState("");
  const [poSubtotal, setPoSubtotal] = React.useState("1000000");
  const [poTax, setPoTax] = React.useState("110000");
  const [poNotes, setPoNotes] = React.useState("");
  const [poEnqueue, setPoEnqueue] = React.useState(true);

  const loadAll = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [pList, poList, vList] = await Promise.all([
        getParts().catch(() => []),
        getPurchaseOrders().catch(() => []),
        getRentalVendors().catch(() => []),
      ]);
      setParts(pList);
      setOrders(poList);
      setVendors(vList);
      if (vList.length > 0) setPoVendorId((prev) => prev || vList[0].id);
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal memuat stok suku cadang.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadAll();
  }, [loadAll]);

  const handleSavePart = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!pSku.trim() || !pName.trim()) return;
    setSaving(true);
    try {
      await createPart({
        sku: pSku.trim(),
        name: pName.trim(),
        category: pCat,
        stock_qty: Number(pQty) || 0,
        min_stock_qty: Number(pMin) || 0,
        avg_unit_cost: Number(pCost) || 0,
      });
      setPartDrawer(false);
      setPSku("");
      setPName("");
      await loadAll();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal menambah SKU suku cadang.");
    } finally {
      setSaving(false);
    }
  };

  const handleAdjust = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!adjustTarget) return;
    setSaving(true);
    try {
      await adjustPartStock(adjustTarget.id, {
        delta_qty: Number(deltaQty) || 0,
        reason: adjustReason.trim() || "Penyesuaian stok",
      });
      setAdjustTarget(null);
      await loadAll();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal menyesuaikan stok.");
    } finally {
      setSaving(false);
    }
  };

  const handleSavePO = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!poVendorId) return;
    setSaving(true);
    try {
      await createPurchaseOrder({
        vendor_id: poVendorId,
        subtotal_amount: Number(poSubtotal) || 0,
        tax_amount: Number(poTax) || 0,
        notes: poNotes.trim() || undefined,
        enqueue_erp_pr: poEnqueue,
      });
      setPoDrawer(false);
      setPoNotes("");
      await loadAll();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal membuat permintaan pengadaan.");
    } finally {
      setSaving(false);
    }
  };

  const handleEnqueueERP = async (poId: string) => {
    setErrorMsg(null);
    try {
      await enqueuePOToERP(poId);
      await loadAll();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal mengantrekan PR_CREATE ke ERP Outbox.");
    }
  };

  const lowStockCount = parts.filter((p) => p.is_low_stock).length;
  const inventoryValue = parts.reduce((sum, p) => sum + p.stock_qty * p.avg_unit_cost, 0);
  const q = search.trim().toLowerCase();

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Suku Cadang & PO"
        count={parts.length}
        countLabel="SKU"
        subtitle="Stok operasional pool serta pengiriman perintah PR_CREATE ke ERP SYSPRO via Outbox."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari SKU, nama suku cadang, nomor PO..."
        extraActions={
          <div className="flex items-center gap-2">
            <Button variant="outline-teal" size="sm" onClick={loadAll} disabled={loading}>
              <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
            {canManage && tab === "parts" && (
              <Button variant="accent" size="sm" onClick={() => setPartDrawer(true)}>
                <Plus className="h-3.5 w-3.5" />
                Tambah SKU
              </Button>
            )}
            {canManage && tab === "po" && (
              <Button variant="accent" size="sm" onClick={() => setPoDrawer(true)}>
                <PackagePlus className="h-3.5 w-3.5" />
                Buat PR Operasional
              </Button>
            )}
          </div>
        }
      />

      <div className="flex items-start gap-2.5 rounded-xl border border-primary/25 bg-accent/60 px-4 py-3 text-xs text-foreground">
        <Info className="mt-0.5 h-4 w-4 shrink-0 text-primary" />
        <span>
          <strong>Batas ERP SYSPRO:</strong> Pool Station mengelola stok suku cadang operasional dan menerbitkan perintah{" "}
          <span className="font-mono font-semibold text-primary">PR_CREATE</span> ke{" "}
          <span className="font-mono">sys_erp_outbox</span>. Siklus formal{" "}
          <strong>PR → PO → Receipt → AP</strong> & akuntansi GL tetap berlangsung di ERP SYSPRO.
        </span>
      </div>

      {errorMsg && (
        <div className="flex items-center gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-xs text-status-overdue">
          <AlertCircle className="h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <MetricStatCard label="Total SKU Aktif" value={parts.length} icon={Boxes} tone="booked" />
        <MetricStatCard label="Stok Menipis (Low Stock)" value={lowStockCount} icon={AlertTriangle} tone={lowStockCount > 0 ? "overdue" : "available"} />
        <MetricStatCard label="Nilai Stok Operasional" value={formatCurrencyIDR(inventoryValue)} icon={ShoppingCart} tone="available" />
      </div>

      <div className="flex flex-wrap gap-2 border-b border-border pb-2">
        {[
          { key: "parts" as TabKey, label: `Stok Suku Cadang (${parts.length})` },
          { key: "po" as TabKey, label: `Purchase Requests & ERP (${orders.length})` },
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

      {tab === "parts" ? (
        <Card>
          <CardContent className="overflow-x-auto pt-4">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-border bg-muted/60 text-muted-foreground">
                <tr>
                  <th className="px-3 py-2 font-semibold">SKU & Nama</th>
                  <th className="px-3 py-2 font-semibold">Kategori</th>
                  <th className="px-3 py-2 font-semibold text-right">Stok / Min</th>
                  <th className="px-3 py-2 font-semibold text-right">Harga Rata-rata</th>
                  <th className="px-3 py-2 font-semibold">Status</th>
                  <th className="px-3 py-2 font-semibold text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {parts
                  .filter((p) => !q || `${p.sku} ${p.name} ${p.category}`.toLowerCase().includes(q))
                  .map((p) => (
                    <tr key={p.id} className="hover:bg-accent/30">
                      <td className="px-3 py-2.5">
                        <p className="font-mono font-bold text-foreground">{p.sku}</p>
                        <p className="text-[11px] text-muted-foreground">{p.name}</p>
                      </td>
                      <td className="px-3 py-2.5 text-muted-foreground">{p.category}</td>
                      <td className="px-3 py-2.5 text-right font-mono tabular-nums">
                        {formatNumberID(p.stock_qty)} / {formatNumberID(p.min_stock_qty)} {p.unit_of_measure}
                      </td>
                      <td className="px-3 py-2.5 text-right font-mono tabular-nums">{formatCurrencyIDR(p.avg_unit_cost)}</td>
                      <td className="px-3 py-2.5">
                        <StatusBadge status={p.is_low_stock ? "OVERDUE" : "AVAILABLE"} label={p.is_low_stock ? "Low Stock" : "Aman"} />
                      </td>
                      <td className="px-3 py-2.5 text-right">
                        {canManage && (
                          <Button variant="outline" size="sm" onClick={() => { setAdjustTarget(p); setDeltaQty("1"); }}>
                            Sesuaikan
                          </Button>
                        )}
                      </td>
                    </tr>
                  ))}
                {parts.length === 0 && (
                  <tr><td colSpan={6} className="py-8 text-center text-muted-foreground">Belum ada SKU suku cadang.</td></tr>
                )}
              </tbody>
            </table>
          </CardContent>
        </Card>
      ) : (
        <Card>
          <CardContent className="overflow-x-auto pt-4">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-border bg-muted/60 text-muted-foreground">
                <tr>
                  <th className="px-3 py-2 font-semibold">Nomor</th>
                  <th className="px-3 py-2 font-semibold">Vendor</th>
                  <th className="px-3 py-2 font-semibold text-right">Total</th>
                  <th className="px-3 py-2 font-semibold">Sync ERP</th>
                  <th className="px-3 py-2 font-semibold text-right">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {orders
                  .filter((o) => !q || `${o.po_number} ${o.vendor_name}`.toLowerCase().includes(q))
                  .map((o) => (
                    <tr key={o.id} className="hover:bg-accent/30">
                      <td className="px-3 py-2.5 font-mono font-bold tabular-nums">{o.po_number}</td>
                      <td className="px-3 py-2.5 text-foreground">{o.vendor_name || o.vendor_id.slice(0, 8)}</td>
                      <td className="px-3 py-2.5 text-right font-mono tabular-nums">{formatCurrencyIDR(o.total_amount)}</td>
                      <td className="px-3 py-2.5">
                        <StatusBadge
                          status={o.erp_sync_status === "SYNCED" ? "CONNECTED" : o.erp_sync_status === "FAILED" ? "FAILED" : o.erp_sync_status === "PENDING" ? "DUE_SOON" : "DRAFT"}
                          label={o.erp_sync_status}
                        />
                      </td>
                      <td className="px-3 py-2.5 text-right">
                        {canManage && o.erp_sync_status !== "SYNCED" && (
                          <Button variant="outline-teal" size="sm" onClick={() => handleEnqueueERP(o.id)}>
                            <Send className="h-3.5 w-3.5" />
                            Kirim PR_CREATE
                          </Button>
                        )}
                      </td>
                    </tr>
                  ))}
                {orders.length === 0 && (
                  <tr><td colSpan={5} className="py-8 text-center text-muted-foreground">Belum ada permintaan pengadaan.</td></tr>
                )}
              </tbody>
            </table>
          </CardContent>
        </Card>
      )}

      <DrawerModal
        open={partDrawer}
        onClose={() => setPartDrawer(false)}
        title="Tambah SKU Suku Cadang"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setPartDrawer(false)}>Batal</Button>
            <Button variant="accent" form="part-form" type="submit" disabled={saving}>Simpan</Button>
          </>
        }
      >
        <form id="part-form" onSubmit={handleSavePart} className="space-y-3">
          <div className="space-y-1"><Label>SKU</Label><Input value={pSku} onChange={(e) => setPSku(e.target.value)} required placeholder="FLT-OLI-01" /></div>
          <div className="space-y-1"><Label>Nama</Label><Input value={pName} onChange={(e) => setPName(e.target.value)} required placeholder="Filter Oli Toyota" /></div>
          <div className="space-y-1"><Label>Kategori</Label><Input value={pCat} onChange={(e) => setPCat(e.target.value)} required /></div>
          <div className="grid grid-cols-3 gap-2">
            <div className="space-y-1"><Label>Stok Awal</Label><Input type="number" value={pQty} onChange={(e) => setPQty(e.target.value)} /></div>
            <div className="space-y-1"><Label>Min Stok</Label><Input type="number" value={pMin} onChange={(e) => setPMin(e.target.value)} /></div>
            <div className="space-y-1"><Label>Harga (Rp)</Label><Input type="number" value={pCost} onChange={(e) => setPCost(e.target.value)} /></div>
          </div>
        </form>
      </DrawerModal>

      <DrawerModal
        open={Boolean(adjustTarget)}
        onClose={() => setAdjustTarget(null)}
        title={adjustTarget ? `Sesuaikan Stok · ${adjustTarget.sku}` : "Sesuaikan Stok"}
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setAdjustTarget(null)}>Batal</Button>
            <Button variant="accent" form="adj-form" type="submit" disabled={saving}>Terapkan</Button>
          </>
        }
      >
        <form id="adj-form" onSubmit={handleAdjust} className="space-y-3">
          <p className="text-xs text-muted-foreground">Gunakan angka positif untuk stok masuk, negatif untuk pemakaian bengkel.</p>
          <div className="space-y-1"><Label>Delta Qty</Label><Input type="number" value={deltaQty} onChange={(e) => setDeltaQty(e.target.value)} required /></div>
          <div className="space-y-1"><Label>Alasan</Label><Input value={adjustReason} onChange={(e) => setAdjustReason(e.target.value)} required /></div>
        </form>
      </DrawerModal>

      <DrawerModal
        open={poDrawer}
        onClose={() => setPoDrawer(false)}
        title="Buat Purchase Request Operasional"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setPoDrawer(false)}>Batal</Button>
            <Button variant="accent" form="po-form" type="submit" disabled={saving}>Simpan PR</Button>
          </>
        }
      >
        <form id="po-form" onSubmit={handleSavePO} className="space-y-3">
          <div className="space-y-1">
            <Label>Vendor</Label>
            <Select value={poVendorId} onChange={(e) => setPoVendorId(e.target.value)}>
              {vendors.map((v) => <option key={v.id} value={v.id}>{v.name}</option>)}
            </Select>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1"><Label>Subtotal (Rp)</Label><Input type="number" value={poSubtotal} onChange={(e) => setPoSubtotal(e.target.value)} /></div>
            <div className="space-y-1"><Label>Pajak (Rp)</Label><Input type="number" value={poTax} onChange={(e) => setPoTax(e.target.value)} /></div>
          </div>
          <div className="space-y-1"><Label>Catatan</Label><Input value={poNotes} onChange={(e) => setPoNotes(e.target.value)} /></div>
          <label className="inline-flex items-center gap-2 text-xs font-medium text-foreground">
            <input type="checkbox" checked={poEnqueue} onChange={(e) => setPoEnqueue(e.target.checked)} className="h-4 w-4 accent-primary" />
            Langsung antrekan perintah PR_CREATE ke ERP Outbox
          </label>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function PartsPage() {
  return (
    <RouteGuard permission="view:maintenance">
      <PartsContent />
    </RouteGuard>
  );
}
