"use client";

import * as React from "react";
import {
  AlertCircle,
  Camera,
  Flashlight,
  FlashlightOff,
  ImageUp,
  RefreshCw,
  SwitchCamera,
  X,
} from "lucide-react";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";

export interface QrCameraScannerModalProps {
  open: boolean;
  onClose: () => void;
  onScanSuccess: (normalizedCode: string, rawText: string) => void;
  title?: string;
  subtitle?: string;
}

interface CameraOption {
  id: string;
  label: string;
}

/**
 * Normalisasi hasil scan QR/Barcode agar cocok dengan format Pool Station:
 * - JSON object ({ gate_pass_qr, qr_token, qr_code, vehicle_qr_code, booking_code, token })
 * - URL magic link / query param (/m/pre-checkout/{token}, ?token=..., ?qr=..., ?code=...)
 * - Kode mentah (GP-BKG-..., GP-DRV-..., QR-VEH-..., BKG-..., DRV-..., plat nomor, Barcode 1D)
 */
export function extractScannedCode(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) return "";

  if (trimmed.startsWith("{") && trimmed.endsWith("}")) {
    try {
      const obj = JSON.parse(trimmed) as Record<string, unknown>;
      const candidates = [
        obj.gate_pass_qr,
        obj.qr_token,
        obj.qr_code,
        obj.vehicle_qr_code,
        obj.booking_code,
        obj.token,
      ];
      for (const c of candidates) {
        if (typeof c === "string" && c.trim()) {
          return c.trim();
        }
      }
    } catch {
      // bukan JSON valid, lanjutkan ke parser URL / plain text
    }
  }

  if (/^https?:\/\//i.test(trimmed)) {
    try {
      const url = new URL(trimmed);
      for (const param of ["token", "qr", "code", "booking_code"]) {
        const val = url.searchParams.get(param);
        if (val && val.trim()) return val.trim();
      }
      const magicMatch = url.pathname.match(
        /\/m\/(?:pre-checkout|post-checkin)\/([^/?#]+)/i
      );
      if (magicMatch?.[1]) {
        return decodeURIComponent(magicMatch[1]).trim();
      }
    } catch {
      // URL tidak valid, pakai teks mentah
    }
  }

  return trimmed;
}

function playScanBeep() {
  if (typeof window === "undefined") return;
  try {
    navigator.vibrate?.(120);
  } catch {
    // getar opsional
  }
  try {
    const AudioCtx =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext?: typeof AudioContext })
        .webkitAudioContext;
    if (!AudioCtx) return;
    const ctx = new AudioCtx();
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = "sine";
    osc.frequency.value = 1046;
    gain.gain.value = 0.08;
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start();
    window.setTimeout(() => {
      osc.stop();
      ctx.close().catch(() => {});
    }, 90);
  } catch {
    // suara opsional
  }
}

export function QrCameraScannerModal({
  open,
  onClose,
  onScanSuccess,
  title = "Scan QR / Barcode",
  subtitle = "Arahkan kamera belakang HP ke QR Gate Pass, Stiker QR Mobil, atau Barcode.",
}: QrCameraScannerModalProps) {
  const reactId = React.useId();
  const readerId = React.useMemo(
    () => `ps-qr-reader-${reactId.replace(/[^a-zA-Z0-9_-]/g, "")}`,
    [reactId]
  );

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const scannerRef = React.useRef<any>(null);
  const handledRef = React.useRef(false);
  const fileInputRef = React.useRef<HTMLInputElement | null>(null);
  const onScanRef = React.useRef(onScanSuccess);
  const onCloseRef = React.useRef(onClose);

  const [cameras, setCameras] = React.useState<CameraOption[]>([]);
  const [selectedCameraId, setSelectedCameraId] = React.useState<string | null>(
    null
  );
  const [starting, setStarting] = React.useState(false);
  const [cameraError, setCameraError] = React.useState<string | null>(null);
  const [torchSupported, setTorchSupported] = React.useState(false);
  const [torchOn, setTorchOn] = React.useState(false);
  const [fileScanning, setFileScanning] = React.useState(false);
  const [retrySeed, setRetrySeed] = React.useState(0);

  React.useEffect(() => {
    onScanRef.current = onScanSuccess;
    onCloseRef.current = onClose;
  }, [onScanSuccess, onClose]);

  const stopScannerInstance = React.useCallback(async () => {
    const inst = scannerRef.current;
    scannerRef.current = null;
    if (!inst) return;
    try {
      await inst.stop();
    } catch {
      // abaikan bila kamera belum aktif / sudah berhenti
    }
    try {
      inst.clear();
    } catch {
      // abaikan bila DOM sudah dilepas
    }
  }, []);

  React.useEffect(() => {
    if (!open) {
      handledRef.current = false;
      setTorchOn(false);
      setTorchSupported(false);
      setCameraError(null);
      return;
    }

    let cancelled = false;
    handledRef.current = false;
    setCameraError(null);
    setTorchOn(false);
    setTorchSupported(false);
    setStarting(true);

    const startCamera = async () => {
      if (typeof window !== "undefined" && !window.isSecureContext) {
        setCameraError(
          "Akses kamera browser wajib melalui HTTPS (mis. https://pool.rananugraha.online/handover) atau localhost."
        );
        setStarting(false);
        return;
      }

      if (
        typeof navigator === "undefined" ||
        !navigator.mediaDevices ||
        typeof navigator.mediaDevices.getUserMedia !== "function"
      ) {
        setCameraError(
          "Browser ini tidak mendukung akses kamera langsung. Gunakan tombol Foto / Upload QR di bawah."
        );
        setStarting(false);
        return;
      }

      try {
        const mod = await import("html5-qrcode");
        if (cancelled) return;

        // Tunggu 1 frame agar container div sudah terpasang
        await new Promise((r) => window.requestAnimationFrame(() => r(null)));
        if (cancelled) return;

        const containerEl = document.getElementById(readerId);
        if (!containerEl) return;

        const supportedFormats = [
          mod.Html5QrcodeSupportedFormats.QR_CODE,
          mod.Html5QrcodeSupportedFormats.CODE_128,
          mod.Html5QrcodeSupportedFormats.CODE_39,
          mod.Html5QrcodeSupportedFormats.EAN_13,
          mod.Html5QrcodeSupportedFormats.EAN_8,
          mod.Html5QrcodeSupportedFormats.UPC_A,
          mod.Html5QrcodeSupportedFormats.ITF,
          mod.Html5QrcodeSupportedFormats.CODABAR,
          mod.Html5QrcodeSupportedFormats.PDF_417,
        ];

        const scanner = new mod.Html5Qrcode(readerId, {
          formatsToSupport: supportedFormats,
          verbose: false,
        });
        scannerRef.current = scanner;

        const cameraConstraint: string | MediaTrackConstraints = selectedCameraId
          ? selectedCameraId
          : { facingMode: "environment" };

        await scanner.start(
          cameraConstraint,
          {
            fps: 12,
            qrbox: (viewfinderWidth: number, viewfinderHeight: number) => {
              const side = Math.max(
                180,
                Math.min(
                  Math.floor(Math.min(viewfinderWidth, viewfinderHeight) * 0.72),
                  280
                )
              );
              return { width: side, height: side };
            },
          },
          (decodedText: string) => {
            if (handledRef.current || cancelled) return;
            const normalized = extractScannedCode(decodedText);
            if (!normalized) return;
            handledRef.current = true;
            playScanBeep();
            void stopScannerInstance().finally(() => {
              onScanRef.current(normalized, decodedText);
              onCloseRef.current();
            });
          },
          () => {
            // frame belum memuat QR/barcode — abaikan
          }
        );

        if (cancelled) {
          await stopScannerInstance();
          return;
        }

        try {
          const cams = await mod.Html5Qrcode.getCameras();
          if (!cancelled && Array.isArray(cams)) {
            setCameras(cams.map((c) => ({ id: c.id, label: c.label })));
          }
        } catch {
          // daftar kamera opsional
        }

        try {
          const caps = scanner.getRunningTrackCameraCapabilities();
          const torchFeat = caps?.torchFeature?.();
          if (!cancelled && torchFeat && torchFeat.isSupported()) {
            setTorchSupported(true);
          }
        } catch {
          // torch tidak didukung pada perangkat ini
        }
      } catch (err) {
        if (cancelled) return;
        const msg = err instanceof Error ? err.message : String(err);
        const name =
          err && typeof err === "object" && "name" in err
            ? String((err as { name?: unknown }).name)
            : "";

        if (
          name === "NotAllowedError" ||
          /permission|denied|notallowed/i.test(msg)
        ) {
          setCameraError(
            "Izin kamera ditolak. Aktifkan izin Kamera untuk situs ini di pengaturan browser HP, lalu tekan Coba Lagi."
          );
        } else if (
          name === "NotFoundError" ||
          /not found|no device|no camera/i.test(msg)
        ) {
          setCameraError(
            "Kamera tidak ditemukan pada perangkat ini. Gunakan tombol Foto / Upload QR di bawah."
          );
        } else {
          setCameraError(
            "Gagal membuka kamera. Pastikan kamera tidak sedang dipakai aplikasi lain, atau gunakan tombol Foto / Upload QR."
          );
        }
        await stopScannerInstance();
      } finally {
        if (!cancelled) setStarting(false);
      }
    };

    void startCamera();

    return () => {
      cancelled = true;
      void stopScannerInstance();
    };
  }, [open, readerId, selectedCameraId, retrySeed, stopScannerInstance]);

  const handleToggleTorch = async () => {
    const inst = scannerRef.current;
    if (!inst) return;
    try {
      const torchFeat = inst.getRunningTrackCameraCapabilities?.().torchFeature?.();
      if (torchFeat?.isSupported?.()) {
        const next = !torchOn;
        await torchFeat.apply(next);
        setTorchOn(next);
      }
    } catch {
      setTorchSupported(false);
    }
  };

  const handleSwitchCamera = () => {
    if (cameras.length < 2) return;
    const currentIdx = selectedCameraId
      ? cameras.findIndex((c) => c.id === selectedCameraId)
      : 0;
    const nextCam = cameras[(currentIdx + 1) % cameras.length];
    if (nextCam) {
      setSelectedCameraId(nextCam.id);
    }
  };

  const handleFileChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = "";
    if (!file) return;

    setFileScanning(true);
    setCameraError(null);
    try {
      const mod = await import("html5-qrcode");
      let decoded = "";

      if (scannerRef.current) {
        await stopScannerInstance();
      }

      const fileScanner = new mod.Html5Qrcode(readerId, {
        formatsToSupport: [
          mod.Html5QrcodeSupportedFormats.QR_CODE,
          mod.Html5QrcodeSupportedFormats.CODE_128,
          mod.Html5QrcodeSupportedFormats.CODE_39,
          mod.Html5QrcodeSupportedFormats.EAN_13,
          mod.Html5QrcodeSupportedFormats.EAN_8,
          mod.Html5QrcodeSupportedFormats.UPC_A,
          mod.Html5QrcodeSupportedFormats.ITF,
          mod.Html5QrcodeSupportedFormats.CODABAR,
          mod.Html5QrcodeSupportedFormats.PDF_417,
        ],
        verbose: false,
      });
      decoded = await fileScanner.scanFile(file, false);
      try {
        fileScanner.clear();
      } catch {
        // abaikan
      }

      const normalized = extractScannedCode(decoded);
      if (!normalized) {
        setCameraError("QR atau barcode tidak terbaca pada gambar tersebut.");
        return;
      }
      playScanBeep();
      onScanRef.current(normalized, decoded);
      onCloseRef.current();
    } catch {
      setCameraError(
        "QR / Barcode tidak terdeteksi pada foto. Pastikan gambar terang, fokus, dan tidak buram."
      );
    } finally {
      setFileScanning(false);
    }
  };

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-foreground/70 p-0 backdrop-blur-[2px] sm:items-center sm:p-4"
      role="dialog"
      aria-modal="true"
      aria-label={title}
      onClick={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div className="flex w-full max-w-md flex-col overflow-hidden rounded-t-2xl border border-border bg-card shadow-card-overlap sm:rounded-2xl">
        {/* Header */}
        <div className="flex items-start justify-between gap-3 border-b border-border px-4 py-3.5">
          <div className="flex items-start gap-2.5 min-w-0">
            <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-accent text-primary">
              <Camera className="h-5 w-5" />
            </div>
            <div className="min-w-0">
              <h3 className="font-heading text-sm font-bold text-foreground">
                {title}
              </h3>
              <p className="mt-0.5 text-xs text-muted-foreground">{subtitle}</p>
            </div>
          </div>
          <Button
            type="button"
            variant="ghost"
            size="icon"
            onClick={onClose}
            aria-label="Tutup kamera scanner"
            className="shrink-0"
          >
            <X className="h-4 w-4" />
          </Button>
        </div>

        {/* Camera Viewport */}
        <div className="relative bg-foreground/95 p-3">
          <div
            id={readerId}
            className={cn(
              "min-h-[280px] w-full overflow-hidden rounded-xl bg-foreground/80 [&_video]:rounded-xl [&_video]:object-cover"
            )}
          />

          {starting && (
            <div className="pointer-events-none absolute inset-3 flex flex-col items-center justify-center gap-2 rounded-xl bg-foreground/75 text-primary-foreground">
              <RefreshCw className="h-6 w-6 animate-spin" />
              <p className="text-xs font-medium">Membuka kamera belakang...</p>
            </div>
          )}

          {cameraError && (
            <div className="mt-3 flex items-start gap-2 rounded-xl border border-status-overdue/40 bg-status-overdue-soft p-3 text-xs text-status-overdue">
              <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
              <div className="space-y-1.5">
                <p className="font-medium leading-relaxed">{cameraError}</p>
                <button
                  type="button"
                  onClick={() => setRetrySeed((n) => n + 1)}
                  className="inline-flex items-center gap-1 font-semibold underline"
                >
                  <RefreshCw className="h-3 w-3" />
                  Coba Lagi
                </button>
              </div>
            </div>
          )}
        </div>

        {/* Field Controls */}
        <div className="flex flex-wrap items-center justify-between gap-2 border-t border-border bg-card px-4 py-3">
          <div className="flex flex-wrap items-center gap-2">
            {torchSupported && (
              <Button
                type="button"
                size="sm"
                variant={torchOn ? "accent" : "outline"}
                onClick={handleToggleTorch}
                className="min-h-[40px]"
              >
                {torchOn ? (
                  <FlashlightOff className="h-4 w-4" />
                ) : (
                  <Flashlight className="h-4 w-4" />
                )}
                <span>{torchOn ? "Matikan Senter" : "Senter"}</span>
              </Button>
            )}

            {cameras.length > 1 && (
              <Button
                type="button"
                size="sm"
                variant="outline"
                onClick={handleSwitchCamera}
                className="min-h-[40px]"
              >
                <SwitchCamera className="h-4 w-4" />
                <span>Ganti Kamera</span>
              </Button>
            )}

            <input
              ref={fileInputRef}
              type="file"
              accept="image/*"
              capture="environment"
              onChange={handleFileChange}
              className="hidden"
            />
            <Button
              type="button"
              size="sm"
              variant="outline"
              disabled={fileScanning}
              onClick={() => fileInputRef.current?.click()}
              className="min-h-[40px]"
            >
              <ImageUp className="h-4 w-4" />
              <span>{fileScanning ? "Membaca..." : "Foto / Upload QR"}</span>
            </Button>
          </div>

          <Button
            type="button"
            size="sm"
            variant="ghost"
            onClick={onClose}
            className="min-h-[40px]"
          >
            Tutup
          </Button>
        </div>
      </div>
    </div>
  );
}
