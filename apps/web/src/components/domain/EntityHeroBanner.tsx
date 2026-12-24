"use client";

import * as React from "react";
import { cn } from "@/lib/utils";
import { StatusBadge } from "@/components/ui/StatusBadge";

export interface EntityHeroTab {
  key: string;
  label: string;
  count?: number;
}

export interface EntityStackedAction {
  label: string;
  onClick: () => void;
  icon?: React.ReactNode;
  variant?: "primary" | "outline";
  disabled?: boolean;
}

export interface EntityHeroBannerProps {
  title: string;
  subtitle?: string;
  status?: string;
  actions?: React.ReactNode;
  stackedActions?: EntityStackedAction[];
  summaryCards?: React.ReactNode;
  tabs?: EntityHeroTab[];
  activeTab?: string;
  onTabChange?: (key: string) => void;
  className?: string;
}

/**
 * MedServ Deep Teal Hero Banner + Overlapping White Cards + Right Stacked Actions
 * (sesuai tangkapan layar utama MedServ).
 */
export function EntityHeroBanner({
  title,
  subtitle,
  status,
  actions,
  stackedActions,
  summaryCards,
  tabs,
  activeTab,
  onTabChange,
  className,
}: EntityHeroBannerProps) {
  const hasStacked = Boolean(stackedActions && stackedActions.length > 0);

  return (
    <section className={cn("space-y-4", className)}>
      <div
        className={cn(
          "grid grid-cols-1 gap-4 items-start",
          hasStacked && "xl:grid-cols-[minmax(0,1fr)_240px]"
        )}
      >
        {/* Left/Main Teal Banner + Overlapping Cards */}
        <div className="relative overflow-hidden rounded-xl border border-border bg-card">
          <div
            className={cn(
              "bg-primary px-5 pt-5 text-primary-foreground sm:px-6 sm:pt-6",
              summaryCards ? "pb-16" : "pb-6"
            )}
          >
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div className="min-w-0 space-y-1">
                <h1 className="font-heading text-xl font-bold tracking-tight text-primary-foreground sm:text-2xl">
                  {title}
                </h1>
                {subtitle && (
                  <p className="text-xs text-primary-foreground/85 sm:text-sm">
                    {subtitle}
                  </p>
                )}
              </div>

              <div className="flex flex-wrap items-center gap-2 shrink-0">
                {status && (
                  <span className="inline-flex rounded-full bg-card px-1.5 py-0.5 shadow-sm">
                    <StatusBadge status={status} />
                  </span>
                )}
                {actions}
              </div>
            </div>
          </div>

          {summaryCards && (
            <div className="-mt-11 px-4 pb-5 sm:px-6">
              <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
                {summaryCards}
              </div>
            </div>
          )}

          {tabs && tabs.length > 0 && onTabChange && (
            <div className="flex items-center gap-2 overflow-x-auto border-t border-border px-4 sm:px-6">
              {tabs.map((tab) => {
                const isActive = tab.key === activeTab;
                return (
                  <button
                    key={tab.key}
                    type="button"
                    onClick={() => onTabChange(tab.key)}
                    className={cn(
                      "relative inline-flex items-center gap-2 whitespace-nowrap px-3 py-3 text-sm transition-colors",
                      isActive
                        ? "font-semibold text-foreground"
                        : "font-medium text-muted-foreground hover:text-foreground"
                    )}
                  >
                    <span>{tab.label}</span>
                    {typeof tab.count === "number" && (
                      <span
                        className={cn(
                          "rounded-full px-1.5 py-0.5 text-[11px] font-semibold tabular-nums",
                          isActive
                            ? "bg-accent text-primary"
                            : "bg-secondary text-muted-foreground"
                        )}
                      >
                        {tab.count}
                      </span>
                    )}
                    {isActive && (
                      <span className="absolute inset-x-0 bottom-0 h-[2.5px] rounded-t bg-primary" />
                    )}
                  </button>
                );
              })}
            </div>
          )}
        </div>

        {/* Right Stacked Actions Column (1 Solid Deep Teal + Outline Deep Teal) */}
        {hasStacked && (
          <div className="flex flex-col gap-2.5">
            {stackedActions!.map((act, idx) => {
              const isPrimary = act.variant === "primary" || (!act.variant && idx === 0);
              return (
                <button
                  key={act.label}
                  type="button"
                  disabled={act.disabled}
                  onClick={act.onClick}
                  className={cn(
                    "flex h-11 w-full items-center justify-center gap-2 rounded-lg px-4 text-sm font-semibold transition-colors disabled:pointer-events-none disabled:opacity-50",
                    isPrimary
                      ? "bg-primary text-primary-foreground hover:bg-brand-primary-hover"
                      : "border border-primary bg-card text-primary hover:bg-accent"
                  )}
                >
                  {act.icon}
                  <span className="truncate">{act.label}</span>
                </button>
              );
            })}
          </div>
        )}
      </div>
    </section>
  );
}
