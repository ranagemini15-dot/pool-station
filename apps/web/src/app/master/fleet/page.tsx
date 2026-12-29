"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import {
  AlertCircle,
  CalendarClock,
  Edit3,
  HeartPulse,
  Plus,
  RefreshCw,
  Sparkles,
} from "lucide-react";
import {
  ApiClientError,
  applyStandardMaintenancePrograms,
  createFleetCard,
  createRentalVendor,
  createVehicle,
  createVehicleDocument,
  getFleetCards,
  getMaintenancePrograms,
  getPools,
  getReferences,
  getRentalVendors,
  getVehicleDocuments,
  getVehicles,
  updateVehicle,
  upsertCustomFieldValues,
} from "@/lib/api";
import type {
  CustomFieldDef,
  FleetCard,
  MaintenanceProgram,
  Pool,
  ReferenceItem,
  RentalVendor,
  Vehicle,
  VehicleCategory,
  VehicleDocument,
} from "@/lib/types";
import { cn, formatCurrencyIDR, formatNumberID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import {
  DynamicFieldRenderer,
  validateDynamicFields,
} from "@/components/domain/DynamicFieldRenderer";
import { VehicleMedicalHistoryDrawer } from "@/components/domain/VehicleMedicalHistoryDrawer";

type TabKey = "vehicles" | "maintenance" | "documents" | "cards" | "vendors";

function daysUntil(dateStr: string): number {
  const target = new Date(`${dateStr}T00:00:00`).getTime();
  const today = new Date().setHours(0, 0, 0, 0);
  return Math.ceil((target - today) / 86400000);
}

function FleetMasterContent() {
  const { can } = useRole();
  const canEdit = can("action:edit_master");

  const [tab, setTab] = React.useState<TabKey>("vehicles");
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [vendors, setVendors] = React.useState<RentalVendor[]>([]);
  const [docs, setDocs] = React.useState<Array<VehicleDocument & { plate: string }>>([]);
  const [cards, setCards] = React.useState<FleetCard[]>([]);
  const [programs, setPrograms] = React.useState<MaintenanceProgram[]>([]);
  const [pmRespFilter, setPmRespFilter] = React.useState("");
  const [pmOwnFilter, setPmOwnFilter] = React.useState("");
  const [medicalVehId, setMedicalVehId] = React.useState<string | null>(null);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [okMsg, setOkMsg] = React.useState<string | null>(null);

  // Vehicle modal state
  const [vehModal, setVehModal] = React.useState(false);
  const [editingVeh, setEditingVeh] = React.useState<Vehicle | null>(null);
  const [plate, setPlate] = React.useState("");
  const [brand, setBrand] = React.useState("");
  const [model, setModel] = React.useState("");
  const [category, setCategory] = React.useState<VehicleCategory>("MPV");
  const [ownership, setOwnership] = React.useState<"OWNED" | "RENTED">("OWNED");
  const [vehPoolId, setVehPoolId] = React.useState("");
  const [vehVendorId, setVehVendorId] = React.useState("");
  const [contractNo, setContractNo] = React.useState("");
  const [contractStart, setContractStart] = React.useState("");
  const [contractEnd, setContractEnd] = React.useState("");
  const [monthlyRent, setMonthlyRent] = React.useState("");
  const [kmQuota, setKmQuota] = React.useState("");
  const [serviceIntervalKm, setServiceIntervalKm] = React.useState("10000");
  const [nextServiceKm, setNextServiceKm] = React.useState("");
  const [nextServiceDate, setNextServiceDate] = React.useState("");
  const [vehStatus, setVehStatus] = React.useState("AVAILABLE");
  const [allowPersonal, setAllowPersonal] = React.useState(true);
  const [allowExternal, setAllowExternal] = React.useState(true);
  const [fuelRefs, setFuelRefs] = React.useState<ReferenceItem[]>([]);
  const [trackingOverride, setTrackingOverride] = React.useState<
    "DEFAULT" | "FORCE_ON" | "FORCE_OFF" | "HARDWARE_GPS"
  >("DEFAULT");
  const [tankCapacity, setTankCapacity] = React.useState("");
  const [baselineKml, setBaselineKml] = React.useState("");
  const [defaultFuelCode, setDefaultFuelCode] = React.useState("");
  const [annualFixedCost, setAnnualFixedCost] = React.useState("");
  const [monthlyDep, setMonthlyDep] = React.useState("");
  const [cfValues, setCfValues] = React.useState<Record<string, unknown>>({});
  const [cfDefs, setCfDefs] = React.useState<CustomFieldDef[]>([]);
  const [cfErrors, setCfErrors] = React.useState<Record<string, string>>({});

  // Document modal state
  const [docModal, setDocModal] = React.useState(false);
  const [docVehId, setDocVehId] = React.useState("");
  const [docType, setDocType] = React.useState<VehicleDocument["doc_type"]>("STNK_ANNUAL");
  const [docNo, setDocNo] = React.useState("");
  const [docExpiry, setDocExpiry] = React.useState("");
  const [docCost, setDocCost] = React.useState("0");

  // Card modal state
  const [cardModal, setCardModal] = React.useState(false);
  const [cardVehId, setCardVehId] = React.useState("");
  const [cardType, setCardType] = React.useState<"ETOLL" | "FUEL_CARD">("ETOLL");
  const [cardNo, setCardNo] = React.useState("");
  const [cardProvider, setCardProvider] = React.useState("Mandiri E-Money");
  const [cardBalance, setCardBalance] = React.useState("0");

  // Vendor modal state
  const [vendorModal, setVendorModal] = React.useState(false);
  const [vendorName, setVendorName] = React.useState("");
  const [vendorPic, setVendorPic] = React.useState("");
  const [vendorPhone, setVendorPhone] = React.useState("");

  const [saving, setSaving] = React.useState(false);
  const [formError, setFormError] = React.useState<string | null>(null);

  const loadAll = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vehRes, poolList, vendorList, cardList, pmList] = await Promise.all([
        getVehicles({ limit: 100 }),
        getPools(),
        getRentalVendors(),
        getFleetCards(),
        getMaintenancePrograms().catch(() => [] as MaintenanceProgram[]),
      ]);
      setVehicles(vehRes.items);
      setPools(poolList);
      setVendors(vendorList);
      setCards(cardList);
      setPrograms(pmList);
      getReferences({ category: "FUEL_TYPE", is_active: true })
        .then(setFuelRefs)
        .catch(() => setFuelRefs([]));

      const docArrays = await Promise.all(
        vehRes.items.map((v) =>
          getVehicleDocuments(v.id)
            .then((arr) => arr.map((d) => ({ ...d, plate: v.plate_number })))
            .catch(() => [])
        )
      );
      setDocs(docArrays.flat().sort((a, b) => a.expiry_date.localeCompare(b.expiry_date)));
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat master armada.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadAll();
  }, [loadAll]);

  const vehMap = React.useMemo(() => new Map(vehicles.map((v) => [v.id, v.plate_number])), [vehicles]);
  const poolMap = React.useMemo(() => new Map(pools.map((p) => [p.id, p.code])), [pools]);
  const vendorMap = React.useMemo(() => new Map(vendors.map((v) => [v.id, v.name])), [vendors]);

  const openCreateVehicle = () => {
    setEditingVeh(null);
    setPlate("");
    setBrand("");
    setModel("");
    setCategory("MPV");
    setOwnership("OWNED");
    setVehPoolId(pools[0]?.id ?? "");
    setVehVendorId("");
    setContractNo("");
    setContractStart("");
    setContractEnd("");
    setMonthlyRent("");
    setKmQuota("");
    setServiceIntervalKm("10000");
    setNextServiceKm("");
    setNextServiceDate("");
    setVehStatus("AVAILABLE");
    setAllowPersonal(true);
    setAllowExternal(true);
    setTrackingOverride("DEFAULT");
    setTankCapacity("");
    setBaselineKml("");
    setDefaultFuelCode("");
    setAnnualFixedCost("");
    setMonthlyDep("");
    setFormError(null);
    setVehModal(true);
  };

  const openEditVehicle = (v: Vehicle) => {
    setEditingVeh(v);
    setPlate(v.plate_number);
    setBrand(v.brand);
    setModel(v.model);
    setCategory(v.category);
    setOwnership(v.ownership_type);
    setVehPoolId(v.current_pool_id ?? "");
    setVehVendorId(v.vendor_id ?? "");
    setContractNo(v.contract_no ?? "");
    setContractStart(v.contract_start_date ?? "");
    setContractEnd(v.contract_end_date ?? "");
    setMonthlyRent(v.monthly_rental_cost ? String(v.monthly_rental_cost) : "");
    setKmQuota(v.km_quota_limit ? String(v.km_quota_limit) : "");
    setServiceIntervalKm(String(v.service_interval_km || 10000));
    setNextServiceKm(v.next_service_km ? String(v.next_service_km) : "");
    setNextServiceDate(v.next_service_date ?? "");
    setVehStatus(v.status);
    setAllowPersonal(v.allow_personal_trip);
    setAllowExternal(v.allow_external_driver);
    setTrackingOverride(v.tracking_override ?? "DEFAULT");
    setTankCapacity(v.tank_capacity_liters ? String(v.tank_capacity_liters) : "");
    setBaselineKml(v.baseline_km_per_liter ? String(v.baseline_km_per_liter) : "");
    setDefaultFuelCode(v.default_fuel_type_code ?? "");
    setAnnualFixedCost(v.annual_fixed_cost_idr ? String(v.annual_fixed_cost_idr) : "");
    setMonthlyDep(v.monthly_depreciation ? String(v.monthly_depreciation) : "");
    setFormError(null);
    setVehModal(true);
  };

  const saveVehicle = async (e: React.FormEvent) => {
    e.preventDefault();
    const errs = validateDynamicFields(cfDefs, cfValues);
    if (Object.keys(errs).length > 0) {
      setCfErrors(errs);
      return;
    }
    setCfErrors({});
    setSaving(true);
    setFormError(null);
    try {
      let savedId = editingVeh?.id;
      if (editingVeh) {
        await updateVehicle(editingVeh.id, {
          current_pool_id: vehPoolId || null,
          status: vehStatus,
          vendor_id: vehVendorId || null,
          contract_no: contractNo.trim() || null,
          contract_start_date: contractStart || null,
          contract_end_date: contractEnd || null,
          monthly_rental_cost: monthlyRent ? Number(monthlyRent) : undefined,
          km_quota_limit: kmQuota ? Number(kmQuota) : null,
          service_interval_km: serviceIntervalKm ? Number(serviceIntervalKm) : undefined,
          next_service_km: nextServiceKm ? Number(nextServiceKm) : null,
          next_service_date: nextServiceDate || null,
          allow_personal_trip: allowPersonal,
          allow_external_driver: allowExternal,
          tracking_override: trackingOverride,
          tank_capacity_liters: tankCapacity ? Number(tankCapacity) : null,
          baseline_km_per_liter: baselineKml ? Number(baselineKml) : null,
          default_fuel_type_code: defaultFuelCode || "",
          annual_fixed_cost_idr: annualFixedCost ? Number(annualFixedCost) : 0,
          monthly_depreciation: monthlyDep ? Number(monthlyDep) : undefined,
        });
      } else {
        const created = await createVehicle({
          plate_number: plate.trim().toUpperCase(),
          brand: brand.trim(),
          model: model.trim(),
          category,
          ownership_type: ownership,
          current_pool_id: vehPoolId || null,
          vendor_id: ownership === "RENTED" && vehVendorId ? vehVendorId : null,
          contract_no: ownership === "RENTED" && contractNo.trim() ? contractNo.trim() : null,
          contract_start_date: ownership === "RENTED" && contractStart ? contractStart : null,
          contract_end_date: ownership === "RENTED" && contractEnd ? contractEnd : null,
          monthly_rental_cost: ownership === "RENTED" && monthlyRent ? Number(monthlyRent) : undefined,
          monthly_depreciation: ownership === "OWNED" && monthlyDep ? Number(monthlyDep) : undefined,
          km_quota_limit: ownership === "RENTED" && kmQuota ? Number(kmQuota) : null,
          service_interval_km: serviceIntervalKm ? Number(serviceIntervalKm) : 10000,
          next_service_km: nextServiceKm ? Number(nextServiceKm) : null,
          next_service_date: nextServiceDate || null,
          status: vehStatus,
          allow_personal_trip: allowPersonal,
          allow_external_driver: allowExternal,
          tracking_override: trackingOverride,
          tank_capacity_liters: tankCapacity ? Number(tankCapacity) : null,
          baseline_km_per_liter: baselineKml ? Number(baselineKml) : null,
          default_fuel_type_code: defaultFuelCode || null,
          annual_fixed_cost_idr: annualFixedCost ? Number(annualFixedCost) : 0,
        });
        savedId = created.id;
      }
      if (savedId && cfDefs.length > 0 && Object.keys(cfValues).length > 0) {
        await upsertCustomFieldValues("VEHICLE", savedId, cfValues).catch(() => {});
      }
      setCfValues({});
      setVehModal(false);
      await loadAll();
    } catch (err) {
      setFormError(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan kendaraan.");
    } finally {
      setSaving(false);
    }
  };

  const saveDoc = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!docVehId || !docExpiry) {
      setFormError("Kendaraan dan tanggal jatuh tempo wajib diisi.");
      return;
    }
    setSaving(true);
    setFormError(null);
    try {
      await createVehicleDocument(docVehId, {
        doc_type: docType,
        doc_number: docNo.trim() || undefined,
        expiry_date: docExpiry,
        cost_amount: Number(docCost) || 0,
      });
      setDocModal(false);
      await loadAll();
    } catch (err) {
      setFormError(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan dokumen.");
    } finally {
      setSaving(false);
    }
  };

  const saveCard = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setFormError(null);
    try {
      await createFleetCard({
        vehicle_id: cardVehId || undefined,
        card_type: cardType,
        card_number: cardNo.trim(),
        provider: cardProvider.trim() || undefined,
        last_balance: Number(cardBalance) || 0,
      });
      setCardModal(false);
      await loadAll();
    } catch (err) {
      setFormError(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan kartu.");
    } finally {
      setSaving(false);
    }
  };

  const saveVendor = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setFormError(null);
    try {
      await createRentalVendor({
        name: vendorName.trim(),
        pic_name: vendorPic.trim() || undefined,
        pic_phone: vendorPhone.trim() || undefined,
      });
      setVendorModal(false);
      await loadAll();
    } catch (err) {
      setFormError(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan vendor.");
    } finally {
      setSaving(false);
    }
  };

  const vehicleColumns = React.useMemo<ColumnDef<Vehicle, unknown>[]>(
    () => [
      {
        accessorKey: "plate_number",
        header: "Plat",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-bold tabular-nums">{row.original.plate_number}</span>
        ),
      },
      {
        accessorKey: "model",
        header: "Unit",
        cell: ({ row }) => `${row.original.brand} ${row.original.model} (${row.original.category})`,
      },
      {
        accessorKey: "ownership_type",
        header: "Tipe",
        cell: ({ row }) => <StatusBadge status={row.original.ownership_type} showDot={false} />,
      },
      {
        id: "pool",
        header: "Pool",
        enableSorting: false,
        cell: ({ row }) =>
          row.original.current_pool_id ? poolMap.get(row.original.current_pool_id) ?? "-" : "-",
      },
      {
        accessorKey: "current_odometer_km",
        header: "Odometer",
        cell: ({ row }) => (
          <span className="font-mono text-xs tabular-nums">
            {formatNumberID(row.original.current_odometer_km)} km
          </span>
        ),
      },
      {
        id: "vendor",
        header: "Vendor / Kontrak",
        enableSorting: false,
        cell: ({ row }) =>
          row.original.ownership_type === "RENTED"
            ? `${row.original.vendor_id ? vendorMap.get(row.original.vendor_id) ?? "-" : "-"} (${row.original.contract_end_date || "-"})`
            : "-",
      },
      {
        accessorKey: "status",
        header: "Status",
        cell: ({ row }) => <StatusBadge status={row.original.status} />,
      },
      {
        id: "actions",
        header: "Aksi",
        enableSorting: false,
        cell: ({ row }) => (
          <div className="flex items-center gap-1">
            <Button
              size="sm"
              variant="outline-teal"
              onClick={() => setMedicalVehId(row.original.id)}
            >
              <HeartPulse className="h-3.5 w-3.5" />
              Rekam Medis
            </Button>
            {canEdit && (
              <Button size="sm" variant="ghost" onClick={() => openEditVehicle(row.original)}>
                <Edit3 className="h-3.5 w-3.5" />
                Edit
              </Button>
            )}
          </div>
        ),
      },
    ],
    [canEdit, poolMap, vendorMap]
  );

  const filteredPrograms = React.useMemo(() => {
    return programs.filter((p) => {
      if (pmRespFilter && p.responsibility !== pmRespFilter) return false;
      if (pmOwnFilter && p.ownership_type !== pmOwnFilter) return false;
      return true;
    });
  }, [programs, pmRespFilter, pmOwnFilter]);

  const pmStats = React.useMemo(() => {
    return {
      overdue: programs.filter((p) => p.computed_status === "OVERDUE").length,
      dueSoon: programs.filter((p) => p.computed_status === "DUE_SOON").length,
      coordinating: programs.filter((p) => p.computed_status === "VENDOR_COORDINATING").length,
      contractH60: programs.filter(
        (p) =>
          p.program_type === "CONTRACT_RENEWAL" &&
          (p.computed_status === "DUE_SOON" || p.computed_status === "OVERDUE")
      ).length,
    };
  }, [programs]);

  const pmColumns = React.useMemo<ColumnDef<MaintenanceProgram, unknown>[]>(
    () => [
      {
        accessorKey: "plate_number",
        header: "Unit",
        cell: ({ row }) => (
          <div>
            <p className="font-mono text-xs font-bold text-primary tabular-nums">
              {row.original.plate_number || "-"}
            </p>
            <p className="text-[11px] text-muted-foreground">
              {row.original.ownership_type} · {row.original.vehicle_name}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "title",
        header: "Program Perawatan / Kontrak",
        cell: ({ row }) => (
          <div className="space-y-0.5">
            <p className="text-xs font-semibold text-foreground">
              {row.original.title}
            </p>
            <p className="text-[10px] text-muted-foreground">
              {row.original.checklist_items.length} poin ceklis ·{" "}
              {row.original.cadence_type}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "responsibility",
        header: "Tanggung Jawab",
        cell: ({ row }) => (
          <div className="space-y-0.5">
            <span className="inline-flex rounded-full bg-accent px-2 py-0.5 text-[10px] font-semibold text-primary">
              {row.original.responsibility === "RENTAL_VENDOR"
                ? "Vendor Rental"
                : "Internal GA"}
            </span>
            {row.original.vendor_name && (
              <p className="text-[10px] text-muted-foreground">
                {row.original.vendor_name}
              </p>
            )}
          </div>
        ),
      },
      {
        id: "due",
        header: "Target Berikutnya",
        cell: ({ row }) => (
          <div className="text-xs font-mono tabular-nums">
            <p className="font-semibold text-foreground">
              {row.original.next_due_date || "-"}
            </p>
            {row.original.next_due_km ? (
              <p className="text-[10px] text-muted-foreground">
                {formatNumberID(row.original.next_due_km)} km
              </p>
            ) : null}
          </div>
        ),
      },
      {
        id: "status",
        header: "Status",
        cell: ({ row }) => {
          const st = row.original.computed_status;
          const badgeClass =
            st === "OVERDUE"
              ? "bg-status-overdue-soft text-status-overdue"
              : st === "DUE_SOON"
                ? "bg-status-due-soon-soft text-status-due-soon"
                : st === "VENDOR_COORDINATING"
                  ? "bg-status-booked-soft text-status-booked"
                  : "bg-status-available-soft text-status-available";
          return (
            <span
              className={cn(
                "inline-flex rounded-full px-2 py-0.5 text-[10px] font-semibold",
                badgeClass
              )}
            >
              {st}
            </span>
          );
        },
      },
      {
        id: "act",
        header: "Aksi",
        cell: ({ row }) => (
          <Button
            size="sm"
            variant="accent"
            onClick={() => setMedicalVehId(row.original.vehicle_id)}
          >
            <CalendarClock className="h-3.5 w-3.5" />
            Kerjakan / Detail
          </Button>
        ),
      },
    ],
    []
  );

  const docColumns = React.useMemo<ColumnDef<VehicleDocument & { plate: string }, unknown>[]>(
    () => [
      {
        accessorKey: "plate",
        header: "Unit",
        cell: ({ row }) => <span className="font-mono text-xs font-bold tabular-nums">{row.original.plate}</span>,
      },
      { accessorKey: "doc_type", header: "Jenis Dokumen" },
      {
        accessorKey: "doc_number",
        header: "No. Dokumen",
        cell: ({ row }) => <span className="font-mono text-xs">{row.original.doc_number || "-"}</span>,
      },
      {
        accessorKey: "expiry_date",
        header: "Jatuh Tempo",
        cell: ({ row }) => <span className="font-mono text-xs tabular-nums">{row.original.expiry_date}</span>,
      },
      {
        id: "due_status",
        header: "Status Tempo",
        enableSorting: false,
        cell: ({ row }) => {
          const left = daysUntil(row.original.expiry_date);
          if (left < 0) return <StatusBadge status="OVERDUE" label="Lewat Tempo" />;
          if (left <= 30) return <StatusBadge status="DUE_SOON" label={`H-${left}`} />;
          return <StatusBadge status="AVAILABLE" label="Aman" />;
        },
      },
      {
        accessorKey: "cost_amount",
        header: "Biaya",
        cell: ({ row }) => <span className="tabular-nums text-xs">{formatCurrencyIDR(row.original.cost_amount)}</span>,
      },
    ],
    []
  );

  const cardColumns = React.useMemo<ColumnDef<FleetCard, unknown>[]>(
    () => [
      {
        accessorKey: "card_number",
        header: "Nomor Kartu",
        cell: ({ row }) => <span className="font-mono text-xs font-semibold tabular-nums">{row.original.card_number}</span>,
      },
      { accessorKey: "card_type", header: "Tipe" },
      {
        accessorKey: "provider",
        header: "Provider",
        cell: ({ row }) => row.original.provider || "-",
      },
      {
        id: "veh",
        header: "Unit Terkait",
        enableSorting: false,
        cell: ({ row }) =>
          row.original.vehicle_id ? (
            <span className="font-mono text-xs tabular-nums">{vehMap.get(row.original.vehicle_id) ?? "-"}</span>
          ) : (
            "-"
          ),
      },
      {
        accessorKey: "last_balance",
        header: "Saldo Terakhir",
        cell: ({ row }) => <span className="font-mono text-xs font-semibold tabular-nums">{formatCurrencyIDR(row.original.last_balance)}</span>,
      },
    ],
    [vehMap]
  );

  const vendorColumns = React.useMemo<ColumnDef<RentalVendor, unknown>[]>(
    () => [
      {
        accessorKey: "name",
        header: "Nama Vendor",
        cell: ({ row }) => <span className="font-medium text-foreground">{row.original.name}</span>,
      },
      {
        accessorKey: "pic_name",
        header: "PIC",
        cell: ({ row }) => row.original.pic_name || "-",
      },
      {
        accessorKey: "pic_phone",
        header: "Telepon PIC",
        cell: ({ row }) => <span className="font-mono text-xs tabular-nums">{row.original.pic_phone || "-"}</span>,
      },
      {
        accessorKey: "emergency_phone",
        header: "Darurat",
        cell: ({ row }) => <span className="font-mono text-xs tabular-nums">{row.original.emergency_phone || "-"}</span>,
      },
      {
        accessorKey: "is_active",
        header: "Status",
        cell: ({ row }) => <StatusBadge status={row.original.is_active ? "ACTIVE" : "INACTIVE"} />,
      },
    ],
    []
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Master Armada, Dokumen & Vendor
          </h1>
          <p className="text-sm text-muted-foreground">
            Kelola unit OWNED/RENTED, dokumen STNK/KIR/Asuransi, kartu E-Toll/BBM, dan vendor rental.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadAll} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {canEdit && tab === "vehicles" && (
            <Button size="sm" variant="accent" onClick={openCreateVehicle}>
              <Plus className="h-3.5 w-3.5" />
              Tambah Unit
            </Button>
          )}
          {canEdit && tab === "documents" && (
            <Button
              size="sm"
              variant="accent"
              onClick={() => {
                setDocVehId(vehicles[0]?.id ?? "");
                setDocNo("");
                setDocExpiry("");
                setDocCost("0");
                setFormError(null);
                setDocModal(true);
              }}
            >
              <Plus className="h-3.5 w-3.5" />
              Tambah Dokumen
            </Button>
          )}
          {canEdit && tab === "cards" && (
            <Button
              size="sm"
              variant="accent"
              onClick={() => {
                setCardVehId(vehicles[0]?.id ?? "");
                setCardNo("");
                setCardBalance("0");
                setFormError(null);
                setCardModal(true);
              }}
            >
              <Plus className="h-3.5 w-3.5" />
              Tambah Kartu
            </Button>
          )}
          {canEdit && tab === "vendors" && (
            <Button
              size="sm"
              variant="accent"
              onClick={() => {
                setVendorName("");
                setVendorPic("");
                setVendorPhone("");
                setFormError(null);
                setVendorModal(true);
              }}
            >
              <Plus className="h-3.5 w-3.5" />
              Tambah Vendor
            </Button>
          )}
        </div>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-2 border-b border-border pb-2">
        {(
          [
            ["vehicles", `Unit Kendaraan (${vehicles.length})`],
            ["maintenance", `Perawatan & Kontrak (${programs.length})`],
            ["documents", `Dokumen Legal (${docs.length})`],
            ["cards", `Kartu Armada (${cards.length})`],
            ["vendors", `Vendor Rental (${vendors.length})`],
          ] as Array<[TabKey, string]>
        ).map(([k, label]) => (
          <Button
            key={k}
            size="sm"
            variant={tab === k ? "default" : "ghost"}
            onClick={() => setTab(k)}
          >
            {label}
          </Button>
        ))}
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {okMsg && (
        <div className="rounded-md border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-sm font-medium text-status-available">
          {okMsg}
        </div>
      )}

      {tab === "vehicles" && <DataTable columns={vehicleColumns} data={vehicles} loading={loading} />}
      {tab === "maintenance" && (
        <div className="space-y-4">
          <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
            <Card className="p-3.5">
              <p className="text-xs text-muted-foreground">Terlewat (Overdue)</p>
              <p className="mt-1 font-heading text-2xl font-bold text-status-overdue tabular-nums">
                {pmStats.overdue}
              </p>
            </Card>
            <Card className="p-3.5">
              <p className="text-xs text-muted-foreground">Segera (Due Soon)</p>
              <p className="mt-1 font-heading text-2xl font-bold text-status-due-soon tabular-nums">
                {pmStats.dueSoon}
              </p>
            </Card>
            <Card className="p-3.5">
              <p className="text-xs text-muted-foreground">Koordinasi Vendor Rental</p>
              <p className="mt-1 font-heading text-2xl font-bold text-status-booked tabular-nums">
                {pmStats.coordinating}
              </p>
            </Card>
            <Card className="p-3.5">
              <p className="text-xs text-muted-foreground">Kontrak Rental H-60</p>
              <p className="mt-1 font-heading text-2xl font-bold text-primary tabular-nums">
                {pmStats.contractH60}
              </p>
            </Card>
          </div>

          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap gap-2">
              <Select
                className="h-9 w-48 text-xs"
                value={pmRespFilter}
                onChange={(e) => setPmRespFilter(e.target.value)}
              >
                <option value="">Semua Tanggung Jawab</option>
                <option value="INTERNAL_GA">Internal GA</option>
                <option value="RENTAL_VENDOR">Vendor Rental</option>
              </Select>
              <Select
                className="h-9 w-40 text-xs"
                value={pmOwnFilter}
                onChange={(e) => setPmOwnFilter(e.target.value)}
              >
                <option value="">Semua Kepemilikan</option>
                <option value="OWNED">OWNED</option>
                <option value="RENTED">RENTED</option>
              </Select>
            </div>
            {canEdit && (
              <Button
                size="sm"
                variant="outline-teal"
                disabled={saving || vehicles.length === 0}
                onClick={async () => {
                  setSaving(true);
                  setErrorMsg(null);
                  try {
                    await Promise.all(
                      vehicles.map((v) => applyStandardMaintenancePrograms(v.id))
                    );
                    setOkMsg(
                      "Paket ceklis perawatan standar (Oli, Servis, Ban, Bulanan/Tahunan & Kontrak Rental) diterapkan ke seluruh armada."
                    );
                    await loadAll();
                  } catch (err) {
                    setErrorMsg(
                      err instanceof ApiClientError
                        ? err.message
                        : "Gagal menerapkan paket standar."
                    );
                  } finally {
                    setSaving(false);
                  }
                }}
              >
                <Sparkles className="h-3.5 w-3.5" />
                Terapkan Standar ke Semua Unit
              </Button>
            )}
          </div>

          <DataTable
            columns={pmColumns}
            data={filteredPrograms}
            loading={loading}
            emptyMessage="Belum ada jadwal perawatan rutin. Klik Terapkan Standar ke Semua Unit."
          />
        </div>
      )}
      {tab === "documents" && <DataTable columns={docColumns} data={docs} loading={loading} emptyMessage="Belum ada dokumen legal tercatat." />}
      {tab === "cards" && <DataTable columns={cardColumns} data={cards} loading={loading} emptyMessage="Belum ada kartu E-Toll / BBM." />}
      {tab === "vendors" && <DataTable columns={vendorColumns} data={vendors} loading={loading} emptyMessage="Belum ada vendor rental." />}

      {/* Vehicle Drawer */}
      <DrawerModal
        open={vehModal}
        onClose={() => setVehModal(false)}
        title={editingVeh ? `Edit ${editingVeh.plate_number}` : "Tambah Unit Kendaraan"}
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setVehModal(false)}>Batal</Button>
            <Button type="submit" form="master-veh-form" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan"}
            </Button>
          </>
        }
      >
        <form id="master-veh-form" onSubmit={saveVehicle} className="space-y-3.5">
          {formError && <p className="rounded bg-status-overdue-soft p-2.5 text-xs text-status-overdue">{formError}</p>}
          {!editingVeh && (
            <>
              <div className="space-y-1">
                <Label>Plat Nomor</Label>
                <Input value={plate} onChange={(e) => setPlate(e.target.value)} placeholder="D 2026 SYG" required />
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1">
                  <Label>Merek</Label>
                  <Input value={brand} onChange={(e) => setBrand(e.target.value)} placeholder="Toyota" required />
                </div>
                <div className="space-y-1">
                  <Label>Model</Label>
                  <Input value={model} onChange={(e) => setModel(e.target.value)} placeholder="Innova Zenix" required />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1">
                  <Label>Kategori</Label>
                  <Select value={category} onChange={(e) => setCategory(e.target.value as VehicleCategory)}>
                    {["MPV", "SUV", "SEDAN", "PICKUP", "BOX", "MOTORCYCLE", "EV"].map((c) => (
                      <option key={c} value={c}>{c}</option>
                    ))}
                  </Select>
                </div>
                <div className="space-y-1">
                  <Label>Kepemilikan</Label>
                  <Select value={ownership} onChange={(e) => setOwnership(e.target.value as "OWNED" | "RENTED")}>
                    <option value="OWNED">OWNED</option>
                    <option value="RENTED">RENTED</option>
                  </Select>
                </div>
              </div>
            </>
          )}
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1">
              <Label>Pool</Label>
              <Select value={vehPoolId} onChange={(e) => setVehPoolId(e.target.value)}>
                <option value="">-- Pilih Pool --</option>
                {pools.map((p) => (
                  <option key={p.id} value={p.id}>{p.code}</option>
                ))}
              </Select>
            </div>
            <div className="space-y-1">
              <Label>Status</Label>
              <Select value={vehStatus} onChange={(e) => setVehStatus(e.target.value)}>
                {["AVAILABLE", "DUE_SOON", "BOOKED", "IN_USE", "MAINTENANCE", "OVERDUE", "OUT_OF_SERVICE"].map((s) => (
                  <option key={s} value={s}>{s}</option>
                ))}
              </Select>
            </div>
          </div>
          <div className="grid grid-cols-3 gap-2.5">
            <div className="space-y-1">
              <Label>Interval Servis (KM)</Label>
              <Input type="number" min={1000} className="font-mono tabular-nums" value={serviceIntervalKm} onChange={(e) => setServiceIntervalKm(e.target.value)} />
            </div>
            <div className="space-y-1">
              <Label>Servis Berikut (KM)</Label>
              <Input type="number" min={0} className="font-mono tabular-nums" value={nextServiceKm} onChange={(e) => setNextServiceKm(e.target.value)} placeholder="Opsional" />
            </div>
            <div className="space-y-1">
              <Label>Jadwal Servis</Label>
              <Input type="date" value={nextServiceDate} onChange={(e) => setNextServiceDate(e.target.value)} />
            </div>
          </div>
          {ownership === "RENTED" && (
            <div className="space-y-3 rounded-lg border border-status-booked/30 bg-status-booked-soft p-3">
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1">
                  <Label>Vendor Rental</Label>
                  <Select value={vehVendorId} onChange={(e) => setVehVendorId(e.target.value)}>
                    <option value="">-- Pilih Vendor --</option>
                    {vendors.map((v) => (
                      <option key={v.id} value={v.id}>{v.name}</option>
                    ))}
                  </Select>
                </div>
                <div className="space-y-1">
                  <Label>No. Kontrak</Label>
                  <Input value={contractNo} onChange={(e) => setContractNo(e.target.value)} placeholder="PO-RNT-..." />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1">
                  <Label>Mulai Kontrak</Label>
                  <Input type="date" value={contractStart} onChange={(e) => setContractStart(e.target.value)} />
                </div>
                <div className="space-y-1">
                  <Label>Akhir Kontrak</Label>
                  <Input type="date" value={contractEnd} onChange={(e) => setContractEnd(e.target.value)} />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="space-y-1">
                  <Label>Biaya Sewa / Bulan (Rp)</Label>
                  <Input type="number" min={0} className="font-mono tabular-nums" value={monthlyRent} onChange={(e) => setMonthlyRent(e.target.value)} />
                </div>
                <div className="space-y-1">
                  <Label>Kuota KM Kontrak</Label>
                  <Input type="number" min={0} className="font-mono tabular-nums" value={kmQuota} onChange={(e) => setKmQuota(e.target.value)} placeholder="Contoh: 100000" />
                </div>
              </div>
            </div>
          )}
          <div className="space-y-3 rounded-lg border border-primary/20 bg-accent/30 p-3">
            <p className="text-[11px] font-bold text-primary">
              Tracking GPS, Kapasitas Tangki &amp; Biaya Tetap True TCO
            </p>
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label className="text-[11px]">Override Tracking GPS</Label>
                <Select
                  value={trackingOverride}
                  onChange={(e) =>
                    setTrackingOverride(
                      e.target.value as
                        | "DEFAULT"
                        | "FORCE_ON"
                        | "FORCE_OFF"
                        | "HARDWARE_GPS"
                    )
                  }
                >
                  <option value="DEFAULT">DEFAULT (Ikuti Policy)</option>
                  <option value="FORCE_ON">FORCE_ON (Wajib GPS)</option>
                  <option value="FORCE_OFF">FORCE_OFF (Nonaktif)</option>
                  <option value="HARDWARE_GPS">HARDWARE_GPS</option>
                </Select>
              </div>
              <div className="space-y-1">
                <Label className="text-[11px]">BBM Default</Label>
                <Select
                  value={defaultFuelCode}
                  onChange={(e) => setDefaultFuelCode(e.target.value)}
                >
                  <option value="">-- Belum Diatur --</option>
                  {fuelRefs.map((r) => (
                    <option key={r.id} value={r.code}>
                      {r.label}
                    </option>
                  ))}
                </Select>
              </div>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label className="text-[11px]">Kapasitas Tangki (Liter)</Label>
                <Input
                  type="number"
                  step="0.1"
                  min={0}
                  className="font-mono tabular-nums"
                  value={tankCapacity}
                  onChange={(e) => setTankCapacity(e.target.value)}
                  placeholder="Contoh: 60"
                />
              </div>
              <div className="space-y-1">
                <Label className="text-[11px]">Baseline Efisiensi (km/L)</Label>
                <Input
                  type="number"
                  step="0.1"
                  min={0}
                  className="font-mono tabular-nums"
                  value={baselineKml}
                  onChange={(e) => setBaselineKml(e.target.value)}
                  placeholder="Contoh: 11.5"
                />
              </div>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1">
                <Label className="text-[11px]">Pajak/STNK/Asuransi / Thn (Rp)</Label>
                <Input
                  type="number"
                  min={0}
                  className="font-mono tabular-nums"
                  value={annualFixedCost}
                  onChange={(e) => setAnnualFixedCost(e.target.value)}
                  placeholder="Contoh: 6000000"
                />
              </div>
              {ownership === "OWNED" && (
                <div className="space-y-1">
                  <Label className="text-[11px]">Penyusutan / Bulan (Rp)</Label>
                  <Input
                    type="number"
                    min={0}
                    className="font-mono tabular-nums"
                    value={monthlyDep}
                    onChange={(e) => setMonthlyDep(e.target.value)}
                    placeholder="Contoh: 3000000"
                  />
                </div>
              )}
            </div>
          </div>

          <div className="space-y-2 pt-1 text-xs">
            <label className="flex items-center gap-2 cursor-pointer">
              <input type="checkbox" checked={allowPersonal} onChange={(e) => setAllowPersonal(e.target.checked)} className="h-4 w-4 accent-primary" />
              Izinkan perjalanan PRIBADI
            </label>
            <label className="flex items-center gap-2 cursor-pointer">
              <input type="checkbox" checked={allowExternal} onChange={(e) => setAllowExternal(e.target.checked)} className="h-4 w-4 accent-primary" />
              Izinkan EXTERNAL_DRIVER
            </label>
          </div>
          <DynamicFieldRenderer
            entityType="VEHICLE"
            entityId={editingVeh?.id}
            values={cfValues}
            onChange={setCfValues}
            onDefsLoaded={setCfDefs}
            errors={cfErrors}
          />
        </form>
      </DrawerModal>

      {/* Document Drawer */}
      <DrawerModal
        open={docModal}
        onClose={() => setDocModal(false)}
        title="Tambah Dokumen Legal"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setDocModal(false)}>Batal</Button>
            <Button type="submit" form="master-doc-form" disabled={saving}>Simpan</Button>
          </>
        }
      >
        <form id="master-doc-form" onSubmit={saveDoc} className="space-y-3.5">
          {formError && <p className="rounded bg-status-overdue-soft p-2.5 text-xs text-status-overdue">{formError}</p>}
          <div className="space-y-1">
            <Label>Kendaraan</Label>
            <Select value={docVehId} onChange={(e) => setDocVehId(e.target.value)} required>
              {vehicles.map((v) => <option key={v.id} value={v.id}>{v.plate_number} — {v.model}</option>)}
            </Select>
          </div>
          <div className="space-y-1">
            <Label>Jenis Dokumen</Label>
            <Select value={docType} onChange={(e) => setDocType(e.target.value as VehicleDocument["doc_type"])}>
              {["STNK_ANNUAL", "STNK_5YEAR", "KIR", "INSURANCE", "TAX", "CONTRACT"].map((d) => (
                <option key={d} value={d}>{d}</option>
              ))}
            </Select>
          </div>
          <div className="space-y-1">
            <Label>Nomor Dokumen</Label>
            <Input value={docNo} onChange={(e) => setDocNo(e.target.value)} placeholder="STNK-..." />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1">
              <Label>Tanggal Jatuh Tempo</Label>
              <Input type="date" value={docExpiry} onChange={(e) => setDocExpiry(e.target.value)} required />
            </div>
            <div className="space-y-1">
              <Label>Biaya (Rp)</Label>
              <Input type="number" min={0} className="font-mono tabular-nums" value={docCost} onChange={(e) => setDocCost(e.target.value)} />
            </div>
          </div>
        </form>
      </DrawerModal>

      {/* Fleet Card Drawer */}
      <DrawerModal
        open={cardModal}
        onClose={() => setCardModal(false)}
        title="Tambah Kartu Armada"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setCardModal(false)}>Batal</Button>
            <Button type="submit" form="master-card-form" disabled={saving}>Simpan</Button>
          </>
        }
      >
        <form id="master-card-form" onSubmit={saveCard} className="space-y-3.5">
          {formError && <p className="rounded bg-status-overdue-soft p-2.5 text-xs text-status-overdue">{formError}</p>}
          <div className="space-y-1">
            <Label>Tipe Kartu</Label>
            <Select value={cardType} onChange={(e) => setCardType(e.target.value as "ETOLL" | "FUEL_CARD")}>
              <option value="ETOLL">ETOLL</option>
              <option value="FUEL_CARD">FUEL_CARD</option>
            </Select>
          </div>
          <div className="space-y-1">
            <Label>Nomor Kartu</Label>
            <Input className="font-mono tabular-nums" value={cardNo} onChange={(e) => setCardNo(e.target.value)} required />
          </div>
          <div className="space-y-1">
            <Label>Provider</Label>
            <Input value={cardProvider} onChange={(e) => setCardProvider(e.target.value)} />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1">
              <Label>Unit Terkait</Label>
              <Select value={cardVehId} onChange={(e) => setCardVehId(e.target.value)}>
                <option value="">-- Tidak Terikat --</option>
                {vehicles.map((v) => <option key={v.id} value={v.id}>{v.plate_number}</option>)}
              </Select>
            </div>
            <div className="space-y-1">
              <Label>Saldo Awal (Rp)</Label>
              <Input type="number" min={0} className="font-mono tabular-nums" value={cardBalance} onChange={(e) => setCardBalance(e.target.value)} />
            </div>
          </div>
        </form>
      </DrawerModal>

      {/* Vendor Drawer */}
      <DrawerModal
        open={vendorModal}
        onClose={() => setVendorModal(false)}
        title="Tambah Vendor Rental"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setVendorModal(false)}>Batal</Button>
            <Button type="submit" form="master-vendor-form" disabled={saving}>Simpan</Button>
          </>
        }
      >
        <form id="master-vendor-form" onSubmit={saveVendor} className="space-y-3.5">
          {formError && <p className="rounded bg-status-overdue-soft p-2.5 text-xs text-status-overdue">{formError}</p>}
          <div className="space-y-1">
            <Label>Nama Vendor</Label>
            <Input value={vendorName} onChange={(e) => setVendorName(e.target.value)} required />
          </div>
          <div className="space-y-1">
            <Label>Nama PIC</Label>
            <Input value={vendorPic} onChange={(e) => setVendorPic(e.target.value)} />
          </div>
          <div className="space-y-1">
            <Label>Telepon PIC</Label>
            <Input value={vendorPhone} onChange={(e) => setVendorPhone(e.target.value)} />
          </div>
        </form>
      </DrawerModal>
      <VehicleMedicalHistoryDrawer
        vehicleId={medicalVehId}
        onClose={() => setMedicalVehId(null)}
        onUpdated={loadAll}
        canManage={canEdit}
      />
    </div>
  );
}

export default function MasterFleetPage() {
  return (
    <RouteGuard permission="view:master">
      <FleetMasterContent />
    </RouteGuard>
  );
}
