"use client";

import * as React from "react";
import {
  AlertCircle,
  Camera,
  CheckCircle2,
  ShieldAlert,
  Trash2,
  Upload,
  UserCheck,
} from "lucide-react";
import {
  ApiClientError,
  createBooking,
  getAllEmployees,
  getAvailableDrivers,
  getPools,
  getVehicles,
  resolveMediaUrl,
  uploadMediaFile,
  upsertCustomFieldValues,
} from "@/lib/api";
import type {
  AvailableDriver,
  CustomFieldDef,
  DriverMode,
  Employee,
  Pool,
  TripPurpose,
  Vehicle,
} from "@/lib/types";
import {
  toLocalDateTimeInputValue,
  toRFC3339WithOffset,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DateTimeRangePicker } from "@/components/ui/DateTimeRangePicker";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { EmployeeSearchCombobox } from "@/components/ui/EmployeeSearchCombobox";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import { DriverAvailabilityPill } from "./DriverAvailabilityPill";
import {
  DynamicFieldRenderer,
  validateDynamicFields,
} from "./DynamicFieldRenderer";
import { useRole } from "./RoleContext";

interface BookingCreateDialogProps {
  open: boolean;
  onClose: () => void;
  defaultVehicleId?: string;
  defaultStartTime?: string;
  defaultEndTime?: string;
  defaultDriverMode?: DriverMode;
  defaultInternalDriverId?: string;
  onSuccess?: () => void;
}

export function BookingCreateDialog({
  open,
  onClose,
  defaultVehicleId,
  defaultStartTime,
  defaultEndTime,
  defaultDriverMode,
  defaultInternalDriverId,
  onSuccess,
}: BookingCreateDialogProps) {
  const { persona, role } = useRole();
  const isGA = role === "ADMIN_GA" || role === "SUPER_ADMIN";

  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [drivers, setDrivers] = React.useState<AvailableDriver[]>([]);
  const [loadingRefs, setLoadingRefs] = React.useState(false);
  const [loadingDrivers, setLoadingDrivers] = React.useState(false);
  const [submitting, setSubmitting] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // On-Behalf & Direct Override (khusus ADMIN_GA / SUPER_ADMIN)
  const [requesterId, setRequesterId] = React.useState("");
  const [directApprove, setDirectApprove] = React.useState(false);
  const [overrideReason, setOverrideReason] = React.useState("");

  // Core booking fields
  const [vehicleId, setVehicleId] = React.useState("");
  const [pickupPoolId, setPickupPoolId] = React.useState("");
  const [returnPoolId, setReturnPoolId] = React.useState("");
  const [tripPurpose, setTripPurpose] = React.useState<TripPurpose>("OPERASIONAL");
  const [driverMode, setDriverMode] = React.useState<DriverMode>("SELF");
  const [internalDriverId, setInternalDriverId] = React.useState("");
  const [destination, setDestination] = React.useState("");
  const [passengerCount, setPassengerCount] = React.useState(1);
  const [startTime, setStartTime] = React.useState("");
  const [endTime, setEndTime] = React.useState("");
  const [notes, setNotes] = React.useState("");
  const [cfValues, setCfValues] = React.useState<Record<string, unknown>>({});
  const [cfDefs, setCfDefs] = React.useState<CustomFieldDef[]>([]);
  const [cfErrors, setCfErrors] = React.useState<Record<string, string>>({});

  // External driver fields
  const [extName, setExtName] = React.useState("");
  const [extRelation, setExtRelation] = React.useState("");
  const [extPhone, setExtPhone] = React.useState("");
  const [extLicenseNo, setExtLicenseNo] = React.useState("");
  const [extLicenseExpiry, setExtLicenseExpiry] = React.useState("");
  const [extKtpUrl, setExtKtpUrl] = React.useState("");
  const [extSimUrl, setExtSimUrl] = React.useState("");
  const [ktpPreviewUrl, setKtpPreviewUrl] = React.useState("");
  const [simPreviewUrl, setSimPreviewUrl] = React.useState("");
  const [uploadingKtp, setUploadingKtp] = React.useState(false);
  const [uploadingSim, setUploadingSim] = React.useState(false);
  const [uploadDocError, setUploadDocError] = React.useState<string | null>(null);
  const [extWaiver, setExtWaiver] = React.useState(false);
  const ktpInputRef = React.useRef<HTMLInputElement | null>(null);
  const simInputRef = React.useRef<HTMLInputElement | null>(null);

  // Initialize defaults & load reference data when dialog opens
  React.useEffect(() => {
    if (!open) return;
    setErrorMsg(null);
    setRequesterId(persona.id);
    setDirectApprove(false);
    setOverrideReason("");
    setExtKtpUrl("");
    setExtSimUrl("");
    setKtpPreviewUrl("");
    setSimPreviewUrl("");
    setUploadDocError(null);

    const tomorrowStart = new Date();
    tomorrowStart.setDate(tomorrowStart.getDate() + 1);
    tomorrowStart.setHours(9, 0, 0, 0);
    const tomorrowEnd = new Date(tomorrowStart);
    tomorrowEnd.setHours(12, 0, 0, 0);
    setStartTime(defaultStartTime || toLocalDateTimeInputValue(tomorrowStart));
    setEndTime(defaultEndTime || toLocalDateTimeInputValue(tomorrowEnd));
    if (defaultDriverMode) {
      setDriverMode(defaultDriverMode);
    }
    if (defaultInternalDriverId !== undefined) {
      setInternalDriverId(defaultInternalDriverId);
    }

    setLoadingRefs(true);
    const empPromise = isGA
      ? getAllEmployees({ status: "ACTIVE" }).catch(() => [] as Employee[])
      : Promise.resolve([] as Employee[]);

    Promise.all([getVehicles({ limit: 100 }), getPools(), empPromise])
      .then(([vehRes, poolList, empList]) => {
        setVehicles(vehRes.items);
        setPools(poolList);
        setEmployees(empList);
        const preferred =
          defaultVehicleId ||
          vehRes.items.find(
            (v) =>
              v.is_active &&
              v.status !== "MAINTENANCE" &&
              v.status !== "OUT_OF_SERVICE"
          )?.id ||
          "";
        setVehicleId(preferred);
        if (poolList.length > 0) {
          setPickupPoolId((prev) => prev || poolList[0].id);
          setReturnPoolId((prev) => prev || poolList[0].id);
        }
      })
      .catch((err) => {
        setErrorMsg(
          err instanceof ApiClientError
            ? err.message
            : "Gagal memuat daftar kendaraan dan pool."
        );
      })
      .finally(() => setLoadingRefs(false));
  }, [
    open,
    defaultVehicleId,
    defaultStartTime,
    defaultEndTime,
    defaultDriverMode,
    defaultInternalDriverId,
    isGA,
    persona.id,
  ]);

  // Auto-switch off INTERNAL_DRIVER when tripPurpose becomes PRIBADI
  React.useEffect(() => {
    if (tripPurpose === "PRIBADI" && driverMode === "INTERNAL_DRIVER") {
      setDriverMode("SELF");
      setInternalDriverId("");
    }
  }, [tripPurpose, driverMode]);

  // Fetch available drivers whenever INTERNAL_DRIVER mode and valid time range are set
  React.useEffect(() => {
    if (!open || driverMode !== "INTERNAL_DRIVER" || !startTime || !endTime) {
      return;
    }
    const startRFC = toRFC3339WithOffset(startTime);
    const endRFC = toRFC3339WithOffset(endTime);
    if (new Date(endTime) <= new Date(startTime)) {
      setDrivers([]);
      return;
    }

    setLoadingDrivers(true);
    getAvailableDrivers(startRFC, endRFC)
      .then((list) => {
        setDrivers(list);
        setInternalDriverId((prev) => {
          if (prev && list.some((d) => d.driver_id === prev)) return prev;
          if (
            defaultInternalDriverId &&
            list.some((d) => d.driver_id === defaultInternalDriverId)
          ) {
            return defaultInternalDriverId;
          }
          return "";
        });
      })
      .catch(() => {
        setDrivers([]);
      })
      .finally(() => setLoadingDrivers(false));
  }, [open, driverMode, startTime, endTime]);

  const selectedVehicle = vehicles.find((v) => v.id === vehicleId);
  const isOnBehalf = isGA && Boolean(requesterId) && requesterId !== persona.id;
  const targetEmployee = employees.find((e) => e.id === requesterId);

  const handleUploadExternalDoc = async (
    kind: "KTP" | "SIM",
    file: File | null
  ) => {
    if (!file) return;
    setUploadDocError(null);
    if (!file.type.startsWith("image/")) {
      setUploadDocError(`File ${kind} harus berupa gambar (JPG, PNG, atau WebP).`);
      return;
    }
    if (file.size > 10 * 1024 * 1024) {
      setUploadDocError(`Ukuran foto ${kind} maksimal 10 MB.`);
      return;
    }
    if (kind === "KTP") setUploadingKtp(true);
    else setUploadingSim(true);
    try {
      const uploaded = await uploadMediaFile(file, "documents");
      const url = (uploaded.media_url || uploaded.receipt_image_url || "").trim();
      if (!url) {
        throw new Error("Server tidak mengembalikan URL gambar.");
      }
      if (kind === "KTP") {
        setExtKtpUrl(url);
        setKtpPreviewUrl(url);
      } else {
        setExtSimUrl(url);
        setSimPreviewUrl(url);
      }
    } catch (err) {
      setUploadDocError(
        err instanceof ApiClientError
          ? `Gagal unggah foto ${kind}: ${err.message}`
          : `Gagal mengunggah foto ${kind} ke penyimpanan.`
      );
    } finally {
      if (kind === "KTP") setUploadingKtp(false);
      else setUploadingSim(false);
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);

    if (!vehicleId) {
      setErrorMsg("Silakan pilih kendaraan terlebih dahulu.");
      return;
    }
    if (!destination.trim()) {
      setErrorMsg("Tujuan perjalanan wajib diisi.");
      return;
    }
    if (!startTime || !endTime || new Date(endTime) <= new Date(startTime)) {
      setErrorMsg("Waktu selesai harus lebih besar dari waktu mulai.");
      return;
    }
    if (isGA && directApprove && !overrideReason.trim()) {
      setErrorMsg(
        "Alasan override (override_reason) wajib diisi jika Direct Approve diaktifkan."
      );
      return;
    }
    if (driverMode === "INTERNAL_DRIVER" && isGA && directApprove && !internalDriverId) {
      setErrorMsg(
        "Pilih supir internal terlebih dahulu jika ingin langsung Direct Approve."
      );
      return;
    }
    if (driverMode === "EXTERNAL_DRIVER") {
      if (
        !extName.trim() ||
        !extRelation.trim() ||
        !extPhone.trim() ||
        !extLicenseNo.trim() ||
        !extLicenseExpiry.trim() ||
        !extKtpUrl.trim() ||
        !extSimUrl.trim() ||
        !extWaiver
      ) {
        setErrorMsg(
          "Untuk supir eksternal, seluruh identitas, unggahan foto KTP & SIM, serta persetujuan Digital Waiver wajib dilengkapi."
        );
        return;
      }
    }

    const dErrs = validateDynamicFields(cfDefs, cfValues);
    if (Object.keys(dErrs).length > 0) {
      setCfErrors(dErrs);
      setErrorMsg("Mohon lengkapi informasi tambahan yang wajib diisi.");
      return;
    }
    setCfErrors({});

    setSubmitting(true);
    try {
      const created = await createBooking({
        requester_id: isOnBehalf ? requesterId : undefined,
        vehicle_id: vehicleId,
        pickup_pool_id: pickupPoolId || undefined,
        return_pool_id: returnPoolId || undefined,
        trip_purpose: tripPurpose,
        driver_mode: driverMode,
        internal_driver_id:
          driverMode === "INTERNAL_DRIVER" ? internalDriverId || null : null,
        destination: destination.trim(),
        passenger_count: Number(passengerCount) || 1,
        start_time: toRFC3339WithOffset(startTime),
        end_time: toRFC3339WithOffset(endTime),
        notes: notes.trim() || undefined,
        direct_approve: isGA && directApprove ? true : undefined,
        override_reason:
          isGA && directApprove ? overrideReason.trim() : undefined,
        external_driver:
          driverMode === "EXTERNAL_DRIVER"
            ? {
                name: extName.trim(),
                relation: extRelation.trim(),
                phone: extPhone.trim(),
                license_no: extLicenseNo.trim(),
                license_expiry: extLicenseExpiry.trim(),
                ktp_url: extKtpUrl.trim(),
                sim_url: extSimUrl.trim(),
                waiver_accepted: extWaiver,
              }
            : undefined,
      });

      if (cfDefs.length > 0 && Object.keys(cfValues).length > 0) {
        await upsertCustomFieldValues("BOOKING", created.id, cfValues).catch(() => {});
      }

      setDestination("");
      setNotes("");
      setExtWaiver(false);
      setExtKtpUrl("");
      setExtSimUrl("");
      setKtpPreviewUrl("");
      setSimPreviewUrl("");
      setUploadDocError(null);
      setDirectApprove(false);
      setOverrideReason("");
      setCfValues({});
      onSuccess?.();
      onClose();
    } catch (err) {
      if (err instanceof ApiClientError) {
        setErrorMsg(`[${err.code}] ${err.message}`);
      } else {
        setErrorMsg("Terjadi kesalahan saat mengirim pengajuan booking.");
      }
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <DrawerModal
      open={open}
      onClose={onClose}
      title="Ajukan Booking Kendaraan"
      description="Validasi anti-bentrok 3 arah (unit, work order bengkel, dan jadwal supir HRIS) dijalankan otomatis oleh server."
      size="lg"
      footer={
        <>
          <Button variant="outline" onClick={onClose} disabled={submitting}>
            Batal
          </Button>
          <Button
            type="submit"
            form="create-booking-form"
            disabled={submitting || loadingRefs || uploadingKtp || uploadingSim}
          >
            {submitting
              ? "Menyimpan..."
              : isGA && directApprove
                ? "Simpan & Direct Approve"
                : "Kirim Pengajuan Booking"}
          </Button>
        </>
      }
    >
      <form id="create-booking-form" onSubmit={handleSubmit} className="space-y-5">
        {errorMsg && (
          <div className="flex items-start gap-2.5 rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-sm text-status-overdue">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{errorMsg}</span>
          </div>
        )}

        {isGA && (
          <div className="space-y-3 rounded-lg border border-status-booked/30 bg-status-booked-soft/50 p-3.5">
            <div className="space-y-1.5">
              <div className="flex items-center gap-1.5">
                <UserCheck className="h-4 w-4 text-status-booked" />
                <Label htmlFor="bkg-requester">
                  Atas Nama Karyawan / Direktur (Mode On-Behalf)
                </Label>
              </div>
              <EmployeeSearchCombobox
                id="bkg-requester"
                employees={employees}
                value={requesterId}
                onChange={setRequesterId}
                disabled={loadingRefs}
                excludeIds={[persona.id]}
                selfOption={{
                  id: persona.id,
                  label: `Diri Sendiri — ${persona.name}`,
                  sublabel: persona.role,
                }}
                placeholder="Cari nama, NIK, departemen, atau jabatan..."
              />
              {isOnBehalf ? (
                <p className="text-xs text-muted-foreground">
                  Booking tercatat atas nama{" "}
                  <strong>{targetEmployee?.full_name ?? "karyawan terpilih"}</strong>{" "}
                  sementara Anda tetap tercatat sebagai pelaku input di audit log.
                  Secara default booking akan masuk ke antrean{" "}
                  <strong>Konfirmasi Pemohon (Unit & Supir)</strong>.
                </p>
              ) : (
                <p className="text-xs text-muted-foreground">
                  Pengajuan sendiri mengikuti alur 2 tahap: Approval Atasan → Dispatch GA.
                </p>
              )}
            </div>

            <div className="space-y-2 border-t border-border/70 pt-3">
              <label className="flex items-start gap-2.5 text-xs text-foreground cursor-pointer">
                <input
                  type="checkbox"
                  className="mt-0.5 h-4 w-4 rounded border-input accent-primary"
                  checked={directApprove}
                  onChange={(e) => setDirectApprove(e.target.checked)}
                />
                <span>
                  <strong>Direct Approve / Override</strong> (mis. Direktur sudah
                  konfirmasi lisan/WA — langsung berstatus APPROVED & terbit QR)
                </span>
              </label>

              {directApprove && (
                <div className="space-y-1.5 pl-6">
                  <Label htmlFor="bkg-override-reason">
                    Alasan Override (Wajib)
                  </Label>
                  <Textarea
                    id="bkg-override-reason"
                    placeholder="Contoh: Direktur sudah mengonfirmasi unit & supir via WhatsApp..."
                    value={overrideReason}
                    onChange={(e) => setOverrideReason(e.target.value)}
                    required
                  />
                </div>
              )}
            </div>
          </div>
        )}

        <div className="space-y-2">
          <Label htmlFor="bkg-vehicle">Kendaraan</Label>
          <Select
            id="bkg-vehicle"
            value={vehicleId}
            onChange={(e) => setVehicleId(e.target.value)}
            disabled={loadingRefs}
            required
          >
            <option value="">-- Pilih kendaraan --</option>
            {vehicles.map((v) => (
              <option key={v.id} value={v.id}>
                {v.plate_number} — {v.brand} {v.model} ({v.ownership_type} · {v.status})
              </option>
            ))}
          </Select>
          {selectedVehicle && (
            <p className="text-xs text-muted-foreground">
              Kapasitas {selectedVehicle.seat_capacity} kursi · Pribadi:{" "}
              {selectedVehicle.allow_personal_trip ? "Diizinkan" : "Tidak"} ·
              Supir Eksternal:{" "}
              {selectedVehicle.allow_external_driver ? "Diizinkan" : "Tidak"}
            </p>
          )}
        </div>

        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <div className="space-y-2">
            <Label htmlFor="bkg-pickup">Pool Ambil</Label>
            <Select
              id="bkg-pickup"
              value={pickupPoolId}
              onChange={(e) => setPickupPoolId(e.target.value)}
            >
              {pools.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.code} — {p.name}
                </option>
              ))}
            </Select>
          </div>
          <div className="space-y-2">
            <Label htmlFor="bkg-return">Pool Kembali</Label>
            <Select
              id="bkg-return"
              value={returnPoolId}
              onChange={(e) => setReturnPoolId(e.target.value)}
            >
              {pools.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.code} — {p.name}
                </option>
              ))}
            </Select>
          </div>
        </div>

        <div className="space-y-1.5">
          <Label>Periode Peminjaman (Tanggal &amp; Jam)</Label>
          <DateTimeRangePicker
            startValue={startTime}
            endValue={endTime}
            onChange={(s, e) => {
              setStartTime(s);
              setEndTime(e);
            }}
            startLabel="Mulai / Berangkat"
            endLabel="Estimasi Kembali"
            disablePast
            compact
          />
        </div>

        <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
          <div className="space-y-2">
            <Label htmlFor="bkg-purpose">Tujuan Perjalanan</Label>
            <Select
              id="bkg-purpose"
              value={tripPurpose}
              onChange={(e) => setTripPurpose(e.target.value as TripPurpose)}
            >
              <option value="OPERASIONAL">OPERASIONAL (Dinas)</option>
              <option value="PRIBADI">PRIBADI (Keluarga)</option>
            </Select>
          </div>
          <div className="space-y-2 sm:col-span-2">
            <Label htmlFor="bkg-driver-mode">Mode Pengemudi</Label>
            <Select
              id="bkg-driver-mode"
              value={driverMode}
              onChange={(e) => setDriverMode(e.target.value as DriverMode)}
            >
              <option value="SELF">SELF — Lepas Kunci (Setir Sendiri)</option>
              <option
                value="INTERNAL_DRIVER"
                disabled={tripPurpose === "PRIBADI"}
              >
                {tripPurpose === "PRIBADI"
                  ? "INTERNAL_DRIVER — Hanya untuk Perjalanan Dinas (OPERASIONAL)"
                  : "INTERNAL_DRIVER — Supir Kantor (Tersedia 24 Jam, Cek Absensi)"}
              </option>
              <option value="EXTERNAL_DRIVER">
                EXTERNAL_DRIVER — Pihak Ketiga / Keluarga / Supir Pribadi (Wajib KTP/SIM)
              </option>
            </Select>
          </div>
        </div>

        {tripPurpose === "PRIBADI" && (
          <div className="flex items-start gap-2 rounded-lg border border-status-due-soon/30 bg-status-due-soon-soft px-3.5 py-2.5 text-xs text-foreground">
            <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0 text-status-due-soon" />
            <span>
              Untuk perjalanan <strong>PRIBADI</strong>, supir dinas kantor tidak dapat dipilih. Jika Anda meminta bantuan supir secara pribadi (non-dinas), pilih mode{" "}
              <strong>EXTERNAL_DRIVER</strong> dan lengkapi data + Digital Waiver.
            </span>
          </div>
        )}

        {driverMode === "SELF" && (
          <p className="rounded-md border border-border bg-secondary/40 px-3 py-2 text-xs text-muted-foreground">
            Server akan memvalidasi ketersediaan dan masa berlaku SIM milik{" "}
            {isOnBehalf ? "pemohon yang dipilih" : "akun Anda"} (mengembalikan 422
            bila SIM kosong/kedaluwarsa).
          </p>
        )}

        {driverMode === "INTERNAL_DRIVER" && (
          <div className="space-y-2 rounded-lg border bg-muted/30 p-3.5">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <Label>
                Pilih Supir Internal Tersedia (Bebas Absensi &amp; Bentrok — Opsional)
              </Label>
              <div className="flex items-center gap-2">
                {internalDriverId && (
                  <button
                    type="button"
                    className="text-xs text-muted-foreground underline hover:text-foreground"
                    onClick={() => setInternalDriverId("")}
                  >
                    Kosongkan (biar GA menetapkan)
                  </button>
                )}
                {loadingDrivers && (
                  <span className="text-xs text-muted-foreground">
                    Memeriksa jadwal...
                  </span>
                )}
              </div>
            </div>
            {!directApprove && (
              <p className="text-xs text-muted-foreground">
                Jam shift &amp; libur akhir pekan diabaikan (tetap bisa ditugaskan lembur; hanya CUTI/SAKIT/IZIN/ALPA dan jadwal bentrok yang memblokir). Boleh dikosongkan pada pengajuan awal agar ditetapkan Admin GA saat tahap <strong>Dispatch GA</strong>.
              </p>
            )}
            {drivers.length === 0 ? (
              <p className="text-xs text-status-due-soon">
                Tidak ada supir internal yang bebas absensi (CUTI/SAKIT/IZIN/ALPA) dan bebas bentrok pada rentang waktu ini.
              </p>
            ) : (
              <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
                {drivers.map((drv) => (
                  <DriverAvailabilityPill
                    key={drv.driver_id}
                    driver={drv}
                    selected={internalDriverId === drv.driver_id}
                    onSelect={(d) => setInternalDriverId(d.driver_id)}
                  />
                ))}
              </div>
            )}
          </div>
        )}

        {driverMode === "EXTERNAL_DRIVER" && (
          <div className="space-y-4 rounded-lg border border-status-due-soon/30 bg-status-due-soon-soft/40 p-4">
            <div className="flex items-start gap-2 text-xs text-foreground">
              <ShieldAlert className="mt-0.5 h-4 w-4 shrink-0 text-status-due-soon" />
              <p>
                Sesuai kebijakan kepatuhan <strong>UU PDP</strong>, foto KTP &
                SIM supir eksternal disimpan terenkripsi dan akan dihapus
                otomatis setelah masa retensi selesai.
              </p>
            </div>
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <div className="space-y-1.5">
                <Label htmlFor="ext-name">Nama Lengkap Supir</Label>
                <Input
                  id="ext-name"
                  placeholder="Andi Wijaya"
                  value={extName}
                  onChange={(e) => setExtName(e.target.value)}
                  required
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="ext-relation">Hubungan</Label>
                <Input
                  id="ext-relation"
                  placeholder="Adik Kandung"
                  value={extRelation}
                  onChange={(e) => setExtRelation(e.target.value)}
                  required
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="ext-phone">Nomor HP</Label>
                <Input
                  id="ext-phone"
                  placeholder="081234567890"
                  value={extPhone}
                  onChange={(e) => setExtPhone(e.target.value)}
                  required
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="ext-sim-no">Nomor SIM</Label>
                <Input
                  id="ext-sim-no"
                  placeholder="SIM-A-99887766"
                  value={extLicenseNo}
                  onChange={(e) => setExtLicenseNo(e.target.value)}
                  required
                />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="ext-sim-exp">Masa Berlaku SIM</Label>
                <Input
                  id="ext-sim-exp"
                  type="date"
                  value={extLicenseExpiry}
                  onChange={(e) => setExtLicenseExpiry(e.target.value)}
                  required
                />
              </div>
              <div className="sm:col-span-2 grid grid-cols-1 gap-3 sm:grid-cols-2">
                {/* Upload Foto KTP */}
                <div className="space-y-1.5">
                  <Label htmlFor="ext-ktp-file">Foto KTP Supir *</Label>
                  <input
                    ref={ktpInputRef}
                    id="ext-ktp-file"
                    type="file"
                    accept="image/*"
                    capture="environment"
                    className="hidden"
                    onChange={(e) => {
                      const f = e.target.files?.[0] ?? null;
                      e.target.value = "";
                      void handleUploadExternalDoc("KTP", f);
                    }}
                  />
                  {ktpPreviewUrl ? (
                    <div className="overflow-hidden rounded-lg border border-status-available/40 bg-card">
                      <a
                        href={resolveMediaUrl(ktpPreviewUrl)}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="block"
                      >
                        <img
                          src={resolveMediaUrl(ktpPreviewUrl)}
                          alt="Pratinjau Foto KTP Supir Eksternal"
                          className="h-28 w-full object-cover"
                        />
                      </a>
                      <div className="flex items-center justify-between gap-2 border-t border-border px-2.5 py-1.5">
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2 py-0.5 text-[10px] font-semibold text-status-available">
                          <CheckCircle2 className="h-3 w-3" />
                          Terunggah
                        </span>
                        <div className="flex items-center gap-1">
                          <Button
                            type="button"
                            size="sm"
                            variant="outline"
                            className="h-7 px-2 text-[11px]"
                            disabled={uploadingKtp}
                            onClick={() => ktpInputRef.current?.click()}
                          >
                            Ganti
                          </Button>
                          <Button
                            type="button"
                            size="sm"
                            variant="ghost"
                            className="h-7 px-1.5 text-status-overdue hover:bg-status-overdue-soft"
                            aria-label="Hapus foto KTP"
                            onClick={() => {
                              setExtKtpUrl("");
                              setKtpPreviewUrl("");
                            }}
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </Button>
                        </div>
                      </div>
                    </div>
                  ) : (
                    <button
                      type="button"
                      disabled={uploadingKtp}
                      onClick={() => ktpInputRef.current?.click()}
                      className="flex h-28 w-full flex-col items-center justify-center gap-1.5 rounded-lg border border-dashed border-border bg-card px-3 text-center transition-colors hover:border-primary/60 hover:bg-accent/40 disabled:opacity-60"
                    >
                      {uploadingKtp ? (
                        <span className="text-xs font-medium text-primary">
                          Mengunggah ke storage...
                        </span>
                      ) : (
                        <>
                          <span className="flex items-center gap-1.5 text-xs font-semibold text-primary">
                            <Camera className="h-4 w-4" />
                            Pilih / Foto KTP
                          </span>
                          <span className="text-[11px] text-muted-foreground">
                            JPG/PNG/WebP · maks. 10 MB
                          </span>
                        </>
                      )}
                    </button>
                  )}
                </div>

                {/* Upload Foto SIM */}
                <div className="space-y-1.5">
                  <Label htmlFor="ext-sim-file">Foto SIM Supir *</Label>
                  <input
                    ref={simInputRef}
                    id="ext-sim-file"
                    type="file"
                    accept="image/*"
                    capture="environment"
                    className="hidden"
                    onChange={(e) => {
                      const f = e.target.files?.[0] ?? null;
                      e.target.value = "";
                      void handleUploadExternalDoc("SIM", f);
                    }}
                  />
                  {simPreviewUrl ? (
                    <div className="overflow-hidden rounded-lg border border-status-available/40 bg-card">
                      <a
                        href={resolveMediaUrl(simPreviewUrl)}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="block"
                      >
                        <img
                          src={resolveMediaUrl(simPreviewUrl)}
                          alt="Pratinjau Foto SIM Supir Eksternal"
                          className="h-28 w-full object-cover"
                        />
                      </a>
                      <div className="flex items-center justify-between gap-2 border-t border-border px-2.5 py-1.5">
                        <span className="inline-flex items-center gap-1 rounded-full bg-status-available-soft px-2 py-0.5 text-[10px] font-semibold text-status-available">
                          <CheckCircle2 className="h-3 w-3" />
                          Terunggah
                        </span>
                        <div className="flex items-center gap-1">
                          <Button
                            type="button"
                            size="sm"
                            variant="outline"
                            className="h-7 px-2 text-[11px]"
                            disabled={uploadingSim}
                            onClick={() => simInputRef.current?.click()}
                          >
                            Ganti
                          </Button>
                          <Button
                            type="button"
                            size="sm"
                            variant="ghost"
                            className="h-7 px-1.5 text-status-overdue hover:bg-status-overdue-soft"
                            aria-label="Hapus foto SIM"
                            onClick={() => {
                              setExtSimUrl("");
                              setSimPreviewUrl("");
                            }}
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </Button>
                        </div>
                      </div>
                    </div>
                  ) : (
                    <button
                      type="button"
                      disabled={uploadingSim}
                      onClick={() => simInputRef.current?.click()}
                      className="flex h-28 w-full flex-col items-center justify-center gap-1.5 rounded-lg border border-dashed border-border bg-card px-3 text-center transition-colors hover:border-primary/60 hover:bg-accent/40 disabled:opacity-60"
                    >
                      {uploadingSim ? (
                        <span className="text-xs font-medium text-primary">
                          Mengunggah ke storage...
                        </span>
                      ) : (
                        <>
                          <span className="flex items-center gap-1.5 text-xs font-semibold text-primary">
                            <Upload className="h-4 w-4" />
                            Pilih / Foto SIM
                          </span>
                          <span className="text-[11px] text-muted-foreground">
                            JPG/PNG/WebP · maks. 10 MB
                          </span>
                        </>
                      )}
                    </button>
                  )}
                </div>
              </div>
              {uploadDocError && (
                <div className="sm:col-span-2 flex items-start gap-2 rounded-lg border border-status-overdue/30 bg-status-overdue-soft px-3 py-2 text-xs text-status-overdue">
                  <AlertCircle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                  <span>{uploadDocError}</span>
                </div>
              )}
            </div>
            <label className="flex items-start gap-2.5 text-xs text-foreground cursor-pointer">
              <input
                type="checkbox"
                className="mt-0.5 h-4 w-4 rounded border-input accent-primary"
                checked={extWaiver}
                onChange={(e) => setExtWaiver(e.target.checked)}
              />
              <span>
                Saya menyetujui <strong>Digital Waiver</strong> dan bertanggung
                jawab penuh atas penggunaan kendaraan oleh supir eksternal
                tersebut.
              </span>
            </label>
          </div>
        )}

        <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
          <div className="space-y-2 sm:col-span-2">
            <Label htmlFor="bkg-dest">Destinasi / Lokasi Tujuan</Label>
            <Input
              id="bkg-dest"
              placeholder="Contoh: Kantor Cabang Bandung"
              value={destination}
              onChange={(e) => setDestination(e.target.value)}
              required
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="bkg-pax">Jumlah Penumpang</Label>
            <Input
              id="bkg-pax"
              type="number"
              min={1}
              max={20}
              value={passengerCount}
              onChange={(e) => setPassengerCount(Number(e.target.value))}
              required
            />
          </div>
        </div>

        <div className="space-y-2">
          <Label htmlFor="bkg-notes">Catatan Tambahan (Opsional)</Label>
          <Textarea
            id="bkg-notes"
            placeholder="Keperluan meeting, nomor PO, atau instruksi khusus..."
            value={notes}
            onChange={(e) => setNotes(e.target.value)}
          />
        </div>

        <DynamicFieldRenderer
          entityType="BOOKING"
          values={cfValues}
          onChange={setCfValues}
          onDefsLoaded={setCfDefs}
          errors={cfErrors}
        />
      </form>
    </DrawerModal>
  );
}
