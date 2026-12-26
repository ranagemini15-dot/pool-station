"use client";

import * as React from "react";
import {
  AlertCircle,
  AlertTriangle,
  CheckCircle2,
  Cloud,
  Database,
  Eye,
  EyeOff,
  HardDrive,
  RefreshCw,
  Save,
  Server,
  ShieldCheck,
  Zap,
} from "lucide-react";
import {
  ApiClientError,
  getStorageSettings,
  testStorageSettings,
  updateStorageSettings,
} from "@/lib/api";
import type {
  ObjectStorageSettings,
  StorageProvider,
  StorageTestResult,
} from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

interface ProviderPreset {
  id: StorageProvider;
  label: string;
  subtitle: string;
  badge: string;
  endpoint: string;
  bucket: string;
  region: string;
  usePathStyle: boolean;
  note: string;
  icon: React.ComponentType<{ className?: string }>;
}

const PROVIDER_PRESETS: ProviderPreset[] = [
  {
    id: "MINIO",
    label: "MinIO (Self-Hosted)",
    subtitle: "Server lokal / on-premise kantor",
    badge: "S3 Path-Style",
    endpoint: "http://192.168.1.6:9000",
    bucket: "pool-station-media",
    region: "us-east-1",
    usePathStyle: true,
    note: "Gunakan port S3 API MinIO (:9000), bukan port Web Console (:9001/browser).",
    icon: Server,
  },
  {
    id: "RUSTFS",
    label: "RustFS (Self-Hosted)",
    subtitle: "Apache 2.0, hemat RAM & cepat",
    badge: "S3 Path-Style",
    endpoint: "http://localhost:9000",
    bucket: "pool-station-media",
    region: "us-east-1",
    usePathStyle: true,
    note: "Alternatif drop-in MinIO berlisensi Apache 2.0 dengan port API default :9000.",
    icon: Zap,
  },
  {
    id: "GCS_S3",
    label: "Google Cloud Storage",
    subtitle: "GCS S3 Interoperability (HMAC)",
    badge: "Cloud S3",
    endpoint: "https://storage.googleapis.com",
    bucket: "pool-station-media",
    region: "auto",
    usePathStyle: true,
    note: "Aktifkan Interoperability di GCP Console → Storage → Settings lalu buat HMAC Access Key & Secret.",
    icon: Cloud,
  },
  {
    id: "AWS_S3",
    label: "Amazon AWS S3",
    subtitle: "Virtual-Hosted Style resmi AWS",
    badge: "Cloud S3",
    endpoint: "https://s3.ap-southeast-1.amazonaws.com",
    bucket: "pool-station-media",
    region: "ap-southeast-1",
    usePathStyle: false,
    note: "Gunakan IAM User dengan izin s3:PutObject, s3:GetObject, s3:DeleteObject, dan s3:ListBucket.",
    icon: Cloud,
  },
  {
    id: "CLOUDFLARE_R2",
    label: "Cloudflare R2",
    subtitle: "Zero egress fee, global CDN",
    badge: "Cloud S3",
    endpoint: "https://ACCOUNT_ID.r2.cloudflarestorage.com",
    bucket: "pool-station-media",
    region: "auto",
    usePathStyle: true,
    note: "Ganti ACCOUNT_ID dengan Account ID Cloudflare Anda; buat R2 API Token (Object Read & Write).",
    icon: Database,
  },
  {
    id: "LOCAL",
    label: "Penyimpanan Lokal Server",
    subtitle: "Disk server API (tanpa S3)",
    badge: "Local Disk",
    endpoint: "",
    bucket: "",
    region: "local",
    usePathStyle: true,
    note: "File disimpan pada folder REPORT_IMAGE_DIR di server API. Cocok untuk development.",
    icon: HardDrive,
  },
];

interface ObjectStorageSettingsPanelProps {
  canManage: boolean;
}

export function ObjectStorageSettingsPanel({
  canManage,
}: ObjectStorageSettingsPanelProps) {
  const [loading, setLoading] = React.useState(true);
  const [saving, setSaving] = React.useState(false);
  const [testing, setTesting] = React.useState(false);
  const [showSecret, setShowSecret] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);
  const [testResult, setTestResult] = React.useState<StorageTestResult | null>(
    null
  );
  const [savedMeta, setSavedMeta] =
    React.useState<ObjectStorageSettings | null>(null);

  const [provider, setProvider] = React.useState<StorageProvider>("MINIO");
  const [endpoint, setEndpoint] = React.useState("http://192.168.1.6:9000");
  const [bucket, setBucket] = React.useState("pool-station-media");
  const [region, setRegion] = React.useState("us-east-1");
  const [accessKey, setAccessKey] = React.useState("");
  const [secretKey, setSecretKey] = React.useState("");
  const [usePathStyle, setUsePathStyle] = React.useState(true);
  const [publicBaseUrl, setPublicBaseUrl] = React.useState("");
  const [presignTtl, setPresignTtl] = React.useState("15");
  const [fallbackLocalRead, setFallbackLocalRead] = React.useState(true);
  const [isActive, setIsActive] = React.useState(true);

  const loadSettings = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const data = await getStorageSettings();
      setSavedMeta(data);
      setProvider(data.provider || "LOCAL");
      setEndpoint(data.endpoint || "http://192.168.1.6:9000");
      setBucket(data.bucket || "pool-station-media");
      setRegion(data.region || "us-east-1");
      setUsePathStyle(data.use_path_style);
      setPublicBaseUrl(data.public_base_url || "");
      setPresignTtl(String(data.presign_ttl_minutes || 15));
      setFallbackLocalRead(data.fallback_local_read);
      setIsActive(data.is_active);
      setAccessKey("");
      setSecretKey("");
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat pengaturan Object Storage."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    void loadSettings();
  }, [loadSettings]);

  const applyPreset = (preset: ProviderPreset) => {
    setProvider(preset.id);
    setTestResult(null);
    setSuccessMsg(null);
    setErrorMsg(null);
    if (preset.id === "LOCAL") {
      setUsePathStyle(true);
      return;
    }
    setEndpoint(preset.endpoint);
    if (!bucket.trim()) setBucket(preset.bucket);
    setRegion(preset.region);
    setUsePathStyle(preset.usePathStyle);
  };

  const activePreset = PROVIDER_PRESETS.find((p) => p.id === provider);
  const looksLikeConsoleUrl =
    provider !== "LOCAL" &&
    (/:9001\b/.test(endpoint) || /\/browser\b/i.test(endpoint));

  const buildPayload = () => ({
    provider,
    endpoint: endpoint.trim().replace(/\/+$/, ""),
    bucket: bucket.trim(),
    region: region.trim() || "us-east-1",
    access_key: accessKey.trim() || undefined,
    secret_key: secretKey.trim() || undefined,
    use_path_style: usePathStyle,
    public_base_url: publicBaseUrl.trim().replace(/\/+$/, ""),
    presign_ttl_minutes: Math.max(1, Math.min(10080, Number(presignTtl) || 15)),
    fallback_local_read: fallbackLocalRead,
    is_active: isActive,
  });

  const handleTest = async () => {
    setTesting(true);
    setTestResult(null);
    setErrorMsg(null);
    try {
      const res = await testStorageSettings(buildPayload());
      setTestResult(res);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal menjalankan uji koneksi storage."
      );
    } finally {
      setTesting(false);
    }
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canManage) return;
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const updated = await updateStorageSettings(buildPayload());
      setSavedMeta(updated);
      setAccessKey("");
      setSecretKey("");
      setSuccessMsg(
        `Pengaturan Object Storage disimpan. Driver aktif saat ini: ${updated.active_runtime_provider}${updated.active_runtime_bucket ? ` (${updated.active_runtime_bucket})` : ""} — langsung berlaku tanpa restart server.`
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menyimpan pengaturan Object Storage."
      );
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-4">
      {/* Runtime Status Banner */}
      <Card className="border-border bg-card p-4">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex items-center gap-3">
            <span className="flex h-10 w-10 items-center justify-center rounded-xl bg-accent text-primary">
              <ShieldCheck className="h-5 w-5" />
            </span>
            <div>
              <p className="text-sm font-semibold text-foreground">
                Object Storage Dinamis (Hot-Swap Tanpa Restart)
              </p>
              <p className="text-xs text-muted-foreground">
                Aktif di runtime:{" "}
                <strong className="text-foreground">
                  {savedMeta?.active_runtime_provider || "Memuat..."}
                </strong>
                {savedMeta?.active_runtime_bucket
                  ? ` · Bucket: ${savedMeta.active_runtime_bucket}`
                  : ""}
                {" · "}Kredensial terenkripsi AES-256-GCM
              </p>
            </div>
          </div>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={() => void loadSettings()}
            disabled={loading}
          >
            <RefreshCw
              className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
            />
            Segarkan
          </Button>
        </div>
      </Card>

      {successMsg && (
        <div className="flex items-start gap-2 rounded-lg border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-xs text-status-available">
          <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}
      {errorMsg && (
        <div className="flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-xs text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* 6 Provider Presets */}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
        {PROVIDER_PRESETS.map((preset) => {
          const Icon = preset.icon;
          const selected = provider === preset.id;
          return (
            <button
              key={preset.id}
              type="button"
              onClick={() => applyPreset(preset)}
              disabled={!canManage}
              className={`flex flex-col items-start gap-2 rounded-xl border p-3.5 text-left transition-all ${
                selected
                  ? "border-primary bg-accent/60 ring-1 ring-primary/30"
                  : "border-border bg-card hover:border-primary/40 hover:bg-secondary/40"
              }`}
            >
              <div className="flex w-full items-center justify-between gap-2">
                <span
                  className={`flex h-8 w-8 items-center justify-center rounded-lg ${
                    selected
                      ? "bg-primary text-primary-foreground"
                      : "bg-secondary text-primary"
                  }`}
                >
                  <Icon className="h-4 w-4" />
                </span>
                <span className="rounded-full border border-border bg-card px-2 py-0.5 text-[10px] font-semibold text-muted-foreground">
                  {preset.badge}
                </span>
              </div>
              <div>
                <p className="text-sm font-semibold text-foreground">
                  {preset.label}
                </p>
                <p className="text-[11px] text-muted-foreground">
                  {preset.subtitle}
                </p>
              </div>
            </button>
          );
        })}
      </div>

      {/* Config Form */}
      <Card>
        <CardHeader className="pb-3">
          <CardTitle className="text-base">
            Konfigurasi {activePreset?.label || provider}
          </CardTitle>
          {activePreset && (
            <p className="text-xs text-muted-foreground">{activePreset.note}</p>
          )}
        </CardHeader>
        <CardContent>
          <form onSubmit={handleSave} className="space-y-4">
            {provider !== "LOCAL" && (
              <>
                <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
                  <div className="space-y-1.5 md:col-span-2">
                    <Label htmlFor="s3-endpoint">Endpoint S3 API URL</Label>
                    <Input
                      id="s3-endpoint"
                      value={endpoint}
                      onChange={(e) => setEndpoint(e.target.value)}
                      placeholder="http://192.168.1.6:9000"
                      disabled={!canManage}
                      required
                    />
                    {looksLikeConsoleUrl && (
                      <div className="flex items-start gap-2 rounded-lg border border-status-due-soon/35 bg-status-due-soon-soft px-3 py-2 text-[11px] text-status-due-soon">
                        <AlertTriangle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                        <span>
                          URL ini mengarah ke Web Console MinIO (port{" "}
                          <code className="font-mono">:9001</code> /{" "}
                          <code className="font-mono">/browser</code>). Untuk
                          upload API S3, gunakan port{" "}
                          <code className="font-mono font-semibold">:9000</code>{" "}
                          (contoh:{" "}
                          <code className="font-mono">
                            http://192.168.1.6:9000
                          </code>
                          ).
                        </span>
                      </div>
                    )}
                  </div>

                  <div className="space-y-1.5">
                    <Label htmlFor="s3-bucket">Nama Bucket</Label>
                    <Input
                      id="s3-bucket"
                      value={bucket}
                      onChange={(e) => setBucket(e.target.value)}
                      placeholder="pool-station-media"
                      disabled={!canManage}
                      required
                    />
                  </div>

                  <div className="space-y-1.5">
                    <Label htmlFor="s3-region">Region</Label>
                    <Input
                      id="s3-region"
                      value={region}
                      onChange={(e) => setRegion(e.target.value)}
                      placeholder="us-east-1 / auto / ap-southeast-1"
                      disabled={!canManage}
                    />
                  </div>

                  <div className="space-y-1.5">
                    <Label htmlFor="s3-access">
                      Access Key{" "}
                      {savedMeta?.has_access_key && (
                        <span className="font-mono text-[10px] font-normal text-status-available">
                          (Tersimpan: {savedMeta.access_key_masked})
                        </span>
                      )}
                    </Label>
                    <Input
                      id="s3-access"
                      value={accessKey}
                      onChange={(e) => setAccessKey(e.target.value)}
                      placeholder={
                        savedMeta?.has_access_key
                          ? "Kosongkan jika tidak ingin mengubah"
                          : "Masukkan Access Key / HMAC Access ID"
                      }
                      disabled={!canManage}
                      autoComplete="off"
                    />
                  </div>

                  <div className="space-y-1.5">
                    <Label htmlFor="s3-secret">
                      Secret Key{" "}
                      {savedMeta?.has_secret_key && (
                        <span className="text-[10px] font-normal text-status-available">
                          (Tersimpan &amp; terenkripsi)
                        </span>
                      )}
                    </Label>
                    <div className="relative">
                      <Input
                        id="s3-secret"
                        type={showSecret ? "text" : "password"}
                        value={secretKey}
                        onChange={(e) => setSecretKey(e.target.value)}
                        placeholder={
                          savedMeta?.has_secret_key
                            ? "Kosongkan jika tidak ingin mengubah"
                            : "Masukkan Secret Key / HMAC Secret"
                        }
                        disabled={!canManage}
                        className="pr-10"
                        autoComplete="new-password"
                      />
                      <button
                        type="button"
                        onClick={() => setShowSecret((v) => !v)}
                        className="absolute right-2.5 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground"
                        aria-label="Tampilkan atau sembunyikan Secret Key"
                      >
                        {showSecret ? (
                          <EyeOff className="h-4 w-4" />
                        ) : (
                          <Eye className="h-4 w-4" />
                        )}
                      </button>
                    </div>
                  </div>

                  <div className="space-y-1.5">
                    <Label htmlFor="s3-public">
                      Public / CDN Base URL (Opsional)
                    </Label>
                    <Input
                      id="s3-public"
                      value={publicBaseUrl}
                      onChange={(e) => setPublicBaseUrl(e.target.value)}
                      placeholder="Kosongkan untuk memakai Endpoint utama"
                      disabled={!canManage}
                    />
                  </div>

                  <div className="space-y-1.5">
                    <Label htmlFor="s3-ttl">Masa Aktif Presigned URL (Menit)</Label>
                    <Input
                      id="s3-ttl"
                      type="number"
                      min={1}
                      max={10080}
                      value={presignTtl}
                      onChange={(e) => setPresignTtl(e.target.value)}
                      disabled={!canManage}
                    />
                  </div>
                </div>

                <div className="flex flex-wrap gap-5 pt-1 text-xs">
                  <label className="inline-flex cursor-pointer items-center gap-2">
                    <input
                      type="checkbox"
                      checked={usePathStyle}
                      onChange={(e) => setUsePathStyle(e.target.checked)}
                      disabled={!canManage}
                      className="rounded border-border"
                    />
                    <span className="text-foreground">
                      Gunakan <strong>Path-Style</strong> (wajib untuk MinIO,
                      RustFS, GCS &amp; R2)
                    </span>
                  </label>
                  <label className="inline-flex cursor-pointer items-center gap-2">
                    <input
                      type="checkbox"
                      checked={fallbackLocalRead}
                      onChange={(e) => setFallbackLocalRead(e.target.checked)}
                      disabled={!canManage}
                      className="rounded border-border"
                    />
                    <span className="text-foreground">
                      Fallback baca foto lama dari disk lokal
                    </span>
                  </label>
                  <label className="inline-flex cursor-pointer items-center gap-2">
                    <input
                      type="checkbox"
                      checked={isActive}
                      onChange={(e) => setIsActive(e.target.checked)}
                      disabled={!canManage}
                      className="rounded border-border"
                    />
                    <span className="text-foreground">Aktifkan konfigurasi ini</span>
                  </label>
                </div>
              </>
            )}

            {testResult && (
              <div
                className={`rounded-xl border p-3.5 text-xs ${
                  testResult.reachable && testResult.can_write
                    ? "border-status-available/30 bg-status-available-soft text-status-available"
                    : "border-status-overdue/30 bg-status-overdue-soft text-status-overdue"
                }`}
              >
                <div className="flex items-center justify-between gap-2 font-semibold">
                  <span className="inline-flex items-center gap-1.5">
                    {testResult.reachable && testResult.can_write ? (
                      <CheckCircle2 className="h-4 w-4" />
                    ) : (
                      <AlertCircle className="h-4 w-4" />
                    )}
                    {testResult.reachable && testResult.can_write
                      ? "Uji Koneksi Berhasil (Read / Write OK)"
                      : "Uji Koneksi Gagal"}
                  </span>
                  <span className="font-mono tabular-nums">
                    {testResult.latency_ms} ms
                  </span>
                </div>
                <p className="mt-1">{testResult.message}</p>
              </div>
            )}

            {savedMeta?.last_test_at && !testResult && (
              <p className="text-[11px] text-muted-foreground">
                Uji terakhir ({formatDateTimeID(savedMeta.last_test_at)}):{" "}
                <strong
                  className={
                    savedMeta.last_test_status === "OK"
                      ? "text-status-available"
                      : "text-status-overdue"
                  }
                >
                  {savedMeta.last_test_status || "-"}
                </strong>{" "}
                — {savedMeta.last_test_message}
              </p>
            )}

            <div className="flex flex-wrap items-center justify-end gap-2 border-t border-border pt-4">
              <Button
                type="button"
                variant="outline"
                size="sm"
                onClick={() => void handleTest()}
                disabled={testing || saving || !canManage}
              >
                <RefreshCw
                  className={`h-3.5 w-3.5 ${testing ? "animate-spin" : ""}`}
                />
                {testing ? "Menguji..." : "Test Koneksi (Read/Write)"}
              </Button>
              {canManage && (
                <Button
                  type="submit"
                  variant="accent"
                  size="sm"
                  disabled={saving || testing}
                >
                  <Save className="h-3.5 w-3.5" />
                  {saving ? "Menyimpan..." : "Simpan & Aktifkan"}
                </Button>
              )}
            </div>
          </form>
        </CardContent>
      </Card>
    </div>
  );
}
