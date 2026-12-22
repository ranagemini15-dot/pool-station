"use client";

import * as React from "react";
import { getCustomFieldDefs, getCustomFieldValues } from "@/lib/api";
import type { CustomFieldDef, CustomFieldEntityType } from "@/lib/types";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";

export function validateDynamicFields(
  defs: CustomFieldDef[],
  values: Record<string, unknown>
): Record<string, string> {
  const errs: Record<string, string> = {};
  for (const d of defs) {
    const val = values[d.field_key];
    const empty =
      val === undefined ||
      val === null ||
      (typeof val === "string" && val.trim() === "") ||
      (Array.isArray(val) && val.length === 0);
    if (d.is_required && empty) {
      errs[d.field_key] = `${d.label} wajib diisi.`;
    }
  }
  return errs;
}

interface DynamicFieldRendererProps {
  entityType: CustomFieldEntityType;
  entityId?: string;
  values: Record<string, unknown>;
  onChange: (next: Record<string, unknown>) => void;
  onDefsLoaded?: (defs: CustomFieldDef[]) => void;
  errors?: Record<string, string>;
  disabled?: boolean;
}

export function DynamicFieldRenderer({
  entityType,
  entityId,
  values,
  onChange,
  onDefsLoaded,
  errors,
  disabled,
}: DynamicFieldRendererProps) {
  const [defs, setDefs] = React.useState<CustomFieldDef[]>([]);
  const [loading, setLoading] = React.useState(true);

  React.useEffect(() => {
    let active = true;
    setLoading(true);
    Promise.all([
      getCustomFieldDefs({ entity_type: entityType, is_active: true }).catch(
        () => [] as CustomFieldDef[]
      ),
      entityId
        ? getCustomFieldValues(entityType, entityId).catch(() => null)
        : Promise.resolve(null),
    ])
      .then(([list, existing]) => {
        if (!active) return;
        setDefs(list);
        onDefsLoaded?.(list);
        if (existing?.values_json) {
          onChange({ ...existing.values_json, ...values });
        }
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [entityType, entityId]);

  if (loading || defs.length === 0) {
    return null;
  }

  const updateKey = (key: string, val: unknown) => {
    onChange({ ...values, [key]: val });
  };

  return (
    <div className="space-y-3 rounded-lg border border-border bg-secondary/30 p-3.5">
      <div className="flex items-center justify-between">
        <p className="font-heading text-xs font-semibold uppercase tracking-wider text-muted-foreground">
          Informasi Tambahan ({entityType})
        </p>
        <span className="text-[11px] text-muted-subtle">
          {defs.length} field kustom
        </span>
      </div>
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
        {defs.map((def) => {
          const val = values[def.field_key];
          const err = errors?.[def.field_key];
          const inputId = `cf-${entityType}-${def.field_key}`;
          return (
            <div
              key={def.id}
              className={
                def.data_type === "MULTI_SELECT" ? "sm:col-span-2 space-y-1" : "space-y-1"
              }
            >
              <Label htmlFor={inputId} className="text-xs">
                {def.label}
                {def.is_required && (
                  <span className="ml-0.5 text-status-overdue">*</span>
                )}
              </Label>

              {def.data_type === "TEXT" && (
                <Input
                  id={inputId}
                  disabled={disabled}
                  value={typeof val === "string" ? val : ""}
                  onChange={(e) => updateKey(def.field_key, e.target.value)}
                />
              )}

              {def.data_type === "NUMBER" && (
                <Input
                  id={inputId}
                  type="number"
                  disabled={disabled}
                  className="tabular-nums"
                  value={typeof val === "number" ? String(val) : ""}
                  onChange={(e) =>
                    updateKey(
                      def.field_key,
                      e.target.value === "" ? null : Number(e.target.value)
                    )
                  }
                />
              )}

              {def.data_type === "DATE" && (
                <Input
                  id={inputId}
                  type="date"
                  disabled={disabled}
                  className="tabular-nums"
                  value={typeof val === "string" ? val : ""}
                  onChange={(e) => updateKey(def.field_key, e.target.value)}
                />
              )}

              {def.data_type === "BOOLEAN" && (
                <label className="flex h-9 items-center gap-2 rounded-md border border-border bg-card px-3 text-xs cursor-pointer">
                  <input
                    id={inputId}
                    type="checkbox"
                    disabled={disabled}
                    checked={Boolean(val)}
                    onChange={(e) => updateKey(def.field_key, e.target.checked)}
                    className="h-4 w-4 rounded border-border accent-primary"
                  />
                  <span>Ya / Aktif</span>
                </label>
              )}

              {def.data_type === "SELECT" && (
                <Select
                  id={inputId}
                  disabled={disabled}
                  value={typeof val === "string" ? val : ""}
                  onChange={(e) => updateKey(def.field_key, e.target.value)}
                >
                  <option value="">-- Pilih {def.label} --</option>
                  {def.options_json.map((opt) => (
                    <option key={opt} value={opt}>
                      {opt}
                    </option>
                  ))}
                </Select>
              )}

              {def.data_type === "MULTI_SELECT" && (
                <div className="flex flex-wrap gap-2 rounded-md border border-border bg-card p-2">
                  {def.options_json.map((opt) => {
                    const current = Array.isArray(val) ? (val as string[]) : [];
                    const checked = current.includes(opt);
                    return (
                      <label
                        key={opt}
                        className="inline-flex items-center gap-1.5 rounded border border-border bg-secondary/50 px-2 py-1 text-xs cursor-pointer"
                      >
                        <input
                          type="checkbox"
                          disabled={disabled}
                          checked={checked}
                          onChange={(e) => {
                            const next = e.target.checked
                              ? [...current, opt]
                              : current.filter((c) => c !== opt);
                            updateKey(def.field_key, next);
                          }}
                          className="h-3.5 w-3.5 rounded border-border accent-primary"
                        />
                        {opt}
                      </label>
                    );
                  })}
                </div>
              )}

              {err && <p className="text-xs text-status-overdue">{err}</p>}
            </div>
          );
        })}
      </div>
    </div>
  );
}
