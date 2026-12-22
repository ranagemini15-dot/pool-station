"use client";

import * as React from "react";
import { AlertCircle, ArrowLeftRight } from "lucide-react";
import { ApiClientError, reassignVehicle } from "@/lib/api";
import type { Booking, Vehicle } from "@/lib/types";
import { Button } from "@/components/ui/button";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";

interface SwapVehicleModalProps {
  open: boolean;
  onClose: () => void;
  booking: Booking | null;
  vehicles: Vehicle[];
  onSuccess: () => void;
}

export function SwapVehicleModal({
  open,
  onClose,
  booking,
  vehicles,
  onSuccess,
}: SwapVehicleModalProps) {
  const [newVehicleId, setNewVehicleId] = React.useState("");
  const [reason, setReason] = React.useState("");
  const [submitting, setSubmitting] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const candidates = React.useMemo(
    () =>
      vehicles.filter(
        (v) =>
          v.id !== booking?.vehicle_id &&
          v.is_active &&
          v.status !== "MAINTENANCE" &&
          v.status !== "OUT_OF_SERVICE"
      ),
    [vehicles, booking]
  );

  React.useEffect(() => {
    if (!open) return;
    setErrorMsg(null);
    setReason("");
    setNewVehicleId(candidates[0]?.id ?? "");
  }, [open, candidates]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!booking) return;
    if (!newVehicleId) {
      setErrorMsg("Pilih unit pengganti terlebih dahulu.");
      return;
    }
    if (!reason.trim()) {
      setErrorMsg("Alasan swap unit wajib diisi.");
      return;
    }

    setSubmitting(true);
    setErrorMsg(null);
    try {
      await reassignVehicle(booking.id, newVehicleId, reason.trim());
      onSuccess();
      onClose();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal memindahkan unit kendaraan."
      );
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <DrawerModal
      open={open}
      onClose={onClose}
      title="Swap / Relokasi Unit Kendaraan"
      description={
        booking
          ? `Memindahkan jadwal ${booking.booking_code} tanpa membatalkan tiket peminjam.`
          : ""
      }
      size="md"
      footer={
        <>
          <Button variant="outline" onClick={onClose} disabled={submitting}>
            Batal
          </Button>
          <Button
            type="submit"
            form="swap-vehicle-form"
            disabled={submitting || candidates.length === 0}
          >
            <ArrowLeftRight className="h-4 w-4" />
            {submitting ? "Memindahkan..." : "Konfirmasi Swap Unit"}
          </Button>
        </>
      }
    >
      <form id="swap-vehicle-form" onSubmit={handleSubmit} className="space-y-4">
        {errorMsg && (
          <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue">
            <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>{errorMsg}</span>
          </div>
        )}

        <div className="space-y-1.5">
          <Label htmlFor="swap-new-vehicle">Unit Pengganti</Label>
          <Select
            id="swap-new-vehicle"
            value={newVehicleId}
            onChange={(e) => setNewVehicleId(e.target.value)}
            required
          >
            <option value="">-- Pilih unit pengganti --</option>
            {candidates.map((v) => (
              <option key={v.id} value={v.id}>
                {v.plate_number} — {v.brand} {v.model} ({v.ownership_type} ·{" "}
                {v.status})
              </option>
            ))}
          </Select>
          {candidates.length === 0 && (
            <p className="text-xs text-status-due-soon">
              Tidak ada unit lain yang aktif/tersedia untuk relokasi.
            </p>
          )}
        </div>

        <div className="space-y-1.5">
          <Label htmlFor="swap-reason">Alasan Swap Unit (Wajib)</Label>
          <Textarea
            id="swap-reason"
            placeholder="Mis. Unit awal masuk servis mendadak, dialihkan ke unit pengganti."
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            required
          />
          <p className="text-[11px] text-muted-foreground">
            Perubahan akan disimpan ke{" "}
            <span className="font-mono">bkg_booking_vehicle_history</span> dan{" "}
            <span className="font-mono">aud_audit_logs</span>.
          </p>
        </div>
      </form>
    </DrawerModal>
  );
}
