"use client";

import type { LucideIcon } from "lucide-react";
import { cn } from "@/lib/utils";
import type { SemanticStatusTone } from "@/theme/tokens";
import { Card } from "./card";

const ICON_TONE_CLASSES: Record<SemanticStatusTone | "primary", string> = {
  primary: "bg-secondary text-primary",
  available: "bg-status-available-soft text-status-available",
  "due-soon": "bg-status-due-soon-soft text-status-due-soon",
  booked: "bg-status-booked-soft text-status-booked",
  maintenance: "bg-status-maintenance-soft text-status-maintenance",
  overdue: "bg-status-overdue-soft text-status-overdue",
  "out-of-service": "bg-status-out-of-service-soft text-status-out-of-service",
};

interface MetricStatCardProps {
  label: string;
  value: string | number;
  subtitle?: string;
  icon: LucideIcon;
  tone?: SemanticStatusTone | "primary";
  loading?: boolean;
}

export function MetricStatCard({
  label,
  value,
  subtitle,
  icon: Icon,
  tone = "primary",
  loading = false,
}: MetricStatCardProps) {
  return (
    <Card className="p-4">
      <div className="flex items-start justify-between gap-3">
        <div className="space-y-1 min-w-0">
          <p className="text-xs font-medium uppercase tracking-wider text-muted-foreground truncate">
            {label}
          </p>
          {loading ? (
            <div className="h-8 w-16 animate-pulse rounded bg-secondary" />
          ) : (
            <p className="font-heading text-3xl font-bold leading-8 tracking-tight text-foreground tabular-nums">
              {value}
            </p>
          )}
          {subtitle && (
            <p className="text-xs text-muted-foreground truncate">{subtitle}</p>
          )}
        </div>
        <div
          className={cn(
            "flex h-9 w-9 shrink-0 items-center justify-center rounded-md",
            ICON_TONE_CLASSES[tone]
          )}
        >
          <Icon className="h-4.5 w-4.5" />
        </div>
      </div>
    </Card>
  );
}
