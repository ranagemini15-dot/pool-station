"use client";

import * as React from "react";
import { ChevronDown, ChevronUp } from "lucide-react";
import { cn } from "@/lib/utils";

export interface EntityDetailField {
  label: string;
  value: React.ReactNode;
}

export interface EntityDetailSection {
  title?: string;
  icon?: React.ReactNode;
  fields: EntityDetailField[];
}

export interface EntityDetailRailProps {
  title: string;
  subtitle?: string;
  initials?: string;
  topActionLabel?: string;
  onTopAction?: () => void;
  sections: EntityDetailSection[];
  className?: string;
}

/**
 * MedServ Deep Teal Vertical Detail Panel (sisi kiri halaman detail entitas).
 */
export function EntityDetailRail({
  title,
  subtitle,
  initials = "PS",
  topActionLabel,
  onTopAction,
  sections,
  className,
}: EntityDetailRailProps) {
  const [expanded, setExpanded] = React.useState(true);

  return (
    <aside
      className={cn(
        "w-full lg:w-[244px] shrink-0 overflow-hidden rounded-xl bg-primary text-primary-foreground shadow-card-overlap",
        className
      )}
    >
      {/* Top Avatar + Action */}
      <div className="p-5 pb-4">
        <div className="flex items-start justify-between gap-2">
          <div className="flex h-12 w-12 items-center justify-center rounded-full bg-card/20 text-sm font-bold text-primary-foreground ring-2 ring-primary-foreground/30">
            {initials}
          </div>
          {topActionLabel && onTopAction && (
            <button
              type="button"
              onClick={onTopAction}
              className="text-xs font-semibold text-primary-foreground/90 underline-offset-4 hover:underline"
            >
              {topActionLabel}
            </button>
          )}
        </div>

        <h2 className="mt-3 font-heading text-lg font-bold leading-snug text-primary-foreground">
          {title}
        </h2>
        {subtitle && (
          <p className="mt-0.5 text-xs text-primary-foreground/80">
            {subtitle}
          </p>
        )}
      </div>

      {/* Sections separated by subtle white rules */}
      {expanded && (
        <div className="divide-y divide-primary-foreground/20 border-t border-primary-foreground/20 px-5">
          {sections.map((section, idx) => (
            <div key={section.title ?? idx} className="py-3.5 space-y-2.5">
              {section.title && (
                <div className="flex items-center gap-1.5 text-xs font-semibold text-primary-foreground">
                  {section.icon}
                  <span>{section.title}</span>
                </div>
              )}
              {section.fields.map((field) => (
                <div key={field.label} className="space-y-0.5">
                  <p className="text-[11px] text-primary-foreground/70">
                    {field.label}
                  </p>
                  <div className="text-xs font-medium text-primary-foreground break-words tabular-nums">
                    {field.value}
                  </div>
                </div>
              ))}
            </div>
          ))}
        </div>
      )}

      {/* Hide / Show Details Footer */}
      <button
        type="button"
        onClick={() => setExpanded((e) => !e)}
        className="flex w-full items-center justify-between border-t border-primary-foreground/20 px-5 py-3 text-xs font-semibold text-primary-foreground/90 transition-colors hover:bg-brand-primary-hover"
      >
        <span>{expanded ? "Sembunyikan detail" : "Tampilkan detail"}</span>
        {expanded ? (
          <ChevronUp className="h-4 w-4" />
        ) : (
          <ChevronDown className="h-4 w-4" />
        )}
      </button>
    </aside>
  );
}
