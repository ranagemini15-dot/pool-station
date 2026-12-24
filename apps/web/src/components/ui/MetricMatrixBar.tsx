"use client";

import * as React from "react";
import { cn } from "@/lib/utils";

export interface MetricMatrixItem {
  key: string;
  label: string;
  value?: string | number;
}

export interface MetricMatrixBarProps {
  items: MetricMatrixItem[];
  activeKey: string;
  onSelect: (key: string) => void;
  columns?: 3 | 4 | 5;
  className?: string;
}

export function MetricMatrixBar({
  items,
  activeKey,
  onSelect,
  columns = 5,
  className,
}: MetricMatrixBarProps) {
  const colClass =
    columns === 3
      ? "grid-cols-2 sm:grid-cols-3"
      : columns === 4
        ? "grid-cols-2 sm:grid-cols-4"
        : "grid-cols-2 sm:grid-cols-3 lg:grid-cols-5";

  return (
    <div
      className={cn(
        "grid overflow-hidden rounded-xl border border-border bg-card",
        colClass,
        className
      )}
    >
      {items.map((item) => {
        const isActive = item.key === activeKey;
        return (
          <button
            key={item.key}
            type="button"
            onClick={() => onSelect(item.key)}
            className={cn(
              "flex flex-col items-start justify-center border-b border-r border-border px-4 py-3 text-left transition-colors",
              isActive
                ? "bg-primary text-primary-foreground font-semibold"
                : "bg-card text-foreground hover:bg-accent/60"
            )}
          >
            <span className="text-xs leading-tight">{item.label}</span>
            {item.value !== undefined && (
              <span
                className={cn(
                  "mt-0.5 text-sm font-bold tabular-nums",
                  isActive ? "text-primary-foreground" : "text-primary"
                )}
              >
                {item.value}
              </span>
            )}
          </button>
        );
      })}
    </div>
  );
}
