"use client";

import * as React from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import {
  AlertTriangle,
  Camera,
  CarFront,
  CheckCircle2,
  ClipboardCheck,
  Clock,
  Copy,
  KeyRound,
  MapPin,
  QrCode,
  Search,
  Send,
  ShieldCheck,
  UserCheck,
} from "lucide-react";
import {
  fetchPublicBookingStatus,
  fetchPublicBootstrap,
  lookupPublicEmployee,
  submitPublicBooking,
  submitPublicPostCheckin,
  submitPublicPreCheckout,
  type EmployeeLookupData,
  type PublicBookingSubmitResult,
  type PublicBootstrapData,
  type SOPWorkflowItem,
} from "@/lib/sopBookingApi";
import { DateTimeRangePicker } from "@/components/ui/DateTimeRangePicker";

function toLocalInputValue(date: Date): string {
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

function fmtDateTime(iso?: string): string {
  if (!iso) return "-";
  return new Date(iso).toLocaleString("id-ID", {
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

const STAGE_STEPS = [
  { key: "REQUESTED", label: "Diajukan" },
  { key: "APPROVED_AWAITING_PRECHECK", label: "Disetujui" },
  { key: "PRECHECK_READY_FOR_GATE", label: "Cek Kondisi & QR" },
  { key: "CHECKED_OUT_ON_TRIP", label: "Keluar Pos Security" },
  { key: "RETURNED_AT_GATE", label: "Masuk Gerbang" },
  { key: "COMPLETED", label: "Kunci Diterima" },
] as const;

function stageIndex(stage: string): number {
  switch (stage) {
    case "REQUESTED":
      return 0;
    case "APPROVED_AWAITING_PRECHECK":
      return 1;
    case "PRECHECK_READY_FOR_GATE":
      return 2;
    case "CHECKED_OUT_ON_TRIP":
      return 3;
    case "RETURNED_AT_GATE":
    case "POSTCHECK_DONE_AWAITING_KEY":
      return 4;
    case "COMPLETED":
      return 5;
    default:
      return -1;
  }
}

async function compressImageToDataUrl(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => {
      const img = new Image();
      img.onload = () => {
        const maxSide = 960;
        const scale = Math.min(1, maxSide / Math.max(img.width, img.height));
        const canvas = document.createElement("canvas");
        canvas.width = Math.max(1, Math.round(img.width * scale));
        canvas.height = Math.max(1, Math.round(img.height * scale));
        const ctx = canvas.getContext("2d");
        if (!ctx) {
          resolve(String(reader.result));
          return;
        }
        ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
        resolve(canvas.toDataURL("image/jpeg", 0.72));
      };
      img.onerror = () => reject(new Error("Gagal membaca foto."));
      img.src = String(reader.result);
    };
    reader.onerror = () => reject(new Error("Gagal membuka file foto."));
    reader.readAsDataURL(file);
  });
}

function PublicBookingLandingInner() {
  const searchParams = useSearchParams();
  const initialTab =
    searchParams.get("tab") === "status" || searchParams.get("code")
      ? "STATUS"
      : "BOOK";
  const initialCode = searchParams.get("code") || "";

  const [tab, setTab] = React.useState<"BOOK" | "STATUS">(initialTab);
  const [bootstrap, setBootstrap] = React.useState<PublicBootstrapData | null>(null);
  const [bootError, setBootError] = React.useState<string | null>(null);
  const [copiedLink, setCopiedLink] = React.useState(false);

  // Form Pengajuan
  const [identifier, setIdentifier] = React.useState("");
  const [employee, setEmployee] = React.useState<EmployeeLookupData | null>(null);
  const [lookupBusy, setLookupBusy] = React.useState(false);
  const [lookupErr, setLookupErr] = React.useState<string | null>(null);

  const [poolId, setPoolId] = React.useState("");
  const [vehicleId, setVehicleId] = React.useState("");
  const [tripPurpose, setTripPurpose] = React.useState<"OPERASIONAL" | "PRIBADI">("OPERASIONAL");
  const [driverMode, setDriverMode] = React.useState<"INTERNAL_DRIVER" | "SELF" | "EXTERNAL_DRIVER">("INTERNAL_DRIVER");
  const [isOutOfTown, setIsOutOfTown] = React.useState(false);
  const [destination, setDestination] = React.useState("");
  const [passengerCount, setPassengerCount] = React.useState(2);
  const [notes, setNotes] = React.useState("");

  const [extName, setExtName] = React.useState("");
  const [extRelation, setExtRelation] = React.useState("");
  const [extPhone, setExtPhone] = React.useState("");
  const [extLicense, setExtLicense] = React.useState("");
  const [waiverAccepted, setWaiverAccepted] = React.useState(false);

  const defaultStart = React.useMemo(() => {
    const d = new Date();
    d.setHours(d.getHours() + 1, 0, 0, 0);
    return toLocalInputValue(d);
  }, []);
  const defaultEnd = React.useMemo(() => {
    const d = new Date();
    d.setHours(d.getHours() + 5, 0, 0, 0);
    return toLocalInputValue(d);
  }, []);

  const [startLocal, setStartLocal] = React.useState(defaultStart);
  const [endLocal, setEndLocal] = React.useState(defaultEnd);
  const [submitBusy, setSubmitBusy] = React.useState(false);
  const [submitErr, setSubmitErr] = React.useState<string | null>(null);
  const [submitted, setSubmitted] = React.useState<PublicBookingSubmitResult | null>(null);

  // Tab Status & Checklist
  const [statusQuery, setStatusQuery] = React.useState(initialCode);
  const [statusBusy, setStatusBusy] = React.useState(false);
  const [statusErr, setStatusErr] = React.useState<string | null>(null);
  const [workflows, setWorkflows] = React.useState<SOPWorkflowItem[]>([]);

  // Inline Pre-Check-Out & Post-Check-In
  const [activeAction, setActiveAction] = React.useState<{
    mode: "PRE" | "POST";
    item: SOPWorkflowItem;
  } | null>(null);
  const [odoInput, setOdoInput] = React.useState("");
  const [fuelInput, setFuelInput] = React.useState("80");
  const [etollInput, setEtollInput] = React.useState("200000");
  const [checkMap, setCheckMap] = React.useState<Record<string, boolean>>({});
  const [docCheckMap, setDocCheckMap] = React.useState<Record<string, boolean>>({
    DOC_STNK: false,
    DOC_SIM: false,
    DOC_KEYS_CARDS: false,
    DOC_SURAT_JALAN: false,
  });
  const [preSidePhotos, setPreSidePhotos] = React.useState<Record<string, string>>({});
  const [preStep, setPreStep] = React.useState<1 | 2>(1);
  const [preReadyConfirmed, setPreReadyConfirmed] = React.useState(false);
  const [postNotes, setPostNotes] = React.useState("");
  const [actionBusy, setActionBusy] = React.useState(false);
  const [actionErr, setActionErr] = React.useState<string | null>(null);

  const PRE_DOC_ITEMS = [
    { key: "DOC_STNK", label: "STNK asli & pajak kendaraan masih aktif" },
    { key: "DOC_SIM", label: "SIM pengemudi asli & masih berlaku" },
    { key: "DOC_KEYS_CARDS", label: "Kunci kendaraan, kartu E-Toll / BBM siap" },
    { key: "DOC_SURAT_JALAN", label: "Surat Jalan / dokumen tugas sudah dicek" },
  ] as const;

  const PRE_PHOTO_SLOTS = [
    { key: "FRONT", label: "Depan (+ Plat)" },
    { key: "LEFT", label: "Samping Kiri" },
    { key: "BACK", label: "Belakang (+ Plat)" },
    { key: "RIGHT", label: "Samping Kanan" },
    { key: "ODOMETER_FUEL", label: "Odo & BBM Bar" },
  ] as const;

  React.useEffect(() => {
    fetchPublicBootstrap()
      .then((data) => {
        setBootstrap(data);
        if (data.pools.length > 0) setPoolId(data.pools[0].id);
      })
      .catch((e) => setBootError(e instanceof Error ? e.message : "Gagal memuat data pool."));
  }, []);

  const runStatusSearch = React.useCallback(async (q: string) => {
    const trimmed = q.trim();
    if (!trimmed) return;
    setStatusBusy(true);
    setStatusErr(null);
    try {
      const list = await fetchPublicBookingStatus(trimmed);
      setWorkflows(list);
      if (list.length === 0) {
        setStatusErr("Tidak ditemukan peminjaman untuk kode/identitas tersebut.");
      }
    } catch (e) {
      setStatusErr(e instanceof Error ? e.message : "Gagal mencari status.");
    } finally {
      setStatusBusy(false);
    }
  }, []);

  React.useEffect(() => {
    if (initialCode) {
      runStatusSearch(initialCode);
    }
  }, [initialCode, runStatusSearch]);

  const handleCopyPortalLink = async () => {
    if (typeof window === "undefined") return;
    const url = `${window.location.origin}/book`;
    try {
      await navigator.clipboard.writeText(url);
      setCopiedLink(true);
      setTimeout(() => setCopiedLink(false), 2000);
    } catch {
      // ignore
    }
  };

  const handleVerifyEmployee = async () => {
    if (!identifier.trim()) return;
    setLookupBusy(true);
    setLookupErr(null);
    try {
      const data = await lookupPublicEmployee(identifier.trim());
      setEmployee(data);
    } catch (e) {
      setEmployee(null);
      setLookupErr(e instanceof Error ? e.message : "Karyawan tidak ditemukan.");
    } finally {
      setLookupBusy(false);
    }
  };

  // Pratinjau otomatis Jalur Cepat (1 Lapis GA) vs Jalur Ketat (2 Lapis Atasan -> GA)
  const routePreview = React.useMemo(() => {
    const maxHours = bootstrap?.policy.fast_track_max_hours ?? 12;
    const st = new Date(startLocal);
    const et = new Date(endLocal);
    const hrs = (et.getTime() - st.getTime()) / 3600000;
    const sameDay = st.toDateString() === et.toDateString();
    const isWeekend =
      st.getDay() === 0 || st.getDay() === 6 || et.getDay() === 0 || et.getDay() === 6;

    const reasons: string[] = [];
    if (tripPurpose === "PRIBADI") reasons.push("Keperluan PRIBADI");
    if (driverMode === "EXTERNAL_DRIVER") reasons.push("Pengemudi Eksternal");
    if (isOutOfTown) reasons.push("Luar Kota");
    if (!sameDay || hrs > maxHours) reasons.push(`Durasi > 1 hari kerja (${maxHours} jam)`);
    if (isWeekend) reasons.push("Akhir Pekan");
    if (employee?.compliance.requires_two_step_escalate) {
      reasons.push(`Audit GPS (${employee.compliance.total_gps_violations}x/90 hari)`);
    }

    if (reasons.length > 0) {
      return {
        isFastTrack: false,
        title: "Jalur Ketat — 2 Lapis Persetujuan (Atasan Langsung → Admin GA)",
        detail: reasons.join(" · "),
      };
    }
    return {
      isFastTrack: true,
      title: "Jalur Cepat — 1 Lapis Langsung Admin GA",
      detail: `Operasional dalam kota, hari kerja, <= 1 hari kerja (${maxHours} jam)`,
    };
  }, [bootstrap, startLocal, endLocal, tripPurpose, driverMode, isOutOfTown, employee]);

  const poolVehicles = React.useMemo(() => {
    if (!bootstrap) return [];
    return bootstrap.vehicles.filter((v) => !poolId || v.pool_id === poolId);
  }, [bootstrap, poolId]);

  const handleSubmitBooking = async (e: React.FormEvent) => {
    e.preventDefault();
    setSubmitErr(null);
    setSubmitBusy(true);
    try {
      const res = await submitPublicBooking({
        identifier: identifier.trim(),
        pickup_pool_id: poolId,
        vehicle_id: vehicleId || undefined,
        trip_purpose: tripPurpose,
        driver_mode: driverMode,
        is_out_of_town: isOutOfTown,
        destination: destination.trim(),
        passenger_count: Number(passengerCount) || 1,
        start_time: new Date(startLocal).toISOString(),
        end_time: new Date(endLocal).toISOString(),
        notes: notes.trim() || undefined,
        external_driver_name: driverMode === "EXTERNAL_DRIVER" ? extName.trim() : undefined,
        external_driver_relation: driverMode === "EXTERNAL_DRIVER" ? extRelation.trim() : undefined,
        external_driver_phone: driverMode === "EXTERNAL_DRIVER" ? extPhone.trim() : undefined,
        external_driver_license: driverMode === "EXTERNAL_DRIVER" ? extLicense.trim() : undefined,
        waiver_accepted: driverMode === "EXTERNAL_DRIVER" ? waiverAccepted : undefined,
      });
      setSubmitted(res);
      setStatusQuery(res.booking_code);
    } catch (err) {
      setSubmitErr(err instanceof Error ? err.message : "Pengajuan gagal dikirim.");
    } finally {
      setSubmitBusy(false);
    }
  };

  const openActionModal = (mode: "PRE" | "POST", item: SOPWorkflowItem) => {
    setActiveAction({ mode, item });
    setOdoInput(String(item.pre_checkout_odometer_km || item.last_odometer_km || ""));
    setFuelInput(mode === "PRE" ? "85" : "70");
    setEtollInput("200000");
    const initCheck: Record<string, boolean> = {};
    (item.checklist_items || []).forEach((c) => {
      initCheck[c.code] = true;
    });
    setCheckMap(initCheck);
    setDocCheckMap({
      DOC_STNK: false,
      DOC_SIM: false,
      DOC_KEYS_CARDS: false,
      DOC_SURAT_JALAN: false,
    });
    setPreSidePhotos({});
    setPreStep(1);
    setPreReadyConfirmed(false);
    setPostNotes("");
    setActionErr(null);
  };

  const preDocsDone = PRE_DOC_ITEMS.filter((d) => Boolean(docCheckMap[d.key])).length;
  const preDocsReady = preDocsDone === PRE_DOC_ITEMS.length;
  const prePhotosDone = PRE_PHOTO_SLOTS.filter((s) => Boolean(preSidePhotos[s.key])).length;
  const prePhotosReady = prePhotosDone === PRE_PHOTO_SLOTS.length;
  const preOdoReady = parseInt(odoInput, 10) > 0;
  const preNotesReady = postNotes.trim().length >= 3;
  const preAllPrereqsMet =
    preDocsReady && prePhotosReady && preOdoReady && preNotesReady;
  const postAllPrereqsMet = prePhotosReady && preOdoReady && preNotesReady;

  React.useEffect(() => {
    const activeReady =
      activeAction?.mode === "POST" ? postAllPrereqsMet : preAllPrereqsMet;
    if (!activeReady && preReadyConfirmed) {
      setPreReadyConfirmed(false);
    }
  }, [activeAction?.mode, postAllPrereqsMet, preAllPrereqsMet, preReadyConfirmed]);

  const handlePreSlotPhoto = async (
    slotKey: string,
    e: React.ChangeEvent<HTMLInputElement>
  ) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const dataUrl = await compressImageToDataUrl(file);
      setPreSidePhotos((prev) => ({ ...prev, [slotKey]: dataUrl }));
      setActionErr(null);
    } catch {
      setActionErr(`Gagal membaca foto slot ${slotKey}.`);
    } finally {
      e.target.value = "";
    }
  };

  const handleSaveInspection = async () => {
    if (!activeAction) return;
    setActionBusy(true);
    setActionErr(null);
    try {
      const odo = parseInt(odoInput, 10);
      const fuel = parseInt(fuelInput, 10);
      const etoll = parseFloat(etollInput) || 0;
      if (activeAction.mode === "PRE") {
        if (!preAllPrereqsMet) {
          setActionErr(
            "Lengkapi seluruh checklist dokumen, 5 foto kondisi (4 sisi + plat nomor + odo/BBM bar), odometer, dan catatan tambahan terlebih dahulu."
          );
          setActionBusy(false);
          return;
        }
        if (!preReadyConfirmed) {
          setActionErr("Centang konfirmasi memulai perjalanan terlebih dahulu.");
          setActionBusy(false);
          return;
        }
        const orderedPhotos = PRE_PHOTO_SLOTS.map(
          (s) => preSidePhotos[s.key]
        ).filter(Boolean);
        await submitPublicPreCheckout({
          booking_code: activeAction.item.booking_code,
          odometer_km: odo,
          fuel_level_pct: fuel,
          etoll_balance: etoll,
          checklist: checkMap,
          document_checklist: docCheckMap,
          notes: postNotes.trim(),
          ready_confirmed: preReadyConfirmed,
          photo_urls: orderedPhotos,
        });
      } else {
        if (!postAllPrereqsMet) {
          setActionErr(
            "Lengkapi 5 foto akhir (4 sisi + plat nomor + odo/BBM bar), odometer, dan catatan kondisi / kejadian di jalan terlebih dahulu."
          );
          setActionBusy(false);
          return;
        }
        if (!preReadyConfirmed) {
          setActionErr("Centang konfirmasi penutupan tugas terlebih dahulu.");
          setActionBusy(false);
          return;
        }
        const orderedPhotos = PRE_PHOTO_SLOTS.map(
          (s) => preSidePhotos[s.key]
        ).filter(Boolean);
        await submitPublicPostCheckin({
          booking_code: activeAction.item.booking_code,
          odometer_km: odo,
          fuel_level_pct: fuel,
          etoll_balance: etoll,
          photo_urls: orderedPhotos,
          notes: postNotes.trim(),
        });
      }
      const code = activeAction.item.booking_code;
      setActiveAction(null);
      await runStatusSearch(code);
    } catch (err) {
      setActionErr(err instanceof Error ? err.message : "Gagal menyimpan inspeksi.");
    } finally {
      setActionBusy(false);
    }
  };

  return (
    <div className="min-h-screen bg-background text-foreground">
      {/* Header MedServ Deep Teal */}
      <header className="bg-primary text-primary-foreground shadow-sm">
        <div className="mx-auto flex max-w-4xl flex-wrap items-center justify-between gap-3 px-4 py-5">
          <div className="flex items-center gap-3">
            <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-primary-foreground/15">
              <CarFront className="h-5 w-5" />
            </div>
            <div>
              <h1 className="text-lg font-bold tracking-tight">
                Portal Peminjaman Kendaraan
              </h1>
              <p className="text-xs text-primary-foreground/80">
                {bootstrap?.tenant_name || "Pool Station"} · Tanpa Wajib Install Aplikasi
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={handleCopyPortalLink}
              className="inline-flex items-center gap-1.5 rounded-lg border border-primary-foreground/25 bg-primary-foreground/10 px-3 py-1.5 text-xs font-medium hover:bg-primary-foreground/20"
            >
              <Copy className="h-3.5 w-3.5" />
              {copiedLink ? "Link Disalin!" : "Salin Link /book"}
            </button>
            <Link
              href="/dashboard"
              className="inline-flex items-center gap-1.5 rounded-lg bg-primary-foreground px-3 py-1.5 text-xs font-semibold text-primary hover:opacity-90"
            >
              <ShieldCheck className="h-3.5 w-3.5" />
              Admin GA / Security
            </Link>
          </div>
        </div>
      </header>

      <main className="mx-auto max-w-4xl space-y-5 px-4 py-6">
        {bootError && (
          <div className="rounded-xl border border-rose-200 bg-rose-50 p-4 text-sm text-rose-700">
            Gagal terhubung ke server Pool Station: {bootError}
          </div>
        )}

        {/* Ringkasan Ketersediaan Pool & Kebijakan Kunci */}
        {bootstrap && (
          <section className="grid gap-3 sm:grid-cols-3">
            {bootstrap.pools.map((p) => (
              <div
                key={p.id}
                className="rounded-xl border border-border bg-card p-3.5 shadow-xs"
              >
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-semibold text-muted-foreground">
                    {p.code}
                  </span>
                  <span className="rounded-full bg-emerald-50 px-2 py-0.5 text-xs font-bold tabular-nums text-emerald-700">
                    {p.available_units} Unit Siap
                  </span>
                </div>
                <p className="mt-1 text-sm font-bold text-foreground">{p.name}</p>
                <p className="mt-0.5 text-xs text-muted-foreground">{p.address}</p>
              </div>
            ))}
            <div className="rounded-xl border border-border bg-card p-3.5 shadow-xs">
              <div className="flex items-center gap-1.5 text-xs font-semibold text-primary">
                <KeyRound className="h-3.5 w-3.5" />
                Pengambilan & Pengembalian Kunci
              </div>
              <p className="mt-1 text-sm font-bold text-foreground">
                {bootstrap.policy.key_custody_location === "SECURITY_POST"
                  ? "Pos Security (1 Titik Gerbang)"
                  : bootstrap.policy.key_custody_location}
              </p>
              <p className="mt-0.5 text-xs text-muted-foreground">
                Kunci, STNK & E-Toll diambil & dikembalikan di Pos Security.
              </p>
            </div>
          </section>
        )}

        {/* Tab Switcher */}
        <div className="grid grid-cols-2 gap-2 rounded-xl border border-border bg-card p-1.5 shadow-xs">
          <button
            type="button"
            onClick={() => setTab("BOOK")}
            className={`flex items-center justify-center gap-2 rounded-lg px-4 py-2.5 text-sm font-semibold transition ${
              tab === "BOOK"
                ? "bg-primary text-primary-foreground shadow-xs"
                : "text-muted-foreground hover:bg-muted"
            }`}
          >
            <Send className="h-4 w-4" />
            Ajukan Peminjaman
          </button>
          <button
            type="button"
            onClick={() => setTab("STATUS")}
            className={`flex items-center justify-center gap-2 rounded-lg px-4 py-2.5 text-sm font-semibold transition ${
              tab === "STATUS"
                ? "bg-primary text-primary-foreground shadow-xs"
                : "text-muted-foreground hover:bg-muted"
            }`}
          >
            <QrCode className="h-4 w-4" />
            Lacak Status, Cek Kondisi & QR
          </button>
        </div>

        {/* ================= TAB 1: AJUKAN PEMINJAMAN ================= */}
        {tab === "BOOK" && (
          <section className="space-y-4">
            {submitted ? (
              <div className="rounded-2xl border border-emerald-200 bg-card p-6 shadow-xs space-y-4">
                <div className="flex items-start gap-3">
                  <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-emerald-50 text-emerald-700">
                    <CheckCircle2 className="h-6 w-6" />
                  </div>
                  <div>
                    <h2 className="text-lg font-bold text-foreground">
                      Pengajuan Terkirim — {submitted.booking_code}
                    </h2>
                    <p className="text-sm text-muted-foreground">
                      Unit dialokasikan sementara:{" "}
                      <strong className="text-foreground">
                        {submitted.plate_number} ({submitted.vehicle_name})
                      </strong>
                    </p>
                  </div>
                </div>

                <div className="grid gap-3 rounded-xl border border-border bg-muted/40 p-4 text-xs sm:grid-cols-2">
                  <div>
                    <p className="font-semibold text-muted-foreground">Jalur Persetujuan</p>
                    <p className="mt-0.5 font-bold text-foreground">
                      {submitted.approval_track === "FAST_TRACK_GA"
                        ? "Jalur Cepat — 1 Lapis Langsung GA"
                        : "Jalur Ketat — 2 Lapis (Atasan → GA)"}
                    </p>
                    <p className="mt-0.5 text-muted-foreground">
                      {submitted.approval_track_reason}
                    </p>
                  </div>
                  <div>
                    <p className="font-semibold text-muted-foreground">Pelacakan GPS & Langkah Berikutnya</p>
                    <p className="mt-0.5 font-semibold text-foreground">
                      {submitted.requires_gps_tracking
                        ? "GPS Aktif di Aplikasi HP Supir (Watchdog 10 Menit)"
                        : "Mode Lepas Kunci (Cek Kondisi via Web Link)"}
                    </p>
                    <p className="mt-0.5 text-muted-foreground">
                      Setelah disetujui, notifikasi WA dikirim otomatis beserta instruksi cek kondisi & QR gerbang.
                    </p>
                  </div>
                </div>

                <div className="flex flex-wrap gap-2">
                  <button
                    type="button"
                    onClick={() => {
                      setTab("STATUS");
                      runStatusSearch(submitted.booking_code);
                    }}
                    className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-semibold text-primary-foreground"
                  >
                    <QrCode className="h-4 w-4" />
                    Pantau Status & QR Sekarang
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setSubmitted(null);
                      setDestination("");
                      setNotes("");
                    }}
                    className="rounded-lg border border-border bg-card px-4 py-2 text-sm font-medium text-foreground hover:bg-muted"
                  >
                    Ajukan Peminjaman Lain
                  </button>
                </div>
              </div>
            ) : (
              <form
                onSubmit={handleSubmitBooking}
                className="space-y-5 rounded-2xl border border-border bg-card p-5 shadow-xs"
              >
                {/* Step 1: Verifikasi Identitas Karyawan HRIS */}
                <div className="space-y-2">
                  <label className="block text-xs font-bold uppercase tracking-wide text-muted-foreground">
                    1. Identitas Karyawan (HRIS)
                  </label>
                  <div className="flex flex-col gap-2 sm:flex-row">
                    <input
                      type="text"
                      required
                      value={identifier}
                      onChange={(e) => setIdentifier(e.target.value)}
                      placeholder="Masukkan NIK (mis. EMP-0005), Email Kantor, atau No. WA (0812...)"
                      className="flex-1 rounded-lg border border-border bg-background px-3 py-2 text-sm focus:border-primary focus:outline-none"
                    />
                    <button
                      type="button"
                      disabled={lookupBusy || !identifier.trim()}
                      onClick={handleVerifyEmployee}
                      className="inline-flex items-center justify-center gap-1.5 rounded-lg border border-primary bg-primary/10 px-4 py-2 text-sm font-semibold text-primary hover:bg-primary/15 disabled:opacity-50"
                    >
                      <UserCheck className="h-4 w-4" />
                      {lookupBusy ? "Mengecek..." : "Verifikasi HRIS"}
                    </button>
                  </div>
                  {lookupErr && (
                    <p className="text-xs font-medium text-rose-600">{lookupErr}</p>
                  )}
                  {employee && (
                    <div className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-emerald-200 bg-emerald-50/70 p-3 text-xs">
                      <div>
                        <p className="font-bold text-foreground">
                          {employee.full_name} ({employee.employee_id}) — {employee.department}
                        </p>
                        <p className="text-muted-foreground">
                          {employee.email_masked} · {employee.phone_masked} ·{" "}
                          {employee.has_valid_sim
                            ? `SIM Aktif s/d ${employee.sim_expiry_date || "Valid"}`
                            : "Belum ada SIM aktif (gunakan Supir Kantor)"}
                        </p>
                      </div>
                      {employee.compliance.total_gps_violations > 0 ? (
                        <span className="inline-flex items-center gap-1 rounded-full bg-amber-100 px-2.5 py-1 font-semibold text-amber-800">
                          <AlertTriangle className="h-3.5 w-3.5" />
                          {employee.compliance.total_gps_violations}x Catatan Audit GPS (90 Hari)
                        </span>
                      ) : (
                        <span className="inline-flex items-center gap-1 rounded-full bg-emerald-100 px-2.5 py-1 font-semibold text-emerald-800">
                          <CheckCircle2 className="h-3.5 w-3.5" />
                          Riwayat Kepatuhan Bersih
                        </span>
                      )}
                    </div>
                  )}
                </div>

                {/* Step 2: Detail Jadwal & Tujuan */}
                <div className="grid gap-4 sm:grid-cols-2">
                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Lokasi Pool Pengambilan
                    </label>
                    <select
                      value={poolId}
                      onChange={(e) => {
                        setPoolId(e.target.value);
                        setVehicleId("");
                      }}
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
                    >
                      {(bootstrap?.pools || []).map((p) => (
                        <option key={p.id} value={p.id}>
                          {p.name} ({p.available_units} siap)
                        </option>
                      ))}
                    </select>
                  </div>

                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Pilihan Kendaraan
                    </label>
                    <select
                      value={vehicleId}
                      onChange={(e) => setVehicleId(e.target.value)}
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
                    >
                      <option value="">Otomatis (Rekomendasi Sistem & GA)</option>
                      {poolVehicles.map((v) => (
                        <option key={v.id} value={v.id}>
                          {v.plate_number} — {v.brand_model} ({v.seat_capacity} kursi · {v.ownership_type})
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="sm:col-span-2">
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Periode Peminjaman (Tanggal &amp; Jam)
                    </label>
                    <DateTimeRangePicker
                      startValue={startLocal}
                      endValue={endLocal}
                      onChange={(s, e) => {
                        setStartLocal(s);
                        setEndLocal(e);
                      }}
                      startLabel="Waktu Mulai"
                      endLabel="Estimasi Kembali ke Pool"
                      disablePast
                    />
                  </div>
                </div>

                {/* Kategori, Area & Mode Pengemudi */}
                <div className="grid gap-4 sm:grid-cols-3">
                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Keperluan
                    </label>
                    <select
                      value={tripPurpose}
                      onChange={(e) =>
                        setTripPurpose(e.target.value as "OPERASIONAL" | "PRIBADI")
                      }
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
                    >
                      <option value="OPERASIONAL">Dinas Operasional</option>
                      <option value="PRIBADI">Pribadi / Non-Dinas</option>
                    </select>
                  </div>

                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Wilayah Perjalanan
                    </label>
                    <select
                      value={isOutOfTown ? "OUT" : "IN"}
                      onChange={(e) => setIsOutOfTown(e.target.value === "OUT")}
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
                    >
                      <option value="IN">Dalam Kota</option>
                      <option value="OUT">Luar Kota</option>
                    </select>
                  </div>

                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Mode Pengemudi
                    </label>
                    <select
                      value={driverMode}
                      onChange={(e) =>
                        setDriverMode(
                          e.target.value as "INTERNAL_DRIVER" | "SELF" | "EXTERNAL_DRIVER"
                        )
                      }
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
                    >
                      <option value="INTERNAL_DRIVER">Supir Kantor (GPS di App Supir)</option>
                      <option value="SELF">Lepas Kunci (Bawa Sendiri)</option>
                      <option value="EXTERNAL_DRIVER">Pengemudi Eksternal / Keluarga</option>
                    </select>
                  </div>
                </div>

                {/* Indikator Jalur Persetujuan Otomatis */}
                <div
                  className={`rounded-xl border p-3.5 text-xs ${
                    routePreview.isFastTrack
                      ? "border-emerald-200 bg-emerald-50/70 text-emerald-900"
                      : "border-amber-200 bg-amber-50/70 text-amber-900"
                  }`}
                >
                  <p className="font-bold">{routePreview.title}</p>
                  <p className="mt-0.5 opacity-90">{routePreview.detail}</p>
                  <p className="mt-1 opacity-80">
                    {driverMode === "INTERNAL_DRIVER"
                      ? "Cek kondisi awal & pelacakan GPS otomatis ditugaskan ke Aplikasi HP Supir Kantor."
                      : "Setelah disetujui, Anda akan mengisi Cek Kondisi Awal + Foto di link web ini untuk menerbitkan QR Keluar Pos Security."}
                  </p>
                </div>

                {/* Tujuan & Penumpang */}
                <div className="grid gap-4 sm:grid-cols-4">
                  <div className="sm:col-span-3">
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Tujuan / Alamat Kunjungan
                    </label>
                    <input
                      type="text"
                      required
                      value={destination}
                      onChange={(e) => setDestination(e.target.value)}
                      placeholder="Contoh: Kunjungan Klien PT Maju Jaya, Jl. Asia Afrika Bandung"
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Penumpang
                    </label>
                    <input
                      type="number"
                      min={1}
                      max={15}
                      value={passengerCount}
                      onChange={(e) => setPassengerCount(Number(e.target.value))}
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm tabular-nums"
                    />
                  </div>
                </div>

                {/* Form Tambahan Khusus EXTERNAL_DRIVER */}
                {driverMode === "EXTERNAL_DRIVER" && (
                  <div className="space-y-3 rounded-xl border border-border bg-muted/30 p-4">
                    <p className="text-xs font-bold uppercase text-foreground">
                      Data Pengemudi Eksternal & Pernyataan Tanggung Jawab (Waiver)
                    </p>
                    <div className="grid gap-3 sm:grid-cols-2">
                      <input
                        type="text"
                        required
                        value={extName}
                        onChange={(e) => setExtName(e.target.value)}
                        placeholder="Nama Lengkap Pengemudi"
                        className="rounded-lg border border-border bg-background px-3 py-2 text-sm"
                      />
                      <input
                        type="text"
                        value={extRelation}
                        onChange={(e) => setExtRelation(e.target.value)}
                        placeholder="Hubungan (mis. Adik / Supir Pribadi)"
                        className="rounded-lg border border-border bg-background px-3 py-2 text-sm"
                      />
                      <input
                        type="text"
                        value={extPhone}
                        onChange={(e) => setExtPhone(e.target.value)}
                        placeholder="No. HP Pengemudi"
                        className="rounded-lg border border-border bg-background px-3 py-2 text-sm"
                      />
                      <input
                        type="text"
                        value={extLicense}
                        onChange={(e) => setExtLicense(e.target.value)}
                        placeholder="Nomor SIM Aktif"
                        className="rounded-lg border border-border bg-background px-3 py-2 text-sm"
                      />
                    </div>
                    <label className="flex items-start gap-2 text-xs text-foreground">
                      <input
                        type="checkbox"
                        checked={waiverAccepted}
                        onChange={(e) => setWaiverAccepted(e.target.checked)}
                        className="mt-0.5"
                      />
                      <span>
                        Saya selaku pemohon bertanggung jawab penuh atas keselamatan unit, kelengkapan STNK/E-Toll, serta risiko selama masa peminjaman dengan pengemudi eksternal.
                      </span>
                    </label>
                  </div>
                )}

                <div>
                  <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                    Catatan Tambahan (Opsional)
                  </label>
                  <textarea
                    rows={2}
                    value={notes}
                    onChange={(e) => setNotes(e.target.value)}
                    placeholder="Contoh: Bawa sampel produk di bagasi / jemput di lobby utama"
                    className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
                  />
                </div>

                {submitErr && (
                  <div className="rounded-xl border border-rose-200 bg-rose-50 p-3 text-xs font-medium text-rose-700">
                    {submitErr}
                  </div>
                )}

                <button
                  type="submit"
                  disabled={submitBusy}
                  className="inline-flex w-full items-center justify-center gap-2 rounded-xl bg-primary px-5 py-3 text-sm font-bold text-primary-foreground shadow-xs hover:opacity-95 disabled:opacity-50"
                >
                  <Send className="h-4 w-4" />
                  {submitBusy ? "Mengirim Pengajuan..." : "Kirim Pengajuan Peminjaman"}
                </button>
              </form>
            )}
          </section>
        )}

        {/* ================= TAB 2: LACAK STATUS, CHECKLIST & QR ================= */}
        {tab === "STATUS" && (
          <section className="space-y-4">
            <div className="rounded-2xl border border-border bg-card p-4 shadow-xs">
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  runStatusSearch(statusQuery);
                }}
                className="flex flex-col gap-2 sm:flex-row"
              >
                <input
                  type="text"
                  value={statusQuery}
                  onChange={(e) => setStatusQuery(e.target.value)}
                  placeholder="Masukkan Kode Booking (BKG-...) atau NIK / No. WA Anda"
                  className="flex-1 rounded-lg border border-border bg-background px-3 py-2 text-sm"
                />
                <button
                  type="submit"
                  disabled={statusBusy || !statusQuery.trim()}
                  className="inline-flex items-center justify-center gap-1.5 rounded-lg bg-primary px-4 py-2 text-sm font-semibold text-primary-foreground disabled:opacity-50"
                >
                  <Search className="h-4 w-4" />
                  {statusBusy ? "Mencari..." : "Cek Status"}
                </button>
              </form>
              {statusErr && (
                <p className="mt-2 text-xs font-medium text-rose-600">{statusErr}</p>
              )}
            </div>

            {workflows.map((w) => {
              const idx = stageIndex(w.sop_stage);
              return (
                <article
                  key={w.booking_id}
                  className="space-y-4 rounded-2xl border border-border bg-card p-5 shadow-xs"
                >
                  <div className="flex flex-wrap items-start justify-between gap-2">
                    <div>
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="font-mono text-sm font-bold text-primary">
                          {w.booking_code}
                        </span>
                        <span className="rounded-full bg-primary/10 px-2.5 py-0.5 text-xs font-bold text-primary">
                          {w.booking_status}
                        </span>
                        <span className="rounded-full bg-muted px-2 py-0.5 text-[11px] font-medium text-muted-foreground">
                          {w.approval_track === "FAST_TRACK_GA"
                            ? "Jalur Cepat GA"
                            : "2 Lapis (Atasan → GA)"}
                        </span>
                      </div>
                      <p className="mt-1 text-base font-bold text-foreground">
                        {w.plate_number} — {w.vehicle_name}
                      </p>
                      <p className="text-xs text-muted-foreground">
                        {w.requester_name} ({w.requester_department}) · {w.driver_mode} ·{" "}
                        {w.destination}
                      </p>
                      <p className="mt-0.5 flex items-center gap-1 text-xs tabular-nums text-muted-foreground">
                        <Clock className="h-3.5 w-3.5" />
                        {fmtDateTime(w.start_time)} s/d {fmtDateTime(w.end_time)}
                      </p>
                    </div>
                  </div>

                  {/* Stepper 6 Tahap SOP v2.7 */}
                  <div className="grid grid-cols-2 gap-2 sm:grid-cols-6">
                    {STAGE_STEPS.map((st, sIdx) => {
                      const done = idx >= sIdx;
                      return (
                        <div
                          key={st.key}
                          className={`rounded-lg border px-2 py-2 text-center text-[11px] font-semibold ${
                            done
                              ? "border-primary/40 bg-primary/10 text-primary"
                              : "border-border bg-muted/30 text-muted-foreground"
                          }`}
                        >
                          {sIdx + 1}. {st.label}
                        </div>
                      );
                    })}
                  </div>

                  {/* Aksi Wajib Berdasarkan Tahap SOP */}
                  {w.can_do_pre_checkout_via_web && (
                    <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-amber-200 bg-amber-50 p-3.5 text-xs">
                      <div>
                        <p className="font-bold text-amber-900">
                          Wajib Cek Kondisi Awal sebelum Keluar Pool
                        </p>
                        <p className="text-amber-800">
                          Isi odometer, BBM, checklist & foto kendaraan untuk menerbitkan QR Gate Pass Pos Security.
                        </p>
                      </div>
                      <button
                        type="button"
                        onClick={() => openActionModal("PRE", w)}
                        className="inline-flex items-center gap-1.5 rounded-lg bg-primary px-3.5 py-2 text-xs font-bold text-primary-foreground"
                      >
                        <ClipboardCheck className="h-4 w-4" />
                        Isi Cek Kondisi Awal
                      </button>
                    </div>
                  )}

                  {w.booking_status === "APPROVED" &&
                    !w.pre_checkout_completed_at &&
                    w.driver_mode === "INTERNAL_DRIVER" && (
                      <div className="rounded-xl border border-border bg-muted/40 p-3 text-xs text-muted-foreground">
                        <strong className="text-foreground">Menunggu Cek Kondisi oleh Supir Kantor:</strong>{" "}
                        Tugas cek kondisi awal telah dikirim langsung ke Aplikasi Mobile Supir. QR Gate Pass otomatis muncul setelah supir menyelesaikan pemeriksaan.
                      </div>
                    )}

                  {/* QR Code Gate Pass untuk Pos Security */}
                  {w.qr_image_data_url && (
                    <div className="flex flex-col items-center gap-3 rounded-xl border border-emerald-200 bg-emerald-50/60 p-4 sm:flex-row">
                      <img
                        src={w.qr_image_data_url}
                        alt={`QR Gate Pass ${w.booking_code}`}
                        className="h-36 w-36 rounded-lg border border-border bg-card p-2"
                      />
                      <div className="space-y-1 text-center sm:text-left">
                        <p className="text-xs font-bold uppercase text-emerald-800">
                          QR Gate Pass Aktif — Tunjukkan di Pos Security
                        </p>
                        <p className="font-mono text-sm font-bold text-foreground">
                          {w.gate_pass_qr}
                        </p>
                        <p className="text-xs text-muted-foreground">
                          Pos Security memindai QR ini saat keluar gerbang sekaligus menyerahkan Kunci, STNK & Kartu E-Toll.
                        </p>
                        <p className="text-[11px] text-muted-foreground">
                          Saat kembali nanti, cukup scan Stiker QR permanen di kaca mobil (
                          <span className="font-mono font-semibold">{w.vehicle_qr_code}</span>
                          ) di gerbang.
                        </p>
                      </div>
                    </div>
                  )}

                  {w.can_do_post_checkin_via_web && (
                    <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-primary/30 bg-primary/5 p-3.5 text-xs">
                      <div>
                        <p className="font-bold text-foreground">
                          Mobil Sudah Masuk Gerbang — Lengkapi Inspeksi Akhir di Parkiran
                        </p>
                        <p className="text-muted-foreground">
                          Isi KM akhir, BBM & foto kondisi setelah parkir, lalu serahkan Kunci + STNK + E-Toll ke Pos Security.
                        </p>
                      </div>
                      <button
                        type="button"
                        onClick={() => openActionModal("POST", w)}
                        className="inline-flex items-center gap-1.5 rounded-lg bg-primary px-3.5 py-2 text-xs font-bold text-primary-foreground"
                      >
                        <Camera className="h-4 w-4" />
                        Isi Inspeksi Akhir
                      </button>
                    </div>
                  )}

                  {w.sop_stage === "POSTCHECK_DONE_AWAITING_KEY" && (
                    <div className="flex items-center gap-2 rounded-xl border border-amber-200 bg-amber-50 p-3 text-xs text-amber-900">
                      <KeyRound className="h-4 w-4 shrink-0" />
                      <span>
                        Inspeksi akhir tersimpan. Segera serahkan <strong>Kunci, STNK & Kartu E-Toll ke Pos Security</strong> agar transaksi ditutup (COMPLETED).
                      </span>
                    </div>
                  )}

                  {w.gps_offline_incidents_count > 0 && (
                    <div className="flex items-center gap-2 rounded-xl border border-rose-200 bg-rose-50 p-3 text-xs text-rose-700">
                      <MapPin className="h-4 w-4 shrink-0" />
                      <span>
                        Tercatat {w.gps_offline_incidents_count}x peringatan GPS tidak terdeteksi (&gt;= 10 menit) pada perjalanan ini.
                      </span>
                    </div>
                  )}
                </article>
              );
            })}
          </section>
        )}
      </main>

      {/* Modal Cek Kondisi Awal (2-Step Wizard) / Inspeksi Akhir (5 Foto Wajib) */}
      {activeAction && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-foreground/50 p-4">
          <div className="max-h-[90vh] w-full max-w-lg overflow-y-auto rounded-2xl border border-border bg-card p-5 shadow-xl space-y-4">
            <div className="flex items-start justify-between gap-2">
              <div>
                <h3 className="text-base font-bold text-foreground">
                  {activeAction.mode === "PRE"
                    ? preStep === 1
                      ? "Langkah 1/2 · Ceklist Dokumen & Unit"
                      : "Langkah 2/2 · Foto 4 Sisi, Odo & BBM"
                    : "Inspeksi Akhir di Parkiran (Post-Check-In)"}
                </h3>
                <p className="text-xs text-muted-foreground">
                  {activeAction.item.booking_code} · {activeAction.item.plate_number}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setActiveAction(null)}
                className="rounded-lg px-2 py-1 text-xs font-semibold text-muted-foreground hover:bg-muted"
              >
                Tutup
              </button>
            </div>

            {activeAction.mode === "PRE" && (
              <div className="grid grid-cols-2 gap-1.5">
                <div className="h-1.5 rounded-full bg-primary" />
                <div
                  className={`h-1.5 rounded-full ${
                    preStep === 2 ? "bg-primary" : "bg-border"
                  }`}
                />
              </div>
            )}

            {activeAction.mode === "PRE" && preStep === 1 ? (
              <>
                <div
                  className={`space-y-2 rounded-xl border p-3 ${
                    preDocsReady
                      ? "border-status-available/40 bg-status-available-soft/60"
                      : "border-border bg-muted/40"
                  }`}
                >
                  <div className="flex items-center justify-between">
                    <p className="text-xs font-bold text-foreground">
                      Checklist Kesiapan Dokumen
                    </p>
                    <span className="font-mono text-[11px] font-bold text-primary tabular-nums">
                      {preDocsDone}/{PRE_DOC_ITEMS.length}
                    </span>
                  </div>
                  {PRE_DOC_ITEMS.map((d) => (
                    <label
                      key={d.key}
                      className="flex cursor-pointer items-center gap-2 text-xs text-foreground"
                    >
                      <input
                        type="checkbox"
                        checked={Boolean(docCheckMap[d.key])}
                        onChange={(e) =>
                          setDocCheckMap((prev) => ({
                            ...prev,
                            [d.key]: e.target.checked,
                          }))
                        }
                      />
                      <span>{d.label}</span>
                    </label>
                  ))}
                </div>

                {(activeAction.item.checklist_items || []).length > 0 && (
                  <div className="space-y-2 rounded-xl border border-border p-3">
                    <p className="text-xs font-bold text-foreground">
                      Checklist Kelengkapan ({activeAction.item.vehicle_category})
                    </p>
                    {(activeAction.item.checklist_items || []).map((ci) => (
                      <label
                        key={ci.code}
                        className="flex items-center gap-2 text-xs text-foreground"
                      >
                        <input
                          type="checkbox"
                          checked={Boolean(checkMap[ci.code])}
                          onChange={(e) =>
                            setCheckMap((prev) => ({
                              ...prev,
                              [ci.code]: e.target.checked,
                            }))
                          }
                        />
                        <span>
                          {ci.label}
                          {ci.is_required ? " *" : ""}
                        </span>
                      </label>
                    ))}
                  </div>
                )}

                <p className="text-[11px] text-muted-foreground">
                  Setelah semua dokumen siap, klik Lanjut untuk mengambil 5 foto kondisi awal (4 sisi + plat nomor + odometer &amp; BBM bar).
                </p>

                <div className="flex justify-end gap-2">
                  <button
                    type="button"
                    onClick={() => setActiveAction(null)}
                    className="rounded-lg border border-border px-4 py-2 text-xs font-semibold"
                  >
                    Batal
                  </button>
                  <button
                    type="button"
                    disabled={!preDocsReady}
                    onClick={() => {
                      setActionErr(null);
                      setPreStep(2);
                    }}
                    className="rounded-lg bg-primary px-4 py-2 text-xs font-bold text-primary-foreground disabled:opacity-50"
                  >
                    Lanjut: Foto &amp; Odo/BBM →
                  </button>
                </div>
              </>
            ) : (
              <>
                <div className="grid gap-3 sm:grid-cols-3">
                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Odometer (km) *
                    </label>
                    <input
                      type="number"
                      value={odoInput}
                      onChange={(e) => setOdoInput(e.target.value)}
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm tabular-nums"
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      BBM Bar (%)
                    </label>
                    <input
                      type="number"
                      min={0}
                      max={100}
                      value={fuelInput}
                      onChange={(e) => setFuelInput(e.target.value)}
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm tabular-nums"
                    />
                  </div>
                  <div>
                    <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                      Saldo E-Toll (Rp)
                    </label>
                    <input
                      type="number"
                      min={0}
                      value={etollInput}
                      onChange={(e) => setEtollInput(e.target.value)}
                      className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm tabular-nums"
                    />
                  </div>
                </div>

                {(() => {
                  const pct = Math.max(0, Math.min(100, parseInt(fuelInput, 10) || 0));
                  const filled = Math.round((pct / 100) * 8);
                  const barColor =
                    pct <= 25
                      ? "bg-status-overdue"
                      : pct <= 50
                        ? "bg-status-maintenance"
                        : "bg-status-available";
                  return (
                    <div className="flex items-center gap-1.5 rounded-lg border border-border bg-muted/30 px-3 py-2">
                      <span className="text-[10px] font-bold text-status-overdue">E</span>
                      {Array.from({ length: 8 }).map((_, idx) => (
                        <span
                          key={idx}
                          className={`h-2.5 flex-1 rounded-sm ${
                            idx < filled ? barColor : "bg-border"
                          }`}
                        />
                      ))}
                      <span className="text-[10px] font-bold text-status-available">F</span>
                      <span className="ml-1 font-mono text-[11px] font-bold text-primary tabular-nums">
                        {pct}%
                      </span>
                    </div>
                  );
                })()}

                <div className="space-y-2">
                  <div className="flex items-center justify-between">
                    <label className="text-xs font-bold text-foreground">
                      {activeAction.mode === "PRE"
                        ? "Foto Awal Wajib 4 Sisi + Plat & Odo/BBM Bar"
                        : "Foto Akhir Wajib 4 Sisi + Plat & Odo/BBM Bar"}
                    </label>
                    <span className="font-mono text-[11px] font-bold text-primary tabular-nums">
                      {prePhotosDone}/{PRE_PHOTO_SLOTS.length}
                    </span>
                  </div>
                  <div className="grid grid-cols-2 gap-2 sm:grid-cols-3">
                    {PRE_PHOTO_SLOTS.map((slot) => {
                      const src = preSidePhotos[slot.key];
                      return (
                        <div
                          key={slot.key}
                          className={`relative flex flex-col items-center justify-center overflow-hidden rounded-xl border p-2 text-center ${
                            src
                              ? "border-status-available/50 bg-status-available-soft/40"
                              : "border-dashed border-border bg-muted/30"
                          }`}
                        >
                          {src ? (
                            <>
                              <img
                                src={src}
                                alt={slot.label}
                                className="h-20 w-full rounded-lg object-cover"
                              />
                              <span className="mt-1 text-[10px] font-semibold text-status-available">
                                {slot.label}
                              </span>
                              <button
                                type="button"
                                onClick={() =>
                                  setPreSidePhotos((prev) => {
                                    const next = { ...prev };
                                    delete next[slot.key];
                                    return next;
                                  })
                                }
                                className="absolute right-1.5 top-1.5 rounded-full bg-foreground/75 px-1.5 py-0.5 text-[10px] font-bold text-background"
                              >
                                ×
                              </button>
                            </>
                          ) : (
                            <label className="flex h-24 w-full cursor-pointer flex-col items-center justify-center gap-1 text-[11px] font-semibold text-muted-foreground hover:text-primary">
                              <span className="text-xs font-bold text-primary">+ Foto</span>
                              <span>{slot.label}</span>
                              <input
                                type="file"
                                accept="image/*"
                                capture="environment"
                                className="hidden"
                                onChange={(e) => handlePreSlotPhoto(slot.key, e)}
                              />
                            </label>
                          )}
                        </div>
                      );
                    })}
                  </div>
                </div>

                <div>
                  <label className="mb-1 block text-xs font-semibold text-muted-foreground">
                    {activeAction.mode === "PRE"
                      ? "Catatan Kondisi Awal Kendaraan (Wajib, min. 3 karakter) *"
                      : "Catatan Kondisi Akhir / Kejadian di Jalan (Wajib, min. 3 karakter) *"}
                  </label>
                  <textarea
                    rows={2}
                    value={postNotes}
                    onChange={(e) => setPostNotes(e.target.value)}
                    placeholder={
                      activeAction.mode === "PRE"
                        ? "Contoh: Bodi mulus, AC dingin, rem & lampu normal, siap jalan"
                        : "Contoh: Bodi aman, tidak ada kejadian di jalan"
                    }
                    className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
                  />
                </div>

                {(() => {
                  const readyNow =
                    activeAction.mode === "PRE"
                      ? preAllPrereqsMet
                      : postAllPrereqsMet;
                  return (
                    <div
                      className={`space-y-1.5 rounded-xl border p-3 ${
                        readyNow
                          ? "border-status-available/40 bg-status-available-soft/60"
                          : "border-status-due-soon/40 bg-status-due-soon-soft/50"
                      }`}
                    >
                      <p className="text-[11px] font-bold text-foreground">
                        {readyNow
                          ? activeAction.mode === "PRE"
                            ? "Siap Konfirmasi Memulai Perjalanan"
                            : "Siap Konfirmasi Penutupan Tugas"
                          : "Terkunci — Lengkapi 5 foto, odometer & catatan terlebih dahulu"}
                      </p>
                      <label className="flex cursor-pointer items-start gap-2 text-xs text-foreground">
                        <input
                          type="checkbox"
                          checked={preReadyConfirmed}
                          disabled={!readyNow}
                          onChange={(e) => setPreReadyConfirmed(e.target.checked)}
                          className="mt-0.5"
                        />
                        <span className="font-semibold">
                          {activeAction.mode === "PRE"
                            ? "Saya pastikan dokumen siap, foto 4 sisi + plat nomor + odo/BBM bar terlampir, dan catatan awal lengkap."
                            : "Saya pastikan 5 foto kondisi akhir (4 sisi + plat + odo/BBM bar) dan catatan kejadian di jalan sudah lengkap."}
                        </span>
                      </label>
                    </div>
                  );
                })()}

                {actionErr && (
                  <div className="rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-2.5 text-xs text-status-overdue">
                    {actionErr}
                  </div>
                )}

                <div className="flex justify-between gap-2">
                  {activeAction.mode === "PRE" ? (
                    <button
                      type="button"
                      onClick={() => setPreStep(1)}
                      className="rounded-lg border border-border px-4 py-2 text-xs font-semibold"
                    >
                      ← Kembali
                    </button>
                  ) : (
                    <button
                      type="button"
                      onClick={() => setActiveAction(null)}
                      className="rounded-lg border border-border px-4 py-2 text-xs font-semibold"
                    >
                      Batal
                    </button>
                  )}
                  <button
                    type="button"
                    disabled={
                      actionBusy ||
                      !preReadyConfirmed ||
                      (activeAction.mode === "PRE"
                        ? !preAllPrereqsMet
                        : !postAllPrereqsMet)
                    }
                    onClick={handleSaveInspection}
                    className="rounded-lg bg-primary px-4 py-2 text-xs font-bold text-primary-foreground disabled:opacity-50"
                  >
                    {actionBusy
                      ? "Menyimpan..."
                      : activeAction.mode === "PRE"
                        ? "Mulai & Terbitkan QR"
                        : "Simpan Inspeksi Akhir"}
                  </button>
                </div>
              </>
            )}
          </div>
        </div>
      )}
    </div>
  );
}

export default function PublicBookingPage() {
  return (
    <React.Suspense
      fallback={
        <div className="flex min-h-screen items-center justify-center bg-background text-sm text-muted-foreground">
          Memuat Portal Peminjaman Kendaraan...
        </div>
      }
    >
      <PublicBookingLandingInner />
    </React.Suspense>
  );
}
