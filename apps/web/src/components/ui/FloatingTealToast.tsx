"use client";

import * as React from "react";
import { X } from "lucide-react";
import { cn } from "@/lib/utils";

export interface FloatingTealToastProps {
  open: boolean;
  title: string;
  lines?: string[];
  icon?: React.ReactNode;
  actionLabel?: string;
  onAction?: () => void;
  onClose: () => void;
  className?: string;
}

export function FloatingTealToast({
  open,
  title,
  lines = [],
  icon,
  actionLabel,
  onAction,
  onClose,
  className,
}: FloatingTealToastProps) {
  if (!open) return null;

  return (
    <div
      role="status"
      className={cn(
        "fixed bottom-5 right-5 z-50 w-full max-w-sm rounded-xl bg-primary p-4 text-primary-foreground shadow-card-overlap",
        className
      )}
    >
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-start gap-2.5 min-w-0">
          {icon && <span className="mt-0.5 shrink-0">{icon}</span>}
          <div className="min-w-0 space-y-1">
            <p className="font-heading text-sm font-bold leading-snug">
              {title}
            </p>
            {lines.map((line) => (
              <p
                key={line}
                className="text-xs text-primary-foreground/85 leading-relaxed"
              >
                {line}
              </p>
            ))}
          </div>
        </div>
        <button
          type="button"
          onClick={onClose}
          aria-label="Tutup notifikasi"
          className="rounded-md p-1 text-primary-foreground/80 transition-colors hover:bg-primary-foreground/15 hover:text-primary-foreground"
        >
          <X className="h-4 w-4" />
        </button>
      </div>

      {actionLabel && onAction && (
        <div className="mt-3 flex justify-end">
          <button
            type="button"
            onClick={onAction}
            className="rounded-lg bg-card px-3 py-1.5 text-xs font-semibold text-primary transition-colors hover:bg-accent"
          >
            {actionLabel}
          </button>
        </div>
      )}
    </div>
  );
}
