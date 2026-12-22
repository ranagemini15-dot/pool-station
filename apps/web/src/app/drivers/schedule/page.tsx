"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, RefreshCw, Search } from "lucide-react";
import {
  ApiClientError,
  getAvailableDrivers,
  getDriverSchedules,
} from "@/lib/api";
import type { AvailableDriver, DriverScheduleView } from "@/lib/types";
import {
  formatDateTimeID,
  toLocalDateTimeInputValue,
  toRFC3339WithOffset,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { DriverAvailabilityPill } from "@/components/domain/DriverAvailabilityPill";
import { RouteGuard } from "@/components/domain/RoleContext";

function DriverScheduleContent() {
  const [schedules, setSchedules] = React.useState<DriverScheduleView[]>([]);
  const [typeFilter, setTypeFilter] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [checkStart, setCheckStart] = React.useState("");
  const [checkEnd, setCheckEnd] = React.useState("");
  const [available, setAvailable] = React.useState<AvailableDriver[] | null>(null);
  const [checking, setChecking] = React.useState(false);

  const loadSchedules = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const res = await getDriverSchedules({
        schedule_type: typeFilter || undefined,
      });
      setSchedules(res.items);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat jadwal supir.");
    } finally {
      setLoading(false);
    }
  }, [typeFilter]);

  React.useEffect(() => {
    loadSchedules();
    const now = new Date();
    now.setDate(now.getDate() + 1);
    now.setHours(8, 0, 0, 0);
    const end = new Date(now);
    end.setHours(17, 0, 0, 0);
    setCheckStart(toLocalDateTimeInputValue(now));
    setCheckEnd(toLocalDateTimeInputValue(end));
  }, [loadSchedules]);

  const handleCheck = async () => {
    if (!checkStart || !checkEnd) return;
    setChecking(true);
    setErrorMsg(null);
    try {
      const list = await getAvailableDrivers(
        toRFC3339WithOffset(checkStart),
        toRFC3339WithOffset(checkEnd)
      );
      setAvailable(list);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memeriksa ketersediaan supir.");
    } finally {
      setChecking(false);
    }
  };

  const columns = React.useMemo<ColumnDef<DriverScheduleView, unknown>[]>(
    () => [
      {
        accessorKey: "driver_name",
        header: "Supir",
        cell: ({ row }) => (
          <div>
            <p className="font-medium text-foreground">{row.original.driver_name}</p>
            <p className="font-mono text-[11px] text-muted-foreground">
              {row.original.employee_id} · SIM {row.original.sim_type || "-"}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "schedule_type",
        header: "Tipe Jadwal",
        cell: ({ row }) => <StatusBadge status={row.original.schedule_type} />,
      },
      {
        accessorKey: "start_time",
        header: "Rentang Waktu",
        cell: ({ row }) => (
          <span className="font-mono text-xs text-muted-foreground tabular-nums">
            {formatDateTimeID(row.original.start_time)} – {formatDateTimeID(row.original.end_time)}
          </span>
        ),
      },
      {
        accessorKey: "hris_ref_id",
        header: "Ref HRIS",
        cell: ({ row }) => (
          <span className="font-mono text-xs text-muted-foreground">
            {row.original.hris_ref_id || "-"}
          </span>
        ),
      },
      {
        accessorKey: "notes",
        header: "Catatan",
        cell: ({ row }) => (
          <span className="text-xs text-muted-foreground">{row.original.notes || "-"}</span>
        ),
      },
    ],
    []
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Jadwal Supir HRIS
          </h1>
          <p className="text-sm text-muted-foreground">
            Sinkronisasi SHIFT, CUTI, SAKIT, IZIN, dan OFF untuk validasi anti-bentrok.
          </p>
        </div>
        <Button variant="outline" size="sm" onClick={loadSchedules} disabled={loading}>
          <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          Muat Ulang
        </Button>
      </div>

      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="text-sm">Cek Ketersediaan Supir Internal</CardTitle>
        </CardHeader>
        <CardContent className="space-y-3">
          <div className="flex flex-wrap items-end gap-3">
            <div className="space-y-1">
              <Label htmlFor="drv-start">Mulai</Label>
              <Input id="drv-start" type="datetime-local" value={checkStart} onChange={(e) => setCheckStart(e.target.value)} />
            </div>
            <div className="space-y-1">
              <Label htmlFor="drv-end">Selesai</Label>
              <Input id="drv-end" type="datetime-local" value={checkEnd} onChange={(e) => setCheckEnd(e.target.value)} />
            </div>
            <Button variant="accent" size="sm" onClick={handleCheck} disabled={checking}>
              <Search className="h-3.5 w-3.5" />
              {checking ? "Mengecek..." : "Cek Supir Tersedia"}
            </Button>
          </div>
          {available !== null && (
            <div className="flex flex-wrap gap-2 pt-1">
              {available.length === 0 ? (
                <p className="text-xs text-muted-foreground">
                  Tidak ada supir tersedia pada rentang waktu tersebut.
                </p>
              ) : (
                available.map((d) => (
                  <DriverAvailabilityPill key={d.driver_id} driver={d} />
                ))
              )}
            </div>
          )}
        </CardContent>
      </Card>

      <div className="max-w-xs space-y-1">
        <Label htmlFor="drv-type-filter">Filter Tipe Jadwal</Label>
        <Select id="drv-type-filter" value={typeFilter} onChange={(e) => setTypeFilter(e.target.value)}>
          <option value="">Semua Tipe</option>
          <option value="SHIFT">SHIFT</option>
          <option value="LEAVE">LEAVE (Cuti)</option>
          <option value="SICK">SICK (Sakit)</option>
          <option value="PERMIT">PERMIT (Izin)</option>
          <option value="OFF">OFF</option>
        </Select>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <DataTable
        columns={columns}
        data={schedules}
        loading={loading}
        emptyMessage="Belum ada jadwal supir tersinkronisasi."
      />
    </div>
  );
}

export default function DriverSchedulePage() {
  return (
    <RouteGuard permission="view:drivers">
      <DriverScheduleContent />
    </RouteGuard>
  );
}
