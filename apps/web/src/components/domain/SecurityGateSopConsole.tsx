"use client";

import * as React from "react";
import {
  AlertTriangle,
  Camera,
  CheckCircle2,
  Clock,
  KeyRound,
  LogIn,
  LogOut,
  QrCode,
  RefreshCw,
  ShieldCheck,
} from "lucide-react";
import { useRole } from "./RoleContext";
import { QrCameraScannerModal } from "./QrCameraScannerModal";
import {
  confirmKeyReturn,
  extractPersonaRole,
  fetchBookingsByStatusRaw,
  fetchBookingSopWorkflow,
  gateConfirmCheckout,
  gateScanReturn,
  type SOPWorkflowItem,
} from "@/lib/sopBookingApi";

type GateTab = "CHECKOUT" | "RETURN" | "KEY_CUSTODY";
type ScannerMode = null | "CHECKOUT" | "RETURN" | "KEY_FIND";

interface RecentScanItem {
  id: string;
  time: string;
  action: "OUT" | "IN";
  code: string;
  plate?: string;
  ok: boolean;
  detail: string;
}

function fmtTime(iso?: string): string {
  if (!iso) return "-";
  return new Date(iso).toLocaleString("id-ID", {
    day: "2-digit",
    month: "short",
    hour: "2-digit",
    minute: "2-digit",
  });
}

function minutesSince(iso?: string): number {
  if (!iso) return 0;
  return Math.max(0, Math.floor((Date.now() - new Date(iso).getTime()) / 60000));
}

export function SecurityGateSopConsole() {
  const { persona, tenantId } = useRole();
  const role = extractPersonaRole(persona);
  const allowed =
    role === "SECURITY" || role === "ADMIN_GA" || role === "SUPER_ADMIN";

  const [tab, setTab] = React.useState<GateTab>("CHECKOUT");

  // Tab 1: Keluar Gerbang (QR Gate Pass + Serah Kunci)
  const [outToken, setOutToken] = React.useState("");
  const [keysHandedOver, setKeysHandedOver] = React.useState(true);
  const [outNotes, setOutNotes] = React.useState("");
  const [outBusy, setOutBusy] = React.useState(false);
  const [outErr, setOutErr] = React.useState<string | null>(null);
  const [outResult, setOutResult] = React.useState<SOPWorkflowItem | null>(null);

  // Tab 2: Masuk Gerbang 3 Detik (Stiker QR Permanen Mobil)
  const [inVehicleQr, setInVehicleQr] = React.useState("");
  const [inNotes, setInNotes] = React.useState("");
  const [inBusy, setInBusy] = React.useState(false);
  const [inErr, setInErr] = React.useState<string | null>(null);
  const [inResult, setInResult] = React.useState<SOPWorkflowItem | null>(null);

  // Tab 3: Antrean Kunci Pos Security -> COMPLETED
  const [keyQueue, setKeyQueue] = React.useState<SOPWorkflowItem[]>([]);
  const [queueBusy, setQueueBusy] = React.useState(false);
  const [confirmTarget, setConfirmTarget] = React.useState<SOPWorkflowItem | null>(null);
  const [chkKeys, setChkKeys] = React.useState(true);
  const [chkStnk, setChkStnk] = React.useState(true);
  const [chkEtoll, setChkEtoll] = React.useState(true);
  const [keyNotes, setKeyNotes] = React.useState("");
  const [keyBusy, setKeyBusy] = React.useState(false);
  const [keyErr, setKeyErr] = React.useState<string | null>(null);
  const [keySuccess, setKeySuccess] = React.useState<string | null>(null);

  // Mobile Web Camera Scanner
  const [scannerMode, setScannerMode] = React.useState<ScannerMode>(null);
  const [autoSubmitOnScan, setAutoSubmitOnScan] = React.useState(true);
  const [recentScans, setRecentScans] = React.useState<RecentScanItem[]>([]);

  const auth = React.useMemo(
    () => ({ tenantId, persona }),
    [tenantId, persona]
  );

  const loadKeyQueue = React.useCallback(async () => {
    if (!allowed) return;
    setQueueBusy(true);
    try {
      const checkedOutList = await fetchBookingsByStatusRaw(auth, "CHECKED_OUT", 25);
      const workflows = await Promise.all(
        checkedOutList.map((b) =>
          fetchBookingSopWorkflow(auth, b.id).catch(() => null)
        )
      );
      const valid = workflows.filter((w): w is SOPWorkflowItem => w !== null);
      // Prioritaskan unit yang sudah scan masuk gerbang (menunggu kunci) di posisi teratas
      valid.sort((a, b) => {
        const aRank = a.gate_returned_at ? 0 : 1;
        const bRank = b.gate_returned_at ? 0 : 1;
        return aRank - bRank;
      });
      setKeyQueue(valid);
    } finally {
      setQueueBusy(false);
    }
  }, [allowed, auth]);

  React.useEffect(() => {
    loadKeyQueue();
  }, [loadKeyQueue]);

  if (!allowed) return null;

  const notifyRefresh = () => {
    window.dispatchEvent(new Event("pool-station:data-refresh"));
    loadKeyQueue();
  };

  const pushRecentScan = (entry: Omit<RecentScanItem, "id" | "time">) => {
    setRecentScans((prev) =>
      [
        {
          id: `${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
          time: new Date().toLocaleTimeString("id-ID", {
            hour: "2-digit",
            minute: "2-digit",
            second: "2-digit",
          }),
          ...entry,
        },
        ...prev,
      ].slice(0, 6)
    );
  };

  const handleConfirmCheckout = async (
    e?: React.FormEvent,
    overrideToken?: string
  ) => {
    if (e) e.preventDefault();
    const token = (overrideToken ?? outToken).trim();
    if (!token) return;
    setOutBusy(true);
    setOutErr(null);
    setOutResult(null);
    try {
      const data = await gateConfirmCheckout(auth, {
        qr_token: token,
        keys_handed_over: keysHandedOver,
        notes: outNotes.trim() || undefined,
      });
      setOutResult(data);
      setOutToken("");
      setOutNotes("");
      pushRecentScan({
        action: "OUT",
        code: data.booking_code || token,
        plate: data.plate_number,
        ok: true,
        detail: "Sah keluar pool",
      });
      notifyRefresh();
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : "Gagal konfirmasi keluar gerbang.";
      setOutErr(msg);
      pushRecentScan({
        action: "OUT",
        code: token,
        ok: false,
        detail: msg,
      });
    } finally {
      setOutBusy(false);
    }
  };

  const handleScanReturn = async (
    e?: React.FormEvent,
    overrideVehicleQr?: string
  ) => {
    if (e) e.preventDefault();
    const code = (overrideVehicleQr ?? inVehicleQr).trim();
    if (!code) return;
    setInBusy(true);
    setInErr(null);
    setInResult(null);
    try {
      const data = await gateScanReturn(auth, {
        vehicle_qr_code: code,
        notes: inNotes.trim() || undefined,
      });
      setInResult(data);
      setInVehicleQr("");
      setInNotes("");
      pushRecentScan({
        action: "IN",
        code: data.booking_code || code,
        plate: data.plate_number,
        ok: true,
        detail: "Masuk gerbang tercatat",
      });
      notifyRefresh();
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : "Gagal mencatat mobil masuk gerbang.";
      setInErr(msg);
      pushRecentScan({
        action: "IN",
        code,
        ok: false,
        detail: msg,
      });
    } finally {
      setInBusy(false);
    }
  };

  const handleCameraScanned = (normalizedCode: string) => {
    const mode = scannerMode;
    setScannerMode(null);
    if (!mode) return;

    if (mode === "CHECKOUT") {
      setTab("CHECKOUT");
      setOutToken(normalizedCode);
      if (autoSubmitOnScan) {
        void handleConfirmCheckout(undefined, normalizedCode);
      }
      return;
    }

    if (mode === "RETURN") {
      setTab("RETURN");
      setInVehicleQr(normalizedCode);
      if (autoSubmitOnScan) {
        void handleScanReturn(undefined, normalizedCode);
      }
      return;
    }

    if (mode === "KEY_FIND") {
      const norm = normalizedCode.trim().toUpperCase();
      const normPlate = norm.replace(/\s+/g, "");
      const found = keyQueue.find((item) => {
        const vehQr = (item.vehicle_qr_code ?? "").toUpperCase();
        const plate = (item.plate_number ?? "").toUpperCase();
        const bkg = (item.booking_code ?? "").toUpperCase();
        const gateQr = (item.gate_pass_qr ?? "").toUpperCase();
        return (
          vehQr === norm ||
          bkg === norm ||
          gateQr === norm ||
          plate === norm ||
          plate.replace(/\s+/g, "") === normPlate
        );
      });
      if (found) {
        setKeyErr(null);
        setConfirmTarget(found);
        setChkKeys(true);
        setChkStnk(true);
        setChkEtoll(true);
      } else {
        setKeySuccess(null);
        setKeyErr(
          `Unit dengan kode "${normalizedCode}" tidak ditemukan dalam antrean aktif (CHECKED_OUT).`
        );
      }
    }
  };

  const handleConfirmKeyReturn = async () => {
    if (!confirmTarget) return;
    setKeyBusy(true);
    setKeyErr(null);
    setKeySuccess(null);
    try {
      const done = await confirmKeyReturn(auth, confirmTarget.booking_id, {
        keys_received: chkKeys,
        stnk_received: chkStnk,
        etoll_received: chkEtoll,
        notes: keyNotes.trim() || undefined,
      });
      setKeySuccess(
        `Kunci, STNK & E-Toll ${done.plate_number} (${done.booking_code}) diterima. Status COMPLETED & unit kembali AVAILABLE.`
      );
      setConfirmTarget(null);
      setKeyNotes("");
      notifyRefresh();
    } catch (err) {
      setKeyErr(err instanceof Error ? err.message : "Gagal mengonfirmasi penerimaan kunci.");
    } finally {
      setKeyBusy(false);
    }
  };

  const waitingKeysCount = keyQueue.filter((k) => Boolean(k.gate_returned_at)).length;

  return (
    <section className="rounded-2xl border border-primary/25 bg-card p-5 shadow-xs space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2.5">
          <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-primary/10 text-primary">
            <ShieldCheck className="h-5 w-5" />
          </div>
          <div>
            <h2 className="text-sm font-bold text-foreground">
              Konsol Pos Security — Gerbang & Lemari Kunci (SOP v2.7)
            </h2>
            <p className="text-xs text-muted-foreground">
              1 Titik Terpadu: Scan QR Gate Pass keluar + serah kunci · Scan Stiker QR Mobil masuk (3 detik) · Konfirmasi terima kunci
            </p>
          </div>
        </div>
        <button
          type="button"
          onClick={loadKeyQueue}
          disabled={queueBusy}
          className="inline-flex items-center gap-1.5 rounded-lg border border-border bg-background px-3 py-1.5 text-xs font-semibold text-foreground hover:bg-muted"
        >
          <RefreshCw className={`h-3.5 w-3.5 ${queueBusy ? "animate-spin" : ""}`} />
          Segarkan Antrean
        </button>
      </div>

      {/* 3 Tab Aksi Cepat Pos Security */}
      <div className="grid gap-2 sm:grid-cols-3">
        <button
          type="button"
          onClick={() => setTab("CHECKOUT")}
          className={`flex items-center justify-center gap-2 rounded-xl border px-3 py-2.5 text-xs font-bold transition ${
            tab === "CHECKOUT"
              ? "border-primary bg-primary text-primary-foreground"
              : "border-border bg-background text-foreground hover:bg-muted"
          }`}
        >
          <LogOut className="h-4 w-4" />
          1. Keluar Gerbang + Serah Kunci
        </button>
        <button
          type="button"
          onClick={() => setTab("RETURN")}
          className={`flex items-center justify-center gap-2 rounded-xl border px-3 py-2.5 text-xs font-bold transition ${
            tab === "RETURN"
              ? "border-primary bg-primary text-primary-foreground"
              : "border-border bg-background text-foreground hover:bg-muted"
          }`}
        >
          <LogIn className="h-4 w-4" />
          2. Masuk Gerbang (Stiker QR Mobil)
        </button>
        <button
          type="button"
          onClick={() => setTab("KEY_CUSTODY")}
          className={`flex items-center justify-center gap-2 rounded-xl border px-3 py-2.5 text-xs font-bold transition ${
            tab === "KEY_CUSTODY"
              ? "border-primary bg-primary text-primary-foreground"
              : "border-border bg-background text-foreground hover:bg-muted"
          }`}
        >
          <KeyRound className="h-4 w-4" />
          3. Terima Kunci → COMPLETED
          {waitingKeysCount > 0 && (
            <span className="rounded-full bg-amber-100 px-2 py-0.5 text-[11px] font-extrabold text-amber-800">
              {waitingKeysCount}
            </span>
          )}
        </button>
      </div>

      {/* TAB 1: KONFIRMASI KELUAR GERBANG + SERAH KUNCI */}
      {tab === "CHECKOUT" && (
        <form onSubmit={(e) => handleConfirmCheckout(e)} className="space-y-3 rounded-xl border border-border bg-muted/20 p-4">
          <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
            <button
              type="button"
              onClick={() => setScannerMode("CHECKOUT")}
              className="inline-flex min-h-[48px] w-full items-center justify-center gap-2 rounded-xl bg-primary px-4 py-2.5 text-sm font-bold text-primary-foreground shadow-xs transition hover:bg-primary/90 sm:w-auto"
            >
              <Camera className="h-5 w-5 shrink-0" />
              Scan QR / Barcode Kamera HP (Keluar Pool)
            </button>
            <label className="flex items-center gap-2 text-xs font-medium text-muted-foreground">
              <input
                type="checkbox"
                checked={autoSubmitOnScan}
                onChange={(e) => setAutoSubmitOnScan(e.target.checked)}
              />
              <span>Langsung proses setelah scan</span>
            </label>
          </div>

          <div className="grid gap-3 sm:grid-cols-3">
            <div className="sm:col-span-2">
              <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                Pindai QR Gate Pass / Ketik Kode Tugas (USB Scanner siap Enter)
              </label>
              <input
                type="text"
                value={outToken}
                onChange={(e) => setOutToken(e.target.value)}
                placeholder="Contoh: GP-BKG-20261225-0001 atau GP-DRV-20261225-ABC123"
                className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm font-mono"
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                Catatan Pos (Opsional)
              </label>
              <input
                type="text"
                value={outNotes}
                onChange={(e) => setOutNotes(e.target.value)}
                placeholder="Mis. Kelengkapan cocok"
                className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
              />
            </div>
          </div>

          <label className="flex items-center gap-2 text-xs font-semibold text-foreground">
            <input
              type="checkbox"
              checked={keysHandedOver}
              onChange={(e) => setKeysHandedOver(e.target.checked)}
            />
            <span>
              Kunci Utama, STNK Asli, dan Kartu E-Toll dari Lemari Pos Security sudah diserahkan ke pengemudi.
            </span>
          </label>

          <button
            type="submit"
            disabled={outBusy || !outToken.trim()}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-xs font-bold text-primary-foreground disabled:opacity-50"
          >
            <QrCode className="h-4 w-4" />
            {outBusy ? "Memverifikasi..." : "Konfirmasi Keluar Gerbang (CHECKED_OUT)"}
          </button>

          {outErr && (
            <div className="flex items-start gap-2 rounded-xl border border-rose-200 bg-rose-50 p-3 text-xs font-semibold text-rose-700">
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{outErr}</span>
            </div>
          )}

          {outResult && (
            <div className="rounded-xl border border-emerald-200 bg-emerald-50 p-3.5 text-xs text-emerald-900 space-y-1">
              <p className="flex items-center gap-1.5 font-bold">
                <CheckCircle2 className="h-4 w-4" />
                SAH KELUAR POOL — {outResult.plate_number} ({outResult.booking_code})
              </p>
              <p className="inline-flex items-center gap-1.5 rounded-md bg-white/80 px-2 py-0.5 font-mono font-bold text-emerald-800 tabular-nums">
                <Clock className="h-3.5 w-3.5" />
                Jam Keluar Pool: {fmtTime(outResult.gate_checkout_at)} WIB
                {outResult.gate_pass_qr ? ` · ${outResult.gate_pass_qr}` : ""}
              </p>
              <p>
                Pemohon: <strong>{outResult.requester_name}</strong> · Mode:{" "}
                <strong>
                  {outResult.driver_mode === "DRIVER_ASSIGNMENT"
                    ? "Non-Pool / Direksi"
                    : outResult.driver_mode}
                </strong>{" "}
                · Tujuan: {outResult.destination}
              </p>
              <p className="opacity-85">
                {outResult.driver_mode === "DRIVER_ASSIGNMENT"
                  ? "Jam keluar pool penugasan Non-Pool / Direksi telah tercatat resmi di Audit Log."
                  : outResult.requires_gps_tracking
                    ? "Status GPS Tracking HP Supir & Watchdog 10 Menit otomatis AKTIF."
                    : "Mode Lepas Kunci (Watchdog GPS non-aktif sesuai kebijakan sementara)."}
              </p>
              <div className="pt-1.5">
                <button
                  type="button"
                  onClick={() => setScannerMode("CHECKOUT")}
                  className="inline-flex min-h-[40px] items-center gap-1.5 rounded-lg border border-primary/30 bg-card px-3 py-1.5 text-xs font-bold text-primary hover:bg-accent"
                >
                  <Camera className="h-4 w-4" />
                  Scan Mobil Berikutnya
                </button>
              </div>
            </div>
          )}
        </form>
      )}

      {/* TAB 2: SCAN STIKER QR PERMANEN MOBIL MASUK GERBANG (3 DETIK) */}
      {tab === "RETURN" && (
        <form onSubmit={(e) => handleScanReturn(e)} className="space-y-3 rounded-xl border border-border bg-muted/20 p-4">
          <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
            <button
              type="button"
              onClick={() => setScannerMode("RETURN")}
              className="inline-flex min-h-[48px] w-full items-center justify-center gap-2 rounded-xl bg-primary px-4 py-2.5 text-sm font-bold text-primary-foreground shadow-xs transition hover:bg-primary/90 sm:w-auto"
            >
              <Camera className="h-5 w-5 shrink-0" />
              Scan Stiker QR / Barcode Mobil (Masuk Pool)
            </button>
            <label className="flex items-center gap-2 text-xs font-medium text-muted-foreground">
              <input
                type="checkbox"
                checked={autoSubmitOnScan}
                onChange={(e) => setAutoSubmitOnScan(e.target.checked)}
              />
              <span>Langsung proses setelah scan</span>
            </label>
          </div>
          <p className="text-xs text-muted-foreground">
            Pindai <strong>Stiker QR Permanen</strong> di pojok kaca depan sisi dalam mobil atau gantungan kunci (tanpa perlu HP peminjam) agar portal cepat dibuka dan GPS Supir langsung berhenti.
          </p>
          <div className="grid gap-3 sm:grid-cols-3">
            <div className="sm:col-span-2">
              <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                Kode Stiker QR Mobil / Plat Nomor
              </label>
              <input
                type="text"
                value={inVehicleQr}
                onChange={(e) => setInVehicleQr(e.target.value)}
                placeholder="Contoh: QR-VEH-D1001SYG atau D 1001 SYG"
                className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm font-mono"
              />
            </div>
            <div>
              <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                Catatan Masuk (Opsional)
              </label>
              <input
                type="text"
                value={inNotes}
                onChange={(e) => setInNotes(e.target.value)}
                placeholder="Mis. Parkir di Slot A1"
                className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
              />
            </div>
          </div>

          <button
            type="submit"
            disabled={inBusy || !inVehicleQr.trim()}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-xs font-bold text-primary-foreground disabled:opacity-50"
          >
            <LogIn className="h-4 w-4" />
            {inBusy ? "Mencatat..." : "Catat Masuk Gerbang (RETURNED_AT_GATE)"}
          </button>

          {inErr && (
            <div className="flex items-start gap-2 rounded-xl border border-rose-200 bg-rose-50 p-3 text-xs font-semibold text-rose-700">
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{inErr}</span>
            </div>
          )}

          {inResult && (
            <div className="rounded-xl border border-emerald-200 bg-emerald-50 p-3.5 text-xs text-emerald-900 space-y-1">
              <p className="flex items-center gap-1.5 font-bold">
                <CheckCircle2 className="h-4 w-4" />
                MASUK GERBANG TERCATAT — {inResult.plate_number} ({inResult.booking_code})
              </p>
              <p>
                GPS Supir otomatis berhenti. Arahkan pengemudi parkir, isi inspeksi akhir (KM/BBM/foto), lalu serahkan Kunci + STNK + E-Toll ke Pos Security (Tab 3).
              </p>
              <div className="pt-1.5">
                <button
                  type="button"
                  onClick={() => setScannerMode("RETURN")}
                  className="inline-flex min-h-[40px] items-center gap-1.5 rounded-lg border border-primary/30 bg-card px-3 py-1.5 text-xs font-bold text-primary hover:bg-accent"
                >
                  <Camera className="h-4 w-4" />
                  Scan Mobil Berikutnya
                </button>
              </div>
            </div>
          )}
        </form>
      )}

      {/* TAB 3: KONFIRMASI TERIMA KUNCI, STNK & E-TOLL -> COMPLETED */}
      {tab === "KEY_CUSTODY" && (
        <div className="space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-border bg-muted/20 p-3">
            <p className="text-xs text-muted-foreground">
              Pindai stiker QR/barcode mobil atau gantungan kunci untuk langsung membuka form terima kunci unit terkait.
            </p>
            <button
              type="button"
              onClick={() => setScannerMode("KEY_FIND")}
              className="inline-flex min-h-[44px] w-full items-center justify-center gap-2 rounded-xl bg-primary px-4 py-2 text-xs font-bold text-primary-foreground transition hover:bg-primary/90 sm:w-auto"
            >
              <Camera className="h-4 w-4" />
              Scan QR / Barcode Cari Unit
            </button>
          </div>
          {keySuccess && (
            <div className="rounded-xl border border-emerald-200 bg-emerald-50 p-3 text-xs font-semibold text-emerald-800">
              {keySuccess}
            </div>
          )}
          {keyErr && (
            <div className="rounded-xl border border-rose-200 bg-rose-50 p-3 text-xs font-semibold text-rose-700">
              {keyErr}
            </div>
          )}

          {keyQueue.length === 0 ? (
            <div className="rounded-xl border border-border bg-muted/20 p-4 text-xs text-muted-foreground">
              Tidak ada perjalanan aktif (CHECKED_OUT) yang menunggu penyerahan kunci saat ini.
            </div>
          ) : (
            <div className="grid gap-2.5 sm:grid-cols-2">
              {keyQueue.map((item) => {
                const minsGate = minutesSince(item.gate_returned_at);
                const overdueKey = Boolean(item.gate_returned_at) && minsGate >= 30;
                return (
                  <div
                    key={item.booking_id}
                    className={`rounded-xl border p-3.5 text-xs space-y-2 ${
                      overdueKey
                        ? "border-rose-300 bg-rose-50/50"
                        : item.gate_returned_at
                          ? "border-amber-300 bg-amber-50/50"
                          : "border-border bg-background"
                    }`}
                  >
                    <div className="flex items-start justify-between gap-2">
                      <div>
                        <p className="font-bold text-sm text-foreground">
                          {item.plate_number} — {item.vehicle_name}
                        </p>
                        <p className="font-mono text-[11px] text-primary font-semibold">
                          {item.booking_code} · {item.requester_name}
                        </p>
                      </div>
                      <span
                        className={`rounded-full px-2 py-0.5 text-[10px] font-bold ${
                          item.post_checkin_completed_at
                            ? "bg-emerald-100 text-emerald-800"
                            : item.gate_returned_at
                              ? "bg-amber-100 text-amber-800"
                              : "bg-muted text-muted-foreground"
                        }`}
                      >
                        {item.post_checkin_completed_at
                          ? "Inspeksi Akhir OK"
                          : item.gate_returned_at
                            ? `Masuk Gerbang (${minsGate}m)`
                            : "Sedang di Jalan"}
                      </span>
                    </div>

                    <div className="flex flex-wrap items-center gap-3 text-[11px] text-muted-foreground tabular-nums">
                      <span className="inline-flex items-center gap-1">
                        <Clock className="h-3 w-3" />
                        Keluar: {fmtTime(item.gate_checkout_at)}
                      </span>
                      {item.post_checkin_odometer_km ? (
                        <span>KM Akhir: {item.post_checkin_odometer_km.toLocaleString("id-ID")} km</span>
                      ) : (
                        <span>Inspeksi akhir belum diisi</span>
                      )}
                    </div>

                    <button
                      type="button"
                      onClick={() => {
                        setConfirmTarget(item);
                        setChkKeys(true);
                        setChkStnk(true);
                        setChkEtoll(true);
                        setKeyErr(null);
                      }}
                      className="inline-flex w-full items-center justify-center gap-1.5 rounded-lg bg-primary px-3 py-2 text-xs font-bold text-primary-foreground"
                    >
                      <KeyRound className="h-3.5 w-3.5" />
                      Konfirmasi Terima Kunci & Selesai (COMPLETED)
                    </button>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      )}

      {/* Modal Konfirmasi Fisik Kunci, STNK & E-Toll */}
      {confirmTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-foreground/50 p-4">
          <div className="w-full max-w-md rounded-2xl border border-border bg-card p-5 shadow-xl space-y-4">
            <div>
              <h3 className="text-base font-bold text-foreground">
                Konfirmasi Penerimaan Kunci Fisik (Pos Security)
              </h3>
              <p className="text-xs text-muted-foreground">
                {confirmTarget.plate_number} · {confirmTarget.booking_code} ({confirmTarget.requester_name})
              </p>
            </div>

            {!confirmTarget.post_checkin_completed_at && (
              <div className="rounded-lg border border-amber-200 bg-amber-50 p-2.5 text-xs text-amber-900">
                Catatan: Pengemudi belum mengisi form inspeksi akhir (KM/BBM/foto) di parkiran. Pastikan kondisi bodi sudah diperiksa sebelum menerima kunci.
              </div>
            )}

            <div className="space-y-2 rounded-xl border border-border p-3 text-xs">
              <label className="flex items-center gap-2 font-semibold text-foreground">
                <input
                  type="checkbox"
                  checked={chkKeys}
                  onChange={(e) => setChkKeys(e.target.checked)}
                />
                Kunci Utama Kendaraan diterima & disimpan ke Lemari Pos Security *
              </label>
              <label className="flex items-center gap-2 font-semibold text-foreground">
                <input
                  type="checkbox"
                  checked={chkStnk}
                  onChange={(e) => setChkStnk(e.target.checked)}
                />
                STNK Asli diterima lengkap *
              </label>
              <label className="flex items-center gap-2 font-semibold text-foreground">
                <input
                  type="checkbox"
                  checked={chkEtoll}
                  onChange={(e) => setChkEtoll(e.target.checked)}
                />
                Kartu E-Toll / Fleet Card diterima lengkap
              </label>
            </div>

            <div>
              <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                Catatan Petugas Security (Opsional)
              </label>
              <input
                type="text"
                value={keyNotes}
                onChange={(e) => setKeyNotes(e.target.value)}
                placeholder="Mis. Kunci masuk slot A1, unit rapi"
                className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
              />
            </div>

            {keyErr && (
              <p className="text-xs font-semibold text-rose-600">{keyErr}</p>
            )}

            <div className="flex justify-end gap-2">
              <button
                type="button"
                onClick={() => setConfirmTarget(null)}
                className="rounded-lg border border-border px-3.5 py-2 text-xs font-semibold"
              >
                Batal
              </button>
              <button
                type="button"
                disabled={keyBusy}
                onClick={handleConfirmKeyReturn}
                className="rounded-lg bg-primary px-4 py-2 text-xs font-bold text-primary-foreground disabled:opacity-50"
              >
                {keyBusy ? "Menyimpan..." : "Simpan & Tutup COMPLETED"}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Riwayat Scan Pos Sesi Ini */}
      {recentScans.length > 0 && (
        <div className="border-t border-border pt-3">
          <p className="mb-2 text-[11px] font-semibold uppercase tracking-wider text-muted-foreground">
            Riwayat Scan Pos Sesi Ini
          </p>
          <div className="grid gap-1.5 sm:grid-cols-2 lg:grid-cols-3">
            {recentScans.map((s) => (
              <div
                key={s.id}
                className={`flex items-start justify-between gap-2 rounded-lg border px-2.5 py-2 text-[11px] ${
                  s.ok
                    ? "border-status-available/30 bg-status-available-soft/50 text-foreground"
                    : "border-status-overdue/30 bg-status-overdue-soft/50 text-status-overdue"
                }`}
              >
                <div className="min-w-0">
                  <p className="truncate font-mono font-bold tabular-nums">
                    {s.action === "OUT" ? "KELUAR" : "MASUK"} · {s.plate || s.code}
                  </p>
                  <p className="truncate text-[10px] opacity-85">{s.detail}</p>
                </div>
                <span className="shrink-0 font-mono text-[10px] text-muted-foreground tabular-nums">
                  {s.time}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}

      <QrCameraScannerModal
        open={scannerMode !== null}
        onClose={() => setScannerMode(null)}
        onScanSuccess={handleCameraScanned}
        title={
          scannerMode === "RETURN"
            ? "Scan Stiker QR / Barcode Mobil (Masuk)"
            : scannerMode === "KEY_FIND"
              ? "Scan QR / Barcode Cari Unit"
              : "Scan QR Gate Pass / Barcode (Keluar)"
        }
        subtitle={
          scannerMode === "RETURN"
            ? "Arahkan kamera ke stiker QR di kaca depan mobil atau gantungan kunci."
            : scannerMode === "KEY_FIND"
              ? "Pindai QR mobil/gantungan kunci untuk langsung membuka form terima kunci."
              : "Arahkan kamera belakang HP ke QR Gate Pass supir atau barcode Surat Jalan."
        }
      />
    </section>
  );
}
