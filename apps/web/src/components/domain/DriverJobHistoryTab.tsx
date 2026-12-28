"use client";

import * as React from "react";
import {
  Camera,
  Car,
  CheckCircle2,
  ChevronRight,
  Clock,
  Gauge,
  History,
  Search,
  UserCheck,
} from "lucide-react";
import type {
  DriverJobHistoryItem,
  DriverJobHistorySummary,
} from "@/lib/types";
import { formatDateTimeID, formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { TripFlightDossierDrawer } from "./TripFlightDossierDrawer";

function formatDurationMinutes(mins?: number): string {
  if (mins == null || mins <= 0) return "-";
  const days = Math.floor(mins / 1440);
  const hours = Math.floor((mins % 1440) / 60);
  const rem = mins % 60;
  if (days > 0) return `${days}h ${hours}j ${rem}m`;
  if (hours > 0) return `${hours}j ${rem}m`;
  return `${rem} mnt`;
}

interface DriverJobHistoryTabProps {
  items: DriverJobHistoryItem[];
  summary: DriverJobHistorySummary;
  loading: boolean;
  driverFilter: string;
  hideDriverColumn?: boolean;
}

export function DriverJobHistoryTab({
  items,
  summary,
  loading,
  driverFilter,
  hideDriverColumn = false,
}: DriverJobHistoryTabProps) {
  const [statusFilter, setStatusFilter] = React.useState<
    "ALL" | "COMPLETED" | "CANCELLED"
  >("ALL");
  const [search, setSearch] = React.useState("");
  const [selectedItem, setSelectedItem] =
    React.useState<DriverJobHistoryItem | null>(null);
  const [dossierTarget, setDossierTarget] = React.useState<{
    kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
    id: string;
  } | null>(null);

  const filtered = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return items.filter((it) => {
      if (driverFilter && it.driver_id !== driverFilter) return false;
      const isDone = it.status === "COMPLETED" || it.status === "CHECKED_IN";
      if (statusFilter === "COMPLETED" && !isDone) return false;
      if (statusFilter === "CANCELLED" && isDone) return false;
      if (!q) return true;
      return (
        it.task_code.toLowerCase().includes(q) ||
        it.driver_name.toLowerCase().includes(q) ||
        it.requester_name.toLowerCase().includes(q) ||
        it.destination.toLowerCase().includes(q) ||
        it.vehicle_label.toLowerCase().includes(q)
      );
    });
  }, [items, driverFilter, statusFilter, search]);

  const scopedSummary = React.useMemo(() => {
    if (!driverFilter) return summary;
    const out = {
      total_completed: 0,
      total_cancelled: 0,
      pool_trips: 0,
      non_pool_trips: 0,
      total_distance_km: 0,
      total_duration_minutes: 0,
    };
    for (const it of items) {
      if (it.driver_id !== driverFilter) continue;
      if (it.status === "COMPLETED" || it.status === "CHECKED_IN") {
        out.total_completed++;
        if (it.task_kind === "POOL_BOOKING") out.pool_trips++;
        else out.non_pool_trips++;
        if (it.distance_km != null) out.total_distance_km += it.distance_km;
        if (it.duration_minutes != null)
          out.total_duration_minutes += it.duration_minutes;
      } else {
        out.total_cancelled++;
      }
    }
    return out;
  }, [items, driverFilter, summary]);

  return (
    <div className="space-y-4 p-4">
      {/* KPI Strip */}
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <div className="rounded-xl border border-border bg-card p-3.5">
          <div className="flex items-center gap-2 text-xs text-muted-foreground">
            <CheckCircle2 className="h-4 w-4 text-status-available" />
            <span>Pekerjaan Selesai</span>
          </div>
          <p className="mt-1 font-heading text-xl font-bold text-foreground tabular-nums">
            {formatNumberID(scopedSummary.total_completed)}
          </p>
          <p className="text-[11px] text-muted-foreground tabular-nums">
            {scopedSummary.total_cancelled} dibatalkan / ditolak
          </p>
        </div>

        <div className="rounded-xl border border-border bg-card p-3.5">
          <div className="flex items-center gap-2 text-xs text-muted-foreground">
            <History className="h-4 w-4 text-primary" />
            <span>Pool / Non-Pool</span>
          </div>
          <p className="mt-1 font-heading text-xl font-bold text-foreground tabular-nums">
            {scopedSummary.pool_trips} / {scopedSummary.non_pool_trips}
          </p>
          <p className="text-[11px] text-muted-foreground">
            Mobil pool vs tugas direksi
          </p>
        </div>

        <div className="rounded-xl border border-border bg-card p-3.5">
          <div className="flex items-center gap-2 text-xs text-muted-foreground">
            <Gauge className="h-4 w-4 text-status-booked" />
            <span>Total Jarak Tempuh</span>
          </div>
          <p className="mt-1 font-heading text-xl font-bold text-foreground tabular-nums">
            {formatNumberID(scopedSummary.total_distance_km)} km
          </p>
          <p className="text-[11px] text-muted-foreground">
            Dari odometer tercatat
          </p>
        </div>

        <div className="rounded-xl border border-border bg-card p-3.5">
          <div className="flex items-center gap-2 text-xs text-muted-foreground">
            <Clock className="h-4 w-4 text-status-due-soon" />
            <span>Total Durasi Tugas</span>
          </div>
          <p className="mt-1 font-heading text-xl font-bold text-foreground tabular-nums">
            {formatDurationMinutes(scopedSummary.total_duration_minutes)}
          </p>
          <p className="text-[11px] text-muted-foreground">
            Akumulasi waktu selesai
          </p>
        </div>
      </div>

      {/* Filters */}
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="relative w-full max-w-sm">
          <Search className="pointer-events-none absolute left-2.5 top-2 h-4 w-4 text-muted-foreground" />
          <Input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder={
              hideDriverColumn
                ? "Cari kode, pemohon, plat, tujuan..."
                : "Cari kode, supir, pemohon, plat, tujuan..."
            }
            className="h-8 pl-8 text-xs"
          />
        </div>
        <Select
          value={statusFilter}
          onChange={(e) =>
            setStatusFilter(
              e.target.value as "ALL" | "COMPLETED" | "CANCELLED"
            )
          }
          className="h-8 w-44 text-xs"
        >
          <option value="ALL">Semua Status ({items.length})</option>
          <option value="COMPLETED">Selesai Saja</option>
          <option value="CANCELLED">Dibatalkan / Ditolak</option>
        </Select>
      </div>

      {/* Table */}
      <div className="overflow-x-auto rounded-xl border border-border">
        <table className="w-full text-left text-xs">
          <thead className="border-b border-border bg-muted text-muted-foreground">
            <tr>
              {!hideDriverColumn && (
                <th className="px-4 py-2.5 font-medium">Supir</th>
              )}
              <th className="px-4 py-2.5 font-medium">Jenis &amp; Kendaraan</th>
              <th className="px-4 py-2.5 font-medium">Pemohon &amp; Tujuan</th>
              <th className="px-4 py-2.5 font-medium">Waktu &amp; Durasi</th>
              <th className="px-4 py-2.5 font-medium">Odometer / Jarak</th>
              <th className="px-4 py-2.5 font-medium">Status</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-border bg-card">
            {loading ? (
              <tr>
                <td
                  colSpan={hideDriverColumn ? 5 : 6}
                  className="px-4 py-8 text-center text-muted-foreground"
                >
                  Memuat riwayat pekerjaan supir...
                </td>
              </tr>
            ) : filtered.length === 0 ? (
              <tr>
                <td
                  colSpan={hideDriverColumn ? 5 : 6}
                  className="px-4 py-8 text-center text-muted-foreground"
                >
                  Belum ada riwayat pekerjaan supir untuk filter ini.
                </td>
              </tr>
            ) : (
              filtered.map((it) => (
                <tr
                  key={`${it.task_kind}-${it.task_id}`}
                  onClick={() => setSelectedItem(it)}
                  className="cursor-pointer transition-colors hover:bg-secondary/40"
                >
                  {!hideDriverColumn && (
                    <td className="px-4 py-3">
                      <p className="font-semibold text-foreground">
                        {it.driver_name}
                      </p>
                      <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                        {it.driver_employee_id} · {it.task_code}
                      </p>
                    </td>
                  )}
                  <td className="px-4 py-3">
                    <span
                      className={`inline-flex items-center gap-1 rounded border px-1.5 py-0 text-[10px] font-semibold ${
                        it.task_kind === "POOL_BOOKING"
                          ? "border-status-booked/30 bg-status-booked-soft text-status-booked"
                          : "border-status-due-soon/30 bg-status-due-soon-soft text-status-due-soon"
                      }`}
                    >
                      {it.task_kind === "POOL_BOOKING" ? (
                        <>
                          <Car className="h-3 w-3" />
                          Mobil Pool
                        </>
                      ) : (
                        <>
                          <UserCheck className="h-3 w-3" />
                          Non-Pool
                        </>
                      )}
                    </span>
                    <p className="mt-0.5 font-medium text-foreground">
                      {it.vehicle_label}
                    </p>
                  </td>
                  <td className="px-4 py-3">
                    <p className="font-semibold text-foreground">
                      {it.requester_name}
                    </p>
                    <p className="text-muted-foreground">{it.destination}</p>
                  </td>
                  <td className="whitespace-nowrap px-4 py-3 tabular-nums">
                    <p className="font-mono text-[11px] text-foreground">
                      {formatDateTimeID(it.actual_start_at || it.start_time)}
                    </p>
                    <p className="text-[10px] text-muted-foreground">
                      Durasi: {formatDurationMinutes(it.duration_minutes)}
                    </p>
                  </td>
                  <td className="whitespace-nowrap px-4 py-3 font-mono tabular-nums">
                    {it.distance_km != null ? (
                      <>
                        <p className="font-semibold text-foreground">
                          +{formatNumberID(it.distance_km)} km
                        </p>
                        <p className="text-[10px] text-muted-foreground">
                          {formatNumberID(it.start_odometer_km ?? 0)} →{" "}
                          {formatNumberID(it.end_odometer_km ?? 0)}
                        </p>
                      </>
                    ) : (
                      <span className="text-muted-subtle">-</span>
                    )}
                  </td>
                  <td className="px-4 py-3">
                    <div className="flex items-center justify-between gap-2">
                      <StatusBadge status={it.status} />
                      <ChevronRight className="h-4 w-4 shrink-0 text-muted-subtle" />
                    </div>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      <DrawerModal
        open={Boolean(selectedItem)}
        onClose={() => setSelectedItem(null)}
        title={
          selectedItem ? `Riwayat Tugas ${selectedItem.task_code}` : ""
        }
        description={selectedItem?.destination}
        size="md"
        footer={
          <div className="flex w-full flex-wrap items-center justify-between gap-2">
            {selectedItem && (
              <Button
                variant="outline-teal"
                size="sm"
                onClick={() => {
                  const target = {
                    kind: selectedItem.task_kind,
                    id: selectedItem.task_id,
                  };
                  setSelectedItem(null);
                  setDossierTarget(target);
                }}
              >
                <Camera className="h-3.5 w-3.5" />
                Buka Laporan Pre/Post-Flight &amp; Foto
              </Button>
            )}
            <Button
              variant="outline"
              size="sm"
              onClick={() => setSelectedItem(null)}
            >
              Tutup
            </Button>
          </div>
        }
      >
        {selectedItem && (
          <div className="space-y-3 text-xs">
            <div className="flex items-center justify-between">
              <span className="font-semibold text-foreground">
                {selectedItem.task_kind === "POOL_BOOKING"
                  ? "Booking Mobil Pool"
                  : "Penugasan Non-Pool"}
              </span>
              <StatusBadge status={selectedItem.status} />
            </div>
            <div className="grid grid-cols-2 gap-3 rounded-lg bg-muted/60 p-3">
              <div>
                <p className="text-muted-foreground">Supir</p>
                <p className="font-semibold text-foreground">
                  {selectedItem.driver_name}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Pejabat / Pemohon</p>
                <p className="font-semibold text-foreground">
                  {selectedItem.requester_name}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Kendaraan</p>
                <p className="font-medium text-foreground">
                  {selectedItem.vehicle_label}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Tujuan</p>
                <p className="font-medium text-foreground">
                  {selectedItem.destination}
                </p>
              </div>
              <div className="col-span-2">
                <p className="text-muted-foreground">Jadwal</p>
                <p className="font-mono font-semibold text-foreground tabular-nums">
                  {formatDateTimeID(selectedItem.start_time)} &ndash;{" "}
                  {formatDateTimeID(selectedItem.end_time)}
                </p>
              </div>
              {(selectedItem.actual_start_at || selectedItem.actual_end_at) && (
                <div className="col-span-2">
                  <p className="text-muted-foreground">Waktu Aktual</p>
                  <p className="font-mono font-semibold text-foreground tabular-nums">
                    {formatDateTimeID(selectedItem.actual_start_at)} &ndash;{" "}
                    {formatDateTimeID(selectedItem.actual_end_at)}
                  </p>
                </div>
              )}
              <div>
                <p className="text-muted-foreground">Durasi Tugas</p>
                <p className="font-mono font-semibold text-foreground tabular-nums">
                  {formatDurationMinutes(selectedItem.duration_minutes)}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Jarak Tempuh</p>
                <p className="font-mono font-semibold text-foreground tabular-nums">
                  {selectedItem.distance_km != null
                    ? `+${formatNumberID(selectedItem.distance_km)} km`
                    : "-"}
                </p>
              </div>
              {selectedItem.distance_km != null && (
                <div className="col-span-2">
                  <p className="text-muted-foreground">Odometer</p>
                  <p className="font-mono font-medium text-foreground tabular-nums">
                    {formatNumberID(selectedItem.start_odometer_km ?? 0)} km →{" "}
                    {formatNumberID(selectedItem.end_odometer_km ?? 0)} km
                  </p>
                </div>
              )}
            </div>
          </div>
        )}
      </DrawerModal>

      <TripFlightDossierDrawer
        open={Boolean(dossierTarget)}
        onClose={() => setDossierTarget(null)}
        taskKind={dossierTarget?.kind ?? null}
        taskId={dossierTarget?.id ?? null}
      />
    </div>
  );
}
