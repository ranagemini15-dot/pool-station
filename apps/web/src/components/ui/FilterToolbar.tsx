"use client";

import * as React from "react";
import { Columns3, Plus, Search, SlidersHorizontal } from "lucide-react";
import { cn } from "@/lib/utils";

export interface FilterToolbarProps {
  title: string;
  count?: number;
  countLabel?: string;
  subtitle?: string;
  searchValue?: string;
  onSearchChange?: (value: string) => void;
  searchPlaceholder?: string;
  onColumnsClick?: () => void;
  onFiltersClick?: () => void;
  activeFilterCount?: number;
  primaryAction?: {
    label: string;
    onClick: () => void;
    disabled?: boolean;
    icon?: React.ReactNode;
  };
  extraActions?: React.ReactNode;
  children?: React.ReactNode;
  className?: string;
}

export function FilterToolbar({
  title,
  count,
  countLabel = "total",
  subtitle,
  searchValue,
  onSearchChange,
  searchPlaceholder = "Cari data...",
  onColumnsClick,
  onFiltersClick,
  activeFilterCount = 0,
  primaryAction,
  extraActions,
  children,
  className,
}: FilterToolbarProps) {
  return (
    <div className={cn("space-y-3", className)}>
      <div className="flex flex-wrap items-baseline justify-between gap-2">
        <div className="flex flex-wrap items-baseline gap-2.5">
          <h1 className="font-heading text-2xl font-bold tracking-tight text-foreground">
            {title}
          </h1>
          {typeof count === "number" && (
            <span className="text-sm font-medium text-muted-subtle tabular-nums">
              {count.toLocaleString("id-ID")} {countLabel}
            </span>
          )}
        </div>
        {subtitle && (
          <p className="text-xs text-muted-foreground">{subtitle}</p>
        )}
      </div>

      <div className="flex flex-col gap-2.5 sm:flex-row sm:items-center sm:justify-between">
        {onSearchChange ? (
          <div className="relative flex-1 max-w-xl">
            <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-subtle" />
            <input
              type="text"
              value={searchValue ?? ""}
              onChange={(e) => onSearchChange(e.target.value)}
              placeholder={searchPlaceholder}
              className="h-10 w-full rounded-lg border border-border bg-card pl-9 pr-3 text-sm text-foreground placeholder:text-muted-subtle transition-colors focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/15"
            />
          </div>
        ) : (
          <div className="flex-1" />
        )}

        <div className="flex flex-wrap items-center gap-2 shrink-0">
          {onColumnsClick && (
            <button
              type="button"
              onClick={onColumnsClick}
              className="inline-flex h-10 items-center gap-2 rounded-lg border border-primary bg-card px-3.5 text-sm font-medium text-primary transition-colors hover:bg-accent"
            >
              <Columns3 className="h-4 w-4" />
              <span>Kolom</span>
            </button>
          )}

          {onFiltersClick && (
            <button
              type="button"
              onClick={onFiltersClick}
              className={cn(
                "inline-flex h-10 items-center gap-2 rounded-lg border border-primary bg-card px-3.5 text-sm font-medium text-primary transition-colors hover:bg-accent",
                activeFilterCount > 0 && "bg-accent"
              )}
            >
              <SlidersHorizontal className="h-4 w-4" />
              <span>Filter</span>
              {activeFilterCount > 0 && (
                <span className="inline-flex h-5 min-w-5 items-center justify-center rounded-full bg-primary px-1.5 text-[11px] font-semibold text-primary-foreground tabular-nums">
                  {activeFilterCount}
                </span>
              )}
            </button>
          )}

          {extraActions}

          {primaryAction && (
            <button
              type="button"
              disabled={primaryAction.disabled}
              onClick={primaryAction.onClick}
              className="inline-flex h-10 items-center gap-2 rounded-lg bg-primary px-4 text-sm font-semibold text-primary-foreground transition-colors hover:bg-brand-primary-hover disabled:pointer-events-none disabled:opacity-50"
            >
              {primaryAction.icon ?? <Plus className="h-4 w-4" />}
              <span>{primaryAction.label}</span>
            </button>
          )}
        </div>
      </div>

      {children && (
        <div className="rounded-xl border border-border bg-card p-3">
          {children}
        </div>
      )}
    </div>
  );
}
