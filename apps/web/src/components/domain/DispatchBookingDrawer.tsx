"use client";

import * as React from "react";
import { AlertCircle, AlertTriangle, CarFront } from "lucide-react";
import {
  ApiClientError,
  dispatchBooking,
  getAvailableDrivers,
} from "@/lib/api";
import type {
  AvailableDriver,
  Booking,
  DriverMode,
  Vehicle,
} from "@/lib/types";
import { formatDateTimeID, formatTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { DriverAvailabilityPill } from "./DriverAvailabilityPill";

interface DispatchBookingDrawerProps {
  open: boolean;
  booking: Booking | null;
  vehicles: Vehicle[];
  onClose: () => void;
  onSuccess?: () => void;
}

export function DispatchBookingDrawer({
  open,
  booking,
  vehicles,
  onClose,
  onSuccess,
}: DispatchBookingDrawerProps) {
  const [vehicleId, setVehicleId] = React.useState("");
  const [driverMode, setDriverMode] = React.useState<DriverMode>("SELF");
  const [internalDriverId, setInternalDriverId] = React.useState("");
  const [drivers, setDrivers] = React.useState<AvailableDriver[]>([]);
  const [loadingDrivers, setLoadingDrivers] = React.useState(false);
  const [reason, setReason] = React.useState("");
  const [finalizeApprove, setFinalizeApprove] = React.useState(false);
  const [overrideReason, setOverrideReason] = React.useState("");
  const [submitting, setSubmitting] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  React.useEffect(() => {
    if (!open || !booking) return;
    setVehicleId(booking.vehicle_id);
    setDriverMode(booking.driver_mode);
    setInternalDriverId(booking.internal_driver_id || "");
    setReason("");
    setFinalizeApprove(false);
    setOverrideReason("");
    setErrorMsg(null);
  }, [open, booking]);

  React.useEffect(() => {
    if (!open || !booking || driverMode !== "INTERNAL_DRIVER") {
      setDrivers([]);
      return;
    }
    setLoadingDrivers(true);
    getAvailableDrivers(booking.start_time, booking.end_time)
      .then((list) => {
        setDrivers(list);
      })
      .catch(() => setDrivers([]))
      .finally(() => setLoadingDrivers(false));
  }, [open, booking, driverMode]);

  if (!booking) return null;

  const vehicleChanged = vehicleId !== booking.vehicle_id;
  const isPending = booking.status === "PENDING_APPROVAL";
  const requiresOverride =
    finalizeApprove &&
    isPending &&
    Boolean(booking.pending_step) &&
    booking.pending_step?.stage_type !== "GA_DISPATCH";

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);

    if (vehicleChanged && !reason.trim()) {
      setErrorMsg("Alasan wajib diisi saat mengganti kendaraan pada tahap dispatch.");
      return;
    }
    if (
      driverMode === "INTERNAL_DRIVER" &&
      (finalizeApprove || booking.status === "APPROVED") &&
      !internalDriverId
    ) {
      setErrorMsg(
        "Pilih supir internal yang tersedia sebelum memfinalisasi booking berstatus APPROVED."
      );
      return;
    }
    if (requiresOverride && !overrideReason.trim()) {
      setErrorMsg(
        "Alasan override wajib diisi jika melewati tahap approval atasan atau konfirmasi pemohon."
      );
      return;
    }

    setSubmitting(true);
    try {
      await dispatchBooking(booking.id, {
        vehicle_id: vehicleId,
        driver_mode: driverMode,
        internal_driver_id:
          driverMode === "INTERNAL_DRIVER" ? internalDriverId || null : null,
        finalize_approve: isPending ? finalizeApprove : false,
        reason: reason.trim() || undefined,
        override_reason: requiresOverride ? overrideReason.trim() : undefined,
      });
      onSuccess?.();
      onClose();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal memperbarui penjadwalan unit & supir."
      );
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <DrawerModal
      open={open}
      onClose={onClose}
      title={`Atur Unit & Supir — ${booking.booking_code}`}
      description="Penjadwalan (Dispatch) oleh Admin GA dengan validasi anti-bentrok 3 arah."
      size="md"
      footer={
        <>
          <Button variant="outline" onClick={onClose} disabled={submitting}>
            Batal
          </Button>
          <Button
            type="submit"
            form="dispatch-booking-form"
            variant="accent"
            disabled={submitting}
          >
            {submitting
              ? "Menyimpan..."
              : finalizeApprove && isPending
              ? "Simpan & Finalisasi (QR)"
              : "Simpan Penjadwalan"}
          </Button>
        </>
      }
    >
      <form id="dispatch-booking-form" onSubmit={handleSubmit} className="space-y-4">
        <div className="rounded-md border border-border bg-secondary/40 p-3 text-xs space-y-1">
          <div className="flex items-center justify-between gap-2">
            <span className="font-semibold text-foreground flex items-center gap-1.5">
              <CarFront className="h-3.5 w-3.5 text-muted-foreground" />
              {booking.destination}
            </span>
            <StatusBadge status={booking.status} />
          </div>
          <p className="font-mono text-muted-foreground tabular-nums">
            {formatDateTimeID(booking.start_time)} – {formatTimeID(booking.end_time)}
          </p>
          {booking.pending_step && (
            <p className="text-foreground">
              Tahap aktif: <strong>{booking.pending_step.step_label || booking.pending_step.stage_type}</strong>
            </p>
          )}
        </div>

        {errorMsg && (
          <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{errorMsg}</span>
          </div>
        )}

        <div className="space-y-1.5">
          <Label htmlFor="dsp-vehicle">Kendaraan</Label>
          <Select
            id="dsp-vehicle"
            value={vehicleId}
            onChange={(e) => setVehicleId(e.target.value)}
            required
          >
            {vehicles.map((v) => (
              <option key={v.id} value={v.id}>
                {v.plate_number} — {v.brand} {v.model} ({v.status})
              </option>
            ))}
          </Select>
        </div>

        <div className="space-y-1.5">
          <Label htmlFor="dsp-driver-mode">Mode Pengemudi</Label>
          <Select
            id="dsp-driver-mode"
            value={driverMode}
            onChange={(e) => setDriverMode(e.target.value as DriverMode)}
          >
            <option value="SELF">SELF — Lepas Kunci</option>
            <option
              value="INTERNAL_DRIVER"
              disabled={booking.trip_purpose === "PRIBADI"}
            >
              {booking.trip_purpose === "PRIBADI"
                ? "INTERNAL_DRIVER — Tidak Diizinkan untuk Perjalanan PRIBADI"
                : "INTERNAL_DRIVER — Supir Kantor (Bebas Absensi 24 Jam)"}
            </option>
            <option value="VENDOR_DRIVER">VENDOR_DRIVER — Supir Vendor</option>
            {booking.driver_mode === "EXTERNAL_DRIVER" && (
              <option value="EXTERNAL_DRIVER">EXTERNAL_DRIVER — Pihak Ketiga</option>
            )}
          </Select>
          {booking.trip_purpose === "PRIBADI" && (
            <p className="text-[11px] text-status-due-soon">
              Perjalanan PRIBADI tidak dapat menggunakan supir dinas kantor (INTERNAL_DRIVER).
            </p>
          )}
        </div>

        {driverMode === "INTERNAL_DRIVER" && (
          <div className="space-y-2 rounded-md border border-border bg-secondary/30 p-3">
            <div className="flex items-center justify-between">
              <Label>Pilih Supir Internal (Bebas Absensi &amp; Bentrok 24 Jam)</Label>
              {loadingDrivers && (
                <span className="text-[11px] text-muted-foreground">
                  Memeriksa jadwal...
                </span>
              )}
            </div>
            {drivers.length === 0 ? (
              <p className="text-xs text-status-due-soon">
                Tidak ada supir internal yang bebas absensi (CUTI/SAKIT/IZIN/ALPA) dan bebas bentrok pada jadwal ini.
                {booking.internal_driver_id
                  ? " (Supir yang sudah ditugaskan saat ini tetap dipertahankan jika tidak diubah.)"
                  : ""}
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

        <div className="space-y-1.5">
          <Label htmlFor="dsp-reason">
            Alasan Penjadwalan / Perubahan Unit{" "}
            {vehicleChanged && <span className="text-status-overdue">(Wajib)</span>}
          </Label>
          <Textarea
            id="dsp-reason"
            placeholder={
              vehicleChanged
                ? "Contoh: Unit awal masuk bengkel, diganti unit cadangan..."
                : "Catatan penjadwalan unit & supir (opsional)..."
            }
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            required={vehicleChanged}
          />
        </div>

        {isPending && (
          <div className="space-y-3 rounded-md border border-border bg-secondary/30 p-3">
            <label className="flex items-start gap-2.5 text-xs text-foreground cursor-pointer">
              <input
                type="checkbox"
                className="mt-0.5 h-4 w-4 rounded border-input accent-primary"
                checked={finalizeApprove}
                onChange={(e) => setFinalizeApprove(e.target.checked)}
              />
              <span>
                <strong>Sekaligus Finalisasi & Setujui</strong> (ubah status menjadi{" "}
                <span className="font-mono">APPROVED</span> dan terbitkan Gate Pass QR).
              </span>
            </label>

            {requiresOverride && (
              <div className="space-y-2 rounded-md border border-status-due-soon/40 bg-status-due-soon-soft p-3">
                <div className="flex items-start gap-2 text-xs text-foreground">
                  <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-status-due-soon" />
                  <span>
                    Tahap aktif saat ini adalah{" "}
                    <strong>{booking.pending_step?.step_label}</strong>. Memfinalisasi
                    langsung membutuhkan <strong>Alasan Override GA</strong> dan akan
                    tercatat ke audit log.
                  </span>
                </div>
                <div className="space-y-1">
                  <Label htmlFor="dsp-override">Alasan Override (Wajib)</Label>
                  <Textarea
                    id="dsp-override"
                    placeholder="Contoh: Sudah dikonfirmasi lisan/WA oleh atasan atau Direktur..."
                    value={overrideReason}
                    onChange={(e) => setOverrideReason(e.target.value)}
                    required
                  />
                </div>
              </div>
            )}
          </div>
        )}
      </form>
    </DrawerModal>
  );
}
