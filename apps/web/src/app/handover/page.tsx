"use client";
import { SecurityGateSopConsole } from "@/components/domain/SecurityGateSopConsole";
import * as React from "react";
import {
  AlertCircle,
  Camera,
  CheckCircle2,
  ChevronDown,
  ChevronRight,
  MapPin,
  QrCode,
  RefreshCw,
  ShieldAlert,
  Upload,
} from "lucide-react";
import { QrCameraScannerModal } from "@/components/domain/QrCameraScannerModal";
import {
  ApiClientError,
  checkInBooking,
  checkOutBooking,
  getBookings,
  getFleetCards,
  getInspectionTemplates,
  getVehicles,
  resolveMediaUrl,
  uploadMediaFile,
} from "@/lib/api";
import type { DocumentVerifyResult } from "@/lib/bookingDocumentsApi";
import type { Booking, FleetCard, InspectionTemplate, Vehicle } from "@/lib/types";
import { cn, formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { SecurityQrVerifyPanel } from "@/components/domain/SecurityQrVerifyPanel";

function HandoverContent() {
  const { persona, roles } = useRole();
  const isSecurityOnly =
    persona.role === "SECURITY" &&
    !roles.includes("ADMIN_GA") &&
    !roles.includes("SUPER_ADMIN");
  const [showManualFallback, setShowManualFallback] = React.useState(false);

  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [cards, setCards] = React.useState<FleetCard[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);
  const [verifiedBookingId, setVerifiedBookingId] = React.useState<string | null>(null);

  const [activeBooking, setActiveBooking] = React.useState<Booking | null>(null);
  const [mode, setMode] = React.useState<"CHECK_OUT" | "CHECK_IN">("CHECK_OUT");
  const [templates, setTemplates] = React.useState<InspectionTemplate[]>([]);
  const [qrCode, setQrCode] = React.useState("");
  const [odometer, setOdometer] = React.useState("");
  const [fuelPct, setFuelPct] = React.useState("80");
  const [cardId, setCardId] = React.useState("");
  const [cardBalance, setCardBalance] = React.useState("");
  const [checklist, setChecklist] = React.useState<Record<string, boolean>>({});
  const [docChecklist, setDocChecklist] = React.useState<Record<string, boolean>>({
    DOC_STNK: false,
    DOC_SIM: false,
    DOC_KEYS_CARDS: false,
    DOC_SURAT_JALAN: false,
  });
  const [checkoutPhotos, setCheckoutPhotos] = React.useState<Record<string, string>>({});
  const [readyConfirmed, setReadyConfirmed] = React.useState(false);
  const [photoUrl, setPhotoUrl] = React.useState("");
  const [uploadingPhoto, setUploadingPhoto] = React.useState(false);
  const [uploadingSlot, setUploadingSlot] = React.useState<string | null>(null);
  const [drawerScannerOpen, setDrawerScannerOpen] = React.useState(false);

  const DOC_ITEMS = [
    { key: "DOC_STNK", label: "STNK asli & pajak kendaraan masih aktif" },
    { key: "DOC_SIM", label: "SIM pengemudi asli & masih berlaku" },
    { key: "DOC_KEYS_CARDS", label: "Kunci kendaraan, kartu E-Toll / BBM siap" },
    { key: "DOC_SURAT_JALAN", label: "Surat Jalan / dokumen tugas sudah dicek" },
  ] as const;

  const CHECKOUT_PHOTO_SLOTS = [
    { key: "FRONT", label: "Depan (+ Plat)" },
    { key: "LEFT", label: "Samping Kiri" },
    { key: "BACK", label: "Belakang (+ Plat)" },
    { key: "RIGHT", label: "Samping Kanan" },
    { key: "ODOMETER_FUEL", label: "Odo & BBM Bar" },
  ] as const;

  const [lat, setLat] = React.useState("-6.9435");
  const [lng, setLng] = React.useState("107.6512");
  const [notes, setNotes] = React.useState("");
  const [startedAt, setStartedAt] = React.useState<number>(0);
  const [submitting, setSubmitting] = React.useState(false);
  const [formError, setFormError] = React.useState<string | null>(null);

  const docsDone = DOC_ITEMS.filter((d) => Boolean(docChecklist[d.key])).length;
  const docsReady = docsDone === DOC_ITEMS.length;
  const photosDone = CHECKOUT_PHOTO_SLOTS.filter((s) => Boolean(checkoutPhotos[s.key])).length;
  const photosReady = photosDone === CHECKOUT_PHOTO_SLOTS.length;
  const odoReady = Number(odometer) > 0;
  const notesReady = notes.trim().length >= 3;
  const checkoutPrereqsMet =
    mode !== "CHECK_OUT" || (docsReady && photosReady && odoReady && notesReady);

  React.useEffect(() => {
    if (!checkoutPrereqsMet && readyConfirmed) {
      setReadyConfirmed(false);
    }
  }, [checkoutPrereqsMet, readyConfirmed]);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [bkgRes, vehRes, cardList] = await Promise.all([
        getBookings({ limit: 100 }),
        getVehicles({ limit: 100 }),
        getFleetCards().catch(() => []),
      ]);
      const filtered = bkgRes.items.filter(
        (b) => b.status === "APPROVED" || b.status === "CHECKED_OUT"
      );
      setBookings(filtered);
      setVehicles(vehRes.items);
      setCards(cardList);
      return filtered;
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat antrean serah terima."
      );
      return [] as Booking[];
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const vehMap = React.useMemo(() => new Map(vehicles.map((v) => [v.id, v])), [vehicles]);

  const sortedBookings = React.useMemo(() => {
    if (!verifiedBookingId) return bookings;
    return [...bookings].sort((a, b) => {
      if (a.id === verifiedBookingId) return -1;
      if (b.id === verifiedBookingId) return 1;
      return 0;
    });
  }, [bookings, verifiedBookingId]);

  const openHandover = async (b: Booking, nextMode: "CHECK_OUT" | "CHECK_IN") => {
    const v = vehMap.get(b.vehicle_id);
    setActiveBooking(b);
    setMode(nextMode);
    setQrCode(v?.qr_code ?? "");
    setOdometer(String(v?.current_odometer_km ?? 0));
    setFuelPct("80");
    setCardId("");
    setCardBalance("");
    setDocChecklist({
      DOC_STNK: false,
      DOC_SIM: false,
      DOC_KEYS_CARDS: false,
      DOC_SURAT_JALAN: false,
    });
    setCheckoutPhotos({});
    setReadyConfirmed(false);
    setPhotoUrl("");
    setNotes("");
    setFormError(null);
    setStartedAt(Date.now());
    const tmpls = v
      ? await getInspectionTemplates({ vehicle_category: v.category }).catch(() => [])
      : [];
    setTemplates(tmpls);
    const initial: Record<string, boolean> = {};
    for (const t of tmpls) initial[t.item_code] = true;
    setChecklist(initial);
  };

  const handleVerifiedBooking = async (res: DocumentVerifyResult) => {
    if (!res.valid || !res.booking_id) {
      setVerifiedBookingId(null);
      return;
    }
    setVerifiedBookingId(res.booking_id);
    const exists = bookings.some(
      (b) => b.id === res.booking_id || b.booking_code === res.booking_code
    );
    if (!exists) {
      await loadData();
    }
  };

  const handleProceedHandover = async (res: DocumentVerifyResult) => {
    if (!res.valid) return;
    let poolList = bookings;
    let target = poolList.find(
      (b) => b.id === res.booking_id || b.booking_code === res.booking_code
    );
    if (!target) {
      poolList = await loadData();
      target = poolList.find(
        (b) => b.id === res.booking_id || b.booking_code === res.booking_code
      );
    }
    if (!target) {
      setErrorMsg(
        `Booking ${res.booking_code || ""} tidak ditemukan dalam antrean Check-Out/Check-In aktif.`
      );
      return;
    }
    setVerifiedBookingId(target.id);
    await openHandover(
      target,
      target.status === "APPROVED" ? "CHECK_OUT" : "CHECK_IN"
    );
  };

  const handleUseCurrentGPS = () => {
    if (!navigator.geolocation) return;
    navigator.geolocation.getCurrentPosition((pos) => {
      setLat(pos.coords.latitude.toFixed(6));
      setLng(pos.coords.longitude.toFixed(6));
    });
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!activeBooking) return;
    setFormError(null);
    const hasFail = Object.values(checklist).some((v) => !v);
    if (mode === "CHECK_OUT") {
      if (!checkoutPrereqsMet) {
        setFormError(
          "Lengkapi checklist dokumen, 5 foto wajib (4 sisi + plat nomor + odo/BBM bar), odometer (> 0 km), dan catatan tambahan (min. 3 karakter) sebelum Check-Out."
        );
        return;
      }
      if (!readyConfirmed) {
        setFormError("Centang konfirmasi memulai perjalanan terlebih dahulu.");
        return;
      }
    } else if (hasFail && !photoUrl.trim()) {
      setFormError("Foto bukti wajib diisi apabila ada item checklist berstatus FAIL.");
      return;
    }
    const durationSec = Math.max(0, Math.round((Date.now() - startedAt) / 1000));
    const orderedPhotoUrls =
      mode === "CHECK_OUT"
        ? CHECKOUT_PHOTO_SLOTS.map((s) => checkoutPhotos[s.key]).filter(Boolean)
        : photoUrl.trim()
          ? [photoUrl.trim()]
          : [];
    const mergedChecklist =
      mode === "CHECK_OUT" ? { ...checklist, ...docChecklist } : checklist;
    const payload = {
      vehicle_qr_code: qrCode.trim(),
      odometer_km: Number(odometer),
      fuel_level_pct: Number(fuelPct),
      fleet_card_id: cardId || null,
      card_balance: cardBalance !== "" ? Number(cardBalance) : null,
      checklist_result: mergedChecklist,
      photo_urls: orderedPhotoUrls,
      gps: { latitude: Number(lat), longitude: Number(lng) },
      notes: notes.trim() || undefined,
      inspection_duration_sec: durationSec,
      client_submitted_at: new Date().toISOString(),
    };
    const idemKey = `ho-${mode}-${activeBooking.id}-${odometer}`;

    setSubmitting(true);
    try {
      if (mode === "CHECK_OUT") {
        await checkOutBooking(activeBooking.id, payload, idemKey);
      } else {
        await checkInBooking(activeBooking.id, payload, idemKey);
      }
      setSuccessMsg(`${mode} untuk ${activeBooking.booking_code} berhasil disimpan.`);
      setActiveBooking(null);
      setVerifiedBookingId(null);
      await loadData();
    } catch (err) {
      setFormError(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal memproses serah terima."
      );
    } finally {
      setSubmitting(false);
    }
  };

  const manualAndVerifySection = (
    <div className="space-y-5">
      <SecurityQrVerifyPanel
        onVerifiedBooking={handleVerifiedBooking}
        onProceedHandover={handleProceedHandover}
      />

      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Serah Terima QR (Check-Out / Check-In)
          </h1>
          <p className="text-sm text-muted-foreground">
            Validasi QR unit, odometer, level BBM, saldo kartu E-Toll, radius GPS pool, dan checklist dinamis.
          </p>
        </div>
        <Button variant="outline" size="sm" onClick={() => loadData()} disabled={loading}>
          <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          Muat Ulang
        </Button>
      </div>

      {successMsg && (
        <div className="flex items-center gap-2 rounded-md border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-sm text-status-available">
          <CheckCircle2 className="h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}
      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {loading ? (
        <div className="space-y-3">
          {[1, 2].map((i) => (
            <div key={i} className="h-24 animate-pulse rounded-lg bg-secondary" />
          ))}
        </div>
      ) : sortedBookings.length === 0 ? (
        <Card className="p-8 text-center text-sm text-muted-foreground">
          Tidak ada unit yang menunggu Check-Out atau Check-In saat ini.
        </Card>
      ) : (
        <div className="grid grid-cols-1 gap-3 md:grid-cols-2">
          {sortedBookings.map((b) => {
            const v = vehMap.get(b.vehicle_id);
            const isOut = b.status === "APPROVED";
            const isVerified = verifiedBookingId === b.id;
            return (
              <Card
                key={b.id}
                className={cn(
                  "p-4 space-y-3 transition-shadow",
                  isVerified && "border-primary ring-2 ring-primary/25"
                )}
              >
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <p className="font-mono text-sm font-bold text-foreground tabular-nums">
                        {v?.plate_number ?? b.booking_code}
                      </p>
                      {isVerified && (
                        <span className="rounded-full bg-primary/10 px-2 py-0.5 text-[10px] font-semibold text-primary">
                          Terverifikasi QR
                        </span>
                      )}
                    </div>
                    <p className="text-xs text-muted-foreground">
                      {v ? `${v.brand} ${v.model}` : ""} · QR: {v?.qr_code ?? "-"}
                    </p>
                  </div>
                  <StatusBadge status={b.status} />
                </div>
                <div className="text-xs text-foreground space-y-0.5">
                  <p className="font-medium">{b.destination}</p>
                  <p className="text-muted-foreground tabular-nums">
                    {formatDateTimeID(b.start_time)}
                  </p>
                </div>
                <Button
                  size="sm"
                  variant={isOut ? "accent" : "default"}
                  className="w-full"
                  onClick={() => openHandover(b, isOut ? "CHECK_OUT" : "CHECK_IN")}
                >
                  <QrCode className="h-4 w-4" />
                  {isOut ? "Proses Check-Out" : "Proses Check-In"}
                </Button>
              </Card>
            );
          })}
        </div>
      )}
    </div>
  );

  return (
    <div className="space-y-5">
      <SecurityGateSopConsole />

      {isSecurityOnly ? (
        <section className="overflow-hidden rounded-2xl border border-border bg-card">
          <button
            type="button"
            onClick={() => setShowManualFallback((prev) => !prev)}
            aria-expanded={showManualFallback}
            className="flex w-full items-center justify-between gap-3 px-4 py-3.5 text-left transition-colors hover:bg-muted/40 sm:px-5"
          >
            <div className="flex items-start gap-2.5 min-w-0">
              <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-secondary text-muted-foreground">
                <ShieldAlert className="h-4 w-4" />
              </div>
              <div className="min-w-0">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="font-heading text-sm font-semibold text-foreground">
                    Verifikasi Surat Jalan &amp; Mode Manual / Darurat (Tanpa QR)
                  </span>
                  <span className="inline-flex h-5 min-w-5 items-center justify-center rounded-full bg-secondary px-1.5 font-mono text-[11px] font-semibold text-muted-foreground tabular-nums">
                    {sortedBookings.length}
                  </span>
                </div>
                <p className="mt-0.5 text-xs text-muted-foreground">
                  Pre-Flight &amp; Post-Flight sudah diisi supir sebelum QR terbit. Buka bagian ini hanya jika kendaraan keluar/masuk tanpa QR atau HP pengemudi mati.
                </p>
              </div>
            </div>
            {showManualFallback ? (
              <ChevronDown className="h-4 w-4 shrink-0 text-muted-foreground" />
            ) : (
              <ChevronRight className="h-4 w-4 shrink-0 text-muted-foreground" />
            )}
          </button>

          {showManualFallback && (
            <div className="border-t border-border bg-muted/15 p-4 sm:p-5">
              {manualAndVerifySection}
            </div>
          )}
        </section>
      ) : (
        manualAndVerifySection
      )}

      <DrawerModal
        open={Boolean(activeBooking)}
        onClose={() => setActiveBooking(null)}
        title={mode === "CHECK_OUT" ? "Form Check-Out QR" : "Form Check-In QR"}
        description={activeBooking?.booking_code}
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setActiveBooking(null)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="ho-form"
              type="submit"
              disabled={
                submitting ||
                uploadingPhoto ||
                Boolean(uploadingSlot) ||
                (mode === "CHECK_OUT" && (!checkoutPrereqsMet || !readyConfirmed))
              }
            >
              {submitting ? "Menyimpan..." : `Konfirmasi ${mode}`}
            </Button>
          </>
        }
      >
        <form id="ho-form" onSubmit={handleSubmit} className="space-y-4">
          {formError && (
            <div className="rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue">
              {formError}
            </div>
          )}
          {mode === "CHECK_OUT" && (
            <div
              className={cn(
                "space-y-2 rounded-lg border p-3",
                docsReady
                  ? "border-status-available/40 bg-status-available-soft/60"
                  : "border-border bg-muted/40"
              )}
            >
              <div className="flex items-center justify-between">
                <p className="text-xs font-bold text-foreground">
                  Tahap 1 · Checklist Kesiapan Dokumen
                </p>
                <span className="font-mono text-[11px] font-bold text-primary tabular-nums">
                  {docsDone}/{DOC_ITEMS.length}
                </span>
              </div>
              <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
                {DOC_ITEMS.map((d) => (
                  <label
                    key={d.key}
                    className="flex cursor-pointer items-center gap-2 text-xs text-foreground"
                  >
                    <input
                      type="checkbox"
                      checked={Boolean(docChecklist[d.key])}
                      onChange={(e) =>
                        setDocChecklist((prev) => ({
                          ...prev,
                          [d.key]: e.target.checked,
                        }))
                      }
                    />
                    <span>{d.label}</span>
                  </label>
                ))}
              </div>
            </div>
          )}

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
            <div className="space-y-1.5">
              <Label htmlFor="ho-qr">QR Code Unit</Label>
              <div className="flex items-center gap-1.5">
                <Input id="ho-qr" value={qrCode} onChange={(e) => setQrCode(e.target.value)} required className="font-mono flex-1" />
                <Button
                  type="button"
                  variant="outline"
                  size="icon"
                  onClick={() => setDrawerScannerOpen(true)}
                  title="Scan QR / Barcode unit dengan kamera HP"
                  aria-label="Scan QR Code Unit"
                  className="shrink-0"
                >
                  <Camera className="h-4 w-4 text-primary" />
                </Button>
              </div>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ho-odo">Odometer (km) *</Label>
              <Input id="ho-odo" type="number" value={odometer} onChange={(e) => setOdometer(e.target.value)} required className="tabular-nums" />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ho-fuel">BBM Bar (%)</Label>
              <Input id="ho-fuel" type="number" min={0} max={100} value={fuelPct} onChange={(e) => setFuelPct(e.target.value)} className="tabular-nums" />
            </div>
          </div>

          {(() => {
            const pct = Math.max(0, Math.min(100, Number(fuelPct) || 0));
            const filled = Math.round((pct / 100) * 8);
            const barColor =
              pct <= 25
                ? "bg-status-overdue"
                : pct <= 50
                  ? "bg-status-maintenance"
                  : "bg-status-available";
            return (
              <div className="flex items-center gap-1.5 rounded-md border border-border bg-muted/30 px-3 py-2">
                <span className="text-[10px] font-bold text-status-overdue">E</span>
                {Array.from({ length: 8 }).map((_, idx) => (
                  <span
                    key={idx}
                    className={cn(
                      "h-2.5 flex-1 rounded-sm",
                      idx < filled ? barColor : "bg-border"
                    )}
                  />
                ))}
                <span className="text-[10px] font-bold text-status-available">F</span>
                <span className="ml-1 font-mono text-[11px] font-bold text-primary tabular-nums">
                  {pct}%
                </span>
              </div>
            );
          })()}

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="ho-card">Kartu E-Toll / BBM (Opsional)</Label>
              <Select id="ho-card" value={cardId} onChange={(e) => setCardId(e.target.value)}>
                <option value="">-- Tidak dipilih --</option>
                {cards.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.card_type} · {c.card_number}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ho-bal">Saldo Kartu (Rp)</Label>
              <Input id="ho-bal" type="number" value={cardBalance} onChange={(e) => setCardBalance(e.target.value)} className="tabular-nums" />
            </div>
          </div>

          <div className="space-y-2 rounded-md border border-border bg-secondary/30 p-3">
            <div className="flex items-center justify-between">
              <p className="text-xs font-semibold uppercase text-muted-foreground">
                Koordinat GPS Serah Terima (SRID 4326)
              </p>
              <Button type="button" size="sm" variant="outline" onClick={handleUseCurrentGPS}>
                <MapPin className="h-3.5 w-3.5" />
                Lokasi Saat Ini
              </Button>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <Input type="number" step="0.000001" value={lat} onChange={(e) => setLat(e.target.value)} className="tabular-nums" />
              <Input type="number" step="0.000001" value={lng} onChange={(e) => setLng(e.target.value)} className="tabular-nums" />
            </div>
          </div>

          {templates.length > 0 && (
            <div className="space-y-2">
              <p className="text-xs font-semibold uppercase text-muted-foreground">
                Checklist Inspeksi Dinamis ({templates.length})
              </p>
              <div className="divide-y divide-border rounded-md border border-border">
                {templates.map((t) => (
                  <div key={t.id} className="flex items-center justify-between px-3 py-2 text-xs">
                    <span className="font-medium text-foreground">{t.item_label}</span>
                    <div className="flex items-center gap-2">
                      <Button
                        type="button"
                        size="sm"
                        variant={checklist[t.item_code] ? "accent" : "outline"}
                        className="h-7 px-2 text-xs"
                        onClick={() => setChecklist((prev) => ({ ...prev, [t.item_code]: true }))}
                      >
                        OK
                      </Button>
                      <Button
                        type="button"
                        size="sm"
                        variant={!checklist[t.item_code] ? "destructive" : "outline"}
                        className="h-7 px-2 text-xs"
                        onClick={() => setChecklist((prev) => ({ ...prev, [t.item_code]: false }))}
                      >
                        FAIL
                      </Button>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}

          {mode === "CHECK_OUT" ? (
            <div className="space-y-2">
              <div className="flex items-center justify-between">
                <Label>Tahap 2 · Foto Wajib 4 Sisi + Plat &amp; Odo/BBM Bar</Label>
                <span className="font-mono text-[11px] font-bold text-primary tabular-nums">
                  {photosDone}/{CHECKOUT_PHOTO_SLOTS.length}
                </span>
              </div>
              <div className="grid grid-cols-2 gap-2 sm:grid-cols-3">
                {CHECKOUT_PHOTO_SLOTS.map((slot) => {
                  const uploaded = checkoutPhotos[slot.key];
                  const isBusy = uploadingSlot === slot.key;
                  return (
                    <div
                      key={slot.key}
                      className={cn(
                        "relative flex flex-col items-center justify-center rounded-lg border p-2 text-center",
                        uploaded
                          ? "border-status-available/50 bg-status-available-soft/40"
                          : "border-dashed border-border bg-muted/30"
                      )}
                    >
                      {uploaded ? (
                        <>
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img
                            src={resolveMediaUrl(uploaded)}
                            alt={slot.label}
                            className="h-20 w-full rounded object-cover"
                          />
                          <span className="mt-1 text-[10px] font-semibold text-status-available">
                            {slot.label}
                          </span>
                          <button
                            type="button"
                            onClick={() =>
                              setCheckoutPhotos((prev) => {
                                const next = { ...prev };
                                delete next[slot.key];
                                return next;
                              })
                            }
                            className="absolute right-1 top-1 rounded-full bg-foreground/75 px-1.5 py-0.5 text-[10px] font-bold text-background"
                          >
                            ×
                          </button>
                        </>
                      ) : (
                        <label className="flex h-24 w-full cursor-pointer flex-col items-center justify-center gap-1 text-[11px] font-semibold text-muted-foreground hover:text-primary">
                          <Upload className="h-4 w-4 text-primary" />
                          <span>{isBusy ? "Mengunggah..." : slot.label}</span>
                          <input
                            type="file"
                            accept=".jpg,.jpeg,.png,.webp,image/jpeg,image/png,image/webp"
                            className="hidden"
                            disabled={Boolean(uploadingSlot) || !activeBooking}
                            onChange={async (e) => {
                              const file = e.target.files?.[0];
                              if (!file || !activeBooking) return;
                              setUploadingSlot(slot.key);
                              setFormError(null);
                              try {
                                const res = await uploadMediaFile(
                                  file,
                                  "inspections",
                                  {
                                    booking_id: activeBooking.id,
                                    trip_code: activeBooking.booking_code,
                                    expense_category: slot.key,
                                  }
                                );
                                setCheckoutPhotos((prev) => ({
                                  ...prev,
                                  [slot.key]: res.media_url,
                                }));
                              } catch (err) {
                                setFormError(
                                  err instanceof ApiClientError
                                    ? err.message
                                    : `Gagal mengunggah foto ${slot.label}.`
                                );
                              } finally {
                                setUploadingSlot(null);
                                e.target.value = "";
                              }
                            }}
                          />
                        </label>
                      )}
                    </div>
                  );
                })}
              </div>
            </div>
          ) : (
            <div className="space-y-1.5">
              <Label htmlFor="ho-photo">Foto Bukti Inspeksi (Wajib jika ada FAIL)</Label>
              <div className="flex flex-wrap items-center gap-2">
                <label className="inline-flex cursor-pointer items-center gap-1.5 rounded-md border border-border bg-card px-3 py-1.5 text-xs font-semibold text-foreground transition-colors hover:bg-secondary">
                  <Upload className="h-3.5 w-3.5 text-primary" />
                  {uploadingPhoto ? "Mengunggah..." : "Unggah Foto"}
                  <input
                    type="file"
                    accept=".jpg,.jpeg,.png,.webp,image/jpeg,image/png,image/webp"
                    className="hidden"
                    disabled={uploadingPhoto}
                    onChange={async (e) => {
                      const file = e.target.files?.[0];
                      if (!file) return;
                      setUploadingPhoto(true);
                      setFormError(null);
                      try {
                        const uploaded = await uploadMediaFile(
                          file,
                          "inspections",
                          activeBooking
                            ? {
                                booking_id: activeBooking.id,
                                trip_code: activeBooking.booking_code,
                                expense_category: "CHECK_IN",
                              }
                            : undefined
                        );
                        setPhotoUrl(uploaded.media_url);
                      } catch (err) {
                        setFormError(
                          err instanceof ApiClientError
                            ? err.message
                            : "Gagal mengunggah foto inspeksi."
                        );
                      } finally {
                        setUploadingPhoto(false);
                        e.target.value = "";
                      }
                    }}
                  />
                </label>
                {photoUrl && (
                  <a
                    href={resolveMediaUrl(photoUrl)}
                    target="_blank"
                    rel="noreferrer"
                    className="text-[11px] font-medium text-primary hover:underline"
                  >
                    Buka Foto
                  </a>
                )}
              </div>
              <Input id="ho-photo" placeholder="/pool/report/image/... atau https://..." value={photoUrl} onChange={(e) => setPhotoUrl(e.target.value)} />
              {photoUrl && (
                <div className="overflow-hidden rounded-lg border border-border bg-muted/40 p-1">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img
                    src={resolveMediaUrl(photoUrl)}
                    alt="Preview bukti inspeksi"
                    className="max-h-36 w-auto rounded object-contain"
                  />
                </div>
              )}
            </div>
          )}
          <div className="space-y-1.5">
            <Label htmlFor="ho-notes">
              {mode === "CHECK_OUT"
                ? "Catatan Tambahan Kondisi Kendaraan (Wajib, min. 3 karakter) *"
                : "Catatan"}
            </Label>
            <Textarea
              id="ho-notes"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              placeholder={
                mode === "CHECK_OUT"
                  ? "Contoh: Bodi mulus, ban normal, lampu & AC baik, siap jalan"
                  : undefined
              }
            />
          </div>
          {mode === "CHECK_OUT" && (
            <div
              className={cn(
                "space-y-1.5 rounded-lg border p-3",
                checkoutPrereqsMet
                  ? "border-status-available/40 bg-status-available-soft/60"
                  : "border-status-due-soon/40 bg-status-due-soon-soft/50"
              )}
            >
              <p className="text-[11px] font-bold text-foreground">
                {checkoutPrereqsMet
                  ? "Tahap 3 · Siap Konfirmasi Memulai Perjalanan"
                  : "Tahap 3 · Terkunci — Lengkapi dokumen, 5 foto, odometer & catatan dulu"}
              </p>
              <label className="flex cursor-pointer items-start gap-2 text-xs text-foreground">
                <input
                  type="checkbox"
                  checked={readyConfirmed}
                  disabled={!checkoutPrereqsMet}
                  onChange={(e) => setReadyConfirmed(e.target.checked)}
                  className="mt-0.5"
                />
                <span className="font-semibold">
                  Saya pastikan dokumen siap, foto 4 sisi + plat nomor + odo/BBM bar terunggah, dan catatan tambahan lengkap untuk memulai perjalanan.
                </span>
              </label>
            </div>
          )}
        </form>
      </DrawerModal>

      <QrCameraScannerModal
        open={drawerScannerOpen}
        onClose={() => setDrawerScannerOpen(false)}
        onScanSuccess={(code) => {
          setQrCode(code);
          setDrawerScannerOpen(false);
        }}
        title="Scan QR / Barcode Unit"
        subtitle="Pindai stiker QR atau barcode pada kaca depan mobil / kunci."
      />
    </div>
  );
}

export default function HandoverPage() {
  return (
    <RouteGuard permission="view:handover">
      <HandoverContent />
    </RouteGuard>
  );
}
