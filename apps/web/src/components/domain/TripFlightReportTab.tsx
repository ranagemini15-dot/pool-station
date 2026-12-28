"use client";

import * as React from "react";
import {
  AlertTriangle,
  BatteryLow,
  Camera,
  Car,
  CheckCircle2,
  ChevronRight,
  Clock,
  Fuel,
  RefreshCw,
  Search,
  ShieldAlert,
  TimerOff,
  UserCheck,
  Zap,
} from "lucide-react";
import { getTripFlightReports } from "@/lib/api";
import type {
  TripFlightReportItem,
  TripFlightReportSummary,
} from "@/lib/types";
import {
  cn,
  formatCurrencyIDR,
  formatDateTimeID,
  formatNumberID,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { TripFlightDossierDrawer } from "./TripFlightDossierDrawer";

function formatDurationMinutes(mins?: number): string {
  if (mins == null || mins < 0) return "-";
  const days = Math.floor(mins / 1440);
  const hours = Math.floor((mins % 1440) / 60);
  const rem = mins % 60;
  if (days > 0) return `${days}h ${hours}j ${rem}m`;
  if (hours > 0) return `${hours}j ${rem}m`;
  return `${rem} mnt`;
}

function formatLiveElapsed(startIso: string | undefined, nowMs: number): string {
  if (!startIso) return "-";
  const startMs = new Date(startIso).getTime();
  if (Number.isNaN(startMs)) return "-";
  const totalSec = Math.max(0, Math.floor((nowMs - startMs) / 1000));
  const hrs = Math.floor(totalSec / 3600);
  const mins = Math.floor((totalSec % 3600) / 60);
  const secs = totalSec % 60;
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${pad(hrs)}:${pad(mins)}:${pad(secs)}`;
}

export function TripFlightReportTab() {
  const [items, setItems] = React.useState<TripFlightReportItem[]>([]);
  const [summary, setSummary] = React.useState<TripFlightReportSummary>({
    total_trips: 0,
    active_live_trips: 0,
    completed_trips: 0,
    attention_trips: 0,
    exception_trips: 0,
    no_go_trips: 0,
    battery_loss_trips: 0,
    total_distance_km: 0,
    total_duration_minutes: 0,
    total_expenses: 0,
  });
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [kindFilter, setKindFilter] = React.useState<
    "ALL" | "POOL_BOOKING" | "DRIVER_ASSIGNMENT"
  >("ALL");
  const [statusFilter, setStatusFilter] = React.useState<
    "ALL" | "ATTENTION" | "ACTIVE" | "COMPLETED"
  >("ALL");
  const [melFilter, setMelFilter] = React.useState<
    "ALL" | "GO" | "GO_WITH_DEFECT" | "NO_GO"
  >("ALL");
  const [exceptionsOnly, setExceptionsOnly] = React.useState(false);
  const [search, setSearch] = React.useState("");
  const [clockOffsetMs, setClockOffsetMs] = React.useState(0);
  const [nowMs, setNowMs] = React.useState(() => Date.now());
  const [selected, setSelected] = React.useState<{
    kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
    id: string;
  } | null>(null);

  const load = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const data = await getTripFlightReports({
        kind: kindFilter,
        status: statusFilter,
        mel_status: melFilter,
        exceptions_only: exceptionsOnly,
        search,
        limit: 120,
      });
      setItems(data.items ?? []);
      setSummary(data.summary);
      const srvMs = new Date(data.server_now).getTime();
      if (!Number.isNaN(srvMs)) {
        setClockOffsetMs(srvMs - Date.now());
        setNowMs(srvMs);
      }
    } catch (err) {
      setErrorMsg(
        err instanceof Error
          ? err.message
          : "Gagal memuat laporan perjalanan Pre/Post-Flight."
      );
    } finally {
      setLoading(false);
    }
  }, [kindFilter, statusFilter, melFilter, exceptionsOnly, search]);

  React.useEffect(() => {
    load();
  }, [load]);

  const hasLive = items.some((it) => it.is_live_running);
  React.useEffect(() => {
    if (!hasLive) return;
    const t = window.setInterval(() => {
      setNowMs(Date.now() + clockOffsetMs);
    }, 1000);
    return () => window.clearInterval(t);
  }, [hasLive, clockOffsetMs]);

  return (
    <div className="space-y-4">
      {/* KPI Strip */}
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <Card>
          <CardContent className="p-4">
            <p className="text-[11px] font-medium text-muted-foreground">
              Total Logbook Perjalanan
            </p>
            <p className="mt-1 font-heading text-2xl font-bold text-foreground tabular-nums">
              {formatNumberID(summary.total_trips)}
            </p>
            <p className="text-[11px] text-muted-foreground tabular-nums">
              {summary.completed_trips} selesai ·{" "}
              {formatDurationMinutes(summary.total_duration_minutes)}
            </p>
          </CardContent>
        </Card>

        <Card>
          <CardContent className="p-4">
            <p className="flex items-center gap-1 text-[11px] font-medium text-muted-foreground">
              <Clock className="h-3.5 w-3.5 text-status-available" />
              Sedang Berjalan (Live)
            </p>
            <p className="mt-1 font-heading text-2xl font-bold text-status-available tabular-nums">
              {formatNumberID(summary.active_live_trips)}
            </p>
            <p className="text-[11px] text-muted-foreground">
              Dihitung jam server (tahan HP mati)
            </p>
          </CardContent>
        </Card>

        <Card>
          <CardContent className="p-4">
            <p className="flex items-center gap-1 text-[11px] font-medium text-muted-foreground">
              <ShieldAlert className="h-3.5 w-3.5 text-status-overdue" />
              Perlu Tinjauan GA (Exception)
            </p>
            <p className="mt-1 font-heading text-2xl font-bold text-status-overdue tabular-nums">
              {formatNumberID(summary.exception_trips)}
            </p>
            <p className="text-[11px] text-muted-foreground tabular-nums">
              {summary.no_go_trips} NO-GO · {summary.battery_loss_trips} low-battery
            </p>
          </CardContent>
        </Card>

        <Card>
          <CardContent className="p-4">
            <p className="text-[11px] font-medium text-muted-foreground">
              Total Jarak &amp; Biaya Trip
            </p>
            <p className="mt-1 font-heading text-2xl font-bold text-foreground tabular-nums">
              {formatNumberID(summary.total_distance_km)} km
            </p>
            <p className="text-[11px] text-muted-foreground tabular-nums">
              Bon: {formatCurrencyIDR(summary.total_expenses)}
            </p>
          </CardContent>
        </Card>
      </div>

      {/* Filters */}
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap items-center gap-2">
          <div className="relative w-64 sm:w-72">
            <Search className="pointer-events-none absolute left-2.5 top-2.5 h-4 w-4 text-muted-foreground" />
            <Input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Cari kode trip, supir, plat, tujuan..."
              className="h-9 pl-8 text-xs"
            />
          </div>
          <Button
            type="button"
            variant={exceptionsOnly ? "destructive" : "outline"}
            size="sm"
            onClick={() => setExceptionsOnly((v) => !v)}
            className="h-9 gap-1.5"
          >
            <AlertTriangle className="h-3.5 w-3.5" />
            Perlu Tinjauan GA
            <span
              className={cn(
                "rounded-full px-1.5 py-0 text-[10px] font-bold tabular-nums",
                exceptionsOnly
                  ? "bg-card/20 text-card"
                  : "bg-status-overdue-soft text-status-overdue"
              )}
            >
              {summary.exception_trips}
            </span>
          </Button>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <Select
            value={melFilter}
            onChange={(e) =>
              setMelFilter(
                e.target.value as "ALL" | "GO" | "GO_WITH_DEFECT" | "NO_GO"
              )
            }
            className="h-9 w-40 text-xs"
          >
            <option value="ALL">Semua MEL</option>
            <option value="GO">GO — Layak</option>
            <option value="GO_WITH_DEFECT">GO + Defect</option>
            <option value="NO_GO">NO_GO — Dikunci</option>
          </Select>
          <Select
            value={kindFilter}
            onChange={(e) =>
              setKindFilter(
                e.target.value as "ALL" | "POOL_BOOKING" | "DRIVER_ASSIGNMENT"
              )
            }
            className="h-9 w-36 text-xs"
          >
            <option value="ALL">Semua Jenis</option>
            <option value="POOL_BOOKING">Mobil Pool</option>
            <option value="DRIVER_ASSIGNMENT">Non-Pool</option>
          </Select>
          <Select
            value={statusFilter}
            onChange={(e) =>
              setStatusFilter(
                e.target.value as "ALL" | "ATTENTION" | "ACTIVE" | "COMPLETED"
              )
            }
            className="h-9 w-40 text-xs"
          >
            <option value="ALL">Semua Status</option>
            <option value="ACTIVE">Live ({summary.active_live_trips})</option>
            <option value="ATTENTION">Anomali</option>
            <option value="COMPLETED">Selesai Saja</option>
          </Select>
          <Button variant="outline" size="sm" onClick={load} disabled={loading}>
            <RefreshCw
              className={cn("h-3.5 w-3.5", loading && "animate-spin")}
            />
          </Button>
        </div>
      </div>

      {errorMsg && (
        <div className="rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-xs text-status-overdue">
          {errorMsg}
        </div>
      )}

      {/* Table */}
      <div className="overflow-x-auto rounded-xl border border-border bg-card">
        <table className="w-full text-left text-xs">
          <thead className="border-b border-border bg-muted/60 text-muted-foreground">
            <tr>
              <th className="px-4 py-2.5 font-semibold">Trip &amp; Supir</th>
              <th className="px-4 py-2.5 font-semibold">Unit &amp; Tujuan</th>
              <th className="px-4 py-2.5 font-semibold">
                Check-Out / Check-In
              </th>
              <th className="px-4 py-2.5 font-semibold">Durasi</th>
              <th className="px-4 py-2.5 font-semibold">Foto MinIO</th>
              <th className="px-4 py-2.5 font-semibold">MEL &amp; Anomali</th>
              <th className="px-4 py-2.5 font-semibold">Status</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-border">
            {loading ? (
              <tr>
                <td
                  colSpan={7}
                  className="px-4 py-10 text-center text-muted-foreground"
                >
                  Memuat laporan Pre/Post-Flight...
                </td>
              </tr>
            ) : items.length === 0 ? (
              <tr>
                <td
                  colSpan={7}
                  className="px-4 py-10 text-center text-muted-foreground"
                >
                  {exceptionsOnly
                    ? "Tidak ada perjalanan yang memerlukan tinjauan anomali saat ini."
                    : "Belum ada laporan perjalanan sesuai filter ini."}
                </td>
              </tr>
            ) : (
              items.map((it) => (
                <tr
                  key={`${it.task_kind}-${it.task_id}`}
                  onClick={() =>
                    setSelected({ kind: it.task_kind, id: it.task_id })
                  }
                  className={cn(
                    "cursor-pointer transition-colors hover:bg-accent/40",
                    it.driver_clearance_status === "NO_GO"
                      ? "bg-status-overdue-soft/40"
                      : it.is_exception && "bg-status-due-soon-soft/20"
                  )}
                >
                  <td className="px-4 py-3">
                    <div className="flex items-center gap-1.5">
                      <span
                        className={cn(
                          "inline-flex items-center gap-0.5 rounded border px-1.5 py-0 text-[9px] font-bold",
                          it.task_kind === "POOL_BOOKING"
                            ? "border-status-booked/30 bg-status-booked-soft text-status-booked"
                            : "border-status-due-soon/30 bg-status-due-soon-soft text-status-due-soon"
                        )}
                      >
                        {it.task_kind === "POOL_BOOKING" ? (
                          <Car className="h-2.5 w-2.5" />
                        ) : (
                          <UserCheck className="h-2.5 w-2.5" />
                        )}
                        {it.task_kind === "POOL_BOOKING" ? "POOL" : "NON-POOL"}
                      </span>
                      <span className="font-mono text-[11px] font-bold text-primary tabular-nums">
                        {it.task_code}
                      </span>
                    </div>
                    <p className="mt-0.5 font-semibold text-foreground">
                      {it.driver_name}
                    </p>
                    <p className="text-[10px] text-muted-foreground">
                      Pemohon: {it.requester_name}
                    </p>
                  </td>
                  <td className="px-4 py-3">
                    <p className="font-semibold text-foreground">
                      {it.vehicle_label}
                    </p>
                    <p className="max-w-[180px] truncate text-[11px] text-muted-foreground">
                      {it.destination}
                    </p>
                  </td>
                  <td className="whitespace-nowrap px-4 py-3 font-mono text-[11px] tabular-nums">
                    <p className="text-foreground">
                      Out:{" "}
                      {it.gate_checkout_at
                        ? formatDateTimeID(it.gate_checkout_at)
                        : it.task_started_at
                          ? formatDateTimeID(it.task_started_at)
                          : "-"}
                    </p>
                    <p className="text-muted-foreground">
                      In:{" "}
                      {it.gate_returned_at
                        ? formatDateTimeID(it.gate_returned_at)
                        : it.task_completed_at
                          ? formatDateTimeID(it.task_completed_at)
                          : it.is_live_running
                            ? "Sedang jalan"
                            : "-"}
                    </p>
                  </td>
                  <td className="whitespace-nowrap px-4 py-3 tabular-nums">
                    <p
                      className={cn(
                        "font-mono font-bold",
                        it.is_live_running
                          ? "text-status-available"
                          : "text-foreground"
                      )}
                    >
                      {it.is_live_running
                        ? formatLiveElapsed(it.effective_start_at, nowMs)
                        : formatDurationMinutes(it.duration_minutes)}
                    </p>
                    <p className="text-[10px] text-muted-foreground">
                      {it.distance_km != null
                        ? `+${formatNumberID(it.distance_km)} km`
                        : it.is_live_running
                          ? "LIVE"
                          : "-"}
                    </p>
                  </td>
                  <td className="whitespace-nowrap px-4 py-3 tabular-nums">
                    <div className="flex flex-col gap-1">
                      <span
                        className={cn(
                          "inline-flex w-fit items-center gap-1 rounded px-1.5 py-0.5 text-[10px] font-bold",
                          it.pre_photo_count >= 5
                            ? "bg-status-available-soft text-status-available"
                            : "bg-muted text-muted-foreground"
                        )}
                      >
                        <Camera className="h-2.5 w-2.5" />
                        Pre {it.pre_photo_count}/5
                      </span>
                      <span
                        className={cn(
                          "inline-flex w-fit items-center gap-1 rounded px-1.5 py-0.5 text-[10px] font-bold",
                          it.post_photo_count >= 5
                            ? "bg-status-available-soft text-status-available"
                            : "bg-muted text-muted-foreground"
                        )}
                      >
                        <Camera className="h-2.5 w-2.5" />
                        Post {it.post_photo_count}/5
                      </span>
                    </div>
                  </td>
                  <td className="max-w-[240px] px-4 py-3">
                    <div className="flex flex-wrap gap-1">
                      {it.driver_clearance_status === "NO_GO" && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-overdue-soft px-2 py-0.5 text-[10px] font-bold text-status-overdue">
                          <AlertTriangle className="h-2.5 w-2.5" />
                          NO_GO
                        </span>
                      )}
                      {it.driver_clearance_status === "GO_WITH_DEFECT" && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-due-soon-soft px-2 py-0.5 text-[10px] font-bold text-status-due-soon">
                          <AlertTriangle className="h-2.5 w-2.5" />
                          GO + Defect
                        </span>
                      )}
                      {it.driver_clearance_status === "GO" &&
                        !it.is_exception && (
                          <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2 py-0.5 text-[10px] font-bold text-status-available">
                            <CheckCircle2 className="h-2.5 w-2.5" />
                            GO
                          </span>
                        )}
                      {it.battery_loss_detected && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-overdue-soft px-2 py-0.5 text-[10px] font-bold text-status-overdue">
                          <BatteryLow className="h-2.5 w-2.5" />
                          Low-Battery
                        </span>
                      )}
                      {it.pencil_whipping_suspected && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-due-soon-soft px-2 py-0.5 text-[10px] font-bold text-status-due-soon">
                          <TimerOff className="h-2.5 w-2.5" />
                          Cek &lt;20d
                        </span>
                      )}
                      {(it.fuel_anomaly_flags?.length ?? 0) > 0 && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-overdue-soft px-2 py-0.5 text-[10px] font-bold text-status-overdue">
                          <Fuel className="h-2.5 w-2.5" />
                          Anomali BBM
                        </span>
                      )}
                      {it.fatigue_warning && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-maintenance-soft px-2 py-0.5 text-[10px] font-bold text-status-maintenance">
                          <Zap className="h-2.5 w-2.5" />
                          Fatigue
                        </span>
                      )}
                      {it.fallback_close_reason && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-muted px-2 py-0.5 text-[10px] font-bold text-muted-foreground">
                          Fallback Close
                        </span>
                      )}
                      {!it.is_exception && !it.driver_clearance_status && (
                        <span className="inline-flex items-center gap-1 text-[10px] font-medium text-status-available">
                          <CheckCircle2 className="h-3 w-3" />
                          Aman
                        </span>
                      )}
                    </div>
                    {(it.end_notes || it.start_notes) && (
                      <p className="mt-1 truncate text-[10px] text-muted-foreground">
                        {it.end_notes || it.start_notes}
                      </p>
                    )}
                  </td>
                  <td className="px-4 py-3">
                    <div className="flex items-center justify-between gap-2">
                      <StatusBadge status={it.status} />
                      <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground" />
                    </div>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      <TripFlightDossierDrawer
        open={Boolean(selected)}
        onClose={() => setSelected(null)}
        taskKind={selected?.kind ?? null}
        taskId={selected?.id ?? null}
        onIssueCreated={load}
      />
    </div>
  );
}
