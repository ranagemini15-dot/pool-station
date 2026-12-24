"use client";

import * as React from "react";
import { Calendar } from "lucide-react";
import { cn } from "@/lib/utils";
import { StatusBadge } from "@/components/ui/StatusBadge";

export interface ActionQueueCardProps {
  scheduleText: string;
  title: string;
  subtitle?: string;
  entityCode: string;
  onEntityClick?: () => void;
  status?: string;
  metaLines?: Array<{
    label: string;
    value: string;
    tone?: "default" | "good" | "warn" | "danger";
  }>;
  onDecline?: () => void;
  declineLabel?: string;
  onAccept?: () => void;
  acceptLabel?: string;
  singleActionLabel?: string;
  onSingleAction?: () => void;
  extraFooter?: React.ReactNode;
  busy?: boolean;
  className?: string;
}

function initialsFrom(text: string): string {
  const words = text.trim().split(/\s+/).filter(Boolean);
  if (words.length === 0) return "PS";
  if (words.length === 1) return words[0].slice(0, 2).toUpperCase();
  return `${words[0][0]}${words[1][0]}`.toUpperCase();
}

export function ActionQueueCard({
  scheduleText,
  title,
  subtitle,
  entityCode,
  onEntityClick,
  status,
  metaLines = [],
  onDecline,
  declineLabel = "Tolak",
  onAccept,
  acceptLabel = "Setujui",
  singleActionLabel,
  onSingleAction,
  extraFooter,
  busy = false,
  className,
}: ActionQueueCardProps) {
  return (
    <div
      className={cn(
        "rounded-xl border border-border bg-card transition-shadow hover:shadow-row-hover",
        className
      )}
    >
      <div className="flex items-center justify-between gap-2 border-b border-border px-4 py-2.5">
        <span className="inline-flex items-center gap-1.5 text-xs font-medium text-muted-foreground tabular-nums min-w-0">
          <Calendar className="h-3.5 w-3.5 text-muted-subtle shrink-0" />
          <span className="truncate">{scheduleText}</span>
        </span>
        {status && <StatusBadge status={status} />}
      </div>

      <div className="p-4 space-y-3">
        <div className="flex items-center gap-3">
          <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-accent text-xs font-bold text-primary">
            {initialsFrom(title)}
          </div>
          <div className="min-w-0">
            <p className="truncate font-heading text-sm font-semibold text-foreground">
              {title}
            </p>
            {subtitle && (
              <p className="truncate text-xs text-muted-foreground">
                {subtitle}
              </p>
            )}
          </div>
        </div>

        <div className="space-y-1 text-xs">
          {onEntityClick ? (
            <button
              type="button"
              onClick={onEntityClick}
              className="font-mono font-semibold text-primary tabular-nums hover:underline"
            >
              {entityCode}
            </button>
          ) : (
            <p className="font-mono font-semibold text-primary tabular-nums">
              {entityCode}
            </p>
          )}

          {metaLines.map((line, idx) => (
            <p key={`${line.label}-${idx}`} className="text-muted-foreground">
              <span>{line.label}: </span>
              <span
                className={cn(
                  "font-medium",
                  line.tone === "good" && "text-status-available",
                  line.tone === "warn" && "text-status-due-soon",
                  line.tone === "danger" && "text-status-overdue",
                  (!line.tone || line.tone === "default") && "text-foreground"
                )}
              >
                {line.value}
              </span>
            </p>
          ))}
        </div>

        {singleActionLabel && onSingleAction ? (
          <button
            type="button"
            disabled={busy}
            onClick={onSingleAction}
            className="mt-1 flex h-9 w-full items-center justify-center rounded-lg bg-primary px-3 text-xs font-semibold text-primary-foreground transition-colors hover:bg-brand-primary-hover disabled:opacity-50"
          >
            {singleActionLabel}
          </button>
        ) : (
          (onDecline || onAccept) && (
            <div className="mt-1 grid grid-cols-2 gap-2.5 pt-1">
              {onDecline && (
                <button
                  type="button"
                  disabled={busy}
                  onClick={onDecline}
                  className="flex h-9 items-center justify-center rounded-lg border border-brand-decline bg-card px-3 text-xs font-semibold text-brand-decline transition-colors hover:bg-brand-decline-soft disabled:opacity-50"
                >
                  {declineLabel}
                </button>
              )}
              {onAccept && (
                <button
                  type="button"
                  disabled={busy}
                  onClick={onAccept}
                  className={cn(
                    "flex h-9 items-center justify-center rounded-lg bg-primary px-3 text-xs font-semibold text-primary-foreground transition-colors hover:bg-brand-primary-hover disabled:opacity-50",
                    !onDecline && "col-span-2"
                  )}
                >
                  {acceptLabel}
                </button>
              )}
            </div>
          )
        )}

        {extraFooter && (
          <div className="flex flex-wrap items-center gap-2 border-t border-border pt-2.5">
            {extraFooter}
          </div>
        )}
      </div>
    </div>
  );
}
