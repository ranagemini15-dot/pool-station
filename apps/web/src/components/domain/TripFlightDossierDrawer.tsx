"use client";

import * as React from "react";
import Link from "next/link";
import {
  AlertTriangle,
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
  ShieldCheck,
  UserCheck,
  Wrench,
  X,
  XCircle,
  ZoomIn,
} from "lucide-react";
import { createIssue, getTripFlightDossier, resolveMediaUrl } from "@/lib/api";
import type {
  TripFlightDossier,
  TripFlightPhoto,
} from "@/lib/types";
import {
  cn,
  formatCurrencyIDR,
  formatDateTimeID,
  formatNumberID,
} from "@/lib/utils";
import { Button, buttonVariants } from "@/components/ui/button";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { StatusBadge } from "@/components/ui/StatusBadge";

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

  React.useEffect(() => {
    if (!open || !taskKind || !taskId) {
      setDossier(null);
      setErrorMsg(null);
      setIssueFeedback(null);
      setCompareMode(false);
      return;
    }
    let cancelled = false;
    setLoading(true);
    setErrorMsg(null);
    setIssueFeedback(null);
    getTripFlightDossier(taskKind, taskId)
      .then((data) => {
        if (cancelled) return;
        setDossier(data);
        const srvMs = new Date(data.server_now).getTime();
        if (!Number.isNaN(srvMs)) {
          setClockOffsetMs(srvMs - Date.now());
          setNowMs(srvMs);
        }
      })
      .catch((err) => {
        if (cancelled) return;
        setErrorMsg(
          err instanceof Error
            ? err.message
            : "Gagal memuat detail laporan perjalanan."
        );
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [open, taskKind, taskId]);

  React.useEffect(() => {
    if (!open || !dossier?.is_live_running) return;
    const timer = window.setInterval(() => {
      setNowMs(Date.now() + clockOffsetMs);
    }, 1000);
    return () => window.clearInterval(timer);
  }, [open, dossier?.is_live_running, clockOffsetMs]);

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
          dossier.attention_level === "ACTION_REQUIRED" ? "HIGH" : "MEDIUM",
        is_unsafe_to_drive: false,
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
            <Button
              variant="outline"
              size="sm"
              className="no-print"
              onClick={() => window.print()}
              disabled={!dossier}
            >
              <Printer className="h-3.5 w-3.5" />
              Cetak Laporan
            </Button>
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

                {issueFeedback && (
                  <p
                    className={cn(
                      "rounded-lg border bg-card px-3 py-1.5 text-[11px] font-semibold",
                      issueFeedback.type === "ok"
                        ? "border-status-available/30 text-status-available"
                        : "border-status-overdue/30 text-status-overdue"
                    )}
                  >
                    {issueFeedback.text}
                  </p>
                )}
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
                <MilestoneBox
                  step="1"
                  label="Jadwal"
                  time={dossier.scheduled_start}
                  done
                />
                <MilestoneBox
                  step="2"
                  label="Konfirmasi Supir"
                  time={dossier.driver_ack_at}
                  done={Boolean(dossier.driver_ack_at)}
                />
                <MilestoneBox
                  step="3"
                  label="Pre-Flight"
                  time={dossier.pre_flight.completed_at}
                  done={Boolean(dossier.pre_flight.completed_at)}
                />
                <MilestoneBox
                  step="4"
                  label="Check-Out Pool"
                  time={dossier.gate_checkout_at}
                  sub={dossier.gate_checkout_by_name}
                  done={Boolean(dossier.gate_checkout_at)}
                />
                <div
                  className={cn(
                    "rounded-lg border p-2",
                    dossier.is_live_running
                      ? "border-status-available/40 bg-status-available-soft"
                      : "border-border bg-muted/40"
                  )}
                >
                  <p className="text-[10px] font-bold text-muted-foreground">
                    5. Durasi Trip
                  </p>
                  <p
                    className={cn(
                      "mt-0.5 font-mono text-xs font-extrabold tabular-nums",
                      dossier.is_live_running
                        ? "text-status-available"
                        : "text-foreground"
                    )}
                  >
                    {dossier.is_live_running
                      ? formatLiveElapsed(dossier.effective_start_at, nowMs)
                      : formatDurationMinutes(dossier.duration_minutes)}
                  </p>
                  <p className="text-[9px] text-muted-foreground">
                    {dossier.is_live_running ? "LIVE" : "FINAL"}
                  </p>
                </div>
                <MilestoneBox
                  step="6"
                  label="Check-In Pool"
                  time={dossier.gate_returned_at}
                  sub={dossier.gate_returned_by_name}
                  done={Boolean(dossier.gate_returned_at)}
                />
                <MilestoneBox
                  step="7"
                  label="Post-Flight / Tutup"
                  time={dossier.keys_returned_at || dossier.post_flight.completed_at}
                  done={Boolean(
                    dossier.keys_returned_at || dossier.post_flight.completed_at
                  )}
                />
              </div>
            </section>

            {/* Summary Metrics Strip */}
            <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="flex items-center gap-1 text-[11px] text-muted-foreground">
                  <Gauge className="h-3.5 w-3.5" />
                  Odometer &amp; Jarak
                </p>
                <p className="mt-1 font-mono text-sm font-bold text-foreground tabular-nums">
                  {dossier.distance_km != null
                    ? `+${formatNumberID(dossier.distance_km)} km`
                    : "-"}
                </p>
                <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                  {dossier.start_odometer_km != null
                    ? formatNumberID(dossier.start_odometer_km)
                    : "-"}{" "}
                  →{" "}
                  {dossier.end_odometer_km != null
                    ? formatNumberID(dossier.end_odometer_km)
                    : "-"}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="flex items-center gap-1 text-[11px] text-muted-foreground">
                  <Fuel className="h-3.5 w-3.5" />
                  BBM Awal → Akhir
                </p>
                <p className="mt-1 font-mono text-sm font-bold text-foreground tabular-nums">
                  {dossier.start_fuel_pct != null
                    ? `${dossier.start_fuel_pct}%`
                    : "-"}{" "}
                  →{" "}
                  {dossier.end_fuel_pct != null
                    ? `${dossier.end_fuel_pct}%`
                    : "-"}
                </p>
                <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                  {fuelDelta != null
                    ? `Selisih: ${fuelDelta > 0 ? "+" : ""}${fuelDelta}%`
                    : "Belum lengkap"}
                </p>
              </div>
              <div className="rounded-lg border border-border bg-muted/40 p-3">
                <p className="flex items-center gap-1 text-[11px] text-muted-foreground">
                  <Camera className="h-3.5 w-3.5" />
                  Kelengkapan Foto
                </p>
                <p className="mt-1 font-mono text-sm font-bold text-foreground tabular-nums">
                  Pre {dossier.pre_photo_count}/5 · Post{" "}
                  {dossier.post_photo_count}/5
                </p>
                <p className="text-[10px] text-muted-foreground">
                  Tersimpan aman di MinIO
                </p>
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
                  {PHOTO_SLOT_ORDER.map((slot) => {
                    const before = preBySlot.get(slot);
                    const after = postBySlot.get(slot);
                    return (
                      <div
                        key={slot}
                        className="rounded-lg border border-border bg-muted/20 p-2.5"
                      >
                        <p className="mb-2 text-[11px] font-bold text-foreground">
                          {SLOT_LABELS[slot]}
                        </p>
                        <div className="grid grid-cols-2 gap-3">
                          <PhotoTile
                            badge="PRE-FLIGHT"
                            photo={before}
                            onZoom={(p) =>
                              setLightbox({
                                url: p.url,
                                label: `PRE-FLIGHT — ${p.label}`,
                              })
                            }
                          />
                          <PhotoTile
                            badge="POST-FLIGHT"
                            photo={after}
                            onZoom={(p) =>
                              setLightbox({
                                url: p.url,
                                label: `POST-FLIGHT — ${p.label}`,
                              })
                            }
                          />
                        </div>
                      </div>
                    );
                  })}
                </div>
              </section>
            ) : (
              <>
                {/* PHASE 1: PRE-FLIGHT */}
                <section className="rounded-xl border border-border bg-card p-4 space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div>
                      <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
                        <ClipboardCheck className="h-4 w-4 text-primary" />
                        Fase 1 · Pre-Flight (Sebelum Berangkat)
                      </h3>
                      <p className="text-[11px] text-muted-foreground tabular-nums">
                        {dossier.pre_flight.completed_at
                          ? `Diselesaikan: ${formatDateTimeID(dossier.pre_flight.completed_at)}`
                          : "Belum dilakukan"}
                        {dossier.pre_flight.odometer_km != null
                          ? ` · Odo: ${formatNumberID(dossier.pre_flight.odometer_km)} km`
                          : ""}
                        {dossier.pre_flight.fuel_level_pct != null
                          ? ` · BBM: ${dossier.pre_flight.fuel_level_pct}%`
                          : ""}
                        {dossier.pre_flight.etoll_balance != null
                          ? ` · E-Toll: ${formatCurrencyIDR(dossier.pre_flight.etoll_balance)}`
                          : ""}
                      </p>
                    </div>
                    {dossier.pre_flight.ready_confirmed && (
                      <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2.5 py-0.5 text-[11px] font-bold text-status-available">
                        <CheckCircle2 className="h-3.5 w-3.5" />
                        Pernyataan Siap Jalan Disetujui
                      </span>
                    )}
                  </div>

                  {(dossier.pre_flight.document_checklist.length > 0 ||
                    dossier.pre_flight.vehicle_checklist.length > 0) && (
                    <div className="grid gap-3 md:grid-cols-2">
                      <ChecklistBox
                        title="A. Checklist Kesiapan Dokumen"
                        items={dossier.pre_flight.document_checklist}
                      />
                      <ChecklistBox
                        title="B. Checklist Kesiapan Kendaraan"
                        items={dossier.pre_flight.vehicle_checklist}
                      />
                    </div>
                  )}

                  {dossier.pre_flight.notes && (
                    <div className="rounded-lg border border-border bg-muted/40 p-3">
                      <p className="text-[10px] font-bold uppercase text-muted-foreground">
                        Catatan Supir Sebelum Berangkat
                      </p>
                      <p className="mt-1 whitespace-pre-wrap text-foreground">
                        {dossier.pre_flight.notes}
                      </p>
                    </div>
                  )}

                  <PhotoGrid
                    photos={dossier.pre_flight.photos}
                    emptyLabel="Belum ada foto Pre-Flight yang diunggah."
                    onZoom={(p) =>
                      setLightbox({
                        url: p.url,
                        label: `PRE-FLIGHT — ${p.label}`,
                      })
                    }
                  />
                </section>

                {/* PHASE 2: POST-FLIGHT */}
                <section className="rounded-xl border border-border bg-card p-4 space-y-3">
                  <div className="flex flex-wrap items-center justify-between gap-2">
                    <div>
                      <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
                        <CheckCircle2 className="h-4 w-4 text-status-available" />
                        Fase 2 · Post-Flight / After-Flight (Setelah Selesai)
                      </h3>
                      <p className="text-[11px] text-muted-foreground tabular-nums">
                        {dossier.post_flight.completed_at
                          ? `Diselesaikan: ${formatDateTimeID(dossier.post_flight.completed_at)}`
                          : "Menunggu penyelesaian tugas"}
                        {dossier.post_flight.odometer_km != null
                          ? ` · Odo: ${formatNumberID(dossier.post_flight.odometer_km)} km`
                          : ""}
                        {dossier.post_flight.fuel_level_pct != null
                          ? ` · BBM: ${dossier.post_flight.fuel_level_pct}%`
                          : ""}
                        {dossier.post_flight.etoll_balance != null
                          ? ` · E-Toll: ${formatCurrencyIDR(dossier.post_flight.etoll_balance)}`
                          : ""}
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
                    <div
                      className={cn(
                        "rounded-lg border p-3",
                        dossier.needs_attention
                          ? "border-status-overdue/30 bg-status-overdue-soft"
                          : "border-border bg-muted/40"
                      )}
                    >
                      <p className="text-[10px] font-bold uppercase text-muted-foreground">
                        Catatan Akhir &amp; Kondisi Kendaraan Saat Selesai
                      </p>
                      <p className="mt-1 whitespace-pre-wrap text-foreground">
                        {dossier.post_flight.notes}
                      </p>
                    </div>
                  )}

                  <PhotoGrid
                    photos={dossier.post_flight.photos}
                    emptyLabel="Belum ada foto Post-Flight (menunggu supir menyelesaikan tugas)."
                    onZoom={(p) =>
                      setLightbox({
                        url: p.url,
                        label: `POST-FLIGHT — ${p.label}`,
                      })
                    }
                  />
                </section>
              </>
            )}

            {/* PHASE 3: EXPENSES & RECEIPTS */}
            <section className="rounded-xl border border-border bg-card p-4 space-y-3">
              <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
                <Receipt className="h-4 w-4 text-primary" />
                Fase 3 · Biaya Perjalanan &amp; Bon Terkait (
                {dossier.expenses.length})
              </h3>
              {dossier.expenses.length === 0 ? (
                <p className="text-muted-foreground">
                  Belum ada nota biaya (BBM, Tol, Parkir, dll.) yang terhubung ke
                  perjalanan ini.
                </p>
              ) : (
                <div className="grid gap-3 sm:grid-cols-2">
                  {dossier.expenses.map((ex) => (
                    <div
                      key={ex.id}
                      className="flex gap-3 rounded-lg border border-border bg-muted/30 p-2.5"
                    >
                      <button
                        type="button"
                        onClick={() =>
                          setLightbox({
                            url: ex.receipt_image_url,
                            label: `${ex.expense_category} — ${formatCurrencyIDR(ex.amount)}`,
                          })
                        }
                        className="group relative h-16 w-16 shrink-0 overflow-hidden rounded border border-border bg-card"
                      >
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img
                          src={resolveMediaUrl(ex.receipt_image_url)}
                          alt={ex.expense_category}
                          className="h-full w-full object-cover transition group-hover:scale-105"
                        />
                      </button>
                      <div className="min-w-0 flex-1 space-y-0.5">
                        <div className="flex items-center justify-between gap-2">
                          <span className="font-bold text-foreground">
                            {ex.expense_category}
                          </span>
                          <span className="font-mono font-bold text-primary tabular-nums">
                            {formatCurrencyIDR(ex.amount)}
                          </span>
                        </div>
                        <p className="truncate text-[11px] text-muted-foreground">
                          {ex.merchant_name || ex.description || "-"}
                        </p>
                        <p className="text-[10px] text-muted-foreground tabular-nums">
                          {formatDateTimeID(ex.expense_date)} · {ex.billed_to} ·{" "}
                          {ex.status}
                        </p>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </section>

            {/* Linked Vehicle Issues */}
            {dossier.linked_issues.length > 0 && (
              <section className="rounded-xl border border-border bg-card p-4 space-y-2.5">
                <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
                  <Wrench className="h-4 w-4 text-status-overdue" />
                  Tiket Issue Perawatan Terkait ({dossier.linked_issues.length})
                </h3>
                <div className="space-y-2">
                  {dossier.linked_issues.map((is) => (
                    <div
                      key={is.id}
                      className="flex flex-wrap items-center justify-between gap-2 rounded-lg border border-border bg-muted/30 px-3 py-2"
                    >
                      <div>
                        <p className="font-semibold text-foreground">
                          <span className="font-mono text-primary">
                            {is.issue_number}
                          </span>{" "}
                          · {is.title}
                        </p>
                        <p className="text-[10px] text-muted-foreground">
                          {is.category} · Prioritas: {is.priority} ·{" "}
                          {formatDateTimeID(is.created_at)}
                        </p>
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

      {/* Lightbox Zoom Modal */}
      {lightbox && (
        <div
          className="fixed inset-0 z-[80] flex items-center justify-center bg-black/80 p-4 backdrop-blur-xs"
          onClick={() => setLightbox(null)}
        >
          <div
            className="relative max-h-[92vh] w-full max-w-4xl overflow-hidden rounded-2xl border border-border bg-card shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between border-b border-border px-4 py-3">
              <p className="text-xs font-bold text-foreground">
                {lightbox.label}
              </p>
              <div className="flex items-center gap-2">
                <a
                  href={resolveMediaUrl(lightbox.url)}
                  target="_blank"
                  rel="noreferrer"
                  className={buttonVariants({ variant: "outline", size: "sm" })}
                >
                  <ExternalLink className="h-3.5 w-3.5" />
                  Buka Asli
                </a>
                <Button
                  variant="ghost"
                  size="icon"
                  onClick={() => setLightbox(null)}
                  aria-label="Tutup pratinjau"
                >
                  <X className="h-4 w-4" />
                </Button>
              </div>
            </div>
            <div className="flex max-h-[80vh] items-center justify-center bg-muted/40 p-4">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img
                src={resolveMediaUrl(lightbox.url)}
                alt={lightbox.label}
                className="max-h-[75vh] w-auto rounded-lg object-contain"
              />
            </div>
          </div>
        </div>
      )}
    </>
  );
}

function MilestoneBox({
  step,
  label,
  time,
  sub,
  done,
}: {
  step: string;
  label: string;
  time?: string;
  sub?: string;
  done: boolean;
}) {
  return (
    <div
      className={cn(
        "rounded-lg border p-2",
        done ? "border-primary/30 bg-accent/40" : "border-border bg-muted/30"
      )}
    >
      <p className="text-[10px] font-bold text-muted-foreground">
        {step}. {label}
      </p>
      <p className="mt-0.5 font-mono text-[11px] font-semibold text-foreground tabular-nums">
        {time ? formatDateTimeID(time) : "-"}
      </p>
      {sub && (
        <p className="truncate text-[9px] text-muted-foreground">{sub}</p>
      )}
    </div>
  );
}

function ChecklistBox({
  title,
  items,
}: {
  title: string;
  items: TripFlightDossier["pre_flight"]["document_checklist"];
}) {
  return (
    <div className="rounded-lg border border-border bg-muted/20 p-3 space-y-1.5">
      <p className="text-[11px] font-bold text-foreground">{title}</p>
      {items.length === 0 ? (
        <p className="text-[11px] text-muted-foreground">-</p>
      ) : (
        <ul className="space-y-1">
          {items.map((it) => (
            <li
              key={it.code}
              className="flex items-start gap-2 text-[11px] text-foreground"
            >
              {it.checked ? (
                <CheckCircle2 className="mt-0.5 h-3.5 w-3.5 shrink-0 text-status-available" />
              ) : (
                <XCircle className="mt-0.5 h-3.5 w-3.5 shrink-0 text-status-overdue" />
              )}
              <span className={it.checked ? "" : "font-semibold text-status-overdue"}>
                {it.label}
              </span>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

function PhotoGrid({
  photos,
  emptyLabel,
  onZoom,
}: {
  photos: TripFlightPhoto[];
  emptyLabel: string;
  onZoom: (photo: TripFlightPhoto) => void;
}) {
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
        <PhotoTile
          key={`${photo.slot}-${idx}`}
          photo={photo}
          onZoom={onZoom}
        />
      ))}
    </div>
  );
}

function PhotoTile({
  photo,
  badge,
  onZoom,
}: {
  photo?: TripFlightPhoto;
  badge?: string;
  onZoom: (photo: TripFlightPhoto) => void;
}) {
  const [imgErr, setImgErr] = React.useState(false);

  if (!photo) {
    return (
      <div className="flex h-36 flex-col items-center justify-center rounded-lg border border-dashed border-border bg-muted/30 p-2 text-center text-[10px] text-muted-foreground">
        {badge && (
          <span className="mb-1 rounded bg-muted px-1.5 py-0.5 font-bold">
            {badge}
          </span>
        )}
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
          <img
            src={resolveMediaUrl(photo.url)}
            alt={photo.label}
            onError={() => setImgErr(true)}
            className="h-full w-full object-cover transition duration-200 group-hover:scale-105"
          />
        )}
        {badge && (
          <span className="absolute left-1.5 top-1.5 rounded bg-foreground/80 px-1.5 py-0.5 text-[9px] font-bold text-background">
            {badge}
          </span>
        )}
        <span className="absolute bottom-1.5 right-1.5 flex h-6 w-6 items-center justify-center rounded-full bg-foreground/70 text-background opacity-0 transition group-hover:opacity-100">
          <ZoomIn className="h-3.5 w-3.5" />
        </span>
      </div>
      <span className="truncate px-2 py-1.5 text-[10px] font-semibold text-foreground">
        {photo.label}
      </span>
    </button>
  );
}
