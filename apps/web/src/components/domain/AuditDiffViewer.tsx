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
        <div className="flex items-start gap-2 rounded-lg border border-status-due-soon/30 bg-status-due-soon-soft p-3 text-sm text-status-due-soon">
          <Info className="mt-0.5 h-4 w-4 shrink-0" />
          <div>
            <p className="font-semibold">Alasan / Catatan Aksi</p>
            <p className="text-foreground">{reason}</p>
          </div>
        </div>
      )}

      {allKeys.length > 0 && (
        <div className="flex items-center justify-between gap-2 text-xs">
          <label className="inline-flex items-center gap-2 font-medium text-foreground cursor-pointer">
            <input
              type="checkbox"
              checked={onlyChanged}
              onChange={(e) => setOnlyChanged(e.target.checked)}
              className="h-3.5 w-3.5 rounded border-border accent-primary"
            />
            Hanya Tampilkan Field Berubah ({changedKeys.size} dari{" "}
            {allKeys.length})
          </label>
        </div>
      )}

      {allKeys.length === 0 ? (
        <p className="rounded-lg border border-border bg-secondary/40 p-4 text-center text-sm text-muted-foreground">
          Tidak ada snapshot data sebelum/sesudah untuk entri audit ini.
        </p>
      ) : (
        <div className="overflow-hidden rounded-lg border border-border">
          <div className="grid grid-cols-12 border-b border-border bg-secondary px-3 py-2 text-xs font-semibold uppercase tracking-wider text-muted-foreground">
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
                      ? "→ "
                      : "";
              const isRedacted =
                String(after[key]) === "[REDACTED]" ||
                String(before[key]) === "[REDACTED]";
              return (
                <div
                  key={key}
                  className={cn(
                    "grid grid-cols-12 gap-2 px-3 py-2 font-mono tabular-nums",
                    !inBefore && inAfter
                      ? "bg-status-available-soft/60"
                      : inBefore && !inAfter
                        ? "bg-status-overdue-soft/60"
                        : changed
                          ? "bg-status-due-soon-soft/50"
                          : "bg-card"
                  )}
                >
                  <div className="col-span-4 break-all font-semibold text-foreground">
                    <span className="text-muted-foreground">{prefix}</span>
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
                          ? "font-medium text-status-available"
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
