"use client";

import type { LucideIcon } from "lucide-react";
import { cn } from "@/lib/utils";
import type { SemanticStatusTone } from "@/theme/tokens";
import { Card } from "./card";

const ICON_TONE_CLASSES: Record<SemanticStatusTone | "primary", string> = {
  primary: "bg-accent text-primary",
  available: "bg-accent text-primary",
  "due-soon": "bg-accent text-primary",
  booked: "bg-accent text-primary",
  maintenance: "bg-accent text-primary",
  overdue: "bg-status-overdue-soft text-status-overdue",
  "out-of-service": "bg-secondary text-muted-foreground",
};

const VALUE_TONE_CLASSES: Record<SemanticStatusTone | "primary", string> = {
  primary: "text-primary",
  available: "text-status-available",
  "due-soon": "text-status-due-soon",
  booked: "text-status-booked",
  maintenance: "text-status-maintenance",
  overdue: "text-status-overdue",
  "out-of-service": "text-status-out-of-service",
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
    <Card className="p-4 transition-shadow hover:shadow-row-hover">
      <div className="space-y-2.5">
        <div className="flex items-center gap-2.5 min-w-0">
          <div
            className={cn(
              "flex h-7 w-7 shrink-0 items-center justify-center rounded-md",
              ICON_TONE_CLASSES[tone]
            )}
          >
            <Icon className="h-4 w-4" />
          </div>
          <p className="text-xs font-medium text-muted-foreground truncate">
            {label}
          </p>
        </div>

        {loading ? (
          <div className="h-8 w-20 animate-pulse rounded-md bg-secondary" />
        ) : (
          <p
            className={cn(
              "font-heading text-3xl font-bold leading-none tracking-tight tabular-nums",
              VALUE_TONE_CLASSES[tone]
            )}
          >
            {value}
          </p>
        )}

        {subtitle && (
          <p className="text-[11px] text-muted-subtle truncate">{subtitle}</p>
        )}
      </div>
    </Card>
  );
}
