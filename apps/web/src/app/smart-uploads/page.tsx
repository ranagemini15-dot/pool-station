"use client";

import * as React from "react";
import {
  AlertCircle,
  CheckCircle2,
  FileScan,
  Plus,
  RefreshCw,
  Sparkles,
  Upload,
} from "lucide-react";
import { resolveMediaUrl, uploadMediaFile } from "@/lib/api";
import {
  createSmartUpload,
  getSmartUploads,
  verifySmartUpload,
  type SmartUpload,
} from "@/lib/fleetio-api";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

const DOC_TYPES: SmartUpload["doc_type"][] = [
  "FUEL_RECEIPT",
  "TOLL_RECEIPT",
  "WORK_ORDER_INVOICE",
  "STNK",
  "KIR",
  "INSURANCE",
  "FINE_TICKET",
];

function SmartUploadsContent() {
  const { can } = useRole();
  const canManage = can("action:manage_wo") || can("action:edit_master") || can("view:expenses");

  const [items, setItems] = React.useState<SmartUpload[]>([]);
  const [search, setSearch] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [saving, setSaving] = React.useState(false);

  // Upload drawer
  const [uploadOpen, setUploadOpen] = React.useState(false);
  const [docType, setDocType] = React.useState<SmartUpload["doc_type"]>("FUEL_RECEIPT");
  const [fileName, setFileName] = React.useState("");
  const [fileUrl, setFileUrl] = React.useState("");
  const [rawText, setRawText] = React.useState("");
  const [uploadingFile, setUploadingFile] = React.useState(false);

  // Verify drawer
  const [verifyTarget, setVerifyTarget] = React.useState<SmartUpload | null>(null);
  const [editJson, setEditJson] = React.useState("{}");

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      setItems(await getSmartUploads());
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal memuat daftar Smart Uploads.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const handleUpload = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!fileName.trim()) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      await createSmartUpload({
        doc_type: docType,
        file_name: fileName.trim(),
        file_url: fileUrl.trim() || undefined,
        raw_ocr_text: rawText.trim() || undefined,
      });
      setUploadOpen(false);
      setFileName("");
      setFileUrl("");
      setRawText("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal memproses dokumen OCR.");
    } finally {
      setSaving(false);
    }
  };

  const handleVerify = async (status: "VERIFIED" | "APPLIED") => {
    if (!verifyTarget) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      const parsed = JSON.parse(editJson) as Record<string, unknown>;
      await verifySmartUpload(verifyTarget.id, { status, extracted_json: parsed });
      setVerifyTarget(null);
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "JSON ekstraksi tidak valid.");
    } finally {
      setSaving(false);
    }
  };

  const pendingCount = items.filter((i) => i.status === "UPLOADED" || i.status === "EXTRACTED").length;
  const verifiedCount = items.filter((i) => i.status === "VERIFIED" || i.status === "APPLIED").length;
  const confValues = items.map((i) => i.confidence_score ?? 0).filter((n) => n > 0);
  const avgConf = confValues.length > 0 ? confValues.reduce((a, b) => a + b, 0) / confValues.length : 0;
  const q = search.trim().toLowerCase();
  const filtered = items.filter(
    (i) => !q || `${i.file_name} ${i.doc_type} ${i.status}`.toLowerCase().includes(q)
  );

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Smart Uploads (AI OCR)"
        count={items.length}
        countLabel="dokumen"
        subtitle="Ekstraksi otomatis nominal Rupiah, liter BBM, plat nomor, tanggal & nomor nota dari struk/STNK."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari nama file, jenis dokumen, status..."
        extraActions={
          <div className="flex items-center gap-2">
            <Button variant="outline-teal" size="sm" onClick={loadData} disabled={loading}>
              <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
            {canManage && (
              <Button variant="accent" size="sm" onClick={() => setUploadOpen(true)}>
                <Plus className="h-3.5 w-3.5" />
                Ekstrak Dokumen
              </Button>
            )}
          </div>
        }
      />

      {errorMsg && (
        <div className="flex items-center gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-xs text-status-overdue">
          <AlertCircle className="h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-4">
        <MetricStatCard label="Total Dokumen" value={items.length} icon={FileScan} tone="booked" />
        <MetricStatCard label="Menunggu Verifikasi" value={pendingCount} icon={Sparkles} tone={pendingCount > 0 ? "due-soon" : "available"} />
        <MetricStatCard label="Terverifikasi" value={verifiedCount} icon={CheckCircle2} tone="available" />
        <MetricStatCard label="Rata-rata Confidence" value={`${avgConf.toFixed(1)}%`} icon={Sparkles} tone="primary" />
      </div>

      <Card>
        <CardContent className="overflow-x-auto pt-4">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-border bg-muted/60 text-muted-foreground">
              <tr>
                <th className="px-3 py-2 font-semibold">File & Jenis</th>
                <th className="px-3 py-2 font-semibold">Hasil Ekstraksi</th>
                <th className="px-3 py-2 font-semibold text-right">Confidence</th>
                <th className="px-3 py-2 font-semibold">Status</th>
                <th className="px-3 py-2 font-semibold text-right">Aksi</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-border">
              {filtered.map((item) => (
                <tr key={item.id} className="hover:bg-accent/30">
                  <td className="px-3 py-2.5">
                    <p className="font-bold text-foreground">{item.file_name}</p>
                    <p className="text-[11px] text-muted-foreground">
                      {item.doc_type} · {formatDateTimeID(item.created_at)}
                    </p>
                  </td>
                  <td className="px-3 py-2.5 font-mono text-[11px] text-foreground">
                    {Object.entries(item.extracted_json)
                      .slice(0, 4)
                      .map(([k, v]) => `${k}=${String(v)}`)
                      .join(" · ") || "-"}
                  </td>
                  <td className="px-3 py-2.5 text-right font-mono tabular-nums">
                    {item.confidence_score ? `${item.confidence_score.toFixed(1)}%` : "-"}
                  </td>
                  <td className="px-3 py-2.5">
                    <StatusBadge
                      status={
                        item.status === "VERIFIED" || item.status === "APPLIED"
                          ? "AVAILABLE"
                          : item.status === "FAILED"
                            ? "FAILED"
                            : "DUE_SOON"
                      }
                      label={item.status}
                    />
                  </td>
                  <td className="px-3 py-2.5 text-right">
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() => {
                        setVerifyTarget(item);
                        setEditJson(JSON.stringify(item.extracted_json, null, 2));
                      }}
                    >
                      Tinjau
                    </Button>
                  </td>
                </tr>
              ))}
              {filtered.length === 0 && (
                <tr>
                  <td colSpan={5} className="py-10 text-center text-muted-foreground">
                    Belum ada dokumen Smart Upload.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </CardContent>
      </Card>

      <DrawerModal
        open={uploadOpen}
        onClose={() => setUploadOpen(false)}
        title="Ekstrak Dokumen OCR Baru"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setUploadOpen(false)}>Batal</Button>
            <Button variant="accent" form="ocr-form" type="submit" disabled={saving}>Proses Ekstraksi</Button>
          </>
        }
      >
        <form id="ocr-form" onSubmit={handleUpload} className="space-y-3">
          <div className="space-y-1">
            <Label>Jenis Dokumen</Label>
            <Select value={docType} onChange={(e) => setDocType(e.target.value as SmartUpload["doc_type"])}>
              {DOC_TYPES.map((dt) => (
                <option key={dt} value={dt}>{dt}</option>
              ))}
            </Select>
          </div>
          <div className="space-y-1">
            <Label>Nama File</Label>
            <Input value={fileName} onChange={(e) => setFileName(e.target.value)} required placeholder="struk-pertamina-d1001syg.jpg" />
          </div>
          <div className="space-y-1">
            <Label>Unggah Foto Dokumen (Ke Object Storage)</Label>
            <div className="flex flex-wrap items-center gap-2">
              <label className="inline-flex cursor-pointer items-center gap-1.5 rounded-md border border-border bg-card px-3 py-1.5 text-xs font-semibold text-foreground transition-colors hover:bg-secondary">
                <Upload className="h-3.5 w-3.5 text-primary" />
                {uploadingFile ? "Mengunggah..." : "Pilih Foto (JPG/PNG/WEBP)"}
                <input
                  type="file"
                  accept=".jpg,.jpeg,.png,.webp,image/jpeg,image/png,image/webp"
                  className="hidden"
                  disabled={uploadingFile}
                  onChange={async (e) => {
                    const file = e.target.files?.[0];
                    if (!file) return;
                    setUploadingFile(true);
                    setErrorMsg(null);
                    try {
                      const uploaded = await uploadMediaFile(file, "documents");
                      setFileName((prev) => prev || file.name);
                      setFileUrl(uploaded.media_url);
                    } catch (err) {
                      setErrorMsg(
                        err instanceof Error
                          ? err.message
                          : "Gagal mengunggah foto dokumen."
                      );
                    } finally {
                      setUploadingFile(false);
                      e.target.value = "";
                    }
                  }}
                />
              </label>
              {fileUrl && (
                <a
                  href={resolveMediaUrl(fileUrl)}
                  target="_blank"
                  rel="noreferrer"
                  className="text-[11px] font-medium text-primary hover:underline"
                >
                  Lihat File
                </a>
              )}
            </div>
            {fileUrl && (
              <div className="mt-1.5 overflow-hidden rounded-lg border border-border bg-muted/40 p-1">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img
                  src={resolveMediaUrl(fileUrl)}
                  alt="Preview dokumen"
                  className="max-h-36 w-auto rounded object-contain"
                />
              </div>
            )}
          </div>
          <div className="space-y-1">
            <Label>URL File (Opsional)</Label>
            <Input value={fileUrl} onChange={(e) => setFileUrl(e.target.value)} placeholder="https://..." />
          </div>
          <div className="space-y-1">
            <div className="flex items-center justify-between">
              <Label>Teks Hasil Scan / OCR</Label>
              <button
                type="button"
                onClick={() =>
                  setRawText(
                    "SPBU 34.40212 No: INV-2026-0091\nTanggal: 2026-12-26\nPlat: D 1001 SYG\nVolume: 32.5 Liter\nTotal: Rp 435.000"
                  )
                }
                className="text-[11px] font-semibold text-primary hover:underline"
              >
                Isi Contoh Nota
              </button>
            </div>
            <Textarea rows={5} value={rawText} onChange={(e) => setRawText(e.target.value)} placeholder="Tempel teks nota/STNK untuk ekstraksi otomatis..." />
          </div>
        </form>
      </DrawerModal>

      <DrawerModal
        open={Boolean(verifyTarget)}
        onClose={() => setVerifyTarget(null)}
        title={verifyTarget ? `Verifikasi · ${verifyTarget.file_name}` : "Verifikasi"}
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setVerifyTarget(null)}>Batal</Button>
            <Button variant="outline-teal" onClick={() => handleVerify("APPLIED")} disabled={saving}>
              Tandai Applied
            </Button>
            <Button variant="accent" onClick={() => handleVerify("VERIFIED")} disabled={saving}>
              Verifikasi
            </Button>
          </>
        }
      >
        <div className="space-y-3">
          <p className="text-xs text-muted-foreground">
            Periksa dan sesuaikan JSON hasil ekstraksi sebelum disetujui.
          </p>
          <Textarea rows={10} className="font-mono text-xs" value={editJson} onChange={(e) => setEditJson(e.target.value)} />
        </div>
      </DrawerModal>
    </div>
  );
}

export default function SmartUploadsPage() {
  return (
    <RouteGuard permission="view:expenses">
      <SmartUploadsContent />
    </RouteGuard>
  );
}
