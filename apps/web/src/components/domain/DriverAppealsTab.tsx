"use client";

import * as React from "react";
import {
  AlertCircle,
  Car,
  CheckCircle2,
  Gavel,
  UserCheck,
  UserRound,
  XCircle,
} from "lucide-react";
import {
  ApiClientError,
  getAvailableDrivers,
  reviewDriverAppeal,
} from "@/lib/api";
import type { AvailableDriver, DriverAppealItem } from "@/lib/types";
import { cn, formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import { DriverAvailabilityPill } from "@/components/domain/DriverAvailabilityPill";

const APPEAL_CATEGORY_LABEL: Record<string, string> = {
  LEAVE_PLAN: "Rencana Cuti / Izin",
  OTHER_TASK: "Bentrok Tugas Lain",
  HEALTH: "Kondisi Kesehatan",
  PERSONAL_URGENT: "Urusan Pribadi Mendesak",
  OTHER: "Alasan Lainnya",
};

const APPEAL_STATUS_META: Record<
  DriverAppealItem["ack_status"],
  { label: string; cls: string }
> = {
  APPEALED: {
    label: "Menunggu Review",
    cls: "border-status-maintenance/40 bg-status-maintenance-soft text-status-maintenance",
  },
  APPEAL_APPROVED: {
    label: "Banding Disetujui",
    cls: "border-status-available/40 bg-status-available-soft text-status-available",
  },
  APPEAL_REJECTED: {
    label: "Banding Ditolak",
    cls: "border-status-overdue/40 bg-status-overdue-soft text-status-overdue",
  },
};

interface DriverAppealsTabProps {
  appeals: DriverAppealItem[];
  loading: boolean;
  canReview: boolean;
  onReviewed: (message: string) => Promise<void>;
}

export function DriverAppealsTab({
  appeals,
  loading,
  canReview,
  onReviewed,
}: DriverAppealsTabProps) {
  const [statusFilter, setStatusFilter] = React.useState<
    "APPEALED" | "ALL" | "APPEAL_APPROVED" | "APPEAL_REJECTED"
  >("APPEALED");

  const [selected, setSelected] = React.useState<DriverAppealItem | null>(null);
  const [decision, setDecision] = React.useState<"APPROVED" | "REJECTED">(
    "APPROVED"
  );
  const [replacementDriverId, setReplacementDriverId] = React.useState("");
  const [availDrivers, setAvailDrivers] = React.useState<AvailableDriver[]>([]);
  const [loadingDrivers, setLoadingDrivers] = React.useState(false);
  const [reviewNotes, setReviewNotes] = React.useState("");
  const [submitting, setSubmitting] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const filtered = React.useMemo(() => {
    if (statusFilter === "ALL") return appeals;
    return appeals.filter((a) => a.ack_status === statusFilter);
  }, [appeals, statusFilter]);

  const pendingCount = React.useMemo(
    () => appeals.filter((a) => a.ack_status === "APPEALED").length,
    [appeals]
  );

  // Load available replacement drivers when drawer opens for an appeal
  React.useEffect(() => {
    if (!selected) return;
    setDecision("APPROVED");
    setReplacementDriverId("");
    setReviewNotes("");
    setErrorMsg(null);
    setLoadingDrivers(true);
    getAvailableDrivers(selected.start_time, selected.end_time)
      .then((list) => {
        const candidates = list.filter((d) => d.driver_id !== selected.driver_id);
        setAvailDrivers(candidates);
        if (candidates.length > 0) {
          setReplacementDriverId(candidates[0].driver_id);
        }
      })
      .catch(() => setAvailDrivers([]))
      .finally(() => setLoadingDrivers(false));
  }, [selected]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selected) return;
    setErrorMsg(null);

    if (
      decision === "APPROVED" &&
      selected.task_kind === "DRIVER_ASSIGNMENT" &&
      !replacementDriverId
    ) {
      setErrorMsg(
        "Untuk penugasan supir non-pool, wajib memilih supir pengganti."
      );
      return;
    }
    if (decision === "REJECTED" && reviewNotes.trim().length < 3) {
      setErrorMsg("Catatan alasan penolakan banding wajib diisi (min. 3 huruf).");
      return;
    }

    setSubmitting(true);
    try {
      const kind =
        selected.task_kind === "POOL_BOOKING" ? "pool" : "assignment";
      await reviewDriverAppeal(kind, selected.task_id, {
        decision,
        replacement_driver_id:
          decision === "APPROVED" && replacementDriverId
            ? replacementDriverId
            : undefined,
        review_notes: reviewNotes.trim() || undefined,
      });
      const code = selected.task_code;
      const msg =
        decision === "APPROVED"
          ? `Banding ${code} disetujui${
              replacementDriverId
                ? " & penugasan dialihkan ke supir pengganti."
                : " & booking dikembalikan ke antrean dispatch."
            }`
          : `Banding ${code} ditolak. Notifikasi sudah dikirim ke aplikasi supir.`;
      setSelected(null);
      await onReviewed(msg);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal menyimpan keputusan banding supir."
      );
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="space-y-4 p-4">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="space-y-0.5">
          <h3 className="font-heading text-sm font-semibold text-foreground">
            Antrean Banding Penolakan Supir
          </h3>
          <p className="text-xs text-muted-foreground">
            Tinjau alasan banding dari aplikasi mobile supir, setujui untuk mengalihkan ke supir pengganti, atau tolak agar supir tetap bertugas.
          </p>
        </div>

        <Select
          value={statusFilter}
          onChange={(e) =>
            setStatusFilter(
              e.target.value as
                | "APPEALED"
                | "ALL"
                | "APPEAL_APPROVED"
                | "APPEAL_REJECTED"
            )
          }
          className="h-8 w-52 text-xs"
        >
          <option value="APPEALED">Menunggu Review ({pendingCount})</option>
          <option value="ALL">Semua Riwayat ({appeals.length})</option>
          <option value="APPEAL_APPROVED">Disetujui</option>
          <option value="APPEAL_REJECTED">Ditolak</option>
        </Select>
      </div>

      {loading ? (
        <div className="rounded-lg border border-border bg-muted/30 p-8 text-center text-xs text-muted-foreground">
          Memuat daftar banding supir...
        </div>
      ) : filtered.length === 0 ? (
        <div className="rounded-lg border border-border bg-muted/30 p-8 text-center text-xs text-muted-foreground">
          {statusFilter === "APPEALED"
            ? "Tidak ada banding supir yang menunggu review saat ini."
            : "Belum ada data banding untuk filter ini."}
        </div>
      ) : (
        <div className="grid grid-cols-1 gap-3 lg:grid-cols-2">
          {filtered.map((item) => {
            const meta = APPEAL_STATUS_META[item.ack_status];
            return (
              <div
                key={item.id}
                className={cn(
                  "flex flex-col justify-between gap-3 rounded-xl border bg-card p-4 transition-colors",
                  item.ack_status === "APPEALED"
                    ? "border-status-maintenance/45"
                    : "border-border"
                )}
              >
                <div className="space-y-2.5">
                  <div className="flex flex-wrap items-start justify-between gap-2">
                    <div className="flex items-center gap-2">
                      <span className="inline-flex items-center gap-1 rounded border border-border bg-muted px-1.5 py-0.5 text-[10px] font-semibold text-foreground">
                        {item.task_kind === "POOL_BOOKING" ? (
                          <>
                            <Car className="h-3 w-3 text-primary" />
                            Mobil Pool
                          </>
                        ) : (
                          <>
                            <UserCheck className="h-3 w-3 text-status-due-soon" />
                            Non-Pool Direksi
                          </>
                        )}
                      </span>
                      <span className="font-mono text-xs font-bold text-foreground tabular-nums">
                        {item.task_code}
                      </span>
                    </div>

                    <span
                      className={cn(
                        "inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[10px] font-semibold",
                        meta.cls
                      )}
                    >
                      <Gavel className="h-2.5 w-2.5" />
                      {meta.label}
                    </span>
                  </div>

                  <div className="flex items-center gap-2.5">
                    <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-secondary text-primary">
                      <UserRound className="h-4 w-4" />
                    </span>
                    <div className="min-w-0 text-xs">
                      <p className="truncate font-semibold text-foreground">
                        {item.driver_name}{" "}
                        <span className="font-mono font-normal text-muted-foreground tabular-nums">
                          ({item.driver_employee_id})
                        </span>
                      </p>
                      <p className="truncate text-muted-foreground">
                        Pemohon: {item.requester_name} · {item.vehicle_label}
                      </p>
                    </div>
                  </div>

                  <div className="grid grid-cols-2 gap-2 rounded-lg bg-muted/60 p-2.5 text-[11px]">
                    <div>
                      <p className="text-muted-foreground">Tujuan</p>
                      <p className="truncate font-medium text-foreground">
                        {item.destination}
                      </p>
                    </div>
                    <div>
                      <p className="text-muted-foreground">Jadwal Tugas</p>
                      <p className="font-mono font-medium text-foreground tabular-nums">
                        {formatDateTimeID(item.start_time)}
                      </p>
                    </div>
                  </div>

                  <div className="space-y-1 rounded-lg border border-status-maintenance/30 bg-status-maintenance-soft/60 p-2.5 text-xs">
                    <p className="font-semibold text-status-maintenance">
                      Kategori:{" "}
                      {APPEAL_CATEGORY_LABEL[item.appeal_category] ||
                        item.appeal_category}
                    </p>
                    <p className="leading-snug text-foreground">
                      &ldquo;{item.appeal_reason}&rdquo;
                    </p>
                    <p className="text-[10px] text-muted-foreground tabular-nums">
                      Diajukan: {formatDateTimeID(item.appealed_at)}
                    </p>
                  </div>

                  {item.ack_status !== "APPEALED" && (
                    <div className="rounded-lg bg-muted/50 px-2.5 py-2 text-[11px] text-muted-foreground">
                      Diproses oleh{" "}
                      <strong className="text-foreground">
                        {item.reviewed_by_name || "Admin GA"}
                      </strong>
                      {item.reviewed_at
                        ? ` · ${formatDateTimeID(item.reviewed_at)}`
                        : ""}
                      {item.review_notes && (
                        <p className="mt-0.5 text-foreground">
                          Catatan: {item.review_notes}
                        </p>
                      )}
                    </div>
                  )}
                </div>

                {canReview && item.ack_status === "APPEALED" && (
                  <div className="flex justify-end border-t border-border pt-2.5">
                    <Button
                      size="sm"
                      variant="accent"
                      onClick={() => setSelected(item)}
                    >
                      <Gavel className="h-3.5 w-3.5" />
                      Proses Banding
                    </Button>
                  </div>
                )}
              </div>
            );
          })}
        </div>
      )}

      {/* Drawer Review Banding */}
      <DrawerModal
        open={Boolean(selected)}
        onClose={() => setSelected(null)}
        title={
          selected ? `Proses Banding — ${selected.task_code}` : "Proses Banding"
        }
        description={
          selected
            ? `${selected.driver_name} · ${selected.destination}`
            : undefined
        }
        size="md"
        footer={
          <>
            <Button
              variant="outline"
              onClick={() => setSelected(null)}
              disabled={submitting}
            >
              Batal
            </Button>
            <Button
              type="submit"
              form="review-appeal-form"
              variant={decision === "APPROVED" ? "accent" : "decline"}
              disabled={submitting}
            >
              {submitting
                ? "Menyimpan..."
                : decision === "APPROVED"
                  ? "Setujui Banding"
                  : "Tolak Banding"}
            </Button>
          </>
        }
      >
        {selected && (
          <form
            id="review-appeal-form"
            onSubmit={handleSubmit}
            className="space-y-4 text-xs"
          >
            {errorMsg && (
              <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-status-overdue">
                <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
                <span>{errorMsg}</span>
              </div>
            )}

            <div className="space-y-1.5 rounded-lg border border-status-maintenance/30 bg-status-maintenance-soft/60 p-3">
              <p className="font-semibold text-status-maintenance">
                {APPEAL_CATEGORY_LABEL[selected.appeal_category] ||
                  selected.appeal_category}
              </p>
              <p className="text-foreground leading-relaxed">
                &ldquo;{selected.appeal_reason}&rdquo;
              </p>
              <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                {formatDateTimeID(selected.start_time)} &ndash;{" "}
                {formatDateTimeID(selected.end_time)}
              </p>
            </div>

            <div className="space-y-1.5">
              <Label>Keputusan Admin GA</Label>
              <div className="grid grid-cols-2 gap-2">
                <button
                  type="button"
                  onClick={() => setDecision("APPROVED")}
                  className={cn(
                    "flex items-center justify-center gap-1.5 rounded-lg border px-3 py-2.5 text-xs font-semibold transition-colors",
                    decision === "APPROVED"
                      ? "border-status-available bg-status-available-soft text-status-available"
                      : "border-border bg-card text-muted-foreground hover:text-foreground"
                  )}
                >
                  <CheckCircle2 className="h-4 w-4" />
                  Setujui &amp; Alihkan
                </button>
                <button
                  type="button"
                  onClick={() => setDecision("REJECTED")}
                  className={cn(
                    "flex items-center justify-center gap-1.5 rounded-lg border px-3 py-2.5 text-xs font-semibold transition-colors",
                    decision === "REJECTED"
                      ? "border-status-overdue bg-status-overdue-soft text-status-overdue"
                      : "border-border bg-card text-muted-foreground hover:text-foreground"
                  )}
                >
                  <XCircle className="h-4 w-4" />
                  Tolak Banding
                </button>
              </div>
            </div>

            {decision === "APPROVED" && (
              <div className="space-y-2 rounded-lg border border-border bg-secondary/25 p-3">
                <div className="flex items-center justify-between">
                  <Label>
                    Supir Pengganti{" "}
                    {selected.task_kind === "DRIVER_ASSIGNMENT"
                      ? "(Wajib)"
                      : "(Opsional — kosongkan jika dilepas dulu)"}
                  </Label>
                  {loadingDrivers && (
                    <span className="text-[10px] text-muted-foreground">
                      Memeriksa jadwal...
                    </span>
                  )}
                </div>
                {availDrivers.length === 0 ? (
                  <p className="text-[11px] text-status-due-soon">
                    Tidak ada supir lain yang tersedia & bebas bentrok pada rentang waktu ini.
                  </p>
                ) : (
                  <div className="grid grid-cols-1 gap-2">
                    {availDrivers.map((drv) => (
                      <DriverAvailabilityPill
                        key={drv.driver_id}
                        driver={drv}
                        selected={replacementDriverId === drv.driver_id}
                        onSelect={(d) => setReplacementDriverId(d.driver_id)}
                      />
                    ))}
                  </div>
                )}
                {selected.task_kind === "POOL_BOOKING" &&
                  availDrivers.length > 0 && (
                    <button
                      type="button"
                      onClick={() => setReplacementDriverId("")}
                      className="text-[11px] font-medium text-muted-foreground hover:text-foreground hover:underline"
                    >
                      Lepas tanpa supir pengganti dulu (dispatch nanti di Board)
                    </button>
                  )}
              </div>
            )}

            <div className="space-y-1.5">
              <Label htmlFor="appeal-review-notes">
                Catatan Keputusan{" "}
                {decision === "REJECTED" ? "(Wajib)" : "(Opsional)"}
              </Label>
              <Textarea
                id="appeal-review-notes"
                placeholder={
                  decision === "APPROVED"
                    ? "Contoh: Dialihkan ke supir cadangan karena ada jadwal kontrol kesehatan."
                    : "Contoh: Tidak ada supir pengganti & tugas prioritas Direksi. Mohon tetap bertugas."
                }
                value={reviewNotes}
                onChange={(e) => setReviewNotes(e.target.value)}
                required={decision === "REJECTED"}
              />
            </div>
          </form>
        )}
      </DrawerModal>
    </div>
  );
}
