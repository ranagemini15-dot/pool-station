"use client";

import * as React from "react";
import { Info } from "lucide-react";
import { cn } from "@/lib/utils";

interface AuditDiffViewerProps {
  beforeData?: Record<string, unknown> | null;
  afterData?: Record<string, unknown> | null;
  reason?: string | null;
}

function formatValue(val: unknown): string {
  if (val === null || val === undefined) return "null";
  if (typeof val === "object") return JSON.stringify(val, null, 2);
  return String(val);
}

export function AuditDiffViewer({
  beforeData,
  afterData,
  reason,
}: AuditDiffViewerProps) {
  const [onlyChanged, setOnlyChanged] = React.useState(true);

  const before = beforeData ?? {};
  const after = afterData ?? {};
  const allKeys = Array.from(
    new Set([...Object.keys(before), ...Object.keys(after)])
  ).sort();

  const changedKeys = new Set(
    allKeys.filter(
      (k) => JSON.stringify(before[k]) !== JSON.stringify(after[k])
    )
  );

  const keys =
    onlyChanged && changedKeys.size > 0
      ? allKeys.filter((k) => changedKeys.has(k))
      : allKeys;

  return (
    <div className="space-y-4">
      {reason && (
        <div className="flex items-start gap-2.5 rounded-xl border border-status-due-soon/35 bg-status-due-soon-soft p-3.5 text-xs">
          <Info className="mt-0.5 h-4 w-4 shrink-0 text-status-due-soon" />
          <div className="space-y-0.5">
            <p className="font-heading font-semibold text-status-due-soon">
              Alasan / Catatan Aksi
            </p>
            <p className="text-foreground leading-relaxed">{reason}</p>
          </div>
        </div>
      )}

      {allKeys.length > 0 && (
        <div className="flex flex-wrap items-center justify-between gap-2 text-xs">
          <label className="inline-flex items-center gap-2 font-medium text-foreground cursor-pointer">
            <input
              type="checkbox"
              checked={onlyChanged}
              onChange={(e) => setOnlyChanged(e.target.checked)}
              className="h-4 w-4 rounded border-border accent-primary"
            />
            <span>
              Hanya tampilkan field berubah{" "}
              <span className="font-semibold text-primary tabular-nums">
                ({changedKeys.size} dari {allKeys.length})
              </span>
            </span>
          </label>
        </div>
      )}

      {allKeys.length === 0 ? (
        <p className="rounded-xl border border-border bg-muted p-6 text-center text-xs text-muted-foreground">
          Tidak ada snapshot data sebelum/sesudah untuk entri audit ini.
        </p>
      ) : (
        <div className="overflow-hidden rounded-xl border border-border bg-card">
          <div className="grid grid-cols-12 border-b border-border bg-muted px-4 py-2.5 text-[11px] font-semibold uppercase tracking-wider text-muted-foreground">
            <div className="col-span-4">Field</div>
            <div className="col-span-4">Before Data</div>
            <div className="col-span-4">After Data</div>
          </div>
          <div className="divide-y divide-border text-xs">
            {keys.map((key) => {
              const inBefore = key in before;
              const inAfter = key in after;
              const changed = changedKeys.has(key);
              const prefix =
                !inBefore && inAfter
                  ? "+ "
                  : inBefore && !inAfter
                    ? "- "
                    : changed
                      ? "-> "
                      : "";
              const isRedacted =
                String(after[key]) === "[REDACTED]" ||
                String(before[key]) === "[REDACTED]";
              return (
                <div
                  key={key}
                  className={cn(
                    "grid grid-cols-12 gap-3 px-4 py-2.5 font-mono tabular-nums",
                    !inBefore && inAfter
                      ? "bg-status-available-soft/60"
                      : inBefore && !inAfter
                        ? "bg-status-overdue-soft/60"
                        : changed
                          ? "bg-status-due-soon-soft/45"
                          : "bg-card"
                  )}
                >
                  <div className="col-span-4 break-all font-semibold text-foreground">
                    <span className="text-muted-subtle">{prefix}</span>
                    {key}
                  </div>
                  <div
                    className={cn(
                      "col-span-4 whitespace-pre-wrap break-all",
                      changed
                        ? "text-status-overdue"
                        : "text-muted-foreground"
                    )}
                  >
                    {inBefore ? formatValue(before[key]) : "-"}
                  </div>
                  <div
                    className={cn(
                      "col-span-4 whitespace-pre-wrap break-all",
                      isRedacted
                        ? "font-semibold text-status-due-soon"
                        : changed
                          ? "font-semibold text-status-available"
                          : "text-muted-foreground"
                    )}
                  >
                    {inAfter ? formatValue(after[key]) : "-"}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      )}
    </div>
  );
}
