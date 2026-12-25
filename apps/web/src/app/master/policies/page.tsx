"use client";

import * as React from "react";
import { AlertCircle, CheckCircle2, RefreshCw, Save } from "lucide-react";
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
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { SopPolicySettingsCard } from "@/components/domain/SopPolicySettingsCard";

function PoliciesMasterContent() {
  const { can } = useRole();
  const canEdit = can("action:edit_master");

  const [policy, setPolicy] = React.useState<TenantPolicy | null>(null);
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
      setPolicy(data);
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

  const handleConfirmSave = async () => {
    if (!policy) return;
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
      });
      setPolicy(updated);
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
