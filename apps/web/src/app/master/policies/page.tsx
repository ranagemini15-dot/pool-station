"use client";

import * as React from "react";
import { AlertCircle, CheckCircle2, Radio, RefreshCw, Save } from "lucide-react";
import {
  ApiClientError,
  getTenantPolicies,
  updateTenantPolicies,
} from "@/lib/api";
import type { TenantPolicy } from "@/lib/types";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { SopPolicySettingsCard } from "@/components/domain/SopPolicySettingsCard";
import { cn } from "@/lib/utils";

function PoliciesMasterContent() {
  const { can } = useRole();
  const canEdit = can("action:edit_master");

  const [policy, setPolicy] = React.useState<TenantPolicy | null>(null);
  const [initialLiveTracking, setInitialLiveTracking] = React.useState(true);
  const [disableReason, setDisableReason] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [saving, setSaving] = React.useState(false);
  const [confirmOpen, setConfirmOpen] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const data = await getTenantPolicies();
      setPolicy({
        ...data,
        live_tracking_enabled: data.live_tracking_enabled ?? true,
        gps_watchdog_mode: data.gps_watchdog_mode ?? "SHADOW_LOG_ONLY",
        tracking_internal_driver: data.tracking_internal_driver ?? true,
        tracking_self_drive: data.tracking_self_drive ?? false,
        tracking_external_driver: data.tracking_external_driver ?? false,
        gps_ping_moving_sec: data.gps_ping_moving_sec ?? 30,
        gps_ping_idle_sec: data.gps_ping_idle_sec ?? 180,
      });
      setInitialLiveTracking(data.live_tracking_enabled ?? true);
      setDisableReason("");
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError ? err.message : "Gagal memuat kebijakan tenant."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const setNum = (key: keyof TenantPolicy, val: string) => {
    if (!policy) return;
    setPolicy({ ...policy, [key]: Number(val) });
  };
  const setBool = (key: keyof TenantPolicy, val: boolean) => {
    if (!policy) return;
    setPolicy({ ...policy, [key]: val });
  };

  const turningOffTracking =
    Boolean(policy) && initialLiveTracking && !policy?.live_tracking_enabled;

  const handleConfirmSave = async () => {
    if (!policy) return;
    if (turningOffTracking && !disableReason.trim()) {
      setErrorMsg("Alasan wajib diisi saat mematikan pelacakan GPS global.");
      return;
    }
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const updated = await updateTenantPolicies({
        default_buffer_minutes: policy.default_buffer_minutes,
        noshow_autorelease_enabled: policy.noshow_autorelease_enabled,
        noshow_release_minutes: policy.noshow_release_minutes,
        approval_sla_hours: policy.approval_sla_hours,
        max_driver_hours_per_day: policy.max_driver_hours_per_day,
        min_driver_rest_minutes: policy.min_driver_rest_minutes,
        pool_checkin_radius_meters: policy.pool_checkin_radius_meters,
        pii_purge_enabled: policy.pii_purge_enabled,
        pii_retention_days: policy.pii_retention_days,
        telemetry_retention_days: policy.telemetry_retention_days,
        allow_personal_trip_global: policy.allow_personal_trip_global,
        allow_external_driver_global: policy.allow_external_driver_global,
        live_tracking_enabled: policy.live_tracking_enabled,
        gps_watchdog_mode: policy.gps_watchdog_mode,
        tracking_internal_driver: policy.tracking_internal_driver,
        tracking_self_drive: policy.tracking_self_drive,
        tracking_external_driver: policy.tracking_external_driver,
        gps_ping_moving_sec: policy.gps_ping_moving_sec,
        gps_ping_idle_sec: policy.gps_ping_idle_sec,
        reason: disableReason.trim() || undefined,
      });
      setPolicy(updated);
      setInitialLiveTracking(updated.live_tracking_enabled ?? true);
      setDisableReason("");
      setConfirmOpen(false);
      setSuccessMsg("Kebijakan tenant berhasil diperbarui dan dicatat ke Audit Log.");
    } catch (err) {
      setConfirmOpen(false);
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal memperbarui kebijakan tenant."
      );
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Kebijakan Tenant (Policies)
          </h1>
          <p className="text-sm text-muted-foreground">
            Konfigurasi buffer booking, no-show, perjalanan pribadi, supir eksternal, dan retensi UU PDP.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {canEdit && policy && (
            <Button
              size="sm"
              variant="accent"
              onClick={() => setConfirmOpen(true)}
              disabled={saving}
            >
              <Save className="h-3.5 w-3.5" />
              Simpan Perubahan
            </Button>
          )}
        </div>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}
      {successMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-sm text-status-available">
          <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}

      {loading || !policy ? (
        <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
          {[1, 2, 3, 4].map((i) => (
            <Card key={i} className="h-44 animate-pulse bg-secondary/50" />
          ))}
        </div>
      ) : (
        <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
          <Card className="lg:col-span-2 border-primary/25">
            <CardHeader>
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div className="flex items-center gap-2">
                  <Radio className="h-4 w-4 text-primary" />
                  <div>
                    <CardTitle>Kontrol Live Tracking GPS &amp; Watchdog (3 Lapis)</CardTitle>
                    <CardDescription>
                      Prioritas: (1) Saklar Global ON/OFF → (2) Override per Kendaraan (/master/fleet) → (3) Saklar Mode Pengemudi.
                    </CardDescription>
                  </div>
                </div>
                <StatusBadge
                  status={
                    !policy.live_tracking_enabled
                      ? "OUT_OF_SERVICE"
                      : policy.gps_watchdog_mode === "STRICT_ALERT"
                        ? "AVAILABLE"
                        : "DUE_SOON"
                  }
                  label={
                    !policy.live_tracking_enabled
                      ? "Global NONAKTIF"
                      : policy.gps_watchdog_mode === "STRICT_ALERT"
                        ? "Aktif · Penalti Penuh"
                        : policy.gps_watchdog_mode === "SHADOW_LOG_ONLY"
                          ? "Aktif · Mode Uji Coba"
                          : "Aktif · Watchdog OFF"
                  }
                />
              </div>
            </CardHeader>
            <CardContent className="space-y-5">
              <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-border bg-muted/40 p-3.5">
                <div>
                  <p className="text-sm font-semibold text-foreground">
                    Lapis 1 — Master Switch Live Tracking Global
                  </p>
                  <p className="text-xs text-muted-foreground">
                    Jika dimatikan, seluruh pelacakan GPS HP supir berhenti dan tidak ada penalti kepatuhan (wajib alasan saat simpan).
                  </p>
                </div>
                <button
                  type="button"
                  disabled={!canEdit}
                  onClick={() => setBool("live_tracking_enabled", !policy.live_tracking_enabled)}
                  className={cn(
                    "rounded-full border px-4 py-1.5 text-xs font-bold transition-colors disabled:opacity-50",
                    policy.live_tracking_enabled
                      ? "border-status-available bg-status-available text-primary-foreground"
                      : "border-status-overdue/40 bg-status-overdue-soft text-status-overdue"
                  )}
                >
                  {policy.live_tracking_enabled ? "ON — Tracking Aktif" : "OFF — Tracking Dimatikan"}
                </button>
              </div>

              <div className="grid grid-cols-1 gap-4 md:grid-cols-3">
                <div className="space-y-2 md:col-span-2">
                  <Label>Mode Pengawasan Watchdog GPS</Label>
                  <div className="grid grid-cols-1 gap-2 sm:grid-cols-3">
                    {([
                      { value: "OFF", title: "OFF", desc: "Tanpa alert GPS mati" },
                      { value: "SHADOW_LOG_ONLY", title: "SHADOW_LOG_ONLY", desc: "Uji coba, tanpa penalti skor" },
                      { value: "STRICT_ALERT", title: "STRICT_ALERT", desc: "Alert & penalti penuh" },
                    ] as const).map((opt) => (
                      <button
                        key={opt.value}
                        type="button"
                        disabled={!canEdit || !policy.live_tracking_enabled}
                        onClick={() => setPolicy({ ...policy, gps_watchdog_mode: opt.value })}
                        className={cn(
                          "rounded-lg border p-3 text-left transition-colors disabled:opacity-50",
                          policy.gps_watchdog_mode === opt.value
                            ? "border-primary bg-accent text-primary"
                            : "border-border bg-card text-foreground hover:bg-muted"
                        )}
                      >
                        <p className="font-mono text-xs font-bold">{opt.title}</p>
                        <p className="mt-0.5 text-[11px] text-muted-foreground">{opt.desc}</p>
                      </button>
                    ))}
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-3">
                  <div className="space-y-1.5">
                    <Label htmlFor="pol-ping-mov">Ping Bergerak (dtk)</Label>
                    <Input
                      id="pol-ping-mov"
                      type="number"
                      min={5}
                      max={600}
                      disabled={!canEdit}
                      className="font-mono tabular-nums"
                      value={policy.gps_ping_moving_sec}
                      onChange={(e) => setNum("gps_ping_moving_sec", e.target.value)}
                    />
                  </div>
                  <div className="space-y-1.5">
                    <Label htmlFor="pol-ping-idle">Ping Diam (dtk)</Label>
                    <Input
                      id="pol-ping-idle"
                      type="number"
                      min={15}
                      max={3600}
                      disabled={!canEdit}
                      className="font-mono tabular-nums"
                      value={policy.gps_ping_idle_sec}
                      onChange={(e) => setNum("gps_ping_idle_sec", e.target.value)}
                    />
                  </div>
                </div>
              </div>

              <div className="space-y-2">
                <Label>Lapis 3 — Default per Mode Pengemudi (saat unit = DEFAULT)</Label>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                  <label className="flex items-center gap-2.5 rounded-lg border border-border bg-card p-3 text-xs font-medium cursor-pointer">
                    <input
                      type="checkbox"
                      disabled={!canEdit || !policy.live_tracking_enabled}
                      checked={policy.tracking_internal_driver}
                      onChange={(e) => setBool("tracking_internal_driver", e.target.checked)}
                      className="h-4 w-4 accent-primary"
                    />
                    <span>Supir Internal (INTERNAL_DRIVER)</span>
                  </label>
                  <label className="flex items-center gap-2.5 rounded-lg border border-border bg-card p-3 text-xs font-medium cursor-pointer">
                    <input
                      type="checkbox"
                      disabled={!canEdit || !policy.live_tracking_enabled}
                      checked={policy.tracking_self_drive}
                      onChange={(e) => setBool("tracking_self_drive", e.target.checked)}
                      className="h-4 w-4 accent-primary"
                    />
                    <span>Lepas Kunci (SELF)</span>
                  </label>
                  <label className="flex items-center gap-2.5 rounded-lg border border-border bg-card p-3 text-xs font-medium cursor-pointer">
                    <input
                      type="checkbox"
                      disabled={!canEdit || !policy.live_tracking_enabled}
                      checked={policy.tracking_external_driver}
                      onChange={(e) => setBool("tracking_external_driver", e.target.checked)}
                      className="h-4 w-4 accent-primary"
                    />
                    <span>Supir Eksternal / Vendor</span>
                  </label>
                </div>
              </div>

              {turningOffTracking && (
                <div className="space-y-1.5 rounded-xl border border-status-overdue/30 bg-status-overdue-soft p-3.5">
                  <Label htmlFor="pol-disable-reason" className="text-status-overdue">
                    Alasan Mematikan Live Tracking Global (Wajib)
                  </Label>
                  <Textarea
                    id="pol-disable-reason"
                    value={disableReason}
                    onChange={(e) => setDisableReason(e.target.value)}
                    placeholder="Contoh: Uji coba internal selesai, penyesuaian SOP privasi, atau kendala jaringan massal..."
                    rows={2}
                    className="bg-card text-xs"
                  />
                </div>
              )}
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Buffer Time & No-Show Auto-Release</CardTitle>
              <CardDescription>
                Jeda pembersihan antar booking dan pelepasan otomatis slot tak diambil.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="space-y-1.5">
                <Label htmlFor="pol-buf">Default Buffer Time (menit)</Label>
                <Input
                  id="pol-buf"
                  type="number"
                  min={0}
                  disabled={!canEdit}
                  className="font-mono tabular-nums"
                  value={policy.default_buffer_minutes}
                  onChange={(e) => setNum("default_buffer_minutes", e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="pol-ns">Batas Toleransi No-Show (menit)</Label>
                <Input
                  id="pol-ns"
                  type="number"
                  min={1}
                  disabled={!canEdit}
                  className="font-mono tabular-nums"
                  value={policy.noshow_release_minutes}
                  onChange={(e) => setNum("noshow_release_minutes", e.target.value)}
                />
              </div>
              <label className="inline-flex items-center gap-2 text-xs font-medium text-foreground cursor-pointer">
                <input
                  type="checkbox"
                  disabled={!canEdit}
                  checked={policy.noshow_autorelease_enabled}
                  onChange={(e) =>
                    setBool("noshow_autorelease_enabled", e.target.checked)
                  }
                  className="h-4 w-4 rounded border-border accent-primary"
                />
                Aktifkan Auto-Release No-Show
              </label>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>SLA Approval & Batas Kelelahan Supir</CardTitle>
              <CardDescription>
                Kontrol jam kerja maksimal harian dan radius default Check-In.
              </CardDescription>
            </CardHeader>
            <CardContent className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div className="space-y-1.5">
                <Label htmlFor="pol-sla">SLA Approval (jam)</Label>
                <Input
                  id="pol-sla"
                  type="number"
                  min={1}
                  disabled={!canEdit}
                  className="font-mono tabular-nums"
                  value={policy.approval_sla_hours}
                  onChange={(e) => setNum("approval_sla_hours", e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="pol-rad">Radius Default Pool (meter)</Label>
                <Input
                  id="pol-rad"
                  type="number"
                  min={10}
                  disabled={!canEdit}
                  className="font-mono tabular-nums"
                  value={policy.pool_checkin_radius_meters}
                  onChange={(e) => setNum("pool_checkin_radius_meters", e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="pol-maxh">Maks. Jam Supir / Hari</Label>
                <Input
                  id="pol-maxh"
                  type="number"
                  min={1}
                  disabled={!canEdit}
                  className="font-mono tabular-nums"
                  value={policy.max_driver_hours_per_day}
                  onChange={(e) => setNum("max_driver_hours_per_day", e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="pol-rest">Jeda Istirahat Min. (menit)</Label>
                <Input
                  id="pol-rest"
                  type="number"
                  min={0}
                  disabled={!canEdit}
                  className="font-mono tabular-nums"
                  value={policy.min_driver_rest_minutes}
                  onChange={(e) => setNum("min_driver_rest_minutes", e.target.value)}
                />
              </div>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Perjalanan Pribadi & External Driver</CardTitle>
              <CardDescription>
                Saklar kebijakan global lintas seluruh kendaraan tenant.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-3">
              <label className="flex items-center gap-2.5 text-sm text-foreground cursor-pointer">
                <input
                  type="checkbox"
                  disabled={!canEdit}
                  checked={policy.allow_personal_trip_global}
                  onChange={(e) =>
                    setBool("allow_personal_trip_global", e.target.checked)
                  }
                  className="h-4 w-4 rounded border-border accent-primary"
                />
                Izinkan peminjaman untuk keperluan PRIBADI (global)
              </label>
              <label className="flex items-center gap-2.5 text-sm text-foreground cursor-pointer">
                <input
                  type="checkbox"
                  disabled={!canEdit}
                  checked={policy.allow_external_driver_global}
                  onChange={(e) =>
                    setBool("allow_external_driver_global", e.target.checked)
                  }
                  className="h-4 w-4 rounded border-border accent-primary"
                />
                Izinkan penggunaan EXTERNAL_DRIVER dengan Digital Waiver (global)
              </label>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Retensi Data & Kepatuhan UU PDP</CardTitle>
              <CardDescription>
                Masa simpan otomatis foto KTP/SIM supir eksternal dan GPS mentah.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                <div className="space-y-1.5">
                  <Label htmlFor="pol-pii">Retensi PII KTP/SIM (hari)</Label>
                  <Input
                    id="pol-pii"
                    type="number"
                    min={0}
                    disabled={!canEdit}
                    className="font-mono tabular-nums"
                    value={policy.pii_retention_days}
                    onChange={(e) => setNum("pii_retention_days", e.target.value)}
                  />
                </div>
                <div className="space-y-1.5">
                  <Label htmlFor="pol-tel">Retensi Telemetri GPS (hari)</Label>
                  <Input
                    id="pol-tel"
                    type="number"
                    min={0}
                    disabled={!canEdit}
                    className="font-mono tabular-nums"
                    value={policy.telemetry_retention_days}
                    onChange={(e) => setNum("telemetry_retention_days", e.target.value)}
                  />
                </div>
              </div>
              <label className="inline-flex items-center gap-2 text-xs font-medium text-foreground cursor-pointer">
                <input
                  type="checkbox"
                  disabled={!canEdit}
                  checked={policy.pii_purge_enabled}
                  onChange={(e) => setBool("pii_purge_enabled", e.target.checked)}
                  className="h-4 w-4 rounded border-border accent-primary"
                />
                Aktifkan Auto-Purge foto KTP/SIM setelah masa retensi berakhir
              </label>
            </CardContent>
          </Card>
        </div>
      )}

      <SopPolicySettingsCard />

      <ConfirmDialog
        open={confirmOpen}
        onClose={() => setConfirmOpen(false)}
        onConfirm={handleConfirmSave}
        loading={saving}
        title="Simpan Perubahan Kebijakan?"
        description="Perubahan ini langsung berlaku untuk validasi booking baru dan akan dicatat di aud_audit_logs."
        confirmLabel="Ya, Simpan"
      />
    </div>
  );
}

export default function MasterPoliciesPage() {
  return (
    <RouteGuard permission="view:master">
      <PoliciesMasterContent />
    </RouteGuard>
  );
}
