"use client";

import * as React from "react";
import Link from "next/link";
import {
  AlertTriangle,
  CheckCircle2,
  Copy,
  MapPin,
  RefreshCw,
  ShieldAlert,
  ShieldCheck,
} from "lucide-react";
import { getDriverScores, type DriverSafetyScore } from "@/lib/fleetio-api";
import { useRole } from "./RoleContext";
import {
  extractPersonaRole,
  fetchBookingsByStatusRaw,
  fetchBookingSopWorkflow,
  fetchUserCompliance,
  reviewComplianceLog,
  type ComplianceLogItem,
  type SOPWorkflowItem,
  type UserComplianceSummary,
} from "@/lib/sopBookingApi";

interface EnrichedApprovalItem {
  bookingId: string;
  requesterId: string;
  workflow: SOPWorkflowItem;
  compliance: UserComplianceSummary | null;
  safetyScore: DriverSafetyScore | null;
}

export function ApprovalSopRiskPanel() {
  const { persona, tenantId } = useRole();
  const role = extractPersonaRole(persona);
  const canSee =
    role === "APPROVER" || role === "ADMIN_GA" || role === "SUPER_ADMIN";
  const canReviewAudit = role === "ADMIN_GA" || role === "SUPER_ADMIN";

  const [items, setItems] = React.useState<EnrichedApprovalItem[]>([]);
  const [fleetScores, setFleetScores] = React.useState<DriverSafetyScore[]>([]);
  const [loading, setLoading] = React.useState(false);
  const [copied, setCopied] = React.useState(false);

  // Modal Review Insiden GPS
  const [reviewTarget, setReviewTarget] = React.useState<{
    requesterName: string;
    compliance: UserComplianceSummary;
  } | null>(null);
  const [reviewNotes, setReviewNotes] = React.useState("");
  const [reviewBusyId, setReviewBusyId] = React.useState<string | null>(null);

  const auth = React.useMemo(
    () => ({ tenantId, persona }),
    [tenantId, persona]
  );

  const loadData = React.useCallback(async () => {
    if (!canSee) return;
    setLoading(true);
    try {
      const [pending, scores] = await Promise.all([
        fetchBookingsByStatusRaw(auth, "PENDING_APPROVAL", 25),
        getDriverScores().catch(() => [] as DriverSafetyScore[]),
      ]);
      setFleetScores(scores);

      const scoreByUserId = new Map<string, DriverSafetyScore>();
      const scoreByName = new Map<string, DriverSafetyScore>();
      for (const sc of scores) {
        if (sc.user_id) scoreByUserId.set(sc.user_id, sc);
        if (sc.full_name) scoreByName.set(sc.full_name.trim().toLowerCase(), sc);
      }

      const uniqueUsers = Array.from(
        new Set(pending.map((b) => b.requester_id).filter(Boolean))
      );
      const compMap = new Map<string, UserComplianceSummary>();
      await Promise.all(
        uniqueUsers.map(async (uid) => {
          const c = await fetchUserCompliance(auth, uid).catch(() => null);
          if (c) compMap.set(uid, c);
        })
      );

      const enriched: EnrichedApprovalItem[] = [];
      await Promise.all(
        pending.map(async (b) => {
          const wf = await fetchBookingSopWorkflow(auth, b.id).catch(() => null);
          if (wf) {
            const matchedScore =
              scoreByUserId.get(b.requester_id) ??
              scoreByName.get((wf.requester_name || "").trim().toLowerCase()) ??
              null;
            enriched.push({
              bookingId: b.id,
              requesterId: b.requester_id,
              workflow: wf,
              compliance: compMap.get(b.requester_id) ?? null,
              safetyScore: matchedScore,
            });
          }
        })
      );

      enriched.sort((a, b) => {
        const aRisk = a.compliance?.total_gps_violations ?? 0;
        const bRisk = b.compliance?.total_gps_violations ?? 0;
        return bRisk - aRisk;
      });
      setItems(enriched);
    } finally {
      setLoading(false);
    }
  }, [canSee, auth]);

  React.useEffect(() => {
    loadData();
    const onRefresh = () => loadData();
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () => window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [loadData]);

  if (!canSee) return null;

  const handleCopyBookingLink = async () => {
    if (typeof window === "undefined") return;
    try {
      await navigator.clipboard.writeText(`${window.location.origin}/book`);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      // ignore
    }
  };

  const handleDecideIncident = async (
    log: ComplianceLogItem,
    decision: "VALID_VIOLATION" | "EXCUSED"
  ) => {
    setReviewBusyId(log.id);
    try {
      await reviewComplianceLog(auth, log.id, {
        audit_status: decision,
        review_notes:
          reviewNotes.trim() ||
          (decision === "EXCUSED"
            ? "Diterima oleh Admin GA setelah klarifikasi."
            : "Ditetapkan sebagai pelanggaran kepatuhan GPS."),
      });
      setReviewNotes("");
      await loadData();
      if (reviewTarget) {
        const refreshed = await fetchUserCompliance(
          auth,
          reviewTarget.compliance.user_id
        ).catch(() => null);
        if (refreshed) {
          setReviewTarget({ ...reviewTarget, compliance: refreshed });
        }
      }
    } finally {
      setReviewBusyId(null);
    }
  };

  const fastTrackCount = items.filter(
    (i) => i.workflow.approval_track === "FAST_TRACK_GA"
  ).length;
  const twoStepCount = items.filter(
    (i) => i.workflow.approval_track === "TWO_STEP_SUPERVISOR_GA"
  ).length;
  const flaggedCount = items.filter(
    (i) => (i.compliance?.total_gps_violations ?? 0) > 0
  ).length;
  const avgScore90d =
    fleetScores.length > 0
      ? Math.round(
          fleetScores.reduce((acc, s) => acc + s.score, 0) / fleetScores.length
        )
      : null;
  const coachingCount = fleetScores.filter(
    (s) => s.tier === "NEEDS_COACHING"
  ).length;

  const scoreTierLabel = (tier: DriverSafetyScore["tier"]) => {
    if (tier === "EXCELLENT") return "Sangat Baik";
    if (tier === "GOOD") return "Baik";
    return "Perlu Pembinaan";
  };

  const scoreTierCls = (tier: DriverSafetyScore["tier"]) => {
    if (tier === "EXCELLENT") {
      return "bg-status-available-soft text-status-available";
    }
    if (tier === "GOOD") {
      return "bg-status-due-soon-soft text-status-due-soon";
    }
    return "bg-status-overdue-soft text-status-overdue";
  };

  return (
    <section className="rounded-2xl border border-border bg-card p-4 shadow-xs space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex items-center gap-2">
          <ShieldAlert className="h-4 w-4 text-primary" />
          <div>
            <h2 className="text-sm font-bold text-foreground">
              Ringkasan Jalur Persetujuan &amp; Audit Kepatuhan GPS (SOP v2.7)
            </h2>
            <p className="text-xs text-muted-foreground tabular-nums">
              Jalur Cepat: <strong>{fastTrackCount}</strong> · 2 Lapis (Atasan → GA):{" "}
              <strong>{twoStepCount}</strong> · Pemohon dengan catatan GPS (90 hari):{" "}
              <strong className={flaggedCount > 0 ? "text-status-due-soon" : ""}>
                {flaggedCount}
              </strong>
              {avgScore90d != null && (
                <>
                  {" "}
                  · Skor Kepatuhan 90 Hari (rata-rata):{" "}
                  <strong
                    className={
                      avgScore90d >= 85
                        ? "text-status-available"
                        : avgScore90d >= 70
                          ? "text-status-due-soon"
                          : "text-status-overdue"
                    }
                  >
                    {avgScore90d}/100
                  </strong>
                  {coachingCount > 0 && (
                    <span className="ml-1 rounded-full bg-status-overdue-soft px-1.5 py-0.5 text-[10px] font-bold text-status-overdue">
                      {coachingCount} perlu pembinaan
                    </span>
                  )}
                </>
              )}
            </p>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={handleCopyBookingLink}
            className="inline-flex items-center gap-1.5 rounded-lg border border-border bg-background px-2.5 py-1.5 text-xs font-semibold hover:bg-muted"
          >
            <Copy className="h-3.5 w-3.5" />
            {copied ? "Link /book Disalin!" : "Salin Link /book (WA)"}
          </button>
          <Link
            href="/book"
            target="_blank"
            className="inline-flex items-center gap-1.5 rounded-lg border border-primary/30 bg-primary/10 px-2.5 py-1.5 text-xs font-semibold text-primary hover:bg-primary/15"
          >
            Buka Portal /book
          </Link>
          <button
            type="button"
            onClick={loadData}
            disabled={loading}
            className="inline-flex items-center gap-1 rounded-lg border border-border px-2.5 py-1.5 text-xs font-semibold hover:bg-muted"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          </button>
        </div>
      </div>

      {items.length > 0 && (
        <div className="grid gap-2.5 md:grid-cols-2">
          {items.map(({ bookingId, workflow, compliance, safetyScore }) => {
            const violations = compliance?.total_gps_violations ?? 0;
            const isFast = workflow.approval_track === "FAST_TRACK_GA";
            return (
              <div
                key={bookingId}
                className="flex flex-col justify-between gap-2 rounded-xl border border-border bg-muted/20 p-3 text-xs"
              >
                <div className="flex flex-wrap items-start justify-between gap-2">
                  <div>
                    <p className="font-mono font-bold text-primary tabular-nums">
                      {workflow.booking_code} · {workflow.plate_number}
                    </p>
                    <p className="font-semibold text-foreground">
                      {workflow.requester_name} ({workflow.requester_department})
                    </p>
                    <p className="text-[11px] text-muted-foreground">
                      {workflow.destination} · {workflow.driver_mode}
                      {workflow.is_out_of_town ? " · Luar Kota" : " · Dalam Kota"}
                    </p>
                  </div>

                  <span
                    className={`rounded-full px-2.5 py-0.5 text-[11px] font-bold ${
                      isFast
                        ? "bg-status-available-soft text-status-available"
                        : "bg-status-due-soon-soft text-status-due-soon"
                    }`}
                  >
                    {isFast ? "Jalur Cepat (1-Klik GA)" : "2 Lapis (Atasan → GA)"}
                  </span>
                </div>

                <div className="flex flex-wrap items-center justify-between gap-2 border-t border-border pt-2">
                  <div className="flex flex-wrap items-center gap-1.5">
                    {violations > 0 ? (
                      <span className="inline-flex items-center gap-1 rounded-full bg-status-overdue-soft px-2.5 py-0.5 font-bold text-status-overdue tabular-nums">
                        <AlertTriangle className="h-3.5 w-3.5" />
                        {violations}x GPS Mati ≥10m (90 hari)
                      </span>
                    ) : (
                      <span className="inline-flex items-center gap-1 font-semibold text-status-available">
                        <CheckCircle2 className="h-3.5 w-3.5" />
                        Kepatuhan GPS 90 Hari Bersih
                      </span>
                    )}
                    {safetyScore && (
                      <span
                        className={`inline-flex items-center gap-1 rounded-full px-2 py-0.5 text-[10px] font-bold tabular-nums ${scoreTierCls(
                          safetyScore.tier
                        )}`}
                      >
                        <ShieldCheck className="h-3 w-3" />
                        Skor {safetyScore.score}/100 · {scoreTierLabel(safetyScore.tier)}
                      </span>
                    )}
                  </div>

                  {compliance && compliance.recent_incidents.length > 0 && (
                    <button
                      type="button"
                      onClick={() =>
                        setReviewTarget({
                          requesterName: workflow.requester_name,
                          compliance,
                        })
                      }
                      className="inline-flex items-center gap-1 rounded-md border border-border bg-card px-2 py-1 text-[11px] font-semibold text-foreground hover:bg-muted"
                    >
                      <MapPin className="h-3 w-3" />
                      Lihat / Review Audit ({compliance.recent_incidents.length})
                    </button>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      )}

      {/* Modal Detail & Review Audit Kepatuhan GPS */}
      {reviewTarget && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-foreground/50 p-4">
          <div className="max-h-[85vh] w-full max-w-lg overflow-y-auto rounded-2xl border border-border bg-card p-5 shadow-xl space-y-4">
            <div className="flex items-start justify-between gap-2">
              <div>
                <h3 className="text-base font-bold text-foreground">
                  Riwayat Kepatuhan GPS — {reviewTarget.requesterName}
                </h3>
                <p className="text-xs text-muted-foreground">
                  90 hari terakhir: {reviewTarget.compliance.total_gps_violations} pelanggaran ·{" "}
                  {reviewTarget.compliance.blank_spot_excused_count} blank spot otomatis dimaafkan
                </p>
              </div>
              <button
                type="button"
                onClick={() => setReviewTarget(null)}
                className="rounded-lg px-2 py-1 text-xs font-semibold text-muted-foreground hover:bg-muted"
              >
                Tutup
              </button>
            </div>

            {canReviewAudit && (
              <input
                type="text"
                value={reviewNotes}
                onChange={(e) => setReviewNotes(e.target.value)}
                placeholder="Catatan keputusan Admin GA (opsional sebelum klik Valid / Maafkan)"
                className="w-full rounded-lg border border-border bg-background px-3 py-2 text-xs"
              />
            )}

            <div className="space-y-2.5">
              {reviewTarget.compliance.recent_incidents.map((inc) => (
                <div
                  key={inc.id}
                  className="rounded-xl border border-border bg-muted/20 p-3 text-xs space-y-1.5"
                >
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-bold text-foreground">
                      {inc.violation_type} ({inc.silence_minutes} menit)
                    </span>
                    <span className="rounded-full bg-muted px-2 py-0.5 text-[10px] font-bold">
                      {inc.audit_status}
                    </span>
                  </div>
                  <p className="text-[11px] text-muted-foreground tabular-nums">
                    Terdeteksi: {new Date(inc.detected_at).toLocaleString("id-ID")}
                  </p>
                  {inc.user_explanation && (
                    <p className="text-foreground">
                      Klarifikasi: <em>&ldquo;{inc.user_explanation}&rdquo;</em>
                    </p>
                  )}
                  {inc.review_notes && (
                    <p className="text-[11px] text-muted-foreground">
                      Catatan GA: {inc.review_notes}
                    </p>
                  )}
                  {canReviewAudit && inc.audit_status === "OPEN" && (
                    <div className="flex gap-2 pt-1">
                      <button
                        type="button"
                        disabled={reviewBusyId === inc.id}
                        onClick={() => handleDecideIncident(inc, "VALID_VIOLATION")}
                        className="rounded-lg bg-status-overdue px-2.5 py-1 text-[11px] font-bold text-primary-foreground disabled:opacity-50"
                      >
                        Tetapkan Pelanggaran
                      </button>
                      <button
                        type="button"
                        disabled={reviewBusyId === inc.id}
                        onClick={() => handleDecideIncident(inc, "EXCUSED")}
                        className="rounded-lg bg-status-available px-2.5 py-1 text-[11px] font-bold text-primary-foreground disabled:opacity-50"
                      >
                        Maafkan (Excused)
                      </button>
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        </div>
      )}
    </section>
  );
}
