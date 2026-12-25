"use client";

import * as React from "react";
import { CheckCircle2, Save, SlidersHorizontal } from "lucide-react";
import { useRole } from "./RoleContext";
import {
  extractPersonaRole,
  fetchSopPolicies,
  updateSopPolicies,
  type SOPPolicy,
} from "@/lib/sopBookingApi";

export function SopPolicySettingsCard() {
  const { persona, tenantId } = useRole();
  const role = extractPersonaRole(persona);
  const canEdit = role === "ADMIN_GA" || role === "SUPER_ADMIN";

  const [policy, setPolicy] = React.useState<SOPPolicy | null>(null);
  const [busy, setBusy] = React.useState(false);
  const [savedMsg, setSavedMsg] = React.useState<string | null>(null);
  const [errMsg, setErrMsg] = React.useState<string | null>(null);

  const auth = React.useMemo(
    () => ({ tenantId, persona }),
    [tenantId, persona]
  );

  React.useEffect(() => {
    fetchSopPolicies(auth)
      .then(setPolicy)
      .catch((e) => setErrMsg(e instanceof Error ? e.message : "Gagal memuat kebijakan SOP."));
  }, [auth]);

  if (!policy) return null;

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setSavedMsg(null);
    setErrMsg(null);
    try {
      const updated = await updateSopPolicies(auth, policy);
      setPolicy(updated);
      setSavedMsg("Kebijakan SOP v2.7 berhasil disimpan & tercatat di Audit Log.");
    } catch (err) {
      setErrMsg(err instanceof Error ? err.message : "Gagal menyimpan kebijakan SOP.");
    } finally {
      setBusy(false);
    }
  };

  return (
    <form
      onSubmit={handleSave}
      className="rounded-2xl border border-primary/25 bg-card p-5 shadow-xs space-y-4"
    >
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2">
          <SlidersHorizontal className="h-4 w-4 text-primary" />
          <div>
            <h2 className="text-sm font-bold text-foreground">
              Kebijakan Operasional SOP v2.7 (Approval, GPS Supir, Kunci & Portal /book)
            </h2>
            <p className="text-xs text-muted-foreground">
              Atur batas Jalur Cepat GA, pelacakan GPS lepas kunci (sebelum hardware tracker terpasang), dan kontrol kunci Pos Security.
            </p>
          </div>
        </div>
        {canEdit && (
          <button
            type="submit"
            disabled={busy}
            className="inline-flex items-center gap-1.5 rounded-lg bg-primary px-3.5 py-2 text-xs font-bold text-primary-foreground disabled:opacity-50"
          >
            <Save className="h-3.5 w-3.5" />
            {busy ? "Menyimpan..." : "Simpan Kebijakan SOP"}
          </button>
        )}
      </div>

      {savedMsg && (
        <div className="flex items-center gap-2 rounded-lg border border-emerald-200 bg-emerald-50 p-2.5 text-xs font-semibold text-emerald-800">
          <CheckCircle2 className="h-4 w-4" />
          {savedMsg}
        </div>
      )}
      {errMsg && (
        <div className="rounded-lg border border-rose-200 bg-rose-50 p-2.5 text-xs font-semibold text-rose-700">
          {errMsg}
        </div>
      )}

      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4 text-xs">
        <div>
          <label className="mb-1 block font-semibold text-muted-foreground">
            Maks. Jam Jalur Cepat GA (≤ 1 Hari)
          </label>
          <input
            type="number"
            min={1}
            max={24}
            disabled={!canEdit}
            value={policy.fast_track_max_hours}
            onChange={(e) =>
              setPolicy({ ...policy, fast_track_max_hours: Number(e.target.value) })
            }
            className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm tabular-nums"
          />
        </div>

        <div>
          <label className="mb-1 block font-semibold text-muted-foreground">
            Watchdog GPS Mati (Menit)
          </label>
          <input
            type="number"
            min={3}
            max={60}
            disabled={!canEdit}
            value={policy.gps_silence_alert_minutes}
            onChange={(e) =>
              setPolicy({ ...policy, gps_silence_alert_minutes: Number(e.target.value) })
            }
            className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm tabular-nums"
          />
        </div>

        <div>
          <label className="mb-1 block font-semibold text-muted-foreground">
            Lokasi Lemari Kunci & STNK
          </label>
          <select
            disabled={!canEdit}
            value={policy.key_custody_location}
            onChange={(e) =>
              setPolicy({
                ...policy,
                key_custody_location: e.target.value as SOPPolicy["key_custody_location"],
              })
            }
            className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm"
          >
            <option value="SECURITY_POST">Pos Security (1 Titik Gerbang)</option>
            <option value="GA_DESK">Meja Admin GA</option>
            <option value="SMART_CABINET">Smart Key Cabinet</option>
          </select>
        </div>

        <div>
          <label className="mb-1 block font-semibold text-muted-foreground">
            Batas Serah Kunci Masuk (Menit)
          </label>
          <input
            type="number"
            min={5}
            max={180}
            disabled={!canEdit}
            value={policy.key_return_timeout_minutes}
            onChange={(e) =>
              setPolicy({ ...policy, key_return_timeout_minutes: Number(e.target.value) })
            }
            className="w-full rounded-lg border border-border bg-background px-3 py-2 text-sm tabular-nums"
          />
        </div>
      </div>

      <div className="grid gap-2.5 sm:grid-cols-2 text-xs">
        <label className="flex items-center gap-2 rounded-xl border border-border bg-muted/20 p-3 font-medium">
          <input
            type="checkbox"
            disabled={!canEdit}
            checked={policy.gps_tracking_required_internal_driver}
            onChange={(e) =>
              setPolicy({
                ...policy,
                gps_tracking_required_internal_driver: e.target.checked,
              })
            }
          />
          <span>Wajibkan GPS Tracking + Watchdog 10m pada HP Supir Kantor (INTERNAL_DRIVER)</span>
        </label>

        <label className="flex items-center gap-2 rounded-xl border border-border bg-muted/20 p-3 font-medium">
          <input
            type="checkbox"
            disabled={!canEdit}
            checked={policy.gps_tracking_required_self_drive}
            onChange={(e) =>
              setPolicy({
                ...policy,
                gps_tracking_required_self_drive: e.target.checked,
              })
            }
          />
          <span>Aktifkan GPS Tracking untuk Lepas Kunci (SELF) — matikan jika belum ada GPS tracker</span>
        </label>

        <label className="flex items-center gap-2 rounded-xl border border-border bg-muted/20 p-3 font-medium">
          <input
            type="checkbox"
            disabled={!canEdit}
            checked={policy.require_pre_checkout_inspection}
            onChange={(e) =>
              setPolicy({
                ...policy,
                require_pre_checkout_inspection: e.target.checked,
              })
            }
          />
          <span>Wajibkan Cek Kondisi Awal & Foto sebelum QR Gate Pass aktif di Pos Security</span>
        </label>

        <label className="flex items-center gap-2 rounded-xl border border-border bg-muted/20 p-3 font-medium">
          <input
            type="checkbox"
            disabled={!canEdit}
            checked={policy.public_booking_enabled}
            onChange={(e) =>
              setPolicy({
                ...policy,
                public_booking_enabled: e.target.checked,
              })
            }
          />
          <span>Aktifkan Landing Page / Link Booking Web (/book) untuk karyawan umum</span>
        </label>
      </div>
    </form>
  );
}
