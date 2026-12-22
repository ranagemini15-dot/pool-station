"use client";

import * as React from "react";
import {
  AlertCircle,
  ArrowLeftRight,
  Check,
  RefreshCw,
  ShieldCheck,
  XCircle,
} from "lucide-react";
import {
  ApiClientError,
  approveBooking,
  getBookings,
  getVehicles,
} from "@/lib/api";
import type { Booking, Vehicle } from "@/lib/types";
import { formatDateTimeID, formatTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { Label } from "@/components/ui/label";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { SwapVehicleModal } from "@/components/domain/SwapVehicleModal";

function ApprovalsContent() {
  const { can, activeDelegations, persona } = useRole();
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [comment, setComment] = React.useState("");
  const [acting, setActing] = React.useState(false);
  const [confirmTarget, setConfirmTarget] = React.useState<{
    booking: Booking;
    decision: "APPROVED" | "REJECTED";
  } | null>(null);
  const [swapBooking, setSwapBooking] = React.useState<Booking | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [bkgRes, vehRes] = await Promise.all([
        getBookings({ status: "PENDING_APPROVAL", limit: 100 }),
        getVehicles({ limit: 100 }),
      ]);
      setBookings(bkgRes.items);
      setVehicles(vehRes.items);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat antrean approval.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const vehMap = React.useMemo(() => new Map(vehicles.map((v) => [v.id, v])), [vehicles]);
  const myDelegations = activeDelegations.filter((d) => d.delegate_user_id === persona.id);

  const handleDecision = async () => {
    if (!confirmTarget) return;
    setActing(true);
    setErrorMsg(null);
    try {
      await approveBooking(
        confirmTarget.booking.id,
        confirmTarget.decision,
        comment.trim()
      );
      setConfirmTarget(null);
      setComment("");
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal memproses keputusan approval."
      );
    } finally {
      setActing(false);
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Antrean Approval & Delegasi SLA
          </h1>
          <p className="text-sm text-muted-foreground">
            Persetujuan peminjaman PENDING_APPROVAL dan swap unit (wajib alasan).
          </p>
        </div>
        <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
          <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          Muat Ulang
        </Button>
      </div>

      {myDelegations.length > 0 && (
        <div className="flex items-center gap-2 rounded-md border border-status-booked/30 bg-status-booked-soft px-3.5 py-2.5 text-xs text-foreground">
          <ShieldCheck className="h-4 w-4 text-status-booked shrink-0" />
          <span>
            Anda sedang memegang <strong>{myDelegations.length} delegasi Plt/Acting aktif</strong>.
          </span>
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
          {[1, 2, 3].map((i) => (
            <div key={i} className="h-24 animate-pulse rounded-lg bg-secondary" />
          ))}
        </div>
      ) : bookings.length === 0 ? (
        <Card className="p-8 text-center text-sm text-muted-foreground">
          Tidak ada pengajuan booking yang menunggu persetujuan.
        </Card>
      ) : (
        <div className="space-y-3">
          {bookings.map((b) => {
            const v = vehMap.get(b.vehicle_id);
            return (
              <Card key={b.id} className="flex flex-wrap items-center justify-between gap-4 p-4">
                <div className="min-w-0 space-y-1">
                  <div className="flex items-center gap-2">
                    <span className="font-mono text-xs font-bold text-foreground tabular-nums">
                      {b.booking_code}
                    </span>
                    <StatusBadge status={b.status} />
                    <span className="text-xs text-muted-foreground">
                      {b.trip_purpose} · {b.driver_mode}
                    </span>
                  </div>
                  <p className="text-sm font-semibold text-foreground">{b.destination}</p>
                  <p className="text-xs text-muted-foreground tabular-nums">
                    Unit: <strong>{v?.plate_number ?? "-"}</strong> ({v?.model ?? ""}) ·{" "}
                    {formatDateTimeID(b.start_time)} – {formatTimeID(b.end_time)}
                  </p>
                </div>

                <div className="flex flex-wrap items-center gap-2">
                  {can("action:swap_vehicle") && (
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() => setSwapBooking(b)}
                    >
                      <ArrowLeftRight className="h-3.5 w-3.5" />
                      Swap Unit
                    </Button>
                  )}
                  {can("action:approve_booking") && (
                    <>
                      <Button
                        variant="destructive"
                        size="sm"
                        onClick={() => {
                          setComment("");
                          setConfirmTarget({ booking: b, decision: "REJECTED" });
                        }}
                      >
                        <XCircle className="h-3.5 w-3.5" />
                        Tolak
                      </Button>
                      <Button
                        variant="accent"
                        size="sm"
                        onClick={() => {
                          setComment("");
                          setConfirmTarget({ booking: b, decision: "APPROVED" });
                        }}
                      >
                        <Check className="h-3.5 w-3.5" />
                        Setujui
                      </Button>
                    </>
                  )}
                </div>
              </Card>
            );
          })}
        </div>
      )}

      <ConfirmDialog
        open={Boolean(confirmTarget)}
        onClose={() => setConfirmTarget(null)}
        onConfirm={handleDecision}
        loading={acting}
        title={
          confirmTarget?.decision === "APPROVED"
            ? "Setujui Booking"
            : "Tolak Booking"
        }
        description={`Proses keputusan ${confirmTarget?.decision} untuk ${confirmTarget?.booking.booking_code}?`}
        confirmLabel={confirmTarget?.decision === "APPROVED" ? "Setujui" : "Tolak"}
        destructive={confirmTarget?.decision === "REJECTED"}
      >
        <div className="space-y-1.5">
          <Label htmlFor="apr-comment">Catatan / Alasan</Label>
          <Textarea
            id="apr-comment"
            placeholder="Tambahkan catatan approval (opsional)..."
            value={comment}
            onChange={(e) => setComment(e.target.value)}
          />
        </div>
      </ConfirmDialog>

      <SwapVehicleModal
        open={Boolean(swapBooking)}
        booking={swapBooking}
        vehicles={vehicles}
        onClose={() => setSwapBooking(null)}
        onSuccess={loadData}
      />
    </div>
  );
}

export default function ApprovalsPage() {
  return (
    <RouteGuard permission="view:approvals">
      <ApprovalsContent />
    </RouteGuard>
  );
}
