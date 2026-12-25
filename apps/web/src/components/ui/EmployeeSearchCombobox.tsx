"use client";

import * as React from "react";
import { Check, ChevronDown, Search, X } from "lucide-react";
import type { Employee } from "@/lib/types";
import { cn } from "@/lib/utils";

function getInitials(name: string): string {
  const parts = name
    .trim()
    .split(/\s+/)
    .filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
}

export interface EmployeeSearchComboboxProps {
  employees: Employee[];
  value: string;
  onChange: (employeeId: string) => void;
  disabled?: boolean;
  placeholder?: string;
  excludeIds?: string[];
  assignedRolesByUserId?: Map<string, string[]>;
  id?: string;
}

const MAX_RENDERED_ITEMS = 80;

export function EmployeeSearchCombobox({
  employees,
  value,
  onChange,
  disabled = false,
  placeholder = "Cari dan pilih karyawan (emp_mstr)...",
  excludeIds,
  assignedRolesByUserId,
  id,
}: EmployeeSearchComboboxProps) {
  const containerRef = React.useRef<HTMLDivElement>(null);
  const searchInputRef = React.useRef<HTMLInputElement>(null);
  const [open, setOpen] = React.useState(false);
  const [query, setQuery] = React.useState("");

  const excludedSet = React.useMemo(
    () => new Set(excludeIds ?? []),
    [excludeIds]
  );

  const selected = React.useMemo(
    () => employees.find((e) => e.id === value) ?? null,
    [employees, value]
  );

  const eligible = React.useMemo(
    () => employees.filter((e) => !excludedSet.has(e.id) || e.id === value),
    [employees, excludedSet, value]
  );

  const filtered = React.useMemo(() => {
    const q = query.trim().toLowerCase();
    if (!q) return eligible;
    return eligible.filter((e) => {
      return (
        e.full_name.toLowerCase().includes(q) ||
        e.employee_id.toLowerCase().includes(q) ||
        (e.email?.toLowerCase().includes(q) ?? false) ||
        (e.department?.toLowerCase().includes(q) ?? false) ||
        (e.job_title?.toLowerCase().includes(q) ?? false)
      );
    });
  }, [eligible, query]);

  const visibleItems = React.useMemo(
    () => filtered.slice(0, MAX_RENDERED_ITEMS),
    [filtered]
  );

  React.useEffect(() => {
    if (!open) return;
    const timer = window.setTimeout(() => {
      searchInputRef.current?.focus();
    }, 30);
    const onOutside = (ev: MouseEvent) => {
      if (
        containerRef.current &&
        !containerRef.current.contains(ev.target as Node)
      ) {
        setOpen(false);
      }
    };
    const onKey = (ev: KeyboardEvent) => {
      if (ev.key === "Escape") setOpen(false);
    };
    document.addEventListener("mousedown", onOutside);
    document.addEventListener("keydown", onKey);
    return () => {
      window.clearTimeout(timer);
      document.removeEventListener("mousedown", onOutside);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  return (
    <div ref={containerRef} className="relative">
      <button
        id={id}
        type="button"
        disabled={disabled}
        onClick={() => {
          if (disabled) return;
          setOpen((prev) => !prev);
          setQuery("");
        }}
        className={cn(
          "flex w-full items-center justify-between gap-2.5 rounded-xl border border-border bg-card px-3 py-2 text-left text-sm transition-colors",
          "hover:border-primary/50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/30",
          disabled && "cursor-not-allowed bg-muted opacity-75"
        )}
      >
        {selected ? (
          <div className="flex min-w-0 items-center gap-2.5">
            <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-accent text-xs font-bold text-primary">
              {getInitials(selected.full_name)}
            </span>
            <div className="min-w-0">
              <p className="truncate text-sm font-semibold text-foreground">
                {selected.full_name}
              </p>
              <p className="truncate font-mono text-[11px] text-muted-foreground">
                {selected.employee_id}
                {selected.department ? ` · ${selected.department}` : ""}
                {selected.job_title ? ` · ${selected.job_title}` : ""}
              </p>
            </div>
          </div>
        ) : (
          <span className="text-muted-foreground">{placeholder}</span>
        )}
        <ChevronDown
          className={cn(
            "h-4 w-4 shrink-0 text-muted-foreground transition-transform",
            open && "rotate-180"
          )}
        />
      </button>

      {open && (
        <div className="absolute left-0 right-0 z-50 mt-1.5 overflow-hidden rounded-xl border border-border bg-card shadow-xl">
          <div className="border-b border-border bg-muted/50 p-2">
            <div className="relative">
              <Search className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-muted-foreground" />
              <input
                ref={searchInputRef}
                type="text"
                value={query}
                onChange={(e) => setQuery(e.target.value)}
                placeholder="Ketik nama, NIK, departemen, jabatan, atau email..."
                className="h-9 w-full rounded-lg border border-border bg-card pl-8 pr-8 text-xs text-foreground placeholder:text-muted-foreground focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20"
              />
              {query && (
                <button
                  type="button"
                  onClick={() => setQuery("")}
                  className="absolute right-2 top-1/2 -translate-y-1/2 rounded p-0.5 text-muted-foreground hover:bg-muted hover:text-foreground"
                >
                  <X className="h-3.5 w-3.5" />
                </button>
              )}
            </div>
            <p className="mt-1.5 px-1 text-[10px] font-medium text-muted-foreground tabular-nums">
              Menampilkan {visibleItems.length} dari {filtered.length} karyawan
              {eligible.length !== filtered.length
                ? ` (total ${eligible.length} aktif)`
                : " aktif di emp_mstr"}
            </p>
          </div>

          <div className="max-h-64 overflow-y-auto p-1">
            {visibleItems.length === 0 ? (
              <p className="px-3 py-6 text-center text-xs text-muted-foreground">
                Tidak ada karyawan yang cocok dengan kata kunci &ldquo;{query}&rdquo;.
              </p>
            ) : (
              visibleItems.map((emp) => {
                const isSelected = emp.id === value;
                const existingRoles = assignedRolesByUserId?.get(emp.id) ?? [];
                return (
                  <button
                    key={emp.id}
                    type="button"
                    onClick={() => {
                      onChange(emp.id);
                      setOpen(false);
                    }}
                    className={cn(
                      "flex w-full items-center gap-2.5 rounded-lg px-2.5 py-2 text-left transition-colors",
                      isSelected
                        ? "bg-accent text-foreground"
                        : "hover:bg-muted"
                    )}
                  >
                    <span
                      className={cn(
                        "flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-[11px] font-bold",
                        isSelected
                          ? "bg-primary text-primary-foreground"
                          : "bg-secondary text-foreground"
                      )}
                    >
                      {getInitials(emp.full_name)}
                    </span>
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-1.5">
                        <span className="truncate text-xs font-semibold text-foreground">
                          {emp.full_name}
                        </span>
                        {existingRoles.slice(0, 2).map((rc) => (
                          <span
                            key={rc}
                            className="shrink-0 rounded bg-accent px-1.5 py-0.5 font-mono text-[9px] font-semibold text-primary"
                          >
                            {rc}
                          </span>
                        ))}
                      </div>
                      <p className="truncate font-mono text-[10px] text-muted-foreground">
                        {emp.employee_id}
                        {emp.department ? ` · ${emp.department}` : ""}
                        {emp.job_title ? ` · ${emp.job_title}` : ""}
                      </p>
                    </div>
                    {isSelected && (
                      <Check className="h-4 w-4 shrink-0 text-primary" />
                    )}
                  </button>
                );
              })
            )}
            {filtered.length > MAX_RENDERED_ITEMS && (
              <p className="px-3 py-2 text-center text-[10px] text-muted-foreground">
                +{filtered.length - MAX_RENDERED_ITEMS} karyawan lainnya — ketik nama atau NIK untuk menyaring lebih spesifik.
              </p>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
