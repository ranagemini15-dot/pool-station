"use client";

import * as React from "react";
import Link from "next/link";
import {
  AlertTriangle,
  ArrowLeftRight,
  BatteryCharging,
  BatteryLow,
  BatteryWarning,
  Camera,
  CheckCircle2,
  ClipboardCheck,
  Clock,
  Columns2,
  ExternalLink,
  Fuel,
  Gauge,
  ImageOff,
  Loader2,
  Printer,
  Receipt,
  ShieldAlert,
  ShieldCheck,
  TimerOff,
  UserCheck,
  Wrench,
  X,
  XCircle,
  Zap,
  ZoomIn,
} from "lucide-react";
import {
  createIssue,
  fallbackCloseTrip,
  getTripFlightDossier,
  getVehicles,
  resolveMediaUrl,
} from "@/lib/api";
import type {
  Booking,
  ImpactedBookingSummary,
  TripFlightDossier,
  TripFlightPhoto,
  Vehicle,
} from "@/lib/types";
import {
  cn,
  formatCurrencyIDR,
  formatDateTimeID,
  formatNumberID,
} from "@/lib/utils";
import { Button, buttonVariants } from "@/components/ui/button";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { CarDamageMapSvg } from "./CarDamageMapSvg";
import { useRole } from "./RoleContext";
import { SwapVehicleModal } from "./SwapVehicleModal";

const PHOTO_SLOT_ORDER: Array<TripFlightPhoto["slot"]> = [
  "FRONT",
  "LEFT",
  "BACK",
  "RIGHT",
  "ODOMETER_FUEL",
];

const SLOT_LABELS: Record<TripFlightPhoto["slot"], string> = {
  FRONT: "Depan + Plat Nomor",
  LEFT: "Samping Kiri",
  BACK: "Belakang + Plat Nomor",
  RIGHT: "Samping Kanan",
  ODOMETER_FUEL: "Odometer & BBM Bar",
  OTHER: "Foto Tambahan",
};

const FUEL_FLAG_LABELS: Record<string, string> = {
  OVER_TANK_CAPACITY: "Melebihi Kapasitas Tangki",
  LOW_EFFICIENCY_OUTLIER: "Efisiensi di Bawah Standar",
  OUTSIDE_TRIP_WINDOW: "Bon di Luar Jam Trip",
  ODOMETER_ROLLBACK: "Odometer Mundur",
  GPS_ODOMETER_MISMATCH: "Selisih Jarak GPS vs Odo > 25%",
  UNREALISTIC_CONSUMPTION: "Konsumsi BBM Tidak Wajar",
  RECEIPT_OUTSIDE_TRIP_WINDOW: "Bon di Luar Jam Trip",
};

function formatDurationMinutes(mins?: number): string {
  if (mins == null || mins < 0) return "-";
  const days = Math.floor(mins / 1440);
  const hours = Math.floor((mins % 1440) / 60);
  const rem = mins % 60;
  if (days > 0) return `${days}h ${hours}j ${rem}m`;
  if (hours > 0) return `${hours}j ${rem}m`;
  return `${rem} mnt`;
}

function formatSecondsCompact(sec?: number): string {
  if (sec == null || sec <= 0) return "0 mnt";
  const hrs = Math.floor(sec / 3600);
  const mins = Math.floor((sec % 3600) / 60);
  const rem = sec % 60;
  if (hrs > 0) return `${hrs}j ${mins}m`;
  if (mins > 0) return `${mins}m ${rem}d`;
  return `${rem} dtk`;
}

function formatLiveElapsed(startIso: string | undefined, nowMs: number): string {
  if (!startIso) return "-";
  const startMs = new Date(startIso).getTime();
  if (Number.isNaN(startMs)) return "-";
  const totalSec = Math.max(0, Math.floor((nowMs - startMs) / 1000));
  const days = Math.floor(totalSec / 86400);
  const hrs = Math.floor((totalSec % 86400) / 3600);
  const mins = Math.floor((totalSec % 3600) / 60);
  const secs = totalSec % 60;
  const pad = (n: number) => String(n).padStart(2, "0");
  if (days > 0) return `${days}h ${pad(hrs)}:${pad(mins)}:${pad(secs)}`;
  return `${pad(hrs)}:${pad(mins)}:${pad(secs)}`;
}

function basisLabel(basis: TripFlightDossier["duration_basis"]): string {
  switch (basis) {
    case "GATE_TO_GATE":
      return "Jam Check-Out → Check-In Security";
    case "START_TO_FINISH":
      return "Jam Mulai → Selesai Tugas (Server)";
    case "LIVE_RUNNING":
      return "Berjalan Live (Jam Server — tahan baterai habis)";
    default:
      return "Fallback Jadwal (tidak ada log aktual)";
  }
}

interface TripFlightDossierDrawerProps {
  open: boolean;
  onClose: () => void;
  taskKind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT" | null;
  taskId: string | null;
  onIssueCreated?: () => void;
}

export function TripFlightDossierDrawer({
  open,
  onClose,
  taskKind,
  taskId,
  onIssueCreated,
}: TripFlightDossierDrawerProps) {
  const { role } = useRole();
  const canFallbackClose =
    role === "ADMIN_GA" || role === "SUPER_ADMIN" || role === "SECURITY";

  const [dossier, setDossier] = React.useState<TripFlightDossier | null>(null);
  const [loading, setLoading] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [compareMode, setCompareMode] = React.useState(false);
  const [lightbox, setLightbox] = React.useState<{
    url: string;
    label: string;
  } | null>(null);
  const [clockOffsetMs, setClockOffsetMs] = React.useState(0);
  const [nowMs, setNowMs] = React.useState(() => Date.now());
  const [creatingIssue, setCreatingIssue] = React.useState(false);
  const [issueFeedback, setIssueFeedback] = React.useState<{
    type: "ok" | "err";
    text: string;
  } | null>(null);

  // Fallback Close dialog state
  const [fbOpen, setFbOpen] = React.useState(false);
  const [fbReason, setFbReason] = React.useState("");
  const [fbOdo, setFbOdo] = React.useState("");
  const [fbFuel, setFbFuel] = React.useState("");
  const [fbNotes, setFbNotes] = React.useState("");
  const [fbClearance, setFbClearance] = React.useState<
    "GO" | "GO_WITH_DEFECT" | "NO_GO"
  >("GO");
  const [fbBusy, setFbBusy] = React.useState(false);

  // Swap Unit modal state for Impacted Bookings 48h
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [swapTarget, setSwapTarget] = React.useState<Booking | null>(null);

  const loadDossier = React.useCallback(async () => {
    if (!taskKind || !taskId) return;
    setLoading(true);
    setErrorMsg(null);
    try {
      const data = await getTripFlightDossier(taskKind, taskId);
      setDossier(data);
      const srvMs = new Date(data.server_now).getTime();
      if (!Number.isNaN(srvMs)) {
        setClockOffsetMs(srvMs - Date.now());
        setNowMs(srvMs);
      }
    } catch (err) {
      setErrorMsg(
        err instanceof Error
          ? err.message
          : "Gagal memuat detail laporan perjalanan."
      );
    } finally {
      setLoading(false);
    }
  }, [taskKind, taskId]);

  React.useEffect(() => {
    if (!open || !taskKind || !taskId) {
      setDossier(null);
      setErrorMsg(null);
      setIssueFeedback(null);
      setCompareMode(false);
      setFbOpen(false);
      return;
    }
    loadDossier();
  }, [open, taskKind, taskId, loadDossier]);

  React.useEffect(() => {
    if (!open || !dossier?.is_live_running) return;
    const timer = window.setInterval(() => {
      setNowMs(Date.now() + clockOffsetMs);
    }, 1000);
    return () => window.clearInterval(timer);
  }, [open, dossier?.is_live_running, clockOffsetMs]);

  const handleOpenSwap = async (imp: ImpactedBookingSummary) => {
    if (!dossier) return;
    if (vehicles.length === 0) {
      try {
        const res = await getVehicles({ limit: 100 });
        setVehicles(res.items);
      } catch {
        // leave empty
      }
    }
    setSwapTarget({
      id: imp.id,
      tenant_id: "",
      booking_code: imp.booking_code,
      requester_id: "",
      vehicle_id: dossier.vehicle_id || "",
      pickup_pool_id: "",
      trip_purpose: "OPERASIONAL",
      driver_mode: "INTERNAL_DRIVER",
      destination: imp.destination,
      passenger_count: 1,
      start_time: imp.start_time,
      end_time: imp.end_time,
      blocked_range: "",
      status: imp.status as Booking["status"],
      is_emergency: false,
      created_at: imp.start_time,
      updated_at: imp.start_time,
    });
  };

  const handleConfirmFallbackClose = async () => {
    if (!dossier || fbReason.trim().length < 5) return;
    setFbBusy(true);
    setIssueFeedback(null);
    try {
      const updated = await fallbackCloseTrip(
        dossier.task_kind,
        dossier.task_id,
        {
          fallback_close_reason: fbReason.trim(),
          end_odometer_km: fbOdo ? Number(fbOdo) : undefined,
          end_fuel_pct: fbFuel ? Number(fbFuel) : undefined,
          end_notes: fbNotes.trim() || undefined,
          driver_clearance_status: fbClearance,
        }
      );
      setDossier(updated);
      setFbOpen(false);
      setFbReason("");
      setFbOdo("");
      setFbFuel("");
      setFbNotes("");
      setIssueFeedback({
        type: "ok",
        text: "Perjalanan berhasil ditutup darurat (Fallback Close) dan tercatat di Audit Log.",
      });
      onIssueCreated?.();
    } catch (err) {
      setIssueFeedback({
        type: "err",
        text:
          err instanceof Error
            ? err.message
            : "Gagal menutup darurat perjalanan.",
      });
    } finally {
      setFbBusy(false);
    }
  };

  const handleCreateIssueFromSnag = async () => {
    if (!dossier || !dossier.vehicle_id) return;
    setCreatingIssue(true);
    setIssueFeedback(null);
    try {
      const kwText =
        dossier.attention_keywords.length > 0
          ? ` (${dossier.attention_keywords.slice(0, 3).join(", ")})`
          : "";
      const notesDesc = [
        `Temuan dari laporan perjalanan ${dossier.task_code} — Supir: ${dossier.driver_name}.`,
        dossier.start_notes ? `Catatan Pre-Flight: ${dossier.start_notes}` : "",
        dossier.end_notes ? `Catatan Post-Flight: ${dossier.end_notes}` : "",
        dossier.failed_checklist_items.length > 0
          ? `Checklist gagal: ${dossier.failed_checklist_items.join(", ")}`
          : "",
      ]
        .filter(Boolean)
        .join("\n");
      const postUrls = dossier.post_flight.photos.map((p) => p.url);
      const created = await createIssue({
        vehicle_id: dossier.vehicle_id,
        booking_id:
          dossier.task_kind === "POOL_BOOKING" ? dossier.task_id : undefined,
        source: "DRIVER_REPORT",
        category: "MECHANICAL",
        title: `Perlu Pengecekan ${dossier.plate_number || dossier.vehicle_label}${kwText}`,
        description: notesDesc,
        priority:
          dossier.driver_clearance_status === "NO_GO" ||
          dossier.attention_level === "ACTION_REQUIRED"
            ? "HIGH"
            : "MEDIUM",
        is_unsafe_to_drive: dossier.driver_clearance_status === "NO_GO",
        odometer_km: dossier.end_odometer_km ?? dossier.start_odometer_km,
        photo_urls: postUrls,
      });
      setIssueFeedback({
        type: "ok",
        text: `Tiket perawatan ${created.issue_number} berhasil dibuat dari laporan ini.`,
      });
      setDossier((prev) =>
        prev
          ? {
              ...prev,
              linked_issues: [
                {
                  id: created.id,
                  issue_number: created.issue_number,
                  title: created.title,
                  category: created.category,
                  priority: created.priority,
                  status: created.status,
                  is_unsafe_to_drive: created.is_unsafe_to_drive,
                  created_at: created.created_at,
                },
                ...prev.linked_issues,
              ],
            }
          : prev
      );
      onIssueCreated?.();
    } catch (err) {
      setIssueFeedback({
        type: "err",
        text:
          err instanceof Error
            ? err.message
            : "Gagal membuat tiket issue perawatan.",
      });
    } finally {
      setCreatingIssue(false);
    }
  };

  const preBySlot = React.useMemo(() => {
    const m = new Map<TripFlightPhoto["slot"], TripFlightPhoto>();
    for (const p of dossier?.pre_flight.photos ?? []) {
      if (!m.has(p.slot)) m.set(p.slot, p);
    }
    return m;
  }, [dossier?.pre_flight.photos]);

  const postBySlot = React.useMemo(() => {
    const m = new Map<TripFlightPhoto["slot"], TripFlightPhoto>();
    for (const p of dossier?.post_flight.photos ?? []) {
      if (!m.has(p.slot)) m.set(p.slot, p);
    }
    return m;
  }, [dossier?.post_flight.photos]);

  const fuelDelta =
    dossier?.start_fuel_pct != null && dossier?.end_fuel_pct != null
      ? dossier.end_fuel_pct - dossier.start_fuel_pct
      : null;

  return (
    <>
      <DrawerModal
        open={open}
        onClose={onClose}
        title={
          dossier
            ? `Logbook Perjalanan · ${dossier.task_code}`
            : "Laporan Pre-Flight & Post-Flight"
        }
        description={
          dossier
            ? `${dossier.vehicle_label} · ${dossier.driver_name} → ${dossier.destination}`
            : "Memuat dossier lengkap inspeksi, foto MinIO, timeline, dan catatan supir..."
        }
        size="xl"
        footer={
          <div className="flex w-full flex-wrap items-center justify-between gap-2">
            <div className="no-print flex flex-wrap items-center gap-2">
              <Button
                variant="outline"
                size="sm"
                onClick={() => window.print()}
                disabled={!dossier}
              >
                <Printer className="h-3.5 w-3.5" />
                Cetak Laporan
              </Button>
              {dossier && dossier.is_live_running && canFallbackClose && (
                <Button
                  variant="destructive"
                  size="sm"
                  onClick={() => setFbOpen(true)}
                >
                  <BatteryLow className="h-3.5 w-3.5" />
                  Tutup Darurat (Fallback Close)
                </Button>
              )}
            </div>
            <Button variant="outline" size="sm" onClick={onClose}>
              Tutup
            </Button>
          </div>
        }
      >
        {loading && (
          <div className="flex flex-col items-center justify-center gap-2 py-16 text-xs text-muted-foreground">
            <Loader2 className="h-6 w-6 animate-spin text-primary" />
            <span>Memuat dossier Pre/Post-Flight &amp; URL foto MinIO...</span>
          </div>
        )}

        {errorMsg && !loading && (
          <div className="rounded-xl border border-status-overdue/30 bg-status-overdue-soft p-4 text-xs text-status-overdue">
            {errorMsg}
          </div>
        )}

        {dossier && !loading && (
          <div className="space-y-5 text-xs">
            {/* Header Badges */}
            <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-border bg-muted/40 p-3.5">
              <div className="flex flex-wrap items-center gap-2">
                <span
                  className={cn(
                    "inline-flex items-center gap-1 rounded-md border px-2 py-0.5 text-[11px] font-bold",
                    dossier.task_kind === "POOL_BOOKING"
                      ? "border-status-booked/30 bg-status-booked-soft text-status-booked"
                      : "border-status-due-soon/30 bg-status-due-soon-soft text-status-due-soon"
                  )}
                >
                  {dossier.task_kind === "POOL_BOOKING" ? (
                    <>
                      <ShieldCheck className="h-3.5 w-3.5" />
                      Mobil Pool
                    </>
                  ) : (
                    <>
                      <UserCheck className="h-3.5 w-3.5" />
                      Non-Pool Direksi
                    </>
                  )}
                </span>
                <StatusBadge status={dossier.status} />
                {dossier.driver_clearance_status && (
                  <span
                    className={cn(
                      "rounded-full px-2.5 py-0.5 text-[10px] font-extrabold",
                      dossier.driver_clearance_status === "NO_GO"
                        ? "bg-status-overdue-soft text-status-overdue"
                        : dossier.driver_clearance_status === "GO_WITH_DEFECT"
                          ? "bg-status-due-soon-soft text-status-due-soon"
                          : "bg-status-available-soft text-status-available"
                    )}
                  >
                    MEL: {dossier.driver_clearance_status}
                  </span>
                )}
                {dossier.gate_pass_qr && (
                  <span className="rounded border border-border bg-card px-2 py-0.5 font-mono text-[11px] font-semibold text-primary tabular-nums">
                    QR: {dossier.gate_pass_qr}
                  </span>
                )}
              </div>
              <div className="text-right">
                <p className="font-mono text-sm font-bold text-foreground tabular-nums">
                  {dossier.is_live_running
                    ? formatLiveElapsed(dossier.effective_start_at, nowMs)
                    : formatDurationMinutes(dossier.duration_minutes)}
                </p>
                <p className="text-[10px] text-muted-foreground">
                  {basisLabel(dossier.duration_basis)}
                </p>
              </div>
            </div>

            {issueFeedback && (
              <p
                className={cn(
                  "rounded-lg border bg-card px-3 py-2 text-[11px] font-semibold",
                  issueFeedback.type === "ok"
                    ? "border-status-available/30 text-status-available"
                    : "border-status-overdue/30 text-status-overdue"
                )}
              >
                {issueFeedback.text}
              </p>
            )}

            {/* Fallback Close Audit Banner */}
            {dossier.fallback_close_reason && (
              <div className="rounded-xl border border-status-due-soon/40 bg-status-due-soon-soft p-3.5 text-xs">
                <p className="flex items-center gap-1.5 font-bold text-status-due-soon">
                  <BatteryLow className="h-4 w-4" />
                  Ditutup Darurat (Fallback Close)
                </p>
                <p className="mt-1 text-foreground">
                  Alasan: <strong>{dossier.fallback_close_reason}</strong>
                  {dossier.closed_by_fallback_name
                    ? ` · Oleh: ${dossier.closed_by_fallback_name}`
                    : ""}
                </p>
              </div>
            )}

            {/* Active Warranties Banner */}
            {dossier.active_warranties?.length > 0 && (
              <div className="rounded-xl border border-primary/30 bg-accent p-3.5 space-y-1.5">
                <p className="flex items-center gap-1.5 text-xs font-bold text-primary">
                  <ShieldCheck className="h-4 w-4" />
                  Garansi Aktif Terdeteksi — Cek Sebelum Bayar Bengkel Luar!
                </p>
                <ul className="space-y-1 text-[11px] text-foreground">
                  {dossier.active_warranties.map((w) => (
                    <li key={w.id} className="tabular-nums">
                      <strong>{w.coverage_type}</strong> ({w.component_category}) ·{" "}
                      {w.provider_name} · Berlaku s/d {w.valid_until_date}
                      {w.valid_until_km != null
                        ? ` / ${formatNumberID(w.valid_until_km)} km`
                        : ""}
                    </li>
                  ))}
                </ul>
              </div>
            )}

            {/* Impacted Bookings 48h Banner */}
            {dossier.impacted_bookings?.length > 0 && (
              <div className="rounded-xl border border-status-overdue/40 bg-status-overdue-soft p-3.5 space-y-2">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <p className="flex items-center gap-1.5 text-xs font-bold text-status-overdue">
                    <ShieldAlert className="h-4 w-4" />
                    Booking Terdampak 48 Jam ke Depan ({dossier.impacted_bookings.length})
                  </p>
                  <Link
                    href="/maintenance"
                    className={buttonVariants({
                      variant: "outline",
                      size: "sm",
                    })}
                  >
                    <Wrench className="h-3.5 w-3.5" />
                    Buat Work Order
                  </Link>
                </div>
                <div className="space-y-1.5">
                  {dossier.impacted_bookings.map((b) => (
                    <div
                      key={b.id}
                      className="flex flex-wrap items-center justify-between gap-2 rounded-lg border border-border bg-card px-3 py-2"
                    >
                      <div>
                        <p className="font-mono font-bold text-primary tabular-nums">
                          {b.booking_code} · {b.requester_name}
                        </p>
                        <p className="text-[10px] text-muted-foreground tabular-nums">
                          {formatDateTimeID(b.start_time)} → {b.destination}
                        </p>
                      </div>
                      <Button
                        size="sm"
                        variant="outline-teal"
                        onClick={() => handleOpenSwap(b)}
                      >
                        <ArrowLeftRight className="h-3.5 w-3.5" />
                        Swap Unit
                      </Button>
                    </div>
                  ))}
                </div>
              </div>
            )}

            {/* Maintenance Attention / Snagging Banner */}
            {dossier.needs_attention && (
              <div
                className={cn(
                  "rounded-xl border p-4 space-y-2.5",
                  dossier.attention_level === "ACTION_REQUIRED"
                    ? "border-status-overdue/40 bg-status-overdue-soft"
                    : "border-status-due-soon/40 bg-status-due-soon-soft"
                )}
              >
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <div className="space-y-1">
                    <p
                      className={cn(
                        "flex items-center gap-1.5 text-sm font-bold",
                        dossier.attention_level === "ACTION_REQUIRED"
                          ? "text-status-overdue"
                          : "text-status-due-soon"
                      )}
                    >
                      <AlertTriangle className="h-4 w-4 shrink-0" />
                      Perlu Perhatian Perawatan (Snagging Report)
                    </p>
                    <p className="text-foreground/90">
                      {dossier.attention_summary}
                    </p>
                    {dossier.attention_keywords.length > 0 && (
                      <div className="flex flex-wrap gap-1 pt-0.5">
                        {dossier.attention_keywords.map((kw) => (
                          <span
                            key={kw}
                            className="rounded-full border border-status-overdue/30 bg-card px-2 py-0.5 text-[10px] font-bold uppercase text-status-overdue"
                          >
                            {kw}
                          </span>
                        ))}
                      </div>
                    )}
                    {dossier.failed_checklist_items.length > 0 && (
                      <p className="text-[11px] font-semibold text-status-overdue">
                        Item ceklist tidak normal:{" "}
                        {dossier.failed_checklist_items.join(", ")}
                      </p>
                    )}
                  </div>

                  <div className="no-print flex shrink-0 flex-wrap gap-2">
                    {dossier.vehicle_id ? (
                      <Button
                        size="sm"
                        variant="destructive"
                        disabled={creatingIssue}
                        onClick={handleCreateIssueFromSnag}
                      >
                        <Wrench className="h-3.5 w-3.5" />
                        {creatingIssue
                          ? "Membuat Tiket..."
                          : "Buat Tiket Issue Perawatan"}
                      </Button>
                    ) : (
                      <Link
                        href="/issues"
                        className={buttonVariants({
                          variant: "outline",
                          size: "sm",
                        })}
                      >
                        <Wrench className="h-3.5 w-3.5" />
                        Catat di Menu Issue
                      </Link>
                    )}
                  </div>
                </div>
              </div>
            )}

            {/* Aviation 7-Milestone Flight Log Timeline */}
            <section className="rounded-xl border border-border bg-card p-4 space-y-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <h3 className="flex items-center gap-1.5 text-xs font-bold uppercase tracking-wide text-foreground">
                  <Clock className="h-4 w-4 text-primary" />
                  Timeline Penerbangan / Perjalanan (7 Milestone)
                </h3>
                <span className="inline-flex items-center gap-1 rounded-full bg-accent px-2 py-0.5 text-[10px] font-semibold text-primary">
                  <BatteryWarning className="h-3 w-3" />
                  Dihitung dari timestamp server (tahan HP mati / baterai habis)
                </span>
              </div>
              <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4 lg:grid-cols-7">
                <MilestoneBox step="1" label="Jadwal" time={dossier.scheduled_start} done />
                <MilestoneBox step="2" label="Konfirmasi Supir" time={dossier.driver_ack_at} done={Boolean(dossier.driver_ack_at)} />
                <MilestoneBox step="3" label="Pre-Flight" time={dossier.pre_flight.completed_at} done={Boolean(dossier.pre_flight.completed_at)} />
                <MilestoneBox step="4" label="Check-Out Pool" time={dossier.gate_checkout_at} sub={dossier.gate_checkout_by_name} done={Boolean(dossier.gate_checkout_at)} />
                <div
                  className={cn(
                    "rounded-lg border p-2",
                    dossier.is_live_running
                      ? "border-status-available/40 bg-status-available-soft"
                      : "border-border bg-muted/40"
                  )}
                >
                  <p className="text-[10px] font-bold text-muted-foreground">5. Durasi Trip</p>
                  <p className={cn("mt-0.5 font-mono text-xs font-extrabold tabular-nums", dossier.is_live_running ? "text-status-available" : "text-foreground")}>
                    {dossier.is_live_running
                      ? formatLiveElapsed(dossier.effective_start_at, nowMs)
                      : formatDurationMinutes(dossier.duration_minutes)}
                  </p>
                  <p className="text-[9px] text-muted-foreground">{dossier.is_live_running ? "LIVE" : "FINAL"}</p>
                </div>
                <MilestoneBox step="6" label="Check-In Pool" time={dossier.gate_returned_at} sub={dossier.gate_returned_by_name} done={Boolean(dossier.gate_returned_at)} />
                <MilestoneBox step="7" label="Post-Flight / Tutup" time={dossier.keys_returned_at || dossier.post_flight.completed_at} done={Boolean(dossier.keys_returned_at || dossier.post_flight.completed_at)} />
              </div>

              {/* Time & Telemetry Decomposition Strip */}
              <div className="grid grid-cols-2 gap-2.5 border-t border-border pt-3 sm:grid-cols-4">
                <div className="rounded-lg bg-muted/40 p-2.5">
                  <p className="text-[10px] text-muted-foreground">Moving vs Standby</p>
                  <p className="font-mono text-xs font-bold text-foreground tabular-nums">
                    {formatSecondsCompact(dossier.moving_duration_sec)} / {formatSecondsCompact(dossier.standby_duration_sec)}
                  </p>
                </div>
                <div className="rounded-lg bg-muted/40 p-2.5">
                  <p className="text-[10px] text-muted-foreground">Telemetry Coverage</p>
                  <p className="font-mono text-xs font-bold text-foreground tabular-nums">
                    {dossier.telemetry_coverage_pct != null ? `${dossier.telemetry_coverage_pct.toFixed(1)}%` : "-"}
                  </p>
                </div>
                <div className={cn("rounded-lg p-2.5", dossier.battery_loss_detected ? "bg-status-overdue-soft" : "bg-muted/40")}>
                  <p className="flex items-center gap-1 text-[10px] text-muted-foreground">
                    {dossier.last_device_is_charging ? (
                      <BatteryCharging className="h-3 w-3 text-status-available" />
                    ) : dossier.battery_loss_detected ? (
                      <BatteryLow className="h-3 w-3 text-status-overdue" />
                    ) : null}
                    Baterai Perangkat
                  </p>
                  <p className={cn("font-mono text-xs font-bold tabular-nums", dossier.battery_loss_detected ? "text-status-overdue" : "text-foreground")}>
                    {dossier.last_device_battery_pct != null ? `${dossier.last_device_battery_pct}%` : "-"}
                    {dossier.battery_loss_detected ? " · Sinyal Putus" : ""}
                  </p>
                </div>
                <div className={cn("rounded-lg p-2.5", dossier.fatigue_warning ? "bg-status-maintenance-soft" : "bg-muted/40")}>
                  <p className="flex items-center gap-1 text-[10px] text-muted-foreground">
                    <Zap className={cn("h-3 w-3", dossier.fatigue_warning ? "text-status-maintenance" : "text-muted-foreground")} />
                    Fatigue Guard (24j)
                  </p>
                  <p className={cn("font-mono text-xs font-bold tabular-nums", dossier.fatigue_warning ? "text-status-maintenance" : "text-foreground")}>
                    {dossier.work_hours_24h.toFixed(1)}j kerja
                    {dossier.rest_hours_since_last != null ? ` · ${dossier.rest_hours_since_last.toFixed(1)}j rehat` : ""}
                  </p>
                </div>
              </div>
              {dossier.fatigue_warning && dossier.fatigue_reason && (
                <p className="rounded-lg border border-status-maintenance/30 bg-status-maintenance-soft px-3 py-1.5 text-[11px] font-semibold text-status-maintenance">
                  Peringatan Fatigue Guard: {dossier.fatigue_reason}
                </p>
              )}
            </section>

            {/* Anti-Pencil-Whipping & Roadworthiness Integrity */}
            <div className="flex flex-wrap items-center gap-2">
              {dossier.preflight_declaration && (
                <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2.5 py-1 text-[11px] font-bold text-status-available">
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  Signed Roadworthiness Statement
                  {dossier.preflight_declared_at ? ` · ${formatDateTimeID(dossier.preflight_declared_at)}` : ""}
                </span>
              )}
              {dossier.acknowledged_open_issue_ids?.length > 0 && (
                <span className="inline-flex items-center gap-1 rounded-full bg-accent px-2.5 py-1 text-[11px] font-semibold text-primary tabular-nums">
                  {dossier.acknowledged_open_issue_ids.length} Open Defect Diakui Supir
                </span>
              )}
              {dossier.pencil_whipping_suspected && (
                <span className="inline-flex items-center gap-1 rounded-full border border-status-due-soon/40 bg-status-due-soon-soft px-2.5 py-1 text-[11px] font-bold text-status-due-soon tabular-nums">
                  <TimerOff className="h-3.5 w-3.5" />
                  Indikasi Ceklist Terlalu Cepat ({dossier.preflight_duration_sec} dtk &lt; 20 dtk)
                </span>
              )}
            </div>

            {/* Summary Metrics Strip */}
            <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="flex items-center gap-1 text-[11px] text-muted-foreground">
                  <Gauge className="h-3.5 w-3.5" />
                  Odometer &amp; Jarak
                </p>
                <p className="mt-1 font-mono text-sm font-bold text-foreground tabular-nums">
                  {dossier.delta_km != null
                    ? `${dossier.delta_km >= 0 ? "+" : ""}${formatNumberID(dossier.delta_km)} km`
                    : dossier.distance_km != null
                      ? `+${formatNumberID(dossier.distance_km)} km`
                      : "-"}
                </p>
                <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                  {dossier.start_odometer_km != null ? formatNumberID(dossier.start_odometer_km) : "-"} →{" "}
                  {dossier.end_odometer_km != null ? formatNumberID(dossier.end_odometer_km) : "-"}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="flex items-center gap-1 text-[11px] text-muted-foreground">
                  <Fuel className="h-3.5 w-3.5" />
                  BBM &amp; Efisiensi
                </p>
                <p className="mt-1 font-mono text-sm font-bold text-foreground tabular-nums">
                  {dossier.km_per_liter != null ? `${dossier.km_per_liter.toFixed(1)} km/L` : `${dossier.start_fuel_pct ?? "-"}% → ${dossier.end_fuel_pct ?? "-"}%`}
                </p>
                <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                  {dossier.cost_per_km != null
                    ? `${formatCurrencyIDR(dossier.cost_per_km)}/km`
                    : fuelDelta != null
                      ? `BBM: ${fuelDelta > 0 ? "+" : ""}${fuelDelta}%`
                      : "Belum lengkap"}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="flex items-center gap-1 text-[11px] text-muted-foreground">
                  <Camera className="h-3.5 w-3.5" />
                  Kelengkapan Foto
                </p>
                <p className="mt-1 font-mono text-sm font-bold text-foreground tabular-nums">
                  Pre {dossier.pre_photo_count}/5 · Post {dossier.post_photo_count}/5
                </p>
                <p className="text-[10px] text-muted-foreground">Tersimpan aman di MinIO</p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="flex items-center gap-1 text-[11px] text-muted-foreground">
                  <Receipt className="h-3.5 w-3.5" />
                  Biaya &amp; Bon Trip
                </p>
                <p className="mt-1 font-mono text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(dossier.expense_total)}
                </p>
                <p className="text-[10px] text-muted-foreground tabular-nums">
                  {dossier.expense_count} nota terlampir
                </p>
              </div>
            </div>

            {/* Fuel / Odometer Anomaly Flags */}
            {dossier.fuel_anomaly_flags?.length > 0 && (
              <div className="flex flex-wrap items-center gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5">
                <Fuel className="h-4 w-4 text-status-overdue" />
                <span className="font-bold text-status-overdue">Anomali Odometer/BBM:</span>
                {dossier.fuel_anomaly_flags.map((flag) => (
                  <span
                    key={flag}
                    className="rounded-full bg-card px-2 py-0.5 text-[10px] font-bold text-status-overdue"
                  >
                    {FUEL_FLAG_LABELS[flag] || flag}
                  </span>
                ))}
              </div>
            )}

            {/* Integrated Distance & Fuel Efficiency Analytics (Printable) */}
            {dossier.fuel_efficiency_analytics && (() => {
              const fa = dossier.fuel_efficiency_analytics;
              return (
                <div className="rounded-xl border border-border bg-card p-4 space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div className="flex items-center gap-2">
                      <Fuel className="h-4 w-4 text-primary" />
                      <h3 className="text-xs font-bold text-foreground">
                        Analitik Jarak &amp; Efisiensi BBM
                      </h3>
                    </div>
                    <div className="flex flex-wrap items-center gap-1.5">
                      <StatusBadge
                        status={
                          fa.tank_adjusted_status === "OK" ? "AVAILABLE" : "DUE_SOON"
                        }
                        label={
                          fa.tank_adjusted_status === "OK"
                            ? "Tank-Adjusted Valid"
                            : "Data Tangki Kurang"
                        }
                      />
                      {fa.full_to_full_status === "OK" && (
                        <StatusBadge status="COMPLETED" label="Full-to-Full Valid" />
                      )}
                    </div>
                  </div>

                  <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
                    <div className="rounded-lg border border-border bg-muted/30 p-2.5">
                      <p className="text-[10px] font-medium text-muted-foreground">
                        Jarak Odometer vs GPS
                      </p>
                      <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                        {fa.odometer_delta_km != null
                          ? `${formatNumberID(fa.odometer_delta_km)} km`
                          : "-"}
                      </p>
                      <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                        {fa.gps_distance_km != null
                          ? `GPS: ${fa.gps_distance_km.toFixed(1)} km${
                              fa.distance_variance_pct != null
                                ? ` (Δ ${fa.distance_variance_pct.toFixed(1)}%)`
                                : ""
                            }`
                          : fa.gps_point_count < 2
                            ? "Tracking nonaktif / titik < 2"
                            : "GPS belum tersedia"}
                      </p>
                    </div>

                    <div className="rounded-lg border border-border bg-muted/30 p-2.5">
                      <p className="text-[10px] font-medium text-muted-foreground">
                        Biaya BBM Kas (Cash-Out)
                      </p>
                      <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                        {fa.cash_out_fuel_cost_per_km != null
                          ? `${formatCurrencyIDR(fa.cash_out_fuel_cost_per_km)}/km`
                          : "-"}
                      </p>
                      <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                        {fa.raw_km_per_liter != null
                          ? `Mentah: ${fa.raw_km_per_liter.toFixed(2)} km/L · ${fa.total_fuel_liters.toFixed(2)} L`
                          : `${formatCurrencyIDR(fa.total_fuel_cost_idr)}`}
                      </p>
                    </div>

                    <div className="rounded-lg border border-border bg-muted/30 p-2.5">
                      <p className="text-[10px] font-medium text-muted-foreground">
                        Total Biaya Perjalanan
                      </p>
                      <p className="mt-0.5 font-mono text-sm font-bold text-foreground tabular-nums">
                        {fa.cash_out_total_cost_per_km != null
                          ? `${formatCurrencyIDR(fa.cash_out_total_cost_per_km)}/km`
                          : "-"}
                      </p>
                      <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                        Total: {formatCurrencyIDR(fa.total_trip_cost_idr)}
                      </p>
                    </div>

                    <div className="rounded-lg border border-primary/25 bg-accent/40 p-2.5">
                      <p className="text-[10px] font-semibold text-primary">
                        Efisiensi Terkoreksi Tangki
                      </p>
                      <p className="mt-0.5 font-mono text-sm font-bold text-primary tabular-nums">
                        {fa.tank_adjusted_status === "OK" &&
                        fa.tank_adjusted_km_per_liter != null
                          ? `${fa.tank_adjusted_km_per_liter.toFixed(2)} km/L`
                          : "INSUFFICIENT_DATA"}
                      </p>
                      <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                        {fa.tank_adjusted_cost_per_km != null
                          ? `${formatCurrencyIDR(fa.tank_adjusted_cost_per_km)}/km · ~${(fa.estimated_liters_used ?? 0).toFixed(1)} L`
                          : "Lengkapi tangki & % BBM"}
                      </p>
                    </div>
                  </div>

                  {fa.full_to_full_status === "OK" &&
                    fa.full_to_full_km_per_liter != null && (
                      <p className="rounded-lg border border-status-available/30 bg-status-available-soft px-3 py-2 text-[11px] font-medium text-status-available tabular-nums">
                        Metode <strong>Full-to-Full</strong>:{" "}
                        <strong>{fa.full_to_full_km_per_liter.toFixed(2)} km/L</strong>
                        {fa.full_to_full_cost_per_km != null
                          ? ` (${formatCurrencyIDR(fa.full_to_full_cost_per_km)}/km)`
                          : ""}
                      </p>
                    )}

                  {fa.tank_remaining_note && (
                    <p className="rounded-lg border border-status-booked/25 bg-status-booked-soft px-3 py-2 text-[11px] text-status-booked">
                      {fa.tank_remaining_note}
                    </p>
                  )}
                </div>
              );
            })()}

            {/* 2D Car Damage Map (Read-Only SVG) */}
            <CarDamageMapSvg
              preflightPins={dossier.pre_flight.damage_pins ?? []}
              postflightPins={dossier.post_flight.damage_pins ?? []}
              onSelectPhoto={(url, label) => setLightbox({ url, label })}
            />

            {/* Compare Toggle */}
            <div className="no-print flex flex-wrap items-center justify-between gap-2">
              <p className="text-[11px] text-muted-foreground">
                Klik foto untuk memperbesar resolusi penuh dari object storage MinIO.
              </p>
              <Button
                variant={compareMode ? "default" : "outline"}
                size="sm"
                onClick={() => setCompareMode((v) => !v)}
              >
                <Columns2 className="h-3.5 w-3.5" />
                {compareMode
                  ? "Tampilan Terpisah Pre / Post"
                  : "Bandingkan Sebelum vs Sesudah"}
              </Button>
            </div>

            {compareMode ? (
              <section className="rounded-xl border border-border bg-card p-4 space-y-3">
                <h3 className="text-xs font-bold uppercase tracking-wide text-foreground">
                  Perbandingan Visual Pre-Flight vs Post-Flight (5 Sudut)
                </h3>
                <div className="space-y-3">
                  {PHOTO_SLOT_ORDER.map((slot) => (
                    <div key={slot} className="rounded-lg border border-border bg-muted/20 p-2.5">
                      <p className="mb-2 text-[11px] font-bold text-foreground">{SLOT_LABELS[slot]}</p>
                      <div className="grid grid-cols-2 gap-3">
                        <PhotoTile badge="PRE-FLIGHT" photo={preBySlot.get(slot)} onZoom={(p) => setLightbox({ url: p.url, label: `PRE-FLIGHT — ${p.label}` })} />
                        <PhotoTile badge="POST-FLIGHT" photo={postBySlot.get(slot)} onZoom={(p) => setLightbox({ url: p.url, label: `POST-FLIGHT — ${p.label}` })} />
                      </div>
                    </div>
                  ))}
                </div>
              </section>
            ) : (
              <>
                <section className="rounded-xl border border-border bg-card p-4 space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div>
                      <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
                        <ClipboardCheck className="h-4 w-4 text-primary" />
                        Fase 1 · Pre-Flight (Sebelum Berangkat)
                      </h3>
                      <p className="text-[11px] text-muted-foreground tabular-nums">
                        {dossier.pre_flight.completed_at ? `Diselesaikan: ${formatDateTimeID(dossier.pre_flight.completed_at)}` : "Belum dilakukan"}
                        {dossier.pre_flight.odometer_km != null ? ` · Odo: ${formatNumberID(dossier.pre_flight.odometer_km)} km` : ""}
                        {dossier.pre_flight.fuel_level_pct != null ? ` · BBM: ${dossier.pre_flight.fuel_level_pct}%` : ""}
                        {dossier.pre_flight.etoll_balance != null ? ` · E-Toll: ${formatCurrencyIDR(dossier.pre_flight.etoll_balance)}` : ""}
                      </p>
                    </div>
                    {dossier.pre_flight.ready_confirmed && (
                      <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2.5 py-0.5 text-[11px] font-bold text-status-available">
                        <CheckCircle2 className="h-3.5 w-3.5" />
                        Pernyataan Siap Jalan Disetujui
                      </span>
                    )}
                  </div>

                  {(dossier.pre_flight.document_checklist.length > 0 || dossier.pre_flight.vehicle_checklist.length > 0) && (
                    <div className="grid gap-3 md:grid-cols-2">
                      <ChecklistBox title="A. Checklist Kesiapan Dokumen" items={dossier.pre_flight.document_checklist} />
                      <ChecklistBox title="B. Checklist Kesiapan Kendaraan" items={dossier.pre_flight.vehicle_checklist} />
                    </div>
                  )}

                  {dossier.pre_flight.notes && (
                    <div className="rounded-lg border border-border bg-muted/40 p-3">
                      <p className="text-[10px] font-bold uppercase text-muted-foreground">Catatan Supir Sebelum Berangkat</p>
                      <p className="mt-1 whitespace-pre-wrap text-foreground">{dossier.pre_flight.notes}</p>
                    </div>
                  )}

                  <PhotoGrid photos={dossier.pre_flight.photos} emptyLabel="Belum ada foto Pre-Flight yang diunggah." onZoom={(p) => setLightbox({ url: p.url, label: `PRE-FLIGHT — ${p.label}` })} />
                </section>

                <section className="rounded-xl border border-border bg-card p-4 space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div>
                      <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
                        <CheckCircle2 className="h-4 w-4 text-status-available" />
                        Fase 2 · Post-Flight / After-Flight (Setelah Selesai)
                      </h3>
                      <p className="text-[11px] text-muted-foreground tabular-nums">
                        {dossier.post_flight.completed_at ? `Diselesaikan: ${formatDateTimeID(dossier.post_flight.completed_at)}` : "Menunggu penyelesaian tugas"}
                        {dossier.post_flight.odometer_km != null ? ` · Odo: ${formatNumberID(dossier.post_flight.odometer_km)} km` : ""}
                        {dossier.post_flight.fuel_level_pct != null ? ` · BBM: ${dossier.post_flight.fuel_level_pct}%` : ""}
                        {dossier.post_flight.etoll_balance != null ? ` · E-Toll: ${formatCurrencyIDR(dossier.post_flight.etoll_balance)}` : ""}
                      </p>
                    </div>
                    {dossier.post_flight.ready_confirmed && (
                      <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2.5 py-0.5 text-[11px] font-bold text-status-available">
                        <CheckCircle2 className="h-3.5 w-3.5" />
                        Konfirmasi Tutup Tugas Lengkap
                      </span>
                    )}
                  </div>

                  {dossier.post_flight.notes && (
                    <div className={cn("rounded-lg border p-3", dossier.needs_attention ? "border-status-overdue/30 bg-status-overdue-soft" : "border-border bg-muted/40")}>
                      <p className="text-[10px] font-bold uppercase text-muted-foreground">Catatan Akhir &amp; Kondisi Kendaraan Saat Selesai</p>
                      <p className="mt-1 whitespace-pre-wrap text-foreground">{dossier.post_flight.notes}</p>
                    </div>
                  )}

                  <PhotoGrid photos={dossier.post_flight.photos} emptyLabel="Belum ada foto Post-Flight (menunggu supir menyelesaikan tugas)." onZoom={(p) => setLightbox({ url: p.url, label: `POST-FLIGHT — ${p.label}` })} />
                </section>
              </>
            )}

            {/* Expenses */}
            <section className="rounded-xl border border-border bg-card p-4 space-y-3">
              <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
                <Receipt className="h-4 w-4 text-primary" />
                Fase 3 · Biaya Perjalanan &amp; Bon Terkait ({dossier.expenses.length})
              </h3>
              {dossier.expenses.length === 0 ? (
                <p className="text-muted-foreground">Belum ada nota biaya (BBM, Tol, Parkir, dll.) yang terhubung ke perjalanan ini.</p>
              ) : (
                <div className="grid gap-3 sm:grid-cols-2">
                  {dossier.expenses.map((ex) => (
                    <div key={ex.id} className="flex gap-3 rounded-lg border border-border bg-muted/30 p-2.5">
                      <button
                        type="button"
                        onClick={() => setLightbox({ url: ex.receipt_image_url, label: `${ex.expense_category} — ${formatCurrencyIDR(ex.amount)}` })}
                        className="group relative h-16 w-16 shrink-0 overflow-hidden rounded border border-border bg-card"
                      >
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img src={resolveMediaUrl(ex.receipt_image_url)} alt={ex.expense_category} className="h-full w-full object-cover transition group-hover:scale-105" />
                      </button>
                      <div className="min-w-0 flex-1 space-y-0.5">
                        <div className="flex items-center justify-between gap-2">
                          <span className="font-bold text-foreground">{ex.expense_category}</span>
                          <span className="font-mono font-bold text-primary tabular-nums">{formatCurrencyIDR(ex.amount)}</span>
                        </div>
                        <p className="truncate text-[11px] text-muted-foreground">{ex.merchant_name || ex.description || "-"}</p>
                        <p className="text-[10px] text-muted-foreground tabular-nums">{formatDateTimeID(ex.expense_date)} · {ex.billed_to} · {ex.status}</p>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </section>

            {/* Linked Issues */}
            {dossier.linked_issues.length > 0 && (
              <section className="rounded-xl border border-border bg-card p-4 space-y-2.5">
                <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
                  <Wrench className="h-4 w-4 text-status-overdue" />
                  Tiket Issue Perawatan Terkait ({dossier.linked_issues.length})
                </h3>
                <div className="space-y-2">
                  {dossier.linked_issues.map((is) => (
                    <div key={is.id} className="flex flex-wrap items-center justify-between gap-2 rounded-lg border border-border bg-muted/30 px-3 py-2">
                      <div>
                        <p className="font-semibold text-foreground">
                          <span className="font-mono text-primary">{is.issue_number}</span> · {is.title}
                        </p>
                        <p className="text-[10px] text-muted-foreground">{is.category} · Prioritas: {is.priority} · {formatDateTimeID(is.created_at)}</p>
                      </div>
                      <StatusBadge status={is.status} />
                    </div>
                  ))}
                </div>
              </section>
            )}
          </div>
        )}
      </DrawerModal>

      {/* Fallback Close ConfirmDialog */}
      <ConfirmDialog
        open={fbOpen}
        onClose={() => setFbOpen(false)}
        onConfirm={handleConfirmFallbackClose}
        loading={fbBusy}
        title="Tutup Darurat Perjalanan (Fallback Close)"
        description="Gunakan hanya jika HP supir mati total (0%) sehingga supir tidak dapat menutup Post-Flight sendiri. Aksi ini tercatat permanen di Audit Log."
        confirmLabel="Tutup Darurat Sekarang"
        destructive
      >
        <div className="space-y-3 text-xs">
          <div className="space-y-1">
            <Label htmlFor="fb-reason">Alasan Tutup Darurat (Wajib, min. 5 karakter) *</Label>
            <Textarea
              id="fb-reason"
              value={fbReason}
              onChange={(e) => setFbReason(e.target.value)}
              placeholder="Contoh: HP supir mati total 0% di jalan, kendaraan sudah tiba di pool pukul 21.15 WIB."
              required
            />
          </div>
          <div className="grid grid-cols-2 gap-2">
            <div className="space-y-1">
              <Label htmlFor="fb-odo">Odometer Akhir (Opsional)</Label>
              <Input id="fb-odo" type="number" value={fbOdo} onChange={(e) => setFbOdo(e.target.value)} placeholder="km" />
            </div>
            <div className="space-y-1">
              <Label htmlFor="fb-fuel">BBM Akhir % (Opsional)</Label>
              <Input id="fb-fuel" type="number" min={0} max={100} value={fbFuel} onChange={(e) => setFbFuel(e.target.value)} placeholder="0-100" />
            </div>
          </div>
          <div className="space-y-1">
            <Label htmlFor="fb-mel">Status Kelaikan Unit (MEL)</Label>
            <Select id="fb-mel" value={fbClearance} onChange={(e) => setFbClearance(e.target.value as "GO" | "GO_WITH_DEFECT" | "NO_GO")}>
              <option value="GO">GO — Aman &amp; Kembali Tersedia</option>
              <option value="GO_WITH_DEFECT">GO_WITH_DEFECT — Tersedia + Buat Issue</option>
              <option value="NO_GO">NO_GO — Kunci ke Maintenance</option>
            </Select>
          </div>
          <div className="space-y-1">
            <Label htmlFor="fb-notes">Catatan Kondisi Unit (Opsional)</Label>
            <Input id="fb-notes" value={fbNotes} onChange={(e) => setFbNotes(e.target.value)} placeholder="Mis. Unit utuh diterima di pos security" />
          </div>
        </div>
      </ConfirmDialog>

      {/* Swap Vehicle Modal for impacted 48h bookings */}
      <SwapVehicleModal
        open={Boolean(swapTarget)}
        onClose={() => setSwapTarget(null)}
        booking={swapTarget}
        vehicles={vehicles}
        onSuccess={() => {
          setSwapTarget(null);
          loadDossier();
          onIssueCreated?.();
        }}
      />

      {/* Lightbox Zoom Modal */}
      {lightbox && (
        <div
          className="fixed inset-0 z-[80] flex items-center justify-center bg-foreground/80 p-4 backdrop-blur-xs"
          onClick={() => setLightbox(null)}
        >
          <div
            className="relative max-h-[92vh] w-full max-w-4xl overflow-hidden rounded-2xl border border-border bg-card shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between border-b border-border px-4 py-3">
              <p className="text-xs font-bold text-foreground">{lightbox.label}</p>
              <div className="flex items-center gap-2">
                <a href={resolveMediaUrl(lightbox.url)} target="_blank" rel="noreferrer" className={buttonVariants({ variant: "outline", size: "sm" })}>
                  <ExternalLink className="h-3.5 w-3.5" />
                  Buka Asli
                </a>
                <Button variant="ghost" size="icon" onClick={() => setLightbox(null)} aria-label="Tutup pratinjau">
                  <X className="h-4 w-4" />
                </Button>
              </div>
            </div>
            <div className="flex max-h-[80vh] items-center justify-center bg-muted/40 p-4">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={resolveMediaUrl(lightbox.url)} alt={lightbox.label} className="max-h-[75vh] w-auto rounded-lg object-contain" />
            </div>
          </div>
        </div>
      )}
    </>
  );
}

function MilestoneBox({ step, label, time, sub, done }: { step: string; label: string; time?: string; sub?: string; done: boolean }) {
  return (
    <div className={cn("rounded-lg border p-2", done ? "border-primary/30 bg-accent/40" : "border-border bg-muted/30")}>
      <p className="text-[10px] font-bold text-muted-foreground">{step}. {label}</p>
      <p className="mt-0.5 font-mono text-[11px] font-semibold text-foreground tabular-nums">{time ? formatDateTimeID(time) : "-"}</p>
      {sub && <p className="truncate text-[9px] text-muted-foreground">{sub}</p>}
    </div>
  );
}

function ChecklistBox({ title, items }: { title: string; items: TripFlightDossier["pre_flight"]["document_checklist"] }) {
  return (
    <div className="rounded-lg border border-border bg-muted/20 p-3 space-y-1.5">
      <p className="text-[11px] font-bold text-foreground">{title}</p>
      {items.length === 0 ? (
        <p className="text-[11px] text-muted-foreground">-</p>
      ) : (
        <ul className="space-y-1">
          {items.map((it) => (
            <li key={it.code} className="flex items-start gap-2 text-[11px] text-foreground">
              {it.checked ? (
                <CheckCircle2 className="mt-0.5 h-3.5 w-3.5 shrink-0 text-status-available" />
              ) : (
                <XCircle className="mt-0.5 h-3.5 w-3.5 shrink-0 text-status-overdue" />
              )}
              <span className={it.checked ? "" : "font-semibold text-status-overdue"}>{it.label}</span>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

function PhotoGrid({ photos, emptyLabel, onZoom }: { photos: TripFlightPhoto[]; emptyLabel: string; onZoom: (photo: TripFlightPhoto) => void }) {
  if (photos.length === 0) {
    return (
      <div className="flex items-center gap-2 rounded-lg border border-dashed border-border bg-muted/20 p-4 text-xs text-muted-foreground">
        <ImageOff className="h-4 w-4 shrink-0" />
        <span>{emptyLabel}</span>
      </div>
    );
  }
  return (
    <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-5">
      {photos.map((photo, idx) => (
        <PhotoTile key={`${photo.slot}-${idx}`} photo={photo} onZoom={onZoom} />
      ))}
    </div>
  );
}

function PhotoTile({ photo, badge, onZoom }: { photo?: TripFlightPhoto; badge?: string; onZoom: (photo: TripFlightPhoto) => void }) {
  const [imgErr, setImgErr] = React.useState(false);

  if (!photo) {
    return (
      <div className="flex h-36 flex-col items-center justify-center rounded-lg border border-dashed border-border bg-muted/30 p-2 text-center text-[10px] text-muted-foreground">
        {badge && <span className="mb-1 rounded bg-muted px-1.5 py-0.5 font-bold">{badge}</span>}
        <ImageOff className="mb-1 h-4 w-4" />
        Belum ada foto
      </div>
    );
  }

  return (
    <button
      type="button"
      onClick={() => onZoom(photo)}
      className="group relative flex flex-col overflow-hidden rounded-lg border border-border bg-card text-left transition hover:border-primary"
    >
      <div className="relative h-32 w-full overflow-hidden bg-muted/40">
        {imgErr ? (
          <div className="flex h-full w-full flex-col items-center justify-center p-2 text-center text-[10px] text-status-overdue">
            <ImageOff className="mb-1 h-4 w-4" />
            Gagal memuat foto
          </div>
        ) : (
          /* eslint-disable-next-line @next/next/no-img-element */
          <img src={resolveMediaUrl(photo.url)} alt={photo.label} onError={() => setImgErr(true)} className="h-full w-full object-cover transition duration-200 group-hover:scale-105" />
        )}
        {badge && (
          <span className="absolute left-1.5 top-1.5 rounded bg-foreground/80 px-1.5 py-0.5 text-[9px] font-bold text-card">{badge}</span>
        )}
        <span className="absolute bottom-1.5 right-1.5 flex h-6 w-6 items-center justify-center rounded-full bg-foreground/70 text-card opacity-0 transition group-hover:opacity-100">
          <ZoomIn className="h-3.5 w-3.5" />
        </span>
      </div>
      <span className="truncate px-2 py-1.5 text-[10px] font-semibold text-foreground">{photo.label}</span>
    </button>
  );
}
