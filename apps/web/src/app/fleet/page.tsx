"use client";

import * as React from "react";
import Link from "next/link";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Database, RefreshCw, Search } from "lucide-react";
import {
  ApiClientError,
  getPools,
  getRentalVendors,
  getVehicles,
} from "@/lib/api";
import type { Pool, RentalVendor, Vehicle } from "@/lib/types";
import { formatCurrencyIDR, formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { BookingCreateDialog } from "@/components/domain/BookingCreateDialog";
import { useRole } from "@/components/domain/RoleContext";

export default function FleetPage() {
  const { activePoolId, can } = useRole();
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [vendors, setVendors] = React.useState<RentalVendor[]>([]);
  const [ownershipFilter, setOwnershipFilter] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState("");
  const [poolFilter, setPoolFilter] = React.useState(activePoolId);
  const [search, setSearch] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [selectedVehicle, setSelectedVehicle] = React.useState<Vehicle | null>(null);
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

  const columns = React.useMemo<ColumnDef<Vehicle, unknown>[]>(
    () => [
      {
        accessorKey: "plate_number",
        header: "Plat Nomor",
        cell: ({ row }) => (
          <div>
            <div className="flex items-center gap-1.5">
              <span className="font-mono text-sm font-bold text-foreground tabular-nums">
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
          <span className="text-xs text-foreground">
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
          <span className="font-mono text-xs tabular-nums">
            {formatNumberID(row.original.current_odometer_km)} km
          </span>
        ),
      },
      {
        accessorKey: "status",
        header: "Status",
        cell: ({ row }) => <StatusBadge status={row.original.status} />,
      },
    ],
    [poolMap, vendorMap]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Armada & Aset Kendaraan
          </h1>
          <p className="text-sm text-muted-foreground">
            Daftar unit OWNED dan RENTED beserta status kontrak serta pengganti vendor.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {can("view:master") && (
            <Link href="/master/fleet">
              <Button size="sm">
                <Database className="h-3.5 w-3.5" />
                Kelola Master Armada
              </Button>
            </Link>
          )}
        </div>
      </div>

      {/* Filters */}
      <Card className="p-4">
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
          <div className="space-y-1">
            <Label htmlFor="fleet-search">Cari Plat / Model</Label>
            <div className="relative">
              <Search className="absolute left-2.5 top-2.5 h-4 w-4 text-muted-subtle" />
              <Input
                id="fleet-search"
                className="pl-8"
                placeholder="D 1001 SYG..."
                value={search}
                onChange={(e) => setSearch(e.target.value)}
              />
            </div>
          </div>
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
      </Card>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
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
          selectedVehicle &&
          can("action:create_booking") && (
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
          )
        }
      >
        {selectedVehicle && (
          <div className="space-y-4 text-xs">
            <div className="flex items-center gap-2">
              <StatusBadge status={selectedVehicle.status} />
              <StatusBadge status={selectedVehicle.ownership_type} showDot={false} />
              {selectedVehicle.is_replacement_unit && (
                <StatusBadge status="REPLACEMENT" showDot={false} />
              )}
            </div>
            <div className="grid grid-cols-2 gap-3 rounded-md border border-border bg-secondary/40 p-3.5">
              <div>
                <p className="text-muted-foreground">Odometer</p>
                <p className="font-mono font-semibold text-foreground tabular-nums">
                  {formatNumberID(selectedVehicle.current_odometer_km)} km
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Kapasitas</p>
                <p className="font-semibold text-foreground tabular-nums">
                  {selectedVehicle.seat_capacity} kursi
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Pribadi / Eksternal</p>
                <p className="font-semibold text-foreground">
                  {selectedVehicle.allow_personal_trip ? "Ya" : "Tidak"} /{" "}
                  {selectedVehicle.allow_external_driver ? "Ya" : "Tidak"}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Biaya Bulanan</p>
                <p className="font-semibold text-foreground tabular-nums">
                  {formatCurrencyIDR(
                    selectedVehicle.ownership_type === "RENTED"
                      ? selectedVehicle.monthly_rental_cost
                      : selectedVehicle.monthly_depreciation
                  )}
                </p>
              </div>
            </div>
          </div>
        )}
      </DrawerModal>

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
