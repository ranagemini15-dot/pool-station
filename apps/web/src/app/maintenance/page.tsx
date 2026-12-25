"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import {
  AlertCircle,
  CalendarClock,
  HeartPulse,
  Plus,
  ReceiptText,
  RefreshCw,
  ShieldCheck,
  Trash2,
  Wrench,
} from "lucide-react";
import {
  ApiClientError,
  createWorkOrder,
  createWorkOrderItem,
  deleteWorkOrderItem,
  getVehicles,
  getWorkOrderDetail,
  getWorkOrders,
  updateWorkOrderStatus,
  upsertCustomFieldValues,
} from "@/lib/api";
import type {
  CustomFieldDef,
  Vehicle,
  WorkOrder,
  WorkOrderDetail,
  WorkOrderItem,
} from "@/lib/types";
import { formatCurrencyIDR, formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import {
  DynamicFieldRenderer,
  validateDynamicFields,
} from "@/components/domain/DynamicFieldRenderer";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { VehicleMedicalHistoryDrawer } from "@/components/domain/VehicleMedicalHistoryDrawer";

function MaintenanceContent() {
  const { can } = useRole();
  const [tab, setTab] = React.useState<"wo" | "pm">("wo");
  const [search, setSearch] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState("");
  const [filtersOpen, setFiltersOpen] = React.useState(false);

  const [workOrders, setWorkOrders] = React.useState<WorkOrder[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [detail, setDetail] = React.useState<WorkOrderDetail | null>(null);
  const [medicalVehId, setMedicalVehId] = React.useState<string | null>(null);
  const [itemType, setItemType] =
    React.useState<WorkOrderItem["item_type"]>("LABOR");
  const [itemDesc, setItemDesc] = React.useState("");
  const [itemQty, setItemQty] = React.useState("1");
  const [itemCost, setItemCost] = React.useState("0");

  // Create WO state
  const [createOpen, setCreateOpen] = React.useState(false);
  const [vehId, setVehId] = React.useState("");
  const [orderType, setOrderType] = React.useState<
    "PREVENTIVE" | "CORRECTIVE" | "VENDOR_SERVICE"
  >("PREVENTIVE");
  const [workshop, setWorkshop] = React.useState("");
  const [summary, setSummary] = React.useState("");
  const [unsafe, setUnsafe] = React.useState(false);
  const [cfValues, setCfValues] = React.useState<Record<string, unknown>>({});
  const [cfDefs, setCfDefs] = React.useState<CustomFieldDef[]>([]);
  const [cfErrors, setCfErrors] = React.useState<Record<string, string>>({});
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [woRes, vehRes] = await Promise.all([
        getWorkOrders({ limit: 100 }),
        getVehicles({ limit: 100 }),
      ]);
      setWorkOrders(woRes.items);
      setVehicles(vehRes.items);
      if (vehRes.items.length > 0) {
        setVehId((prev) => prev || vehRes.items[0].id);
      }
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat Work Orders."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const vehMap = React.useMemo(
    () => new Map(vehicles.map((v) => [v.id, v])),
    [vehicles]
  );

  const filteredWorkOrders = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return workOrders.filter((w) => {
      if (statusFilter && w.status !== statusFilter) return false;
      if (!q) return true;
      const plate = vehMap.get(w.vehicle_id)?.plate_number.toLowerCase() ?? "";
      return (
        plate.includes(q) ||
        w.issue_summary.toLowerCase().includes(q) ||
        (w.workshop_name?.toLowerCase().includes(q) ?? false) ||
        w.order_type.toLowerCase().includes(q)
      );
    });
  }, [workOrders, search, statusFilter, vehMap]);

  const pmVehicles = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return vehicles.filter((v) => {
      const due =
        Boolean(v.next_service_km) &&
        v.current_odometer_km >= (v.next_service_km ?? 0) - 2000;
      if (!due) return false;
      if (!q) return true;
      return (
        v.plate_number.toLowerCase().includes(q) ||
        v.brand.toLowerCase().includes(q) ||
        v.model.toLowerCase().includes(q)
      );
    });
  }, [vehicles, search]);

  const openCount = workOrders.filter((w) =>
    ["OPEN", "IN_PROGRESS", "WAITING_PARTS"].includes(w.status)
  ).length;
  const totalCost = workOrders.reduce(
    (s, w) => s + w.parts_cost + w.labor_cost,
    0
  );

  const openDetail = async (id: string) => {
    try {
      const d = await getWorkOrderDetail(id);
      setDetail(d);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat detail Work Order."
      );
    }
  };

  const handleCreateWO = async (e: React.FormEvent) => {
    e.preventDefault();
    const errs = validateDynamicFields(cfDefs, cfValues);
    if (Object.keys(errs).length > 0) {
      setCfErrors(errs);
      return;
    }
    setCfErrors({});
    setSaving(true);
    try {
      const created = await createWorkOrder({
        vehicle_id: vehId,
        order_type: orderType,
        workshop_name: workshop.trim() || undefined,
        issue_summary: summary.trim(),
        is_unsafe_to_drive: unsafe,
      });
      if (cfDefs.length > 0 && Object.keys(cfValues).length > 0) {
        await upsertCustomFieldValues("WORK_ORDER", created.id, cfValues).catch(
          () => {}
        );
      }
      setCreateOpen(false);
      setSummary("");
      setWorkshop("");
      setUnsafe(false);
      setCfValues({});
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal membuat Work Order."
      );
    } finally {
      setSaving(false);
    }
  };

  const handleAddItem = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!detail || !itemDesc.trim()) return;
    setSaving(true);
    try {
      await createWorkOrderItem(detail.work_order.id, {
        item_type: itemType,
        description: itemDesc.trim(),
        qty: Number(itemQty) || 1,
        unit_cost: Number(itemCost) || 0,
        tax_amount: 0,
      });
      setItemDesc("");
      setItemQty("1");
      setItemCost("0");
      await openDetail(detail.work_order.id);
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal menambahkan item."
      );
    } finally {
      setSaving(false);
    }
  };

  const columns = React.useMemo<ColumnDef<WorkOrder, unknown>[]>(
    () => [
      {
        id: "vehicle",
        header: "Unit",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-bold text-primary tabular-nums">
            {vehMap.get(row.original.vehicle_id)?.plate_number ?? "-"}
          </span>
        ),
      },
      {
        accessorKey: "issue_summary",
        header: "Ringkasan & Bengkel",
        cell: ({ row }) => (
          <div>
            <p className="font-medium text-foreground">
              {row.original.issue_summary}
            </p>
            <p className="text-[11px] text-muted-foreground">
              {row.original.order_type} ·{" "}
              {row.original.workshop_name || "Bengkel belum diisi"}
            </p>
          </div>
        ),
      },
      {
        id: "cost",
        header: "Parts / Labor",
        cell: ({ row }) => (
          <div className="font-mono text-xs tabular-nums">
            <p className="font-semibold text-foreground">
              Part: {formatCurrencyIDR(row.original.parts_cost)}
            </p>
            <p className="text-muted-foreground">
              Jasa: {formatCurrencyIDR(row.original.labor_cost)}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "status",
        header: "Status",
        cell: ({ row }) => <StatusBadge status={row.original.status} />,
      },
    ],
    [vehMap]
  );

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Work Orders & PM"
        count={tab === "wo" ? filteredWorkOrders.length : pmVehicles.length}
        countLabel={tab === "wo" ? "tiket" : "unit"}
        subtitle="Rincian biaya Jasa (Labor), Suku Cadang (Parts), dan pemeriksaan garansi aktif."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari plat nomor, bengkel, atau ringkasan pekerjaan..."
        onFiltersClick={tab === "wo" ? () => setFiltersOpen((o) => !o) : undefined}
        activeFilterCount={statusFilter ? 1 : 0}
        extraActions={
          <Button
            variant="outline"
            className="h-10"
            onClick={loadData}
            disabled={loading}
          >
            <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
        }
        primaryAction={
          can("action:manage_wo")
            ? {
                label: "Buat Work Order",
                icon: <Plus className="h-4 w-4" />,
                onClick: () => setCreateOpen(true),
              }
            : undefined
        }
      >
        {tab === "wo" && filtersOpen && (
          <div className="max-w-xs space-y-1">
            <Label htmlFor="wo-filter-status">Filter Status Work Order</Label>
            <Select
              id="wo-filter-status"
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
            >
              <option value="">Semua Status</option>
              <option value="OPEN">OPEN</option>
              <option value="IN_PROGRESS">IN_PROGRESS</option>
              <option value="WAITING_PARTS">WAITING_PARTS</option>
              <option value="COMPLETED">COMPLETED</option>
              <option value="CANCELLED">CANCELLED</option>
            </Select>
          </div>
        )}
      </FilterToolbar>

      {/* MedServ Vital-Style KPI Strip */}
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <MetricStatCard
          label="Work Order Aktif"
          value={openCount}
          subtitle="OPEN / IN_PROGRESS / WAITING_PARTS"
          icon={Wrench}
          tone={openCount > 0 ? "maintenance" : "available"}
          loading={loading}
        />
        <MetricStatCard
          label="Akumulasi Biaya Servis"
          value={formatCurrencyIDR(totalCost)}
          subtitle="Total Parts + Labor"
          icon={ReceiptText}
          tone="primary"
          loading={loading}
        />
        <MetricStatCard
          label="PM Jatuh Tempo"
          value={pmVehicles.length}
          subtitle="Ambang <= 2.000 km sebelum servis"
          icon={CalendarClock}
          tone={pmVehicles.length > 0 ? "due-soon" : "available"}
          loading={loading}
        />
      </div>

      {/* Teal-Underlined Tabs */}
      <div className="flex items-center gap-2 overflow-x-auto border-b border-border">
        <button
          type="button"
          onClick={() => setTab("wo")}
          className={`relative inline-flex items-center gap-2 whitespace-nowrap px-3 py-3 text-sm transition-colors ${
            tab === "wo"
              ? "font-semibold text-foreground"
              : "font-medium text-muted-foreground hover:text-foreground"
          }`}
        >
          <span>Work Orders</span>
          <span
            className={`rounded-full px-1.5 py-0.5 text-[11px] font-semibold tabular-nums ${
              tab === "wo"
                ? "bg-accent text-primary"
                : "bg-secondary text-muted-foreground"
            }`}
          >
            {workOrders.length}
          </span>
          {tab === "wo" && (
            <span className="absolute inset-x-0 bottom-0 h-[2.5px] rounded-t bg-primary" />
          )}
        </button>

        <button
          type="button"
          onClick={() => setTab("pm")}
          className={`relative inline-flex items-center gap-2 whitespace-nowrap px-3 py-3 text-sm transition-colors ${
            tab === "pm"
              ? "font-semibold text-foreground"
              : "font-medium text-muted-foreground hover:text-foreground"
          }`}
        >
          <span>PM Jatuh Tempo</span>
          <span
            className={`rounded-full px-1.5 py-0.5 text-[11px] font-semibold tabular-nums ${
              tab === "pm"
                ? "bg-accent text-primary"
                : "bg-secondary text-muted-foreground"
            }`}
          >
            {pmVehicles.length}
          </span>
          {tab === "pm" && (
            <span className="absolute inset-x-0 bottom-0 h-[2.5px] rounded-t bg-primary" />
          )}
        </button>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {tab === "wo" ? (
        <DataTable
          columns={columns}
          data={filteredWorkOrders}
          loading={loading}
          emptyMessage="Belum ada Work Order terdaftar."
          onRowClick={(wo) => openDetail(wo.id)}
        />
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {pmVehicles.length === 0 ? (
            <Card className="col-span-full p-10 text-center text-sm text-muted-foreground">
              Seluruh unit masih berada di bawah ambang servis berkala berikutnya.
            </Card>
          ) : (
            pmVehicles.map((v) => (
              <Card
                key={v.id}
                className="flex items-center justify-between gap-3 p-4 transition-shadow hover:shadow-row-hover"
              >
                <div className="space-y-0.5">
                  <p className="font-mono text-sm font-bold text-primary tabular-nums">
                    {v.plate_number}
                  </p>
                  <p className="text-xs text-muted-foreground">
                    {v.brand} {v.model}
                  </p>
                  <p className="text-xs text-foreground tabular-nums">
                    Odo: {formatNumberID(v.current_odometer_km)} / Next:{" "}
                    {formatNumberID(v.next_service_km ?? 0)} km
                  </p>
                </div>
                <div className="flex flex-col items-end gap-2">
                  <StatusBadge status="DUE_SOON" label="Perlu Servis" />
                  <Button
                    size="sm"
                    variant="outline-teal"
                    onClick={() => setMedicalVehId(v.id)}
                  >
                    <HeartPulse className="h-3.5 w-3.5" />
                    Rekam Medis
                  </Button>
                </div>
              </Card>
            ))
          )}
        </div>
      )}

      {/* Detail Work Order & Line Items Drawer */}
      <DrawerModal
        open={Boolean(detail)}
        onClose={() => setDetail(null)}
        title={
          detail
            ? `Work Order · ${vehMap.get(detail.work_order.vehicle_id)?.plate_number ?? ""}`
            : ""
        }
        description={detail?.work_order.issue_summary}
        size="xl"
      >
        {detail && (
          <div className="space-y-5 text-sm">
            {/* Deep Teal Banner */}
            <div className="rounded-xl bg-primary p-4 text-primary-foreground">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <div className="space-y-1">
                  <p className="font-mono text-xs text-primary-foreground/80">
                    {detail.work_order.order_type} ·{" "}
                    {detail.work_order.workshop_name || "Bengkel belum diisi"}
                  </p>
                  <p className="font-heading text-lg font-bold">
                    {vehMap.get(detail.work_order.vehicle_id)?.plate_number ?? "-"}{" "}
                    — {detail.work_order.issue_summary}
                  </p>
                </div>
                <div className="flex items-center gap-2">
                  <span className="rounded-full bg-card px-1 py-0.5">
                    <StatusBadge status={detail.work_order.status} />
                  </span>
                  {can("action:manage_wo") && (
                    <Select
                      className="h-8 w-40 border-primary-foreground/40 bg-card text-xs text-foreground"
                      value={detail.work_order.status}
                      onChange={async (e) => {
                        await updateWorkOrderStatus(detail.work_order.id, {
                          status: e.target.value,
                        });
                        await openDetail(detail.work_order.id);
                        await loadData();
                      }}
                    >
                      <option value="OPEN">OPEN</option>
                      <option value="IN_PROGRESS">IN_PROGRESS</option>
                      <option value="WAITING_PARTS">WAITING_PARTS</option>
                      <option value="COMPLETED">COMPLETED</option>
                      <option value="CANCELLED">CANCELLED</option>
                    </Select>
                  )}
                </div>
              </div>
              <div className="mt-3 flex flex-wrap gap-5 border-t border-primary-foreground/20 pt-2.5 text-xs tabular-nums">
                <span>
                  Parts:{" "}
                  <strong>{formatCurrencyIDR(detail.work_order.parts_cost)}</strong>
                </span>
                <span>
                  Labor:{" "}
                  <strong>{formatCurrencyIDR(detail.work_order.labor_cost)}</strong>
                </span>
              </div>
            </div>

            {detail.active_warranties.length > 0 && (
              <div className="space-y-1 rounded-xl border border-status-available/40 bg-status-available-soft p-3.5 text-xs">
                <p className="inline-flex items-center gap-1.5 font-semibold text-status-available">
                  <ShieldCheck className="h-4 w-4" />
                  Masih Dalam Garansi — Klaim Dealer/Vendor
                </p>
                {detail.active_warranties.map((w) => (
                  <p key={w.id} className="text-foreground">
                    {w.coverage_type} · {w.component_category} ({w.provider_name})
                    s.d. {w.valid_until_date}
                  </p>
                ))}
              </div>
            )}

            <div className="overflow-hidden rounded-xl border border-border bg-card">
              <table className="w-full text-xs">
                <thead className="border-b border-border bg-muted text-muted-foreground">
                  <tr>
                    <th className="px-4 py-2.5 text-left font-medium">Tipe</th>
                    <th className="px-4 py-2.5 text-left font-medium">Deskripsi</th>
                    <th className="px-4 py-2.5 text-right font-medium">Qty</th>
                    <th className="px-4 py-2.5 text-right font-medium">Harga</th>
                    <th className="px-4 py-2.5 text-right font-medium">Subtotal</th>
                    <th className="px-4 py-2.5" />
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {detail.items.length === 0 ? (
                    <tr>
                      <td
                        colSpan={6}
                        className="px-4 py-6 text-center text-muted-foreground"
                      >
                        Belum ada line item jasa/sparepart.
                      </td>
                    </tr>
                  ) : (
                    detail.items.map((it) => (
                      <tr key={it.id} className="hover:bg-muted/50">
                        <td className="px-4 py-2.5 font-mono font-semibold text-primary">
                          {it.item_type}
                        </td>
                        <td className="px-4 py-2.5">{it.description}</td>
                        <td className="px-4 py-2.5 text-right tabular-nums">
                          {it.qty}
                        </td>
                        <td className="px-4 py-2.5 text-right font-mono tabular-nums">
                          {formatCurrencyIDR(it.unit_cost)}
                        </td>
                        <td className="px-4 py-2.5 text-right font-mono font-semibold tabular-nums">
                          {formatCurrencyIDR(it.subtotal)}
                        </td>
                        <td className="px-4 py-2.5 text-right">
                          {can("action:manage_wo") && (
                            <Button
                              variant="ghost"
                              size="icon"
                              className="h-7 w-7"
                              onClick={async () => {
                                await deleteWorkOrderItem(
                                  detail.work_order.id,
                                  it.id
                                );
                                await openDetail(detail.work_order.id);
                                await loadData();
                              }}
                            >
                              <Trash2 className="h-3.5 w-3.5 text-status-overdue" />
                            </Button>
                          )}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>

            {can("action:manage_wo") && (
              <form
                onSubmit={handleAddItem}
                className="grid grid-cols-1 gap-2 rounded-xl border border-border bg-muted p-3 sm:grid-cols-12"
              >
                <div className="sm:col-span-2">
                  <Select
                    value={itemType}
                    onChange={(e) =>
                      setItemType(e.target.value as WorkOrderItem["item_type"])
                    }
                    className="h-9 text-xs"
                  >
                    <option value="LABOR">LABOR</option>
                    <option value="PART">PART</option>
                    <option value="SUBLET">SUBLET</option>
                    <option value="FEE">FEE</option>
                    <option value="DISCOUNT">DISCOUNT</option>
                  </Select>
                </div>
                <div className="sm:col-span-4">
                  <Input
                    placeholder="Deskripsi item..."
                    value={itemDesc}
                    onChange={(e) => setItemDesc(e.target.value)}
                    className="h-9 text-xs"
                    required
                  />
                </div>
                <div className="sm:col-span-2">
                  <Input
                    type="number"
                    step="0.1"
                    placeholder="Qty"
                    value={itemQty}
                    onChange={(e) => setItemQty(e.target.value)}
                    className="h-9 text-xs tabular-nums"
                    required
                  />
                </div>
                <div className="sm:col-span-2">
                  <Input
                    type="number"
                    placeholder="Biaya"
                    value={itemCost}
                    onChange={(e) => setItemCost(e.target.value)}
                    className="h-9 text-xs tabular-nums"
                    required
                  />
                </div>
                <div className="sm:col-span-2">
                  <Button
                    type="submit"
                    size="sm"
                    variant="accent"
                    className="h-9 w-full text-xs"
                    disabled={saving}
                  >
                    Tambah
                  </Button>
                </div>
              </form>
            )}
          </div>
        )}
      </DrawerModal>

      {/* Create WO Drawer */}
      <DrawerModal
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Buat Work Order Baru"
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setCreateOpen(false)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="create-wo-form"
              type="submit"
              disabled={saving}
            >
              {saving ? "Menyimpan..." : "Simpan Work Order"}
            </Button>
          </>
        }
      >
        <form id="create-wo-form" onSubmit={handleCreateWO} className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="wo-veh">Kendaraan</Label>
              <Select
                id="wo-veh"
                value={vehId}
                onChange={(e) => setVehId(e.target.value)}
              >
                {vehicles.map((v) => (
                  <option key={v.id} value={v.id}>
                    {v.plate_number} — {v.model}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="wo-type">Tipe</Label>
              <Select
                id="wo-type"
                value={orderType}
                onChange={(e) =>
                  setOrderType(
                    e.target.value as
                      | "PREVENTIVE"
                      | "CORRECTIVE"
                      | "VENDOR_SERVICE"
                  )
                }
              >
                <option value="PREVENTIVE">PREVENTIVE</option>
                <option value="CORRECTIVE">CORRECTIVE</option>
                <option value="VENDOR_SERVICE">VENDOR_SERVICE</option>
              </Select>
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="wo-shop">Nama Bengkel</Label>
            <Input
              id="wo-shop"
              value={workshop}
              onChange={(e) => setWorkshop(e.target.value)}
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="wo-sum">Ringkasan Pekerjaan</Label>
            <Textarea
              id="wo-sum"
              value={summary}
              onChange={(e) => setSummary(e.target.value)}
              required
            />
          </div>
          <label className="inline-flex items-center gap-2 text-xs font-medium text-status-overdue cursor-pointer">
            <input
              type="checkbox"
              checked={unsafe}
              onChange={(e) => setUnsafe(e.target.checked)}
              className="h-4 w-4 accent-primary"
            />
            Unsafe to Drive (kunci unit otomatis ke MAINTENANCE)
          </label>
          <DynamicFieldRenderer
            entityType="WORK_ORDER"
            values={cfValues}
            onChange={setCfValues}
            onDefsLoaded={setCfDefs}
            errors={cfErrors}
          />
        </form>
      </DrawerModal>
      <VehicleMedicalHistoryDrawer
        vehicleId={medicalVehId}
        onClose={() => setMedicalVehId(null)}
        onUpdated={loadData}
        canManage={can("action:manage_wo")}
      />
    </div>
  );
}

export default function MaintenancePage() {
  return (
    <RouteGuard permission="view:maintenance">
      <MaintenanceContent />
    </RouteGuard>
  );
}
