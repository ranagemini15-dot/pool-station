"use client";

import * as React from "react";
import Link from "next/link";
import {
  AlertTriangle,
  ArrowRight,
  Camera,
  Check,
  CheckCircle2,
  Copy,
  Printer,
  QrCode,
  RotateCcw,
  ScanLine,
  ShieldCheck,
  XCircle,
} from "lucide-react";
import { QrCameraScannerModal } from "@/components/domain/QrCameraScannerModal";
import {
  verifyBookingDocumentQR,
  type DocumentVerifyResult,
} from "@/lib/bookingDocumentsApi";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { useRole } from "@/components/domain/RoleContext";

interface ScanHistoryItem {
  token: string;
  scannedAt: string;
  valid: boolean;
  reason: string;
  bookingCode?: string;
  plateNumber?: string;
}

interface SecurityQrVerifyPanelProps {
  onVerifiedBooking?: (result: DocumentVerifyResult) => void;
  onProceedHandover?: (result: DocumentVerifyResult) => void;
}

function fmtTime(iso?: string) {
  if (!iso) return "-";
  return new Date(iso).toLocaleString("id-ID", {
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

function describeReason(reason: string): { title: string; subtitle: string } {
  switch (reason) {
    case "VALID_FOR_CHECKOUT":
      return {
        title: "SAH — IZINKAN KELUAR POOL (CHECK-OUT)",
        subtitle:
          "Booking berstatus APPROVED. Cocokkan kunci, STNK, kartu e-toll, dan identitas pengemudi sebelum membuka portal.",
      };
    case "ACTIVE_IN_USE_FOR_CHECKIN":
      return {
        title: "AKTIF — SIAP MASUK KEMBALI (CHECK-IN)",
        subtitle:
          "Unit sedang dalam status CHECKED_OUT. Lanjutkan pencatatan KM akhir, level BBM, dan inspeksi kembali.",
      };
    case "TOKEN_NOT_FOUND":
      return {
        title: "DITOLAK — QR / KODE TIDAK TERDAFTAR",
        subtitle:
          "Token tidak ditemukan pada tenant ini. Pastikan cetakan berasal dari sistem Pool Station resmi.",
      };
    default:
      return {
        title: `DITOLAK — STATUS TIDAK VALID (${reason.replace("INVALID_BOOKING_STATUS_", "")})`,
        subtitle:
          "Cetakan ini tidak lagi berlaku untuk keluar/masuk gerbang (kemungkinan sudah dibatalkan, auto-released, atau selesai).",
      };
  }
}

export function SecurityQrVerifyPanel({
  onVerifiedBooking,
  onProceedHandover,
}: SecurityQrVerifyPanelProps) {
  const { persona, tenantId } = useRole();
  const allowedRoles = ["SECURITY", "ADMIN_GA", "SUPER_ADMIN"];
  const canVerify = allowedRoles.includes(persona.role);

  const [tokenInput, setTokenInput] = React.useState("");
  const [loading, setLoading] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [result, setResult] = React.useState<DocumentVerifyResult | null>(null);
  const [copied, setCopied] = React.useState(false);
  const [cameraOpen, setCameraOpen] = React.useState(false);
  const [history, setHistory] = React.useState<ScanHistoryItem[]>([]);

  const inputRef = React.useRef<HTMLInputElement | null>(null);

  if (!canVerify) {
    return null;
  }

  const handleVerify = async (e?: React.FormEvent, overrideToken?: string) => {
    if (e) e.preventDefault();
    const raw = (overrideToken ?? tokenInput).trim();
    if (!raw) {
      setErrorMsg("Masukkan atau pindai QR Token / Kode Booking terlebih dahulu.");
      return;
    }

    setLoading(true);
    setErrorMsg(null);
    setCopied(false);

    try {
      const data = await verifyBookingDocumentQR(raw, {
        tenantId,
        userId: persona.id,
        userRole: persona.role,
      });
      setResult(data);
      setHistory((prev) =>
        [
          {
            token: raw,
            scannedAt: new Date().toISOString(),
            valid: data.valid,
            reason: data.reason,
            bookingCode: data.booking_code,
            plateNumber: data.plate_number,
          },
          ...prev.filter((item) => item.token !== raw),
        ].slice(0, 5)
      );

      if (onVerifiedBooking) {
        onVerifiedBooking(data);
      }
    } catch (err) {
      setResult(null);
      setErrorMsg(
        err instanceof Error ? err.message : "Gagal memverifikasi QR cetakan."
      );
    } finally {
      setLoading(false);
    }
  };

  const handleReset = () => {
    setTokenInput("");
    setResult(null);
    setErrorMsg(null);
    setCopied(false);
    inputRef.current?.focus();
  };

  const handleCopyBookingCode = async (code: string) => {
    try {
      await navigator.clipboard.writeText(code);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      // fallback diam bila clipboard tidak tersedia
    }
  };

  const verdict = result ? describeReason(result.reason) : null;

  return (
    <Card className="border-primary/25 bg-card p-4 sm:p-5">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="flex items-start gap-2.5">
          <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-primary/10 text-primary">
            <ShieldCheck className="h-5 w-5" />
          </div>
          <div>
            <div className="flex flex-wrap items-center gap-2">
              <h2 className="font-heading text-sm font-bold text-foreground sm:text-base">
                Verifikasi QR Cetakan — Pos Security
              </h2>
              <span className="rounded-full border border-primary/30 bg-primary/10 px-2 py-0.5 text-[11px] font-semibold text-primary">
                Gate Pass &amp; Surat Jalan
              </span>
              {onVerifiedBooking && (
                <span className="rounded-full border border-border bg-secondary px-2 py-0.5 text-[11px] font-medium text-muted-foreground">
                  Auto-Sync Handover
                </span>
              )}
            </div>
            <p className="mt-0.5 text-xs text-muted-foreground">
              Pindai QR pada slip Gate Pass / Surat Jalan fisik (mendukung scanner USB)
              atau ketik Kode Booking untuk memastikan dokumen belum dibatalkan.
            </p>
          </div>
        </div>

        {(result || tokenInput) && (
          <Button
            type="button"
            variant="ghost"
            size="sm"
            onClick={handleReset}
            className="text-xs"
          >
            <RotateCcw className="h-3.5 w-3.5" />
            Scan Baru
          </Button>
        )}
      </div>

      <form
        onSubmit={(e) => handleVerify(e)}
        className="mt-4 flex flex-col gap-2 sm:flex-row"
      >
        <div className="relative flex-1">
          <QrCode className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            ref={inputRef}
            value={tokenInput}
            onChange={(e) => setTokenInput(e.target.value)}
            placeholder="Scan QR Gate Pass atau ketik kode booking (mis. BKG-20261224-0001)..."
            className="pl-9 font-mono text-xs sm:text-sm"
            autoComplete="off"
          />
        </div>
        <div className="flex flex-wrap items-center gap-2 shrink-0">
          <Button
            type="button"
            variant="accent"
            onClick={() => setCameraOpen(true)}
            className="min-h-[40px] flex-1 sm:flex-none"
          >
            <Camera className="h-4 w-4" />
            Scan Kamera
          </Button>
          <Button type="submit" disabled={loading} className="min-h-[40px] flex-1 sm:flex-none">
            <ScanLine className="h-4 w-4" />
            {loading ? "Memverifikasi..." : "Verifikasi Gerbang"}
          </Button>
        </div>
      </form>

      {errorMsg && (
        <div className="mt-3 flex items-start gap-2 rounded-lg border border-destructive/30 bg-destructive/10 p-3 text-xs text-destructive">
          <XCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {result && verdict && (
        <div
          className={cn(
            "mt-4 rounded-xl border p-4",
            result.valid
              ? "border-primary/35 bg-primary/5"
              : "border-destructive/40 bg-destructive/10"
          )}
        >
          <div className="flex flex-wrap items-start justify-between gap-3">
            <div className="flex items-start gap-2.5">
              {result.valid ? (
                <CheckCircle2 className="mt-0.5 h-5 w-5 shrink-0 text-primary" />
              ) : (
                <XCircle className="mt-0.5 h-5 w-5 shrink-0 text-destructive" />
              )}
              <div>
                <p
                  className={cn(
                    "font-heading text-sm font-bold",
                    result.valid ? "text-primary" : "text-destructive"
                  )}
                >
                  {verdict.title}
                </p>
                <p className="mt-0.5 text-xs text-muted-foreground">
                  {verdict.subtitle}
                </p>
              </div>
            </div>

            {result.booking_code && (
              <div className="flex flex-wrap items-center gap-1.5">
                {result.valid && onProceedHandover && (
                  <Button
                    type="button"
                    size="sm"
                    onClick={() => onProceedHandover(result)}
                  >
                    {result.status === "APPROVED"
                      ? "Buka Form Check-Out"
                      : "Buka Form Check-In"}
                    <ArrowRight className="h-3.5 w-3.5" />
                  </Button>
                )}
                <Button
                  type="button"
                  size="sm"
                  variant="outline"
                  onClick={() => handleCopyBookingCode(result.booking_code!)}
                >
                  {copied ? (
                    <>
                      <Check className="h-3.5 w-3.5 text-primary" />
                      Tersalin
                    </>
                  ) : (
                    <>
                      <Copy className="h-3.5 w-3.5" />
                      Salin Kode
                    </>
                  )}
                </Button>
                {result.booking_id && result.valid && (
                  <>
                    <Link
                      href={`/bookings/${result.booking_id}/print?type=GATE_PASS`}
                    >
                      <Button type="button" size="sm" variant="outline">
                        <Printer className="h-3.5 w-3.5" />
                        Gate Pass
                      </Button>
                    </Link>
                    <Link
                      href={`/bookings/${result.booking_id}/print?type=SURAT_JALAN`}
                    >
                      <Button type="button" size="sm" variant="outline">
                        <Printer className="h-3.5 w-3.5" />
                        Surat Jalan
                      </Button>
                    </Link>
                  </>
                )}
              </div>
            )}
          </div>

          {result.booking_code && (
            <div className="mt-3 grid grid-cols-2 gap-3 border-t border-border/70 pt-3 text-xs sm:grid-cols-4">
              <div>
                <p className="text-[11px] text-muted-foreground">Plat Nomor</p>
                <p className="font-heading text-sm font-bold tabular-nums text-foreground">
                  {result.plate_number || "-"}
                </p>
              </div>
              <div>
                <p className="text-[11px] text-muted-foreground">
                  Kode Booking / Status
                </p>
                <p className="font-mono font-semibold tabular-nums text-foreground">
                  {result.booking_code}
                </p>
                <p className="text-[11px] text-muted-foreground">
                  {result.status || "-"}
                </p>
              </div>
              <div>
                <p className="text-[11px] text-muted-foreground">
                  Pengemudi ({result.driver_mode || "-"})
                </p>
                <p className="font-semibold text-foreground">
                  {result.driver_name || "-"}
                </p>
              </div>
              <div>
                <p className="text-[11px] text-muted-foreground">
                  Estimasi Kembali
                </p>
                <p className="font-mono tabular-nums text-foreground">
                  {fmtTime(result.planned_end_time)}
                </p>
                {result.destination && (
                  <p className="truncate text-[11px] text-muted-foreground">
                    Tujuan: {result.destination}
                  </p>
                )}
              </div>
            </div>
          )}

          {result.valid && result.driver_mode === "EXTERNAL_DRIVER" && (
            <div className="mt-3 flex items-start gap-2 rounded-lg border border-border bg-secondary/50 p-2.5 text-xs text-foreground">
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-primary" />
              <span>
                <strong>Pengemudi Eksternal (Pihak Ketiga):</strong> Wajib
                cocokkan <strong>KTP &amp; SIM asli</strong> pengemudi di gerbang
                serta pastikan Waiver fisik sudah ditandatangani bila disyaratkan SOP.
              </span>
            </div>
          )}
        </div>
      )}

      {history.length > 0 && (
        <div className="mt-3 border-t border-border pt-3">
          <p className="mb-1.5 text-[11px] font-semibold uppercase tracking-wide text-muted-foreground">
            Riwayat Verifikasi Sesi Ini
          </p>
          <div className="flex flex-wrap gap-1.5">
            {history.map((item) => (
              <button
                key={item.token}
                type="button"
                onClick={() => {
                  setTokenInput(item.token);
                  handleVerify(undefined, item.token);
                }}
                className={cn(
                  "inline-flex items-center gap-1.5 rounded-md border px-2 py-1 text-[11px] font-mono tabular-nums transition-colors hover:bg-secondary",
                  item.valid
                    ? "border-primary/30 bg-primary/5 text-foreground"
                    : "border-destructive/30 bg-destructive/5 text-destructive"
                )}
              >
                {item.valid ? (
                  <CheckCircle2 className="h-3 w-3 text-primary" />
                ) : (
                  <XCircle className="h-3 w-3 text-destructive" />
                )}
                <span>{item.plateNumber || item.token}</span>
                {item.bookingCode && (
                  <span className="text-muted-foreground">
                    · {item.bookingCode}
                  </span>
                )}
              </button>
            ))}
          </div>
        </div>
      )}
      <QrCameraScannerModal
        open={cameraOpen}
        onClose={() => setCameraOpen(false)}
        onScanSuccess={(code) => {
          setCameraOpen(false);
          setTokenInput(code);
          void handleVerify(undefined, code);
        }}
        title="Scan QR Gate Pass / Surat Jalan"
        subtitle="Arahkan kamera belakang HP ke QR atau barcode pada dokumen/HP pengemudi."
      />
    </Card>
  );
}
