"use client";

import { Check, Minus, Shield } from "lucide-react";
import { DEFAULT_TENANT_ID, DEV_PERSONAS } from "@/lib/api";
import { ALL_ROLES, RBAC_MATRIX, ROLE_LABELS } from "@/lib/rbac";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { useRole } from "@/components/domain/RoleContext";

export default function RbacSettingsPage() {
  const { persona, role, switchPersona } = useRole();

  return (
    <div className="space-y-5">
      <div>
        <h1 className="font-heading text-xl font-semibold text-foreground">
          Matriks Hak Akses (RBAC)
        </h1>
        <p className="text-sm text-muted-foreground">
          Konfigurasi izin 5 role utama dan kontrol header development sebelum JWT aktif.
        </p>
      </div>

      {/* Active Dev Auth Headers */}
      <Card>
        <CardHeader className="pb-3">
          <div className="flex items-center gap-2">
            <Shield className="h-4 w-4 text-brand-accent" />
            <CardTitle>Header Autentikasi Aktif (Mode Dev)</CardTitle>
          </div>
          <CardDescription>
            Setiap request dari API client menyertakan header berikut ke backend.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4 text-xs">
            <div className="rounded-md border border-border bg-secondary/40 p-3">
              <p className="text-muted-foreground">X-Tenant-ID</p>
              <p className="mt-1 truncate font-mono font-semibold text-foreground tabular-nums">
                {DEFAULT_TENANT_ID}
              </p>
            </div>
            <div className="rounded-md border border-border bg-secondary/40 p-3">
              <p className="text-muted-foreground">X-User-ID</p>
              <p className="mt-1 truncate font-mono font-semibold text-foreground tabular-nums">
                {persona.id}
              </p>
            </div>
            <div className="rounded-md border border-border bg-secondary/40 p-3">
              <p className="text-muted-foreground">X-User-Role</p>
              <p className="mt-1 font-mono font-semibold text-brand-accent">
                {role}
              </p>
            </div>
            <div className="rounded-md border border-border bg-secondary/40 p-3">
              <p className="text-muted-foreground">X-Platform</p>
              <p className="mt-1 font-mono font-semibold text-foreground">WEB</p>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            <span className="text-xs text-muted-foreground mr-1">Uji sebagai:</span>
            {DEV_PERSONAS.map((p) => (
              <Button
                key={p.id}
                size="sm"
                variant={p.role === role ? "default" : "outline"}
                onClick={() => switchPersona(p.id)}
              >
                {p.role}
              </Button>
            ))}
          </div>
        </CardContent>
      </Card>

      {/* Permission Matrix Table */}
      <Card className="overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="border-b border-border bg-secondary text-xs font-medium uppercase tracking-wider text-muted-foreground">
              <tr>
                <th className="px-4 py-2.5 text-left min-w-[240px]">Izin / Modul</th>
                <th className="px-3 py-2.5 text-left">Kelompok</th>
                {ALL_ROLES.map((r) => (
                  <th
                    key={r}
                    className={`px-3 py-2.5 text-center whitespace-nowrap ${
                      r === role ? "text-brand-accent font-semibold" : ""
                    }`}
                  >
                    <div>{r}</div>
                    <div className="text-[10px] font-normal normal-case text-muted-subtle">
                      {ROLE_LABELS[r]}
                    </div>
                  </th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-border">
              {RBAC_MATRIX.map((perm) => (
                <tr key={perm.key} className="hover:bg-secondary/40">
                  <td className="px-4 py-2.5">
                    <p className="font-medium text-foreground">{perm.label}</p>
                    <p className="text-xs text-muted-foreground">{perm.description}</p>
                  </td>
                  <td className="px-3 py-2.5">
                    <span className="rounded bg-secondary px-2 py-0.5 text-[11px] font-medium text-foreground">
                      {perm.group}
                    </span>
                  </td>
                  {ALL_ROLES.map((r) => {
                    const allowed = perm.roles[r];
                    return (
                      <td
                        key={r}
                        className={`px-3 py-2.5 text-center ${
                          r === role ? "bg-accent/50" : ""
                        }`}
                      >
                        {allowed ? (
                          <span className="inline-flex h-6 w-6 items-center justify-center rounded-full border border-status-available/30 bg-status-available-soft text-status-available">
                            <Check className="h-3.5 w-3.5 stroke-[2.5]" />
                          </span>
                        ) : (
                          <span className="inline-flex h-6 w-6 items-center justify-center rounded-full bg-secondary text-muted-subtle">
                            <Minus className="h-3.5 w-3.5" />
                          </span>
                        )}
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </Card>
    </div>
  );
}
