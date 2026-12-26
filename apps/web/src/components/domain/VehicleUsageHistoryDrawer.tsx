"use client";

import * as React from "react";
import Link from "next/link";
import {
  AlertCircle,
  Clock,
  Gauge,
  Printer,
  ReceiptText,
  Route,
  Search,
} from "lucide-react";
import { ApiClientError, getVehicleUsageHistory } from "@/lib/api";
import type { VehicleUsageHistoryResponse } from "@/lib/types";
import {
  formatCurrencyIDR,
  formatDateTimeID,
  formatNumberID,
} from "@/lib/utils";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";

function formatDurationMinutes(mins?: number): string {
  if (mins == null || mins <= 0) return "-";
  const days = Math.floor(mins / 1440);
  const hours = Math.floor((mins % 1440) / 60);
  const rem = mins % 60;
  if (days > 0) return `${days}h ${hours}j ${rem}m`;
  if (hours > 0) return `${hours}j ${rem}m`;
  return `${rem} mnt`;
}

interface VehicleUsageHistoryDrawerProps {
  vehicleId: string | null;
  onClose: () => void;
}

export function VehicleUsageHistoryDrawer({
  vehicleId,
  onClose,
}: VehicleUsageHistoryDrawerProps) {
  const [data, setData] = React.useState<VehicleUsageHistoryResponse | null>(
    null
  );
  const [statusFilter, setStatusFilter] = React.useState<
    "ALL" | "COMPLETED" | "ACTIVE" | "CANCELLED"
  >("ALL");
  const [search, setSearch] = React.useState("");
  const [loading, setLoading] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  React.useEffect(() => {
    if (!vehicleId) return;
    setLoading(true);
    setErrorMsg(null);
    getVehicleUsageHistory(vehicleId, { status: statusFilter, limit: 100 })
      .then((res) => setData(res))
      .catch((err) => {
        setData(null);
        setErrorMsg(
          err instanceof ApiClientError
            ? err.message
            : "Gagal memuat riwayat penggunaan kendaraan."
        );
      })
      .finally(() => setLoading(false));
  }, [vehicleId, statusFilter]);

  const filteredItems = React.useMemo(() => {
    if (!data) return [];
    const q = search.trim().toLowerCase();
    if (!q) return data.items;
    return data.items.filter(
      (it) =>
        it.booking_code.toLowerCase().includes(q) ||
        it.requester_name.toLowerCase().includes(q) ||
        (it.driver_name || "").toLowerCase().includes(q) ||
        it.destination.toLowerCase().includes(q)
    );
  }, [data, search]);

  return (
    <DrawerModal
      open={Boolean(vehicleId)}
      onClose={onClose}
      title={
        data
          ? `Riwayat Penggunaan — ${data.plate_number}`
          : "Riwayat Penggunaan Kendaraan"
      }
      description={
        data
          ? `${data.vehicle_name} · ${data.summary.unique_requesters} peminjam berbeda`
          : "Memuat histori pemakaian unit..."
      }
      size="lg"
    >
      <div className="space-y-4">
        {errorMsg && (
          <div className="flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft px-3 py-2 text-xs text-status-overdue">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{errorMsg}</span>
          </div>
        )}

        {/* KPI Strip */}
        <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
          <div className="rounded-xl border border-border bg-muted/40 p-3">
            <div className="flex items-center gap-1.5 text-[11px] text-muted-foreground">
              <Route className="h-3.5 w-3.5 text-primary" />
              Total Pemakaian
            </div>
            <p className="mt-1 font-heading text-lg font-bold text-foreground tabular-nums">
              {loading ? "..." : formatNumberID(data?.summary.total_trips ?? 0)}
            </p>
            <p className="text-[10px] text-muted-foreground tabular-nums">
              {data?.summary.completed_trips ?? 0} selesai ·{" "}
              {data?.summary.active_trips ?? 0} aktif
            </p>
          </div>
          <div className="rounded-xl border border-border bg-muted/40 p-3">
            <div className="flex items-center gap-1.5 text-[11px] text-muted-foreground">
              <Gauge className="h-3.5 w-3.5 text-status-booked" />
              Total Jarak
            </div>
            <p className="mt-1 font-heading text-lg font-bold text-foreground tabular-nums">
              {loading
                ? "..."
                : `${formatNumberID(data?.summary.total_distance_km ?? 0)} km`}
            </p>
            <p className="text-[10px] text-muted-foreground">
              Akumulasi odometer
            </p>
          </div>
          <div className="rounded-xl border border-border bg-muted/40 p-3">
            <div className="flex items-center gap-1.5 text-[11px] text-muted-foreground">
              <Clock className="h-3.5 w-3.5 text-status-due-soon" />
              Total Durasi
            </div>
            <p className="mt-1 font-heading text-lg font-bold text-foreground tabular-nums">
              {loading
                ? "..."
                : formatDurationMinutes(data?.summary.total_duration_minutes)}
            </p>
            <p className="text-[10px] text-muted-foreground">Trip selesai</p>
          </div>
          <div className="rounded-xl border border-border bg-muted/40 p-3">
            <div className="flex items-center gap-1.5 text-[11px] text-muted-foreground">
              <ReceiptText className="h-3.5 w-3.5 text-status-available" />
              Biaya Trip
            </div>
            <p className="mt-1 font-heading text-sm font-bold text-foreground tabular-nums">
              {loading
                ? "..."
                : formatCurrencyIDR(data?.summary.total_trip_cost ?? 0)}
            </p>
            <p className="text-[10px] text-muted-foreground">BBM, tol, parkir</p>
          </div>
        </div>

        {/* Filters */}
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="relative w-full max-w-xs">
            <Search className="pointer-events-none absolute left-2.5 top-2 h-4 w-4 text-muted-foreground" />
            <Input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Cari kode, peminjam, supir, tujuan..."
              className="h-8 pl-8 text-xs"
            />
          </div>
          <Select
            value={statusFilter}
            onChange={(e) =>
              setStatusFilter(
                e.target.value as "ALL" | "COMPLETED" | "ACTIVE" | "CANCELLED"
              )
            }
            className="h-8 w-44 text-xs"
          >
            <option value="ALL">Semua Status</option>
            <option value="COMPLETED">Selesai</option>
            <option value="ACTIVE">Aktif / Terjadwal</option>
            <option value="CANCELLED">Dibatalkan / Ditolak</option>
          </Select>
        </div>

        {/* Usage History List */}
        {loading ? (
          <div className="rounded-lg border border-border bg-muted/30 p-8 text-center text-xs text-muted-foreground">
            Memuat riwayat penggunaan kendaraan...
          </div>
        ) : filteredItems.length === 0 ? (
          <div className="rounded-lg border border-border bg-muted/30 p-8 text-center text-xs text-muted-foreground">
            Belum ada riwayat penggunaan untuk filter ini.
          </div>
        ) : (
          <div className="space-y-2.5">
            {filteredItems.map((it) => (
              <div
                key={it.booking_id}
                className="rounded-xl border border-border bg-card p-3.5 text-xs transition-colors hover:bg-secondary/20"
              >
                <div className="flex flex-wrap items-start justify-between gap-2">
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="font-mono font-bold text-primary tabular-nums">
                        {it.booking_code}
                      </span>
                      <span className="rounded bg-muted px-1.5 py-0 text-[10px] font-medium text-muted-foreground">
                        {it.trip_purpose}
                      </span>
                    </div>
                    <p className="mt-0.5 font-semibold text-foreground">
                      {it.destination}
                    </p>
                  </div>
                  <div className="flex items-center gap-2">
                    <StatusBadge status={it.status} />
                    <Link
                      href={`/bookings/${it.booking_id}/print`}
                      title="Cetak Surat Jalan / Dokumen"
                      className="inline-flex h-7 w-7 items-center justify-center rounded-md border border-border text-muted-foreground hover:bg-muted hover:text-primary"
                    >
                      <Printer className="h-3.5 w-3.5" />
                    </Link>
                  </div>
                </div>

                <div className="mt-2.5 grid grid-cols-2 gap-2 rounded-lg bg-muted/50 p-2.5 text-[11px] sm:grid-cols-4">
                  <div>
                    <p className="text-muted-foreground">Peminjam</p>
                    <p className="truncate font-semibold text-foreground">
                      {it.requester_name}
                    </p>
                    {it.requester_department && (
                      <p className="truncate text-[10px] text-muted-foreground">
                        {it.requester_department}
                      </p>
                    )}
                  </div>
                  <div>
                    <p className="text-muted-foreground">Pengemudi</p>
                    <p className="truncate font-medium text-foreground">
                      {it.driver_name || "Lepas Kunci (SELF)"}
                    </p>
                    <p className="truncate text-[10px] text-muted-foreground">
                      {it.driver_mode}
                    </p>
                  </div>
                  <div>
                    <p className="text-muted-foreground">Waktu &amp; Durasi</p>
                    <p className="font-mono font-medium text-foreground tabular-nums">
                      {formatDateTimeID(it.actual_start_at || it.start_time)}
                    </p>
                    <p className="text-[10px] text-muted-foreground tabular-nums">
                      Durasi: {formatDurationMinutes(it.duration_minutes)}
                    </p>
                  </div>
                  <div>
                    <p className="text-muted-foreground">Jarak &amp; Biaya</p>
                    <p className="font-mono font-semibold text-foreground tabular-nums">
                      {it.distance_km != null
                        ? `+${formatNumberID(it.distance_km)} km`
                        : "-"}
                    </p>
                    <p className="text-[10px] text-muted-foreground tabular-nums">
                      {it.trip_cost > 0
                        ? formatCurrencyIDR(it.trip_cost)
                        : "Rp0"}
                    </p>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </DrawerModal>
  );
}
