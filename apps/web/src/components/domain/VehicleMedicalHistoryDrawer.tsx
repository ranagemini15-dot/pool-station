"use client";

import * as React from "react";
import {
  Activity,
  AlertCircle,
  CalendarClock,
  CheckCircle2,
  ClipboardCheck,
  FileText,
  Gauge,
  HeartPulse,
  PhoneCall,
  Plus,
  RefreshCw,
  ShieldCheck,
  Sparkles,
  Wrench,
} from "lucide-react";
import {
  ApiClientError,
  applyStandardMaintenancePrograms,
  completeMaintenanceProgram,
  createVehicleMedicalRecord,
  getVehicleMedicalHistory,
  updateMaintenanceProgram,
} from "@/lib/api";
import type {
  MaintenanceChecklistItem,
  MaintenanceProgram,
  VehicleMedicalHistoryResponse,
} from "@/lib/types";
import { cn, formatCurrencyIDR, formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";

interface VehicleMedicalHistoryDrawerProps {
  vehicleId: string | null;
  onClose: () => void;
  onUpdated?: () => void;
  canManage?: boolean;
}

const PROG_STATUS_STYLE: Record<string, string> = {
  OVERDUE: "bg-status-overdue-soft text-status-overdue",
  DUE_SOON: "bg-status-due-soon-soft text-status-due-soon",
  VENDOR_COORDINATING: "bg-status-booked-soft text-status-booked",
  IN_SERVICE: "bg-status-maintenance-soft text-status-maintenance",
  SCHEDULED: "bg-status-available-soft text-status-available",
  PAUSED: "bg-muted text-muted-foreground",
};

const PROG_STATUS_LABEL: Record<string, string> = {
  OVERDUE: "Terlewat",
  DUE_SOON: "Segera",
  VENDOR_COORDINATING: "Koordinasi Vendor",
  IN_SERVICE: "Di Bengkel",
  SCHEDULED: "Terjadwal",
  PAUSED: "Ditunda",
};

const TIMELINE_SOURCE_LABEL: Record<string, string> = {
  MEDICAL_RECORD: "Rekam Perawatan",
  WORK_ORDER: "Work Order",
  ISSUE: "Issue / Temuan",
  INCIDENT: "Insiden",
  DOCUMENT: "Dokumen Legal",
};

export function VehicleMedicalHistoryDrawer({
  vehicleId,
  onClose,
  onUpdated,
  canManage = false,
}: VehicleMedicalHistoryDrawerProps) {
  const [data, setData] = React.useState<VehicleMedicalHistoryResponse | null>(
    null
  );
  const [loading, setLoading] = React.useState(false);
  const [tab, setTab] = React.useState<"programs" | "timeline" | "record">(
    "programs"
  );
  const [errMsg, setErrMsg] = React.useState<string | null>(null);
  const [okMsg, setOkMsg] = React.useState<string | null>(null);
  const [busy, setBusy] = React.useState(false);

  // Active completion form
  const [completingProg, setCompletingProg] =
    React.useState<MaintenanceProgram | null>(null);
  const [compDate, setCompDate] = React.useState(() =>
    new Date().toISOString().slice(0, 10)
  );
  const [compOdo, setCompOdo] = React.useState("");
  const [compProvider, setCompProvider] = React.useState("");
  const [compCovered, setCompCovered] = React.useState(false);
  const [compCost, setCompCost] = React.useState("0");
  const [compSummary, setCompSummary] = React.useState("");
  const [compFindings, setCompFindings] = React.useState("");
  const [compReplPlate, setCompReplPlate] = React.useState("");
  const [compNewContractNo, setCompNewContractNo] = React.useState("");
  const [compNewContractEnd, setCompNewContractEnd] = React.useState("");
  const [compChecks, setCompChecks] = React.useState<MaintenanceChecklistItem[]>(
    []
  );

  // Vendor coordination state
  const [coordProgId, setCoordProgId] = React.useState<string | null>(null);
  const [coordTicket, setCoordTicket] = React.useState("");

  // Ad-hoc medical record form
  const [recType, setRecType] = React.useState("OIL_CHANGE");
  const [recDate, setRecDate] = React.useState(() =>
    new Date().toISOString().slice(0, 10)
  );
  const [recOdo, setRecOdo] = React.useState("");
  const [recProvider, setRecProvider] = React.useState("");
  const [recResp, setRecResp] = React.useState<"INTERNAL_GA" | "RENTAL_VENDOR">(
    "INTERNAL_GA"
  );
  const [recCovered, setRecCovered] = React.useState(false);
  const [recCost, setRecCost] = React.useState("0");
  const [recSummary, setRecSummary] = React.useState("");
  const [recFindings, setRecFindings] = React.useState("");
  const [recReplPlate, setRecReplPlate] = React.useState("");

  const load = React.useCallback(async () => {
    if (!vehicleId) return;
    setLoading(true);
    setErrMsg(null);
    try {
      const res = await getVehicleMedicalHistory(vehicleId);
      setData(res);
      setRecOdo(String(res.vehicle.current_odometer_km || 0));
      setRecResp(
        res.vehicle.ownership_type === "RENTED" ? "RENTAL_VENDOR" : "INTERNAL_GA"
      );
      setRecCovered(res.vehicle.ownership_type === "RENTED");
      setRecProvider(res.vendor_name ?? "");
    } catch (err) {
      setErrMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat rekam medis kendaraan."
      );
    } finally {
      setLoading(false);
    }
  }, [vehicleId]);

  React.useEffect(() => {
    if (vehicleId) {
      setTab("programs");
      setCompletingProg(null);
      setCoordProgId(null);
      setOkMsg(null);
      void load();
    } else {
      setData(null);
    }
  }, [vehicleId, load]);

  const handleApplyStandard = async () => {
    if (!vehicleId) return;
    setBusy(true);
    setErrMsg(null);
    try {
      const res = await applyStandardMaintenancePrograms(vehicleId);
      setOkMsg(res.message);
      await load();
      onUpdated?.();
    } catch (err) {
      setErrMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal menerapkan paket standar."
      );
    } finally {
      setBusy(false);
    }
  };

  const openComplete = (p: MaintenanceProgram) => {
    setCompletingProg(p);
    setCoordProgId(null);
    setCompDate(new Date().toISOString().slice(0, 10));
    setCompOdo(String(data?.vehicle.current_odometer_km ?? 0));
    setCompProvider(p.vendor_name ?? data?.vendor_name ?? "");
    setCompCovered(p.responsibility === "RENTAL_VENDOR");
    setCompCost("0");
    setCompSummary(`Selesai: ${p.title}`);
    setCompFindings("");
    setCompReplPlate("");
    setCompNewContractNo(data?.vehicle.contract_no ?? "");
    setCompNewContractEnd("");
    setCompChecks(
      p.checklist_items.map((ci) => ({
        ...ci,
        checked: true,
      }))
    );
  };

  const submitComplete = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!completingProg) return;
    setBusy(true);
    setErrMsg(null);
    try {
      await completeMaintenanceProgram(completingProg.id, {
        performed_date: compDate,
        odometer_km: compOdo ? Number(compOdo) : undefined,
        provider_name: compProvider.trim(),
        covered_by_rental: compCovered,
        cost_amount: compCovered ? 0 : Number(compCost) || 0,
        summary: compSummary.trim(),
        findings: compFindings.trim() || undefined,
        checklist_result: compChecks,
        replacement_plate: compReplPlate.trim() || undefined,
        new_contract_no: compNewContractNo.trim() || undefined,
        new_contract_end_date: compNewContractEnd || undefined,
      });
      setOkMsg("Perawatan selesai dicatat ke Rekam Medis & jadwal diperbarui.");
      setCompletingProg(null);
      await load();
      onUpdated?.();
    } catch (err) {
      setErrMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal menyimpan penyelesaian perawatan."
      );
    } finally {
      setBusy(false);
    }
  };

  const submitCoordinate = async (progId: string) => {
    setBusy(true);
    setErrMsg(null);
    try {
      await updateMaintenanceProgram(progId, {
        status: "VENDOR_COORDINATING",
        vendor_ticket_ref: coordTicket.trim() || undefined,
      });
      setOkMsg("Status diubah ke Koordinasi Vendor Rental.");
      setCoordProgId(null);
      setCoordTicket("");
      await load();
      onUpdated?.();
    } catch (err) {
      setErrMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memperbarui status koordinasi."
      );
    } finally {
      setBusy(false);
    }
  };

  const submitAdHocRecord = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!vehicleId || !recSummary.trim()) return;
    setBusy(true);
    setErrMsg(null);
    try {
      await createVehicleMedicalRecord(vehicleId, {
        record_type: recType,
        performed_date: recDate,
        odometer_km: recOdo ? Number(recOdo) : undefined,
        provider_name: recProvider.trim(),
        responsibility: recResp,
        covered_by_rental: recCovered,
        cost_amount: recCovered ? 0 : Number(recCost) || 0,
        summary: recSummary.trim(),
        findings: recFindings.trim() || undefined,
        replacement_plate: recReplPlate.trim() || undefined,
      });
      setOkMsg("Riwayat medis kendaraan berhasil dicatat.");
      setRecSummary("");
      setRecFindings("");
      setRecReplPlate("");
      setTab("timeline");
      await load();
      onUpdated?.();
    } catch (err) {
      setErrMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal mencatat riwayat medis."
      );
    } finally {
      setBusy(false);
    }
  };

  const hs = data?.health_summary;
  const score = hs?.health_score ?? 100;
  const scoreClass =
    score >= 85
      ? "bg-status-available-soft text-status-available"
      : score >= 65
        ? "bg-status-due-soon-soft text-status-due-soon"
        : "bg-status-overdue-soft text-status-overdue";

  return (
    <DrawerModal
      open={Boolean(vehicleId)}
      onClose={onClose}
      title={
        data
          ? `Rekam Medis & Perawatan — ${data.vehicle.plate_number}`
          : "Rekam Medis & Perawatan"
      }
      description={
        data
          ? `${data.vehicle.brand} ${data.vehicle.model} · ${data.vehicle.ownership_type}${data.vendor_name ? ` · ${data.vendor_name}` : ""}`
          : "Memuat riwayat perawatan kendaraan..."
      }
      size="lg"
    >
      <div className="space-y-4">
        {errMsg && (
          <div className="flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-xs text-status-overdue">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{errMsg}</span>
          </div>
        )}
        {okMsg && (
          <div className="flex items-start gap-2 rounded-lg border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-xs font-medium text-status-available">
            <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{okMsg}</span>
          </div>
        )}

        {loading && !data ? (
          <div className="flex items-center justify-center py-16 text-sm text-muted-foreground">
            <RefreshCw className="mr-2 h-4 w-4 animate-spin" />
            Memuat rekam medis kendaraan...
          </div>
        ) : data ? (
          <>
            {/* Health Summary KPI Strip */}
            <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
              <Card className="p-3">
                <p className="flex items-center gap-1 text-[11px] font-medium text-muted-foreground">
                  <HeartPulse className="h-3.5 w-3.5 text-primary" />
                  Health Score
                </p>
                <p
                  className={cn(
                    "mt-1 inline-flex rounded-full px-2 py-0.5 font-heading text-lg font-bold tabular-nums",
                    scoreClass
                  )}
                >
                  {score}/100
                </p>
              </Card>
              <Card className="p-3">
                <p className="flex items-center gap-1 text-[11px] font-medium text-muted-foreground">
                  <Gauge className="h-3.5 w-3.5 text-primary" />
                  Odometer
                </p>
                <p className="mt-1 font-heading text-lg font-bold text-foreground tabular-nums">
                  {formatNumberID(data.vehicle.current_odometer_km)} km
                </p>
              </Card>
              <Card className="p-3">
                <p className="flex items-center gap-1 text-[11px] font-medium text-muted-foreground">
                  <CalendarClock className="h-3.5 w-3.5 text-status-maintenance" />
                  Due / Overdue
                </p>
                <p className="mt-1 font-heading text-lg font-bold text-foreground tabular-nums">
                  <span className="text-status-overdue">
                    {hs?.overdue_programs ?? 0}
                  </span>{" "}
                  /{" "}
                  <span className="text-status-due-soon">
                    {hs?.due_soon_programs ?? 0}
                  </span>
                </p>
              </Card>
              <Card className="p-3">
                <p className="text-[11px] font-medium text-muted-foreground">
                  Biaya Internal YTD
                </p>
                <p className="mt-1 font-heading text-sm font-bold text-foreground tabular-nums">
                  {formatCurrencyIDR(hs?.total_cost_ytd ?? 0)}
                </p>
              </Card>
            </div>

            {/* Rental Contract & KM Quota Banner */}
            {data.vehicle.ownership_type === "RENTED" && (
              <div className="rounded-xl border border-status-booked/30 bg-status-booked-soft px-4 py-3 text-xs space-y-2">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <div className="space-y-0.5">
                    <p className="font-semibold text-foreground">
                      Unit Sewa — {data.vendor_name ?? "Vendor Rental"} (
                      {data.vehicle.contract_no || "No. Kontrak belum diisi"})
                    </p>
                    <p className="text-muted-foreground tabular-nums">
                      Akhir kontrak:{" "}
                      <strong className="text-foreground">
                        {data.vehicle.contract_end_date || "-"}
                      </strong>
                      {hs?.rental_days_remaining !== undefined &&
                        hs?.rental_days_remaining !== null &&
                        ` (${hs.rental_days_remaining < 0 ? `lewat ${Math.abs(hs.rental_days_remaining)} hari` : `sisa ${hs.rental_days_remaining} hari`})`}
                    </p>
                  </div>
                  {hs?.rental_contract_alert &&
                    hs.rental_contract_alert !== "OK" && (
                      <span className="rounded-full bg-status-overdue-soft px-2.5 py-0.5 font-semibold text-status-overdue">
                        Kontrak {hs.rental_contract_alert}
                      </span>
                    )}
                </div>
                {data.vehicle.km_quota_limit ? (
                  <div className="space-y-1">
                    <div className="flex justify-between text-[11px] text-muted-foreground tabular-nums">
                      <span>Pemakaian Kuota KM Kontrak</span>
                      <span className="font-semibold text-foreground">
                        {formatNumberID(data.vehicle.current_odometer_km)} /{" "}
                        {formatNumberID(data.vehicle.km_quota_limit)} km (
                        {hs?.km_quota_used_pct ?? 0}%)
                      </span>
                    </div>
                    <div className="h-2 overflow-hidden rounded-full bg-card">
                      <div
                        className={cn(
                          "h-full rounded-full",
                          (hs?.km_quota_used_pct ?? 0) >= 90
                            ? "bg-status-overdue"
                            : "bg-primary"
                        )}
                        style={{
                          width: `${Math.min(100, hs?.km_quota_used_pct ?? 0)}%`,
                        }}
                      />
                    </div>
                  </div>
                ) : null}
              </div>
            )}

            {/* Sub-Tabs */}
            <div className="flex flex-wrap items-center gap-1 rounded-xl border border-border bg-muted p-1">
              {[
                {
                  id: "programs" as const,
                  label: `Jadwal & Ceklis PM (${data.programs.length})`,
                  icon: ClipboardCheck,
                },
                {
                  id: "timeline" as const,
                  label: `Medical History (${data.timeline.length})`,
                  icon: Activity,
                },
                ...(canManage
                  ? [
                      {
                        id: "record" as const,
                        label: "Catat Riwayat",
                        icon: Plus,
                      },
                    ]
                  : []),
              ].map((t) => {
                const Icon = t.icon;
                return (
                  <button
                    key={t.id}
                    type="button"
                    onClick={() => {
                      setTab(t.id);
                      setCompletingProg(null);
                    }}
                    className={cn(
                      "inline-flex flex-1 items-center justify-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold transition-colors",
                      tab === t.id
                        ? "bg-card text-primary shadow-sm"
                        : "text-muted-foreground hover:text-foreground"
                    )}
                  >
                    <Icon className="h-3.5 w-3.5" />
                    <span className="truncate">{t.label}</span>
                  </button>
                );
              })}
            </div>

            {/* TAB 1: PM Schedules & Checklists */}
            {tab === "programs" && (
              <div className="space-y-3">
                {canManage && (
                  <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-border bg-muted/40 px-3.5 py-2.5">
                    <p className="text-xs text-muted-foreground">
                      Terapkan paket ceklis standar{" "}
                      <strong>
                        {data.vehicle.ownership_type === "RENTED"
                          ? "Perawatan & Kontrak Rental"
                          : "Oli, Servis, Ban, Bulanan & Tahunan"}
                      </strong>
                      .
                    </p>
                    <Button
                      size="sm"
                      variant="outline-teal"
                      disabled={busy}
                      onClick={handleApplyStandard}
                    >
                      <Sparkles className="h-3.5 w-3.5" />
                      Terapkan Paket Standar
                    </Button>
                  </div>
                )}

                {completingProg ? (
                  <form
                    onSubmit={submitComplete}
                    className="space-y-3 rounded-xl border border-primary/40 bg-card p-4"
                  >
                    <div className="flex items-center justify-between gap-2">
                      <div>
                        <p className="text-sm font-bold text-foreground">
                          {completingProg.title}
                        </p>
                        <p className="text-[11px] text-muted-foreground">
                          Centang item ceklis yang telah diselesaikan untuk masuk ke Rekam Medis.
                        </p>
                      </div>
                      <Button
                        type="button"
                        size="sm"
                        variant="ghost"
                        onClick={() => setCompletingProg(null)}
                      >
                        Batal
                      </Button>
                    </div>

                    <div className="grid grid-cols-1 gap-2.5 sm:grid-cols-3">
                      <div className="space-y-1">
                        <Label>Tanggal Selesai</Label>
                        <Input
                          type="date"
                          value={compDate}
                          onChange={(e) => setCompDate(e.target.value)}
                          required
                        />
                      </div>
                      <div className="space-y-1">
                        <Label>Odometer (KM)</Label>
                        <Input
                          type="number"
                          min={0}
                          value={compOdo}
                          onChange={(e) => setCompOdo(e.target.value)}
                        />
                      </div>
                      <div className="space-y-1">
                        <Label>Bengkel / Vendor</Label>
                        <Input
                          value={compProvider}
                          onChange={(e) => setCompProvider(e.target.value)}
                          placeholder="Nama bengkel / PIC"
                        />
                      </div>
                    </div>

                    <div className="space-y-1.5 rounded-lg border border-border bg-muted/40 p-3">
                      <p className="text-[11px] font-semibold uppercase tracking-wide text-muted-foreground">
                        Ceklis Standar ({compChecks.filter((c) => c.checked).length}/
                        {compChecks.length})
                      </p>
                      {compChecks.map((ci, idx) => (
                        <label
                          key={ci.code}
                          className="flex cursor-pointer items-center gap-2 text-xs text-foreground"
                        >
                          <input
                            type="checkbox"
                            checked={Boolean(ci.checked)}
                            onChange={(e) =>
                              setCompChecks((prev) =>
                                prev.map((x, i) =>
                                  i === idx
                                    ? { ...x, checked: e.target.checked }
                                    : x
                                )
                              )
                            }
                            className="h-4 w-4 accent-primary"
                          />
                          <span>
                            {ci.label}
                            {ci.is_required ? " *" : ""}
                          </span>
                        </label>
                      ))}
                    </div>

                    <div className="grid grid-cols-1 gap-2.5 sm:grid-cols-2">
                      <div className="space-y-1">
                        <Label>Ringkasan Tindakan *</Label>
                        <Input
                          value={compSummary}
                          onChange={(e) => setCompSummary(e.target.value)}
                          required
                        />
                      </div>
                      <div className="space-y-1">
                        <Label>Plat Unit Pengganti (Opsional)</Label>
                        <Input
                          value={compReplPlate}
                          onChange={(e) => setCompReplPlate(e.target.value)}
                          placeholder="Contoh: D 9999 TMP"
                        />
                      </div>
                    </div>

                    {completingProg.program_type === "CONTRACT_RENEWAL" && (
                      <div className="grid grid-cols-1 gap-2.5 rounded-lg border border-status-booked/30 bg-status-booked-soft p-3 sm:grid-cols-2">
                        <div className="space-y-1">
                          <Label>No. Kontrak Baru</Label>
                          <Input
                            value={compNewContractNo}
                            onChange={(e) => setCompNewContractNo(e.target.value)}
                            placeholder="PO-RNT-2027-..."
                          />
                        </div>
                        <div className="space-y-1">
                          <Label>Berakhir Kontrak Baru</Label>
                          <Input
                            type="date"
                            value={compNewContractEnd}
                            onChange={(e) => setCompNewContractEnd(e.target.value)}
                          />
                        </div>
                      </div>
                    )}

                    <div className="flex flex-wrap items-center justify-between gap-3">
                      <label className="inline-flex cursor-pointer items-center gap-2 text-xs font-medium text-foreground">
                        <input
                          type="checkbox"
                          checked={compCovered}
                          onChange={(e) => setCompCovered(e.target.checked)}
                          className="h-4 w-4 accent-primary"
                        />
                        <span>Ditanggung Vendor Rental (Rp 0)</span>
                      </label>
                      {!compCovered && (
                        <div className="w-44">
                          <Input
                            type="number"
                            min={0}
                            value={compCost}
                            onChange={(e) => setCompCost(e.target.value)}
                            placeholder="Biaya (IDR)"
                          />
                        </div>
                      )}
                    </div>

                    <div className="space-y-1">
                      <Label>Temuan / Catatan Teknis</Label>
                      <Textarea
                        rows={2}
                        value={compFindings}
                        onChange={(e) => setCompFindings(e.target.value)}
                        placeholder="Catatan hasil servis, kondisi ban, rekomendasi berikutnya..."
                      />
                    </div>

                    <div className="flex justify-end gap-2">
                      <Button
                        type="button"
                        variant="outline"
                        onClick={() => setCompletingProg(null)}
                      >
                        Batal
                      </Button>
                      <Button type="submit" disabled={busy}>
                        <CheckCircle2 className="h-4 w-4" />
                        {busy ? "Menyimpan..." : "Simpan ke Rekam Medis"}
                      </Button>
                    </div>
                  </form>
                ) : data.programs.length === 0 ? (
                  <Card className="p-6 text-center text-xs text-muted-foreground">
                    Belum ada jadwal perawatan rutin untuk unit ini. Klik{" "}
                    <strong>Terapkan Paket Standar</strong> di atas untuk membuat jadwal otomatis.
                  </Card>
                ) : (
                  <div className="space-y-2.5">
                    {data.programs.map((p) => (
                      <Card key={p.id} className="p-3.5 space-y-2">
                        <div className="flex flex-wrap items-start justify-between gap-2">
                          <div className="space-y-1 min-w-0">
                            <p className="text-sm font-bold text-foreground">
                              {p.title}
                            </p>
                            <div className="flex flex-wrap items-center gap-1.5 text-[10px] font-semibold">
                              <span
                                className={cn(
                                  "rounded-full px-2 py-0.5",
                                  PROG_STATUS_STYLE[p.computed_status] ??
                                    "bg-muted text-muted-foreground"
                                )}
                              >
                                {PROG_STATUS_LABEL[p.computed_status] ??
                                  p.computed_status}
                              </span>
                              <span className="rounded-full bg-accent px-2 py-0.5 text-primary">
                                {p.responsibility === "RENTAL_VENDOR"
                                  ? "Vendor Rental"
                                  : "Internal GA"}
                              </span>
                              {p.requires_replacement_unit && (
                                <span className="rounded-full bg-status-maintenance-soft px-2 py-0.5 text-status-maintenance">
                                  Butuh Unit Pengganti
                                </span>
                              )}
                              {p.vendor_ticket_ref && (
                                <span className="font-mono text-muted-foreground">
                                  Tiket: {p.vendor_ticket_ref}
                                </span>
                              )}
                            </div>
                          </div>

                          <div className="text-right text-[11px] text-muted-foreground tabular-nums">
                            {p.next_due_date && (
                              <p>
                                Target:{" "}
                                <strong className="text-foreground">
                                  {p.next_due_date}
                                </strong>
                              </p>
                            )}
                            {p.next_due_km ? (
                              <p>{formatNumberID(p.next_due_km)} km</p>
                            ) : null}
                          </div>
                        </div>

                        {p.checklist_items.length > 0 && (
                          <p className="text-[11px] text-muted-foreground">
                            {p.checklist_items.length} poin ceklis:{" "}
                            {p.checklist_items
                              .slice(0, 3)
                              .map((c) => c.label)
                              .join(" · ")}
                            {p.checklist_items.length > 3 ? " …" : ""}
                          </p>
                        )}

                        {canManage && coordProgId === p.id ? (
                          <div className="flex flex-wrap items-center gap-2 pt-1">
                            <Input
                              value={coordTicket}
                              onChange={(e) => setCoordTicket(e.target.value)}
                              placeholder="No. Tiket / Referensi PIC Rental"
                              className="h-8 flex-1 text-xs"
                            />
                            <Button
                              size="sm"
                              disabled={busy}
                              onClick={() => submitCoordinate(p.id)}
                            >
                              Simpan
                            </Button>
                            <Button
                              size="sm"
                              variant="ghost"
                              onClick={() => setCoordProgId(null)}
                            >
                              Batal
                            </Button>
                          </div>
                        ) : (
                          canManage && (
                            <div className="flex flex-wrap justify-end gap-2 pt-1">
                              {p.responsibility === "RENTAL_VENDOR" &&
                                p.computed_status !== "VENDOR_COORDINATING" && (
                                  <Button
                                    size="sm"
                                    variant="outline"
                                    onClick={() => {
                                      setCoordProgId(p.id);
                                      setCoordTicket(p.vendor_ticket_ref ?? "");
                                    }}
                                  >
                                    <PhoneCall className="h-3.5 w-3.5" />
                                    Koordinasi Vendor
                                  </Button>
                                )}
                              <Button
                                size="sm"
                                variant="accent"
                                onClick={() => openComplete(p)}
                              >
                                <ClipboardCheck className="h-3.5 w-3.5" />
                                Kerjakan & Ceklis
                              </Button>
                            </div>
                          )
                        )}
                      </Card>
                    ))}
                  </div>
                )}
              </div>
            )}

            {/* TAB 2: Unified Medical History Timeline */}
            {tab === "timeline" && (
              <div className="space-y-2.5">
                {data.timeline.length === 0 ? (
                  <Card className="p-6 text-center text-xs text-muted-foreground">
                    Belum ada riwayat medis, work order, maupun dokumen untuk unit ini.
                  </Card>
                ) : (
                  data.timeline.map((item) => (
                    <Card key={`${item.source}-${item.id}`} className="p-3.5 space-y-1.5">
                      <div className="flex flex-wrap items-start justify-between gap-2">
                        <div className="flex items-start gap-2.5 min-w-0">
                          <span className="mt-0.5 flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-accent text-primary">
                            {item.source === "WORK_ORDER" ? (
                              <Wrench className="h-3.5 w-3.5" />
                            ) : item.source === "DOCUMENT" ? (
                              <FileText className="h-3.5 w-3.5" />
                            ) : item.source === "ISSUE" ? (
                              <AlertCircle className="h-3.5 w-3.5" />
                            ) : (
                              <ShieldCheck className="h-3.5 w-3.5" />
                            )}
                          </span>
                          <div className="min-w-0">
                            <p className="text-xs font-bold text-foreground">
                              {item.title}
                            </p>
                            <p className="text-[11px] text-muted-foreground tabular-nums">
                              {item.event_date} ·{" "}
                              {TIMELINE_SOURCE_LABEL[item.source] ?? item.source}
                              {item.odometer_km
                                ? ` · ${formatNumberID(item.odometer_km)} km`
                                : ""}
                              {item.provider_name ? ` · ${item.provider_name}` : ""}
                            </p>
                          </div>
                        </div>
                        <div className="text-right space-y-1">
                          {item.status && (
                            <StatusBadge
                              status={item.status}
                              showDot={false}
                              className="px-2 py-0 text-[10px]"
                            />
                          )}
                          <p className="text-[11px] font-semibold text-foreground tabular-nums">
                            {item.covered_by_rental
                              ? "Ditanggung Rental (Rp 0)"
                              : item.cost_amount > 0
                                ? formatCurrencyIDR(item.cost_amount)
                                : "-"}
                          </p>
                        </div>
                      </div>
                      {item.description && (
                        <p className="pl-9 text-xs text-muted-foreground">
                          {item.description}
                        </p>
                      )}
                      {item.replacement_unit && (
                        <p className="pl-9 text-[11px] font-medium text-status-booked">
                          Unit Pengganti: {item.replacement_unit}
                        </p>
                      )}
                      {item.checklist_result && item.checklist_result.length > 0 && (
                        <p className="pl-9 text-[11px] text-status-available tabular-nums">
                          Ceklis selesai:{" "}
                          {item.checklist_result.filter((c) => c.checked).length}/
                          {item.checklist_result.length} item OK
                        </p>
                      )}
                    </Card>
                  ))
                )}
              </div>
            )}

            {/* TAB 3: Quick Ad-hoc Record Form */}
            {tab === "record" && canManage && (
              <form onSubmit={submitAdHocRecord} className="space-y-3">
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div className="space-y-1">
                    <Label>Jenis Perawatan / Peristiwa</Label>
                    <Select
                      value={recType}
                      onChange={(e) => setRecType(e.target.value)}
                    >
                      <option value="OIL_CHANGE">Ganti Oli</option>
                      <option value="PERIODIC_SERVICE">Servis Berkala</option>
                      <option value="TIRE_REPLACEMENT">Ganti / Rotasi Ban</option>
                      <option value="MONTHLY_CHECKLIST">Ceklis Bulanan</option>
                      <option value="ANNUAL_CHECKLIST">Audit / Servis Tahunan</option>
                      <option value="RENTAL_VENDOR_SERVICE">Servis Vendor Rental</option>
                      <option value="CONTRACT_RENEWAL">Perpanjangan Kontrak</option>
                      <option value="REPAIR">Perbaikan Insidentil</option>
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>Tanggal</Label>
                    <Input
                      type="date"
                      value={recDate}
                      onChange={(e) => setRecDate(e.target.value)}
                      required
                    />
                  </div>
                  <div className="space-y-1">
                    <Label>Odometer (KM)</Label>
                    <Input
                      type="number"
                      min={0}
                      value={recOdo}
                      onChange={(e) => setRecOdo(e.target.value)}
                    />
                  </div>
                  <div className="space-y-1">
                    <Label>Bengkel / Vendor</Label>
                    <Input
                      value={recProvider}
                      onChange={(e) => setRecProvider(e.target.value)}
                      placeholder="Nama bengkel / vendor"
                    />
                  </div>
                </div>
                <div className="space-y-1">
                  <Label>Ringkasan Tindakan *</Label>
                  <Input
                    value={recSummary}
                    onChange={(e) => setRecSummary(e.target.value)}
                    placeholder="Contoh: Ganti oli mesin 5W-30 & filter oli"
                    required
                  />
                </div>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div className="space-y-1">
                    <Label>Penanggung Jawab</Label>
                    <Select
                      value={recResp}
                      onChange={(e) =>
                        setRecResp(
                          e.target.value as "INTERNAL_GA" | "RENTAL_VENDOR"
                        )
                      }
                    >
                      <option value="INTERNAL_GA">Internal GA</option>
                      <option value="RENTAL_VENDOR">Vendor Rental</option>
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>Plat Unit Pengganti (Opsional)</Label>
                    <Input
                      value={recReplPlate}
                      onChange={(e) => setRecReplPlate(e.target.value)}
                      placeholder="Jika ada unit sementara"
                    />
                  </div>
                </div>
                <div className="flex flex-wrap items-center justify-between gap-3">
                  <label className="inline-flex cursor-pointer items-center gap-2 text-xs font-medium text-foreground">
                    <input
                      type="checkbox"
                      checked={recCovered}
                      onChange={(e) => setRecCovered(e.target.checked)}
                      className="h-4 w-4 accent-primary"
                    />
                    <span>Ditanggung Vendor Rental (Rp 0)</span>
                  </label>
                  {!recCovered && (
                    <Input
                      type="number"
                      min={0}
                      className="w-44"
                      value={recCost}
                      onChange={(e) => setRecCost(e.target.value)}
                      placeholder="Biaya (IDR)"
                    />
                  )}
                </div>
                <div className="space-y-1">
                  <Label>Temuan / Catatan</Label>
                  <Textarea
                    rows={3}
                    value={recFindings}
                    onChange={(e) => setRecFindings(e.target.value)}
                    placeholder="Detail suku cadang, ketebalan ban, atau catatan kontrak..."
                  />
                </div>
                <div className="flex justify-end">
                  <Button type="submit" disabled={busy}>
                    <Plus className="h-4 w-4" />
                    {busy ? "Menyimpan..." : "Simpan Riwayat Medis"}
                  </Button>
                </div>
              </form>
            )}
          </>
        ) : null}
      </div>
    </DrawerModal>
  );
}
