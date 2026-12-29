"use client";

import * as React from "react";
import {
  AlertCircle,
  Bell,
  CheckCircle2,
  FileJson,
  Loader2,
  RefreshCw,
  Send,
  ShieldCheck,
  Smartphone,
} from "lucide-react";
import {
  ApiClientError,
  getPushSettings,
  testPushSettings,
  updatePushSettings,
} from "@/lib/api";
import type { PushSettingsView } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";

interface PushNotificationSettingsPanelProps {
  canManage: boolean;
}

export function PushNotificationSettingsPanel({
  canManage,
}: PushNotificationSettingsPanelProps) {
  const [settings, setSettings] = React.useState<PushSettingsView | null>(null);
  const [loading, setLoading] = React.useState(true);
  const [saving, setSaving] = React.useState(false);
  const [testing, setTesting] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  const [isActive, setIsActive] = React.useState(false);
  const [provider, setProvider] = React.useState<"FCM_V1" | "DISABLED">(
    "FCM_V1"
  );
  const [serviceAccountJson, setServiceAccountJson] = React.useState("");
  const [targetUserId, setTargetUserId] = React.useState("");
  const [testTitle, setTestTitle] = React.useState(
    "Uji Notifikasi Pool Station"
  );
  const [testBody, setTestBody] = React.useState(
    "Push Notification FCM HTTP v1 terhubung normal ke perangkat Anda."
  );

  const uniqueTargetUsers = React.useMemo(() => {
    const devs = settings?.registered_devices ?? [];
    const seen = new Set<string>();
    const out: { user_id: string; label: string }[] = [];
    for (const d of devs) {
      if (!d.user_id || seen.has(d.user_id)) continue;
      seen.add(d.user_id);
      const name = d.full_name || d.email || d.user_id;
      const role = d.role ? ` (${d.role})` : "";
      const dev = d.device_name ? ` — ${d.device_name}` : "";
      out.push({ user_id: d.user_id, label: `${name}${role}${dev}` });
    }
    return out;
  }, [settings?.registered_devices]);

  const loadSettings = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const data = await getPushSettings();
      setSettings(data);
      setIsActive(Boolean(data.is_active));
      setProvider(data.provider === "DISABLED" ? "DISABLED" : "FCM_V1");
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat konfigurasi Push Notification."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadSettings();
  }, [loadSettings]);

  const handleFileUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const text = await file.text();
      JSON.parse(text);
      setServiceAccountJson(text);
      setErrorMsg(null);
      setSuccessMsg(`File "${file.name}" dimuat — klik Simpan Konfigurasi.`);
    } catch {
      setErrorMsg("File yang dipilih bukan format JSON yang valid.");
    }
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canManage) return;
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const updated = await updatePushSettings({
        provider,
        is_active: isActive,
        ...(serviceAccountJson.trim()
          ? { service_account_json: serviceAccountJson.trim() }
          : {}),
      });
      setSettings(updated);
      setServiceAccountJson("");
      setSuccessMsg(
        "Konfigurasi FCM HTTP v1 tersimpan & terenkripsi AES-256-GCM."
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal menyimpan konfigurasi FCM."
      );
    } finally {
      setSaving(false);
    }
  };

  const handleTest = async (sendPush: boolean) => {
    if (!canManage) return;
    setTesting(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const res = await testPushSettings({
        send_test_push: sendPush,
        target_user_id: sendPush ? targetUserId || undefined : undefined,
        title: testTitle.trim(),
        body: testBody.trim(),
      });
      if (res.status === "OK") {
        setSuccessMsg(res.message);
      } else {
        setErrorMsg(res.message);
      }
      await loadSettings();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal menguji koneksi Firebase."
      );
    } finally {
      setTesting(false);
    }
  };

  if (loading && !settings) {
    return (
      <Card>
        <CardContent className="flex items-center justify-center gap-2 py-10 text-sm text-muted-foreground">
          <Loader2 className="h-4 w-4 animate-spin" />
          Memuat pengaturan Push Notification FCM...
        </CardContent>
      </Card>
    );
  }

  return (
    <div className="space-y-5">
      {/* Status Banner */}
      <Card>
        <CardContent className="flex flex-wrap items-center justify-between gap-4 p-4">
          <div className="flex items-center gap-3">
            <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-accent text-primary">
              <Bell className="h-5 w-5" />
            </div>
            <div>
              <div className="flex flex-wrap items-center gap-2">
                <h2 className="text-sm font-bold text-foreground">
                  Firebase Cloud Messaging (FCM HTTP v1)
                </h2>
                <StatusBadge
                  status={
                    settings?.is_active &&
                    (settings.has_service_account ||
                      settings.env_fallback_active)
                      ? "CONNECTED"
                      : "OUT_OF_SERVICE"
                  }
                  label={
                    settings?.is_active &&
                    (settings.has_service_account ||
                      settings.env_fallback_active)
                      ? "FCM Aktif"
                      : "Belum Aktif"
                  }
                />
              </div>
              <p className="text-xs text-muted-foreground tabular-nums">
                Project:{" "}
                <strong className="text-foreground">
                  {settings?.project_id || "-"}
                </strong>{" "}
                · Perangkat Android aktif:{" "}
                <strong className="text-foreground">
                  {settings?.active_devices_count ?? 0}
                </strong>{" "}
                · Kredensial terenkripsi AES-256-GCM
              </p>
            </div>
          </div>

          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={loadSettings}
            disabled={loading}
          >
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Segarkan
          </Button>
        </CardContent>
      </Card>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-xs text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}
      {successMsg && (
        <div className="flex items-start gap-2 rounded-lg border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-xs text-status-available">
          <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}

      {/* Configuration Form */}
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="flex items-center gap-2 text-sm font-bold">
            <ShieldCheck className="h-4 w-4 text-primary" />
            Konfigurasi Service Account Firebase
          </CardTitle>
        </CardHeader>
        <CardContent>
          <form onSubmit={handleSave} className="space-y-4">
            <div className="grid gap-4 sm:grid-cols-2">
              <div className="space-y-1.5">
                <Label>Status Provider</Label>
                <div className="flex gap-2">
                  <button
                    type="button"
                    disabled={!canManage}
                    onClick={() => {
                      setProvider("FCM_V1");
                      setIsActive(true);
                    }}
                    className={`flex-1 rounded-lg border px-3 py-2 text-xs font-semibold transition-colors ${
                      provider === "FCM_V1" && isActive
                        ? "border-primary bg-primary text-primary-foreground"
                        : "border-border bg-card text-foreground hover:bg-muted"
                    }`}
                  >
                    Aktif (FCM HTTP v1)
                  </button>
                  <button
                    type="button"
                    disabled={!canManage}
                    onClick={() => {
                      setProvider("DISABLED");
                      setIsActive(false);
                    }}
                    className={`flex-1 rounded-lg border px-3 py-2 text-xs font-semibold transition-colors ${
                      provider === "DISABLED" || !isActive
                        ? "border-primary bg-accent text-primary"
                        : "border-border bg-card text-foreground hover:bg-muted"
                    }`}
                  >
                    Nonaktif
                  </button>
                </div>
              </div>

              <div className="space-y-1.5">
                <Label>Client Email Tersimpan</Label>
                <Input
                  value={settings?.client_email || "Belum diatur"}
                  readOnly
                  className="bg-muted/40 font-mono text-xs"
                />
              </div>
            </div>

            <div className="space-y-1.5">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <Label htmlFor="fcm-sa-json">
                  Firebase Service Account JSON{" "}
                  {settings?.has_service_account && (
                    <span className="font-normal text-status-available">
                      (Tersimpan &amp; terenkripsi — kosongkan bila tidak diubah)
                    </span>
                  )}
                </Label>
                {canManage && (
                  <label className="inline-flex cursor-pointer items-center gap-1.5 rounded-md border border-border bg-card px-2.5 py-1 text-[11px] font-semibold text-primary hover:bg-accent">
                    <FileJson className="h-3.5 w-3.5" />
                    Unggah File .json
                    <input
                      type="file"
                      accept=".json,application/json"
                      onChange={handleFileUpload}
                      className="hidden"
                    />
                  </label>
                )}
              </div>
              <Textarea
                id="fcm-sa-json"
                rows={4}
                disabled={!canManage}
                value={serviceAccountJson}
                onChange={(e) => setServiceAccountJson(e.target.value)}
                placeholder='{"type":"service_account","project_id":"...","private_key":"-----BEGIN PRIVATE KEY-----...","client_email":"..."}'
                className="font-mono text-xs"
              />
            </div>

            <div className="grid gap-3 rounded-xl border border-border bg-muted/20 p-3 sm:grid-cols-3">
              <div className="space-y-1">
                <Label htmlFor="fcm-test-target" className="text-[11px]">
                  Target Penerima Uji Push
                </Label>
                <select
                  id="fcm-test-target"
                  value={targetUserId}
                  onChange={(e) => setTargetUserId(e.target.value)}
                  className="h-8 w-full rounded-md border border-input bg-card px-2.5 text-xs text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
                >
                  <option value="">Akun Saya (Login Web Saat Ini)</option>
                  {(settings?.registered_devices?.length ?? 0) > 0 && (
                    <option value="ALL">
                      Semua Perangkat Terdaftar (
                      {settings?.registered_devices?.length ?? 0})
                    </option>
                  )}
                  {uniqueTargetUsers.map((u) => (
                    <option key={u.user_id} value={u.user_id}>
                      {u.label}
                    </option>
                  ))}
                </select>
              </div>
              <div className="space-y-1">
                <Label htmlFor="fcm-test-title" className="text-[11px]">
                  Judul Uji Push
                </Label>
                <Input
                  id="fcm-test-title"
                  value={testTitle}
                  onChange={(e) => setTestTitle(e.target.value)}
                  className="h-8 text-xs"
                />
              </div>
              <div className="space-y-1">
                <Label htmlFor="fcm-test-body" className="text-[11px]">
                  Isi Pesan Uji Push
                </Label>
                <Input
                  id="fcm-test-body"
                  value={testBody}
                  onChange={(e) => setTestBody(e.target.value)}
                  className="h-8 text-xs"
                />
              </div>
            </div>

            {canManage && (
              <div className="flex flex-wrap items-center gap-2">
                <Button type="submit" disabled={saving}>
                  {saving && <Loader2 className="h-4 w-4 animate-spin" />}
                  Simpan Konfigurasi
                </Button>
                <Button
                  type="button"
                  variant="outline"
                  disabled={testing}
                  onClick={() => handleTest(false)}
                >
                  {testing ? (
                    <Loader2 className="h-4 w-4 animate-spin" />
                  ) : (
                    <ShieldCheck className="h-4 w-4" />
                  )}
                  Uji Kredensial Google
                </Button>
                <Button
                  type="button"
                  variant="outline-teal"
                  disabled={testing}
                  onClick={() => handleTest(true)}
                >
                  <Send className="h-4 w-4" />
                  Kirim Test Push
                </Button>
              </div>
            )}

            {settings?.last_test_at && (
              <p className="text-[11px] text-muted-foreground tabular-nums">
                Uji terakhir: {formatDateTimeID(settings.last_test_at)} ·{" "}
                <strong
                  className={
                    settings.last_test_status === "OK"
                      ? "text-status-available"
                      : "text-status-overdue"
                  }
                >
                  {settings.last_test_status}
                </strong>{" "}
                — {settings.last_test_message}
              </p>
            )}
          </form>
        </CardContent>
      </Card>

      {/* Setup Guide */}
      <Card>
        <CardContent className="space-y-2 p-4 text-xs text-muted-foreground">
          <p className="flex items-center gap-1.5 font-bold text-foreground">
            <Smartphone className="h-4 w-4 text-primary" />
            Panduan Aktivasi 3 Langkah (Firebase Console)
          </p>
          <ol className="list-decimal space-y-1 pl-5 leading-relaxed">
            <li>
              Buat project di Firebase Console, tambahkan aplikasi Android dengan
              package name{" "}
              <code className="rounded bg-muted px-1 py-0.5 font-mono text-[11px] text-foreground">
                com.sygmacorp.pool_station_mobile
              </code>
              , lalu simpan{" "}
              <code className="rounded bg-muted px-1 py-0.5 font-mono text-[11px] text-foreground">
                google-services.json
              </code>{" "}
              ke folder{" "}
              <code className="rounded bg-muted px-1 py-0.5 font-mono text-[11px] text-foreground">
                apps/mobile/android/app/
              </code>
              .
            </li>
            <li>
              Di <strong>Project Settings → Service accounts</strong>, klik{" "}
              <strong>Generate new private key</strong> lalu unggah file{" "}
              <code>.json</code> tersebut pada form di atas.
            </li>
            <li>
              Rebuild &amp; install ulang APK Android agar token FCM otomatis
              terdaftar saat pengguna login.
            </li>
          </ol>
        </CardContent>
      </Card>

      {/* Registered Active Devices */}
      <Card>
        <CardHeader className="pb-2">
          <CardTitle className="flex items-center gap-2 text-sm font-bold">
            <Smartphone className="h-4 w-4 text-primary" />
            Perangkat Android Terdaftar Aktif (
            {settings?.registered_devices?.length ?? 0})
          </CardTitle>
        </CardHeader>
        <CardContent>
          {!settings?.registered_devices ||
          settings.registered_devices.length === 0 ? (
            <p className="py-6 text-center text-xs text-muted-foreground">
              Belum ada perangkat Android aktif terdaftar. Buka aplikasi Pool
              Station di HP lalu login agar token FCM terkirim otomatis ke
              server.
            </p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead>
                  <tr className="border-b border-border text-[11px] text-muted-foreground">
                    <th className="py-2 pr-3 font-semibold">Pengguna</th>
                    <th className="py-2 pr-3 font-semibold">Role</th>
                    <th className="py-2 pr-3 font-semibold">Perangkat</th>
                    <th className="py-2 pr-3 font-semibold">Token</th>
                    <th className="py-2 font-semibold">Terakhir Aktif</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {settings.registered_devices.map((dev) => (
                    <tr key={dev.id} className="align-top">
                      <td className="py-2 pr-3">
                        <p className="font-semibold text-foreground">
                          {dev.full_name || "-"}
                        </p>
                        <p className="text-[11px] text-muted-foreground">
                          {dev.email || dev.user_id}
                        </p>
                      </td>
                      <td className="whitespace-nowrap py-2 pr-3 font-mono text-[11px] font-semibold text-foreground">
                        {dev.role || "-"}
                      </td>
                      <td className="py-2 pr-3 text-[11px] text-foreground">
                        {dev.device_name || dev.platform}{" "}
                        <span className="text-muted-foreground">
                          ({dev.platform} v{dev.app_version || "-"})
                        </span>
                      </td>
                      <td className="whitespace-nowrap py-2 pr-3 font-mono text-[11px] text-muted-foreground">
                        {dev.token_mask}
                      </td>
                      <td className="whitespace-nowrap py-2 font-mono text-[11px] text-muted-foreground tabular-nums">
                        {formatDateTimeID(dev.last_seen_at)}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </CardContent>
      </Card>

      {/* Delivery Logs */}
      <Card>
        <CardHeader className="pb-2">
          <CardTitle className="text-sm font-bold">
            Log Pengiriman Terbaru (25 terakhir)
          </CardTitle>
        </CardHeader>
        <CardContent>
          {!settings || settings.delivery_logs.length === 0 ? (
            <p className="py-6 text-center text-xs text-muted-foreground">
              Belum ada aktivitas pengiriman Push Notification.
            </p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead>
                  <tr className="border-b border-border text-[11px] text-muted-foreground">
                    <th className="py-2 pr-3 font-semibold">Waktu</th>
                    <th className="py-2 pr-3 font-semibold">Event</th>
                    <th className="py-2 pr-3 font-semibold">Pesan</th>
                    <th className="py-2 pr-3 font-semibold">Status</th>
                    <th className="py-2 font-semibold">Keterangan</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {settings.delivery_logs.map((log) => (
                    <tr key={log.id} className="align-top">
                      <td className="whitespace-nowrap py-2 pr-3 font-mono text-[11px] text-muted-foreground tabular-nums">
                        {formatDateTimeID(log.created_at)}
                      </td>
                      <td className="whitespace-nowrap py-2 pr-3 font-mono text-[11px] font-semibold text-foreground">
                        {log.event_type}
                      </td>
                      <td className="py-2 pr-3">
                        <p className="font-semibold text-foreground">
                          {log.title}
                        </p>
                        <p className="text-[11px] text-muted-foreground">
                          {log.body}
                        </p>
                      </td>
                      <td className="py-2 pr-3">
                        <StatusBadge
                          status={
                            log.status === "SENT"
                              ? "COMPLETED"
                              : log.status === "FAILED"
                                ? "FAILED"
                                : "DUE_SOON"
                          }
                          label={log.status}
                        />
                      </td>
                      <td className="max-w-xs py-2 text-[11px] text-muted-foreground">
                        {log.error_message || log.fcm_message_id || "-"}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </CardContent>
      </Card>
    </div>
  );
}
