"use client";

import * as React from "react";
import { useRouter } from "next/navigation";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, CarFront, Database, HeartPulse, History, RefreshCw } from "lucide-react";
import {
  ApiClientError,
  getPools,
  getRentalVendors,
  getVehicles,
} from "@/lib/api";
import type { Pool, RentalVendor, Vehicle } from "@/lib/types";
import { formatCurrencyIDR, formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { BookingCreateDialog } from "@/components/domain/BookingCreateDialog";
import { EntityDetailRail } from "@/components/domain/EntityDetailRail";
import { VehicleMedicalHistoryDrawer } from "@/components/domain/VehicleMedicalHistoryDrawer";
import { VehicleUsageHistoryDrawer } from "@/components/domain/VehicleUsageHistoryDrawer";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function FleetContent() {
  const router = useRouter();
  const { activePoolId, can } = useRole();

  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [vendors, setVendors] = React.useState<RentalVendor[]>([]);
  const [ownershipFilter, setOwnershipFilter] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState("");
  const [poolFilter, setPoolFilter] = React.useState(activePoolId);
  const [search, setSearch] = React.useState("");
  const [filtersOpen, setFiltersOpen] = React.useState(false);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [selectedVehicle, setSelectedVehicle] = React.useState<Vehicle | null>(null);
  const [medicalVehId, setMedicalVehId] = React.useState<string | null>(null);
  const [usageVehId, setUsageVehId] = React.useState<string | null>(null);
  const [bookingOpen, setBookingOpen] = React.useState(false);

  React.useEffect(() => {
    setPoolFilter(activePoolId);
  }, [activePoolId]);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vehRes, poolList, vendorList] = await Promise.all([
        getVehicles({
          ownership_type: ownershipFilter || undefined,
          status: statusFilter || undefined,
          pool_id: poolFilter || undefined,
          limit: 100,
        }),
        getPools(),
        getRentalVendors().catch(() => []),
      ]);
      setVehicles(vehRes.items);
      setPools(poolList);
      setVendors(vendorList);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat daftar armada."
      );
    } finally {
      setLoading(false);
    }
  }, [ownershipFilter, statusFilter, poolFilter]);

  React.useEffect(() => {
    loadData();
    const onRefresh = () => loadData();
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () => window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [loadData]);

  const poolMap = React.useMemo(
    () => new Map(pools.map((p) => [p.id, p.name])),
    [pools]
  );
  const vendorMap = React.useMemo(
    () => new Map(vendors.map((v) => [v.id, v.name])),
    [vendors]
  );

  const filteredData = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return vehicles;
    return vehicles.filter(
      (v) =>
        v.plate_number.toLowerCase().includes(q) ||
        v.brand.toLowerCase().includes(q) ||
        v.model.toLowerCase().includes(q) ||
        v.qr_code.toLowerCase().includes(q)
    );
  }, [vehicles, search]);

  const activeFilterCount =
    (poolFilter ? 1 : 0) + (ownershipFilter ? 1 : 0) + (statusFilter ? 1 : 0);

  const columns = React.useMemo<ColumnDef<Vehicle, unknown>[]>(
    () => [
      {
        accessorKey: "plate_number",
        header: "Plat Nomor",
        cell: ({ row }) => (
          <div className="flex items-center gap-3">
            <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-accent text-primary">
              <CarFront className="h-4 w-4" />
            </div>
            <div>
              <div className="flex items-center gap-1.5">
                <span className="font-mono text-sm font-bold text-primary tabular-nums">
                  {row.original.plate_number}
                </span>
                {row.original.is_replacement_unit && (
                  <StatusBadge
                    status="REPLACEMENT"
                    showDot={false}
                    className="px-1.5 py-0 text-[10px]"
                  />
                )}
              </div>
              <p className="font-mono text-[11px] text-muted-subtle">
                {row.original.qr_code}
              </p>
            </div>
          </div>
        ),
      },
      {
        accessorKey: "model",
        header: "Unit & Kategori",
        cell: ({ row }) => (
          <div>
            <p className="font-medium text-foreground">
              {row.original.brand} {row.original.model}
            </p>
            <p className="text-xs text-muted-foreground tabular-nums">
              {row.original.category} · {row.original.seat_capacity} kursi
            </p>
          </div>
        ),
      },
      {
        accessorKey: "ownership_type",
        header: "Kepemilikan / Kontrak",
        cell: ({ row }) => (
          <div className="space-y-0.5">
            <StatusBadge status={row.original.ownership_type} showDot={false} />
            {row.original.ownership_type === "RENTED" && (
              <p className="text-[11px] text-muted-foreground tabular-nums">
                {row.original.vendor_id
                  ? vendorMap.get(row.original.vendor_id) ?? "Vendor"
                  : "Rental"}{" "}
                · Exp: {row.original.contract_end_date || "-"}
              </p>
            )}
          </div>
        ),
      },
      {
        id: "pool",
        header: "Pool",
        enableSorting: false,
        cell: ({ row }) => (
          <span className="text-xs font-medium text-foreground">
            {row.original.current_pool_id
              ? poolMap.get(row.original.current_pool_id) ?? "-"
              : "-"}
          </span>
        ),
      },
      {
        accessorKey: "current_odometer_km",
        header: "Odometer",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-medium text-foreground tabular-nums">
            {formatNumberID(row.original.current_odometer_km)} km
          </span>
        ),
      },
      {
        accessorKey: "status",
        header: "Status",
        cell: ({ row }) => <StatusBadge status={row.original.status} />,
      },
      {
        id: "quick_history",
        header: "Riwayat",
        enableSorting: false,
        cell: ({ row }) => (
          <Button
            size="sm"
            variant="outline"
            className="h-7 px-2 text-[11px]"
            onClick={(e) => {
              e.stopPropagation();
              setUsageVehId(row.original.id);
            }}
          >
            <History className="h-3 w-3" />
            Pemakaian
          </Button>
        ),
      },
    ],
    [poolMap, vendorMap]
  );

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Armada & Aset"
        count={filteredData.length}
        countLabel="unit"
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari plat nomor, merk, model, atau kode QR..."
        onFiltersClick={() => setFiltersOpen((o) => !o)}
        activeFilterCount={activeFilterCount}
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
          can("view:master")
            ? {
                label: "Master Armada",
                icon: <Database className="h-4 w-4" />,
                onClick: () => router.push("/master/fleet"),
              }
            : can("action:create_booking")
              ? {
                  label: "Buat Booking",
                  onClick: () => setBookingOpen(true),
                }
              : undefined
        }
      >
        {filtersOpen && (
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
            <div className="space-y-1">
              <Label htmlFor="fleet-pool">Pool</Label>
              <Select
                id="fleet-pool"
                value={poolFilter}
                onChange={(e) => setPoolFilter(e.target.value)}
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
              <Label htmlFor="fleet-own">Kepemilikan</Label>
              <Select
                id="fleet-own"
                value={ownershipFilter}
                onChange={(e) => setOwnershipFilter(e.target.value)}
              >
                <option value="">Semua</option>
                <option value="OWNED">OWNED</option>
                <option value="RENTED">RENTED</option>
              </Select>
            </div>
            <div className="space-y-1">
              <Label htmlFor="fleet-status">Status</Label>
              <Select
                id="fleet-status"
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value)}
              >
                <option value="">Semua Status</option>
                <option value="AVAILABLE">AVAILABLE</option>
                <option value="DUE_SOON">DUE_SOON</option>
                <option value="BOOKED">BOOKED</option>
                <option value="IN_USE">IN_USE</option>
                <option value="MAINTENANCE">MAINTENANCE</option>
                <option value="OVERDUE">OVERDUE</option>
                <option value="OUT_OF_SERVICE">OUT_OF_SERVICE</option>
              </Select>
            </div>
          </div>
        )}
      </FilterToolbar>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <DataTable
        columns={columns}
        data={filteredData}
        loading={loading}
        emptyMessage="Tidak ada unit armada sesuai filter."
        onRowClick={(v) => setSelectedVehicle(v)}
      />

      <DrawerModal
        open={Boolean(selectedVehicle)}
        onClose={() => setSelectedVehicle(null)}
        title={selectedVehicle?.plate_number ?? ""}
        description={
          selectedVehicle
            ? `${selectedVehicle.brand} ${selectedVehicle.model} · ${selectedVehicle.qr_code}`
            : ""
        }
        size="md"
        footer={
          selectedVehicle && (
            <div className="flex flex-wrap items-center gap-2">
              <Button
                variant="outline-teal"
                onClick={() => setMedicalVehId(selectedVehicle.id)}
              >
                <HeartPulse className="h-4 w-4" />
                Rekam Medis & PM
              </Button>
              <Button
                variant="outline"
                onClick={() => setUsageVehId(selectedVehicle.id)}
              >
                <History className="h-4 w-4" />
                Riwayat Pemakaian
              </Button>
              {can("action:create_booking") && (
                <Button
                  variant="accent"
                  disabled={
                    !selectedVehicle.is_active ||
                    selectedVehicle.status === "MAINTENANCE" ||
                    selectedVehicle.status === "OUT_OF_SERVICE"
                  }
                  onClick={() => setBookingOpen(true)}
                >
                  Ajukan Booking Unit Ini
                </Button>
              )}
            </div>
          )
        }
      >
        {selectedVehicle && (
          <div className="space-y-4">
            <EntityDetailRail
              className="lg:w-full"
              title={selectedVehicle.plate_number}
              subtitle={`${selectedVehicle.brand} ${selectedVehicle.model} (${selectedVehicle.category})`}
              initials={selectedVehicle.plate_number.slice(0, 2).toUpperCase()}
              sections={[
                {
                  fields: [
                    { label: "Kode QR", value: selectedVehicle.qr_code },
                    {
                      label: "Pool Penempatan",
                      value: selectedVehicle.current_pool_id
                        ? poolMap.get(selectedVehicle.current_pool_id) ?? "-"
                        : "-",
                    },
                    {
                      label: "Odometer Saat Ini",
                      value: `${formatNumberID(selectedVehicle.current_odometer_km)} km`,
                    },
                    {
                      label: "Kapasitas Penumpang",
                      value: `${selectedVehicle.seat_capacity} kursi`,
                    },
                  ],
                },
                {
                  title: "Kepemilikan & Kebijakan",
                  fields: [
                    {
                      label: "Tipe Kepemilikan",
                      value: selectedVehicle.ownership_type,
                    },
                    {
                      label: "Biaya / Penyusutan Bulanan",
                      value: formatCurrencyIDR(
                        selectedVehicle.ownership_type === "RENTED"
                          ? selectedVehicle.monthly_rental_cost
                          : selectedVehicle.monthly_depreciation
                      ),
                    },
                    {
                      label: "Perjalanan Pribadi / Supir Eksternal",
                      value: `${selectedVehicle.allow_personal_trip ? "Diizinkan" : "Tidak"} / ${
                        selectedVehicle.allow_external_driver ? "Diizinkan" : "Tidak"
                      }`,
                    },
                    ...(selectedVehicle.ownership_type === "RENTED"
                      ? [
                          {
                            label: "Vendor & Akhir Kontrak",
                            value: `${
                              selectedVehicle.vendor_id
                                ? vendorMap.get(selectedVehicle.vendor_id) ?? "Vendor"
                                : "Rental"
                            } (${selectedVehicle.contract_end_date || "-"})`,
                          },
                        ]
                      : []),
                  ],
                },
                {
                  title: "Pelacakan GPS & Efisiensi BBM",
                  fields: [
                    {
                      label: "Tracking Override",
                      value: selectedVehicle.tracking_override || "DEFAULT",
                    },
                    {
                      label: "Kapasitas Tangki",
                      value: selectedVehicle.tank_capacity_liters
                        ? `${selectedVehicle.tank_capacity_liters} Liter`
                        : "Belum diatur",
                    },
                    {
                      label: "Baseline Efisiensi",
                      value: selectedVehicle.baseline_km_per_liter
                        ? `${selectedVehicle.baseline_km_per_liter} km/L`
                        : "Belum diatur",
                    },
                    {
                      label: "BBM Default",
                      value: selectedVehicle.default_fuel_type_code || "-",
                    },
                    {
                      label: "Biaya Tetap Tahunan (STNK/Asuransi)",
                      value: selectedVehicle.annual_fixed_cost_idr
                        ? formatCurrencyIDR(selectedVehicle.annual_fixed_cost_idr)
                        : "-",
                    },
                  ],
                },
              ]}
            />

            <div className="flex flex-wrap items-center gap-2">
              <StatusBadge status={selectedVehicle.status} />
              <StatusBadge status={selectedVehicle.ownership_type} showDot={false} />
              {selectedVehicle.is_replacement_unit && (
                <StatusBadge status="REPLACEMENT" showDot={false} />
              )}
            </div>
          </div>
        )}
      </DrawerModal>

      <VehicleMedicalHistoryDrawer
        vehicleId={medicalVehId}
        onClose={() => setMedicalVehId(null)}
        onUpdated={loadData}
        canManage={can("action:edit_master")}
      />

      <VehicleUsageHistoryDrawer
        vehicleId={usageVehId}
        onClose={() => setUsageVehId(null)}
      />

      <BookingCreateDialog
        open={bookingOpen}
        onClose={() => setBookingOpen(false)}
        defaultVehicleId={selectedVehicle?.id}
        onSuccess={() => {
          setSelectedVehicle(null);
          loadData();
        }}
      />
    </div>
  );
}

export default function FleetPage() {
  return (
    <RouteGuard permission="view:fleet">
      <FleetContent />
    </RouteGuard>
  );
}
