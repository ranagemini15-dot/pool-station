"use client";

import * as React from "react";
import {
  AlertCircle,
  CarFront,
  CheckCircle2,
  Eye,
  ReceiptText,
  RefreshCw,
  Upload,
  Wrench,
  XCircle,
} from "lucide-react";
import {
  ApiClientError,
  createBookingExpense,
  createDriverExpense,
  getBookings,
  getDriverAssignments,
  getDriverExpenses,
  getReferences,
  getVehicles,
  getWorkOrders,
  resolveMediaUrl,
  updateDriverExpense,
  uploadMediaFile,
} from "@/lib/api";
import { getFleetTCO, type FleetTCOSummary } from "@/lib/fleetio-api";
import type {
  Booking,
  DriverAssignment,
  DriverExpenseCategory,
  DriverExpenseListResponse,
  DriverExpenseReport,
  DriverExpenseStatus,
  MediaUploadResult,
  ReferenceItem,
  Vehicle,
  WorkOrder,
} from "@/lib/types";
import { formatCurrencyIDR, formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard } from "@/components/domain/RoleContext";

const EXPENSE_CATEGORY_OPTIONS: Array<{
  value: DriverExpenseCategory;
  label: string;
}> = [
  { value: "FUEL", label: "Bensin / BBM" },
  { value: "ETOLL", label: "Tol / E-Toll" },
  { value: "TIRE_REPAIR", label: "Tambal Ban" },
  { value: "PARKING", label: "Parkir" },
  { value: "WASH", label: "Cuci Unit" },
  { value: "MEAL", label: "Uang Makan" },
  { value: "FINE", label: "Tilang" },
  { value: "OTHER", label: "Lainnya" },
];

const CATEGORY_LABEL_MAP = new Map(
  EXPENSE_CATEGORY_OPTIONS.map((o) => [o.value, o.label])
);

function mapCoreExpenseType(
  cat: DriverExpenseCategory
): "FUEL" | "ETOLL" | "PARKING" | "WASH" | "FINE" | "OTHER" {
  if (cat === "FUEL" || cat === "ETOLL" || cat === "PARKING" || cat === "WASH" || cat === "FINE") {
    return cat;
  }
  return "OTHER";
}

function ExpensesContent() {
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [workOrders, setWorkOrders] = React.useState<WorkOrder[]>([]);
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [assignments, setAssignments] = React.useState<DriverAssignment[]>([]);
  const [expenseFeed, setExpenseFeed] =
    React.useState<DriverExpenseListResponse | null>(null);
  const [tco, setTco] = React.useState<FleetTCOSummary | null>(null);
  const [search, setSearch] = React.useState("");
  const [receiptSearch, setReceiptSearch] = React.useState("");
  const [receiptCategoryFilter, setReceiptCategoryFilter] = React.useState("");
  const [receiptStatusFilter, setReceiptStatusFilter] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  const [taskKind, setTaskKind] = React.useState<
    "POOL_BOOKING" | "DRIVER_ASSIGNMENT"
  >("POOL_BOOKING");
  const [bookingId, setBookingId] = React.useState("");
  const [assignmentId, setAssignmentId] = React.useState("");
  const [expType, setExpType] = React.useState<DriverExpenseCategory>("FUEL");
  const [amount, setAmount] = React.useState("150000");
  const [liters, setLiters] = React.useState("");
  const [fuelRefs, setFuelRefs] = React.useState<ReferenceItem[]>([]);
  const [fuelTypeCode, setFuelTypeCode] = React.useState("");
  const [isFullTank, setIsFullTank] = React.useState(false);
  const [litersManual, setLitersManual] = React.useState(false);
  const [merchantName, setMerchantName] = React.useState("");
  const [description, setDescription] = React.useState("");
  const [billedTo, setBilledTo] = React.useState<"COMPANY" | "PERSONAL">(
    "COMPANY"
  );
  const [uploadedReceipt, setUploadedReceipt] =
    React.useState<MediaUploadResult | null>(null);
  const [uploadingReceipt, setUploadingReceipt] = React.useState(false);
  const [saving, setSaving] = React.useState(false);
  const [reviewingId, setReviewingId] = React.useState<string | null>(null);
  const [previewItem, setPreviewItem] =
    React.useState<DriverExpenseReport | null>(null);
  const fileInputRef = React.useRef<HTMLInputElement | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vRes, woRes, bRes, aRes, eRes, tcoRes] = await Promise.all([
        getVehicles({ limit: 100 }),
        getWorkOrders({ limit: 100 }),
        getBookings({ limit: 100 }),
        getDriverAssignments({ limit: 100 }).catch(() => ({
          items: [] as DriverAssignment[],
        })),
        getDriverExpenses({ scope: "all" }).catch(() => null),
        getFleetTCO(12).catch(() => null),
      ]);
      setVehicles(vRes.items);
      setWorkOrders(woRes.items);
      setBookings(bRes.items);
      setAssignments(aRes.items);
      setExpenseFeed(eRes);
      setTco(tcoRes);
      getReferences({ category: "FUEL_TYPE", is_active: true })
        .then((refs) => {
          setFuelRefs(refs);
          if (refs.length > 0) setFuelTypeCode((prev) => prev || refs[0].code);
        })
        .catch(() => setFuelRefs([]));
      if (bRes.items.length > 0) {
        setBookingId((prev) => prev || bRes.items[0].id);
      }
      if (aRes.items.length > 0) {
        setAssignmentId((prev) => prev || aRes.items[0].id);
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
    void loadData();
  }, [loadData]);

  const selectedBooking = React.useMemo(
    () => bookings.find((b) => b.id === bookingId) ?? null,
    [bookings, bookingId]
  );

  const selectedAssignment = React.useMemo(
    () => assignments.find((a) => a.id === assignmentId) ?? null,
    [assignments, assignmentId]
  );

  const selectedTripCode =
    taskKind === "POOL_BOOKING"
      ? selectedBooking?.booking_code ?? ""
      : selectedAssignment?.assignment_code ?? "";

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

  const filteredReceipts = React.useMemo(() => {
    const items = expenseFeed?.items ?? [];
    const q = receiptSearch.trim().toLowerCase();
    return items.filter((it) => {
      if (receiptCategoryFilter && it.expense_category !== receiptCategoryFilter) {
        return false;
      }
      if (receiptStatusFilter && it.status !== receiptStatusFilter) {
        return false;
      }
      if (!q) return true;
      return (
        it.task_code.toLowerCase().includes(q) ||
        it.task_label.toLowerCase().includes(q) ||
        (it.merchant_name?.toLowerCase().includes(q) ?? false) ||
        (it.reporter_name?.toLowerCase().includes(q) ?? false) ||
        (it.driver_name?.toLowerCase().includes(q) ?? false) ||
        (it.description?.toLowerCase().includes(q) ?? false)
      );
    });
  }, [expenseFeed, receiptSearch, receiptCategoryFilter, receiptStatusFilter]);

  const selectedFuelPrice = React.useMemo(() => {
    const ref = fuelRefs.find((r) => r.code === fuelTypeCode);
    const p = Number(ref?.metadata?.price_per_liter);
    return Number.isFinite(p) && p > 0 ? p : 0;
  }, [fuelRefs, fuelTypeCode]);

  React.useEffect(() => {
    if (expType !== "FUEL" || litersManual) return;
    const amt = Number(amount);
    if (amt > 0 && selectedFuelPrice > 0) {
      setLiters((amt / selectedFuelPrice).toFixed(2));
    }
  }, [expType, amount, selectedFuelPrice, litersManual]);

  const handleReceiptUpload = async (file: File | null) => {
    if (!file) return;
    if (!selectedTripCode) {
      setErrorMsg("Pilih perjalanan terlebih dahulu sebelum mengunggah foto bon.");
      return;
    }
    setUploadingReceipt(true);
    setErrorMsg(null);
    try {
      const res = await uploadMediaFile(file, "receipts", {
        booking_id: taskKind === "POOL_BOOKING" ? bookingId : undefined,
        driver_assignment_id:
          taskKind === "DRIVER_ASSIGNMENT" ? assignmentId : undefined,
        trip_code: selectedTripCode,
        expense_category: expType,
      });
      setUploadedReceipt(res);
      setSuccessMsg(
        `Foto bon diunggah ke ${res.storage_provider} (${res.object_key}).`
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal mengunggah foto bon ke object storage."
      );
    } finally {
      setUploadingReceipt(false);
      if (fileInputRef.current) fileInputRef.current.value = "";
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (taskKind === "POOL_BOOKING" && !bookingId) return;
    if (taskKind === "DRIVER_ASSIGNMENT" && !assignmentId) return;
    const numericAmount = Number(amount) || 0;
    if (numericAmount <= 0) {
      setErrorMsg("Nominal biaya wajib lebih besar dari 0.");
      return;
    }
    const numericLiters =
      expType === "FUEL" && Number(liters) > 0 ? Number(liters) : undefined;

    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      if (uploadedReceipt) {
        await createDriverExpense({
          task_kind: taskKind,
          booking_id: taskKind === "POOL_BOOKING" ? bookingId : undefined,
          driver_assignment_id:
            taskKind === "DRIVER_ASSIGNMENT" ? assignmentId : undefined,
          expense_category: expType,
          amount: numericAmount,
          liters: numericLiters,
          fuel_type_code: expType === "FUEL" && fuelTypeCode ? fuelTypeCode : undefined,
          unit_price_per_liter:
            expType === "FUEL" && selectedFuelPrice > 0 ? selectedFuelPrice : undefined,
          is_full_tank: expType === "FUEL" ? isFullTank : false,
          merchant_name: merchantName.trim() || undefined,
          description: description.trim() || undefined,
          receipt_image_url: uploadedReceipt.receipt_image_url,
          billed_to: billedTo,
        });
        setSuccessMsg(
          `Biaya ${CATEGORY_LABEL_MAP.get(expType) ?? expType} + foto bon terikat pada ${selectedTripCode} berhasil disimpan.`
        );
      } else if (taskKind === "POOL_BOOKING") {
        await createBookingExpense(bookingId, {
          expense_type: mapCoreExpenseType(expType),
          amount: numericAmount,
          liters: numericLiters,
          fuel_type_code: expType === "FUEL" && fuelTypeCode ? fuelTypeCode : undefined,
          unit_price_per_liter:
            expType === "FUEL" && selectedFuelPrice > 0 ? selectedFuelPrice : undefined,
          is_full_tank: expType === "FUEL" ? isFullTank : false,
          billed_to: billedTo,
        });
        setSuccessMsg(
          `Biaya ${CATEGORY_LABEL_MAP.get(expType) ?? expType} berhasil dicatat (tanpa lampiran foto bon).`
        );
      } else {
        setErrorMsg(
          "Untuk penugasan Supir Direksi (Non-Pool), unggah foto bon terlebih dahulu agar tersimpan sebagai bukti perjalanan."
        );
        setSaving(false);
        return;
      }

      setUploadedReceipt(null);
      setMerchantName("");
      setDescription("");
      setLiters("");
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError ? err.message : "Gagal menyimpan biaya."
      );
    } finally {
      setSaving(false);
    }
  };

  const handleReviewStatus = async (
    item: DriverExpenseReport,
    nextStatus: DriverExpenseStatus
  ) => {
    setReviewingId(item.id);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      await updateDriverExpense(item.id, { status: nextStatus });
      setSuccessMsg(
        `Status bukti biaya ${item.task_code} (${formatCurrencyIDR(
          item.amount
        )}) diperbarui menjadi ${
          nextStatus === "VERIFIED" ? "Terverifikasi" : "Ditolak"
        }.`
      );
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memperbarui status verifikasi nota."
      );
    } finally {
      setReviewingId(null);
    }
  };

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Biaya, Bukti Nota & True TCO"
        count={unitRows.length}
        countLabel="unit"
        subtitle="Pencatatan bon BBM, tol, dan biaya perjalanan (supir & admin) yang terikat pada kode perjalanan di Object Storage."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari plat nomor, merk, model, atau kepemilikan..."
        extraActions={
          <Button
            variant="outline-teal"
            className="h-10"
            onClick={() => void loadData()}
            disabled={loading}
          >
            <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
        }
      />

      {/* KPI Strip */}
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
                <p className="font-mono text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(tco.fleet_total_tco)}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-muted-foreground">Total KM Terlacak</p>
                <p className="font-mono text-sm font-bold text-foreground tabular-nums">
                  {tco.total_tracked_km.toLocaleString("id-ID")} km
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-muted-foreground">Total BBM + Ban</p>
                <p className="font-mono text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(tco.total_fuel_cost + tco.total_tire_cost)}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="text-muted-foreground">Efisiensi Rata-rata</p>
                <p className="font-mono text-sm font-bold text-primary tabular-nums">
                  {tco.fleet_avg_km_per_liter.toFixed(1)} km/L
                </p>
              </div>
            </div>
          </CardContent>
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

      {/* Split 7:5 — Rekap Biaya Per Unit + Form Catat Biaya & Upload Bon */}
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
              Catat Biaya &amp; Upload Bon Perjalanan
            </h2>
            <p className="mt-0.5 text-xs text-primary-foreground/85">
              Bon bensin, tol, parkir, atau beban lain otomatis terikat ke folder kode perjalanan di Object Storage.
            </p>
          </div>
          <CardContent className="p-5">
            <form onSubmit={handleSubmit} className="space-y-3.5">
              <div className="grid grid-cols-2 gap-1 rounded-lg border border-border bg-muted p-1">
                <button
                  type="button"
                  onClick={() => {
                    setTaskKind("POOL_BOOKING");
                    setUploadedReceipt(null);
                  }}
                  className={`rounded-md px-2.5 py-1.5 text-xs font-semibold transition-colors ${
                    taskKind === "POOL_BOOKING"
                      ? "bg-card text-primary shadow-sm"
                      : "text-muted-foreground hover:text-foreground"
                  }`}
                >
                  Booking Pool
                </button>
                <button
                  type="button"
                  onClick={() => {
                    setTaskKind("DRIVER_ASSIGNMENT");
                    setUploadedReceipt(null);
                  }}
                  className={`rounded-md px-2.5 py-1.5 text-xs font-semibold transition-colors ${
                    taskKind === "DRIVER_ASSIGNMENT"
                      ? "bg-card text-primary shadow-sm"
                      : "text-muted-foreground hover:text-foreground"
                  }`}
                >
                  Supir Direksi (Non-Pool)
                </button>
              </div>

              {taskKind === "POOL_BOOKING" ? (
                <div className="space-y-1.5">
                  <Label htmlFor="exp-booking">Perjalanan (Booking Pool)</Label>
                  <Select
                    id="exp-booking"
                    value={bookingId}
                    onChange={(e) => {
                      setBookingId(e.target.value);
                      setUploadedReceipt(null);
                    }}
                    required
                  >
                    {bookings.map((b) => (
                      <option key={b.id} value={b.id}>
                        {b.booking_code} — {b.destination}
                      </option>
                    ))}
                  </Select>
                </div>
              ) : (
                <div className="space-y-1.5">
                  <Label htmlFor="exp-assignment">
                    Penugasan Supir (Non-Pool)
                  </Label>
                  <Select
                    id="exp-assignment"
                    value={assignmentId}
                    onChange={(e) => {
                      setAssignmentId(e.target.value);
                      setUploadedReceipt(null);
                    }}
                    required
                  >
                    {assignments.length === 0 ? (
                      <option value="">-- Belum ada penugasan supir --</option>
                    ) : (
                      assignments.map((a) => (
                        <option key={a.id} value={a.id}>
                          {a.assignment_code} — {a.requester_name} ({a.destination})
                        </option>
                      ))
                    )}
                  </Select>
                </div>
              )}

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <Label htmlFor="exp-type">Jenis Biaya</Label>
                  <Select
                    id="exp-type"
                    value={expType}
                    onChange={(e) =>
                      setExpType(e.target.value as DriverExpenseCategory)
                    }
                  >
                    {EXPENSE_CATEGORY_OPTIONS.map((opt) => (
                      <option key={opt.value} value={opt.value}>
                        {opt.label}
                      </option>
                    ))}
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
                    <option value="COMPANY">Perusahaan</option>
                    <option value="PERSONAL">Pribadi</option>
                  </Select>
                </div>
              </div>

              {expType === "FUEL" && (
                <div className="space-y-2.5 rounded-lg border border-primary/20 bg-accent/30 p-3">
                  <div className="space-y-1">
                    <Label htmlFor="exp-fuel-type" className="text-[11px]">
                      Jenis BBM (Auto-Hitung Liter)
                    </Label>
                    <Select
                      id="exp-fuel-type"
                      value={fuelTypeCode}
                      onChange={(e) => {
                        setFuelTypeCode(e.target.value);
                        setLitersManual(false);
                      }}
                      className="h-8 text-xs"
                    >
                      <option value="">-- Pilih Jenis BBM --</option>
                      {fuelRefs.map((r) => {
                        const p = Number(r.metadata?.price_per_liter);
                        return (
                          <option key={r.id} value={r.code}>
                            {r.label}
                            {Number.isFinite(p) && p > 0
                              ? ` (${formatCurrencyIDR(p)}/L)`
                              : ""}
                          </option>
                        );
                      })}
                    </Select>
                  </div>
                  <label className="inline-flex items-center gap-2 text-xs font-medium text-foreground cursor-pointer">
                    <input
                      type="checkbox"
                      checked={isFullTank}
                      onChange={(e) => setIsFullTank(e.target.checked)}
                      className="h-4 w-4 accent-primary"
                    />
                    Isi Penuh (Full Tank) — untuk kalkulasi Full-to-Full
                  </label>
                </div>
              )}

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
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
                {expType === "FUEL" && (
                  <div className="space-y-1.5">
                    <Label htmlFor="exp-liters">Liter BBM (Bisa Edit Manual)</Label>
                    <Input
                      id="exp-liters"
                      type="number"
                      step="0.01"
                      placeholder="15.5"
                      value={liters}
                      onChange={(e) => {
                        setLiters(e.target.value);
                        setLitersManual(true);
                      }}
                      className="font-mono tabular-nums"
                    />
                  </div>
                )}
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="exp-merchant">
                  SPBU / Gerbang Tol / Merchant (Opsional)
                </Label>
                <Input
                  id="exp-merchant"
                  placeholder="Contoh: SPBU Pertamina 34-40122"
                  value={merchantName}
                  onChange={(e) => setMerchantName(e.target.value)}
                />
              </div>

              <div className="space-y-1.5">
                <Label htmlFor="exp-desc">Keterangan (Opsional)</Label>
                <Textarea
                  id="exp-desc"
                  rows={2}
                  placeholder="Catatan tambahan laporan biaya perjalanan..."
                  value={description}
                  onChange={(e) => setDescription(e.target.value)}
                />
              </div>

              {/* Upload Foto Bon / Struk */}
              <div className="space-y-2 rounded-xl border border-dashed border-border bg-muted/40 p-3">
                <div className="flex items-center justify-between gap-2">
                  <div>
                    <p className="text-xs font-semibold text-foreground">
                      Foto Bon / Struk Perjalanan
                    </p>
                    <p className="font-mono text-[10px] text-muted-foreground">
                      Folder: trips/{selectedTripCode || "..."}/receipts/
                    </p>
                  </div>
                  <input
                    ref={fileInputRef}
                    type="file"
                    accept="image/jpeg,image/png,image/webp"
                    className="hidden"
                    onChange={(e) =>
                      void handleReceiptUpload(e.target.files?.[0] ?? null)
                    }
                  />
                  <Button
                    type="button"
                    size="sm"
                    variant="outline"
                    disabled={uploadingReceipt || !selectedTripCode}
                    onClick={() => fileInputRef.current?.click()}
                  >
                    <Upload className="h-3.5 w-3.5" />
                    {uploadingReceipt ? "Mengunggah..." : "Pilih Foto"}
                  </Button>
                </div>

                {uploadedReceipt && (
                  <div className="flex items-center gap-3 rounded-lg border border-status-available/30 bg-status-available-soft/60 p-2">
                    <img
                      src={resolveMediaUrl(uploadedReceipt.receipt_image_url)}
                      alt="Preview bon"
                      className="h-12 w-12 rounded-md border border-border object-cover"
                    />
                    <div className="min-w-0 flex-1 text-[11px]">
                      <p className="font-semibold text-status-available">
                        Tersimpan di {uploadedReceipt.storage_provider} ·{" "}
                        {uploadedReceipt.bucket || "local"}
                      </p>
                      <p className="truncate font-mono text-[10px] text-muted-foreground">
                        {uploadedReceipt.object_key}
                      </p>
                    </div>
                  </div>
                )}
              </div>

              <Button
                type="submit"
                variant="accent"
                className="h-10 w-full"
                disabled={
                  saving ||
                  uploadingReceipt ||
                  (taskKind === "POOL_BOOKING" ? !bookingId : !assignmentId)
                }
              >
                {saving ? "Menyimpan..." : "Simpan Biaya Perjalanan"}
              </Button>
            </form>
          </CardContent>
        </Card>
      </div>

      {/* Daftar Laporan Bukti Bon (Supir & Admin) */}
      <Card className="overflow-hidden">
        <CardHeader className="border-b border-border pb-3">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <div>
              <CardTitle>
                Laporan Biaya &amp; Bukti Nota Perjalanan (Supir &amp; Admin)
              </CardTitle>
              <CardDescription>
                Total {expenseFeed?.total_count ?? 0} bukti bon ·{" "}
                {expenseFeed?.submitted_count ?? 0} menunggu verifikasi ·{" "}
                {expenseFeed?.verified_count ?? 0} terverifikasi (
                {formatCurrencyIDR(expenseFeed?.total_amount ?? 0)}).
              </CardDescription>
            </div>
            <div className="flex flex-wrap items-center gap-2">
              <Input
                value={receiptSearch}
                onChange={(e) => setReceiptSearch(e.target.value)}
                placeholder="Cari kode perjalanan, merchant, supir..."
                className="h-8 w-56 text-xs"
              />
              <Select
                value={receiptCategoryFilter}
                onChange={(e) => setReceiptCategoryFilter(e.target.value)}
                className="h-8 w-36 text-xs"
              >
                <option value="">Semua Kategori</option>
                {EXPENSE_CATEGORY_OPTIONS.map((opt) => (
                  <option key={opt.value} value={opt.value}>
                    {opt.label}
                  </option>
                ))}
              </Select>
              <Select
                value={receiptStatusFilter}
                onChange={(e) => setReceiptStatusFilter(e.target.value)}
                className="h-8 w-40 text-xs"
              >
                <option value="">Semua Status</option>
                <option value="SUBMITTED">Menunggu Verifikasi</option>
                <option value="VERIFIED">Terverifikasi</option>
                <option value="REJECTED">Ditolak</option>
              </Select>
            </div>
          </div>
        </CardHeader>
        <CardContent className="p-0">
          <div className="overflow-x-auto">
            <table className="w-full text-xs">
              <thead className="border-b border-border bg-muted text-muted-foreground">
                <tr>
                  <th className="px-4 py-2.5 text-left font-medium">
                    Perjalanan
                  </th>
                  <th className="px-4 py-2.5 text-left font-medium">
                    Pelapor / Supir
                  </th>
                  <th className="px-4 py-2.5 text-left font-medium">
                    Kategori &amp; Merchant
                  </th>
                  <th className="px-4 py-2.5 text-right font-medium">Nominal</th>
                  <th className="px-4 py-2.5 text-left font-medium">Foto Bon</th>
                  <th className="px-4 py-2.5 text-left font-medium">Status</th>
                  <th className="px-4 py-2.5 text-right font-medium">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border bg-card">
                {loading ? (
                  <tr>
                    <td
                      colSpan={7}
                      className="px-4 py-8 text-center text-muted-foreground"
                    >
                      Memuat daftar bukti nota perjalanan...
                    </td>
                  </tr>
                ) : filteredReceipts.length === 0 ? (
                  <tr>
                    <td
                      colSpan={7}
                      className="px-4 py-8 text-center text-muted-foreground"
                    >
                      Belum ada laporan bukti nota untuk filter ini.
                    </td>
                  </tr>
                ) : (
                  filteredReceipts.map((it) => (
                    <tr
                      key={it.id}
                      className="transition-colors hover:bg-secondary/30"
                    >
                      <td className="px-4 py-3">
                        <p className="font-mono font-bold text-primary tabular-nums">
                          {it.task_code}
                        </p>
                        <p className="max-w-[200px] truncate text-[11px] text-muted-foreground">
                          {it.task_label}
                        </p>
                        <p className="font-mono text-[10px] text-muted-subtle tabular-nums">
                          {formatDateTimeID(it.expense_date)}
                        </p>
                      </td>
                      <td className="px-4 py-3">
                        <p className="font-semibold text-foreground">
                          {it.reporter_name || "-"}
                        </p>
                        {it.driver_name && it.driver_name !== it.reporter_name && (
                          <p className="text-[11px] text-muted-foreground">
                            Supir: {it.driver_name}
                          </p>
                        )}
                      </td>
                      <td className="px-4 py-3">
                        <span className="inline-flex rounded border border-border bg-muted px-1.5 py-0.5 text-[10px] font-semibold text-foreground">
                          {CATEGORY_LABEL_MAP.get(it.expense_category) ??
                            it.expense_category}
                        </span>
                        <p className="mt-0.5 font-medium text-foreground">
                          {it.merchant_name || "-"}
                        </p>
                        {it.description && (
                          <p className="max-w-[190px] truncate text-[11px] text-muted-foreground">
                            {it.description}
                          </p>
                        )}
                      </td>
                      <td className="whitespace-nowrap px-4 py-3 text-right font-mono tabular-nums">
                        <p className="font-bold text-foreground">
                          {formatCurrencyIDR(it.amount)}
                        </p>
                        {it.liters != null && it.liters > 0 && (
                          <p className="text-[10px] text-muted-foreground">
                            {it.liters} L
                          </p>
                        )}
                        <p className="text-[10px] text-muted-subtle">
                          {it.billed_to === "COMPANY" ? "Perusahaan" : "Pribadi"}
                        </p>
                      </td>
                      <td className="px-4 py-3">
                        <button
                          type="button"
                          onClick={() => setPreviewItem(it)}
                          className="group inline-flex items-center gap-2 rounded-lg border border-border p-1 transition-colors hover:border-primary"
                        >
                          <img
                            src={resolveMediaUrl(it.receipt_image_url)}
                            alt={`Bon ${it.task_code}`}
                            className="h-10 w-10 rounded object-cover"
                          />
                          <span className="pr-1.5 text-[10px] font-semibold text-primary group-hover:underline">
                            <Eye className="inline h-3 w-3 mr-0.5" />
                            Lihat
                          </span>
                        </button>
                      </td>
                      <td className="px-4 py-3">
                        <StatusBadge status={it.status} />
                      </td>
                      <td className="whitespace-nowrap px-4 py-3 text-right">
                        <div className="inline-flex items-center gap-1.5">
                          {it.status !== "VERIFIED" && (
                            <Button
                              size="sm"
                              variant="outline-teal"
                              className="h-7 px-2 text-xs"
                              disabled={reviewingId === it.id}
                              onClick={() =>
                                void handleReviewStatus(it, "VERIFIED")
                              }
                            >
                              <CheckCircle2 className="h-3.5 w-3.5" />
                              Verifikasi
                            </Button>
                          )}
                          {it.status !== "REJECTED" && (
                            <Button
                              size="sm"
                              variant="decline"
                              className="h-7 px-2 text-xs"
                              disabled={reviewingId === it.id}
                              onClick={() =>
                                void handleReviewStatus(it, "REJECTED")
                              }
                            >
                              <XCircle className="h-3.5 w-3.5" />
                              Tolak
                            </Button>
                          )}
                        </div>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>

      {/* Preview Foto Bon Modal */}
      <DrawerModal
        open={Boolean(previewItem)}
        onClose={() => setPreviewItem(null)}
        title={
          previewItem
            ? `Bukti Bon ${previewItem.task_code} — ${
                CATEGORY_LABEL_MAP.get(previewItem.expense_category) ??
                previewItem.expense_category
              }`
            : ""
        }
        description={previewItem?.task_label}
        size="md"
        footer={
          previewItem && (
            <div className="flex w-full items-center justify-between gap-2">
              <div className="flex items-center gap-2">
                {previewItem.status !== "VERIFIED" && (
                  <Button
                    size="sm"
                    variant="outline-teal"
                    disabled={reviewingId === previewItem.id}
                    onClick={async () => {
                      const target = previewItem;
                      setPreviewItem(null);
                      await handleReviewStatus(target, "VERIFIED");
                    }}
                  >
                    <CheckCircle2 className="h-3.5 w-3.5" />
                    Verifikasi
                  </Button>
                )}
                {previewItem.status !== "REJECTED" && (
                  <Button
                    size="sm"
                    variant="decline"
                    disabled={reviewingId === previewItem.id}
                    onClick={async () => {
                      const target = previewItem;
                      setPreviewItem(null);
                      await handleReviewStatus(target, "REJECTED");
                    }}
                  >
                    <XCircle className="h-3.5 w-3.5" />
                    Tolak
                  </Button>
                )}
              </div>
              <Button
                size="sm"
                variant="outline"
                onClick={() => setPreviewItem(null)}
              >
                Tutup
              </Button>
            </div>
          )
        }
      >
        {previewItem && (
          <div className="space-y-4 text-xs">
            <div className="overflow-hidden rounded-xl border border-border bg-muted/40">
              <img
                src={resolveMediaUrl(previewItem.receipt_image_url)}
                alt={`Foto bon ${previewItem.task_code}`}
                className="max-h-[420px] w-full object-contain"
              />
            </div>
            <div className="grid grid-cols-2 gap-3 rounded-lg bg-muted/60 p-3">
              <div>
                <p className="text-muted-foreground">Nominal</p>
                <p className="font-mono text-sm font-bold text-primary tabular-nums">
                  {formatCurrencyIDR(previewItem.amount)}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Status</p>
                <StatusBadge status={previewItem.status} />
              </div>
              <div>
                <p className="text-muted-foreground">Pelapor</p>
                <p className="font-semibold text-foreground">
                  {previewItem.reporter_name || "-"}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Merchant / SPBU</p>
                <p className="font-medium text-foreground">
                  {previewItem.merchant_name || "-"}
                </p>
              </div>
              {previewItem.description && (
                <div className="col-span-2">
                  <p className="text-muted-foreground">Keterangan</p>
                  <p className="text-foreground">{previewItem.description}</p>
                </div>
              )}
              <div className="col-span-2">
                <p className="text-muted-foreground">Path Object Storage</p>
                <p className="break-all font-mono text-[10px] text-muted-foreground">
                  {previewItem.receipt_image_url.split("?")[0]}
                </p>
              </div>
            </div>
          </div>
        )}
      </DrawerModal>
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
