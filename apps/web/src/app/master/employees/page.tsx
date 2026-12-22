"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, RefreshCw, Search } from "lucide-react";
import {
  ApiClientError,
  getDriverSchedules,
  getEmployees,
} from "@/lib/api";
import type { DriverScheduleView, Employee } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard } from "@/components/domain/RoleContext";

function simStatus(expiry?: string): { status: string; label: string } {
  if (!expiry) return { status: "OUT_OF_SERVICE", label: "Tanpa SIM" };
  const left = Math.ceil(
    (new Date(`${expiry}T00:00:00`).getTime() - new Date().setHours(0, 0, 0, 0)) /
      86400000
  );
  if (left < 0) return { status: "EXPIRED", label: "SIM Kadaluarsa" };
  if (left <= 30) return { status: "DUE_SOON", label: `Exp H-${left}` };
  return { status: "AVAILABLE", label: `Aktif (${expiry})` };
}

function EmployeesMasterContent() {
  const [tab, setTab] = React.useState<"employees" | "schedules">("employees");
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [schedules, setSchedules] = React.useState<DriverScheduleView[]>([]);
  const [search, setSearch] = React.useState("");
  const [roleFilter, setRoleFilter] = React.useState("");
  const [schedType, setSchedType] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [empRes, schedRes] = await Promise.all([
        getEmployees({ role: roleFilter || undefined, limit: 100 }),
        getDriverSchedules({ schedule_type: schedType || undefined, limit: 100 }),
      ]);
      setEmployees(empRes.items);
      setSchedules(schedRes.items);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError ? err.message : "Gagal memuat data karyawan."
      );
    } finally {
      setLoading(false);
    }
  }, [roleFilter, schedType]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const filteredEmployees = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return employees;
    return employees.filter(
      (e) =>
        e.full_name.toLowerCase().includes(q) ||
        e.employee_id.toLowerCase().includes(q) ||
        e.email.toLowerCase().includes(q)
    );
  }, [employees, search]);

  const empColumns = React.useMemo<ColumnDef<Employee, unknown>[]>(
    () => [
      {
        accessorKey: "employee_id",
        header: "NIP / ID",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-semibold tabular-nums">
            {row.original.employee_id}
          </span>
        ),
      },
      {
        accessorKey: "full_name",
        header: "Nama & Email",
        cell: ({ row }) => (
          <div>
            <p className="font-medium text-foreground">{row.original.full_name}</p>
            <p className="text-xs text-muted-foreground">{row.original.email}</p>
          </div>
        ),
      },
      {
        accessorKey: "department",
        header: "Departemen",
        cell: ({ row }) => row.original.department || "-",
      },
      {
        accessorKey: "role",
        header: "Role",
        cell: ({ row }) => (
          <span className="rounded bg-secondary px-2 py-0.5 font-mono text-[11px] font-semibold text-foreground">
            {row.original.role}
          </span>
        ),
      },
      {
        id: "sim",
        header: "Status SIM",
        enableSorting: false,
        cell: ({ row }) => {
          const s = simStatus(row.original.sim_expiry_date);
          return <StatusBadge status={s.status} label={s.label} />;
        },
      },
      {
        accessorKey: "status",
        header: "Status HRIS",
        cell: ({ row }) => <StatusBadge status={row.original.status} />,
      },
    ],
    []
  );

  const schedColumns = React.useMemo<ColumnDef<DriverScheduleView, unknown>[]>(
    () => [
      {
        accessorKey: "driver_name",
        header: "Supir",
        cell: ({ row }) => (
          <div>
            <p className="font-medium text-foreground">{row.original.driver_name}</p>
            <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
              {row.original.employee_id} · {row.original.sim_type || "SIM A"}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "schedule_type",
        header: "Tipe Jadwal",
        cell: ({ row }) => <StatusBadge status={row.original.schedule_type} />,
      },
      {
        accessorKey: "start_time",
        header: "Mulai",
        cell: ({ row }) => (
          <span className="font-mono text-xs tabular-nums">
            {formatDateTimeID(row.original.start_time)}
          </span>
        ),
      },
      {
        accessorKey: "end_time",
        header: "Selesai",
        cell: ({ row }) => (
          <span className="font-mono text-xs tabular-nums">
            {formatDateTimeID(row.original.end_time)}
          </span>
        ),
      },
      {
        accessorKey: "hris_ref_id",
        header: "Ref HRIS",
        cell: ({ row }) => (
          <span className="font-mono text-xs text-muted-foreground">
            {row.original.hris_ref_id || "-"}
          </span>
        ),
      },
      {
        accessorKey: "notes",
        header: "Catatan",
        cell: ({ row }) => (
          <span className="text-xs text-muted-foreground">{row.original.notes || "-"}</span>
        ),
      },
    ],
    []
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Karyawan, Status SIM & Jadwal Supir HRIS
          </h1>
          <p className="text-sm text-muted-foreground">
            Cache lokal sinkronisasi HRIS (read-only) untuk validasi SIM dan jadwal SHIFT/LEAVE.
          </p>
        </div>
        <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
          <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          Muat Ulang
        </Button>
      </div>

      <div className="flex gap-2 border-b border-border pb-2">
        <Button
          size="sm"
          variant={tab === "employees" ? "default" : "ghost"}
          onClick={() => setTab("employees")}
        >
          Karyawan & SIM ({employees.length})
        </Button>
        <Button
          size="sm"
          variant={tab === "schedules" ? "default" : "ghost"}
          onClick={() => setTab("schedules")}
        >
          Jadwal SHIFT / LEAVE ({schedules.length})
        </Button>
      </div>

      <Card className="p-4">
        {tab === "employees" ? (
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
            <div className="space-y-1 sm:col-span-2">
              <Label htmlFor="emp-search">Cari Nama / NIP / Email</Label>
              <div className="relative">
                <Search className="absolute left-2.5 top-2.5 h-4 w-4 text-muted-subtle" />
                <Input
                  id="emp-search"
                  className="pl-8"
                  placeholder="Mis. Asep atau EMP-0006..."
                  value={search}
                  onChange={(e) => setSearch(e.target.value)}
                />
              </div>
            </div>
            <div className="space-y-1">
              <Label htmlFor="emp-role">Filter Role</Label>
              <Select id="emp-role" value={roleFilter} onChange={(e) => setRoleFilter(e.target.value)}>
                <option value="">Semua Role</option>
                {["SUPER_ADMIN", "ADMIN_GA", "APPROVER", "SECURITY", "DRIVER", "USER"].map((r) => (
                  <option key={r} value={r}>{r}</option>
                ))}
              </Select>
            </div>
          </div>
        ) : (
          <div className="max-w-xs space-y-1">
            <Label htmlFor="sched-type">Filter Tipe Jadwal</Label>
            <Select id="sched-type" value={schedType} onChange={(e) => setSchedType(e.target.value)}>
              <option value="">Semua Tipe</option>
              {["SHIFT", "LEAVE", "SICK", "PERMIT", "OFF"].map((t) => (
                <option key={t} value={t}>{t}</option>
              ))}
            </Select>
          </div>
        )}
      </Card>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {tab === "employees" ? (
        <DataTable columns={empColumns} data={filteredEmployees} loading={loading} />
      ) : (
        <DataTable
          columns={schedColumns}
          data={schedules}
          loading={loading}
          emptyMessage="Belum ada jadwal supir tersinkronisasi dari HRIS."
        />
      )}
    </div>
  );
}

export default function MasterEmployeesPage() {
  return (
    <RouteGuard permission="view:master">
      <EmployeesMasterContent />
    </RouteGuard>
  );
}
