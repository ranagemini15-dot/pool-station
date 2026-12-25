"use client";

import * as React from "react";
import Link from "next/link";
import { ArrowLeft, Printer } from "lucide-react";
import type {
  BookingPrintPayload,
  PrintDocType,
} from "@/lib/bookingDocumentsApi";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";

interface BookingPrintSheetProps {
  payload: BookingPrintPayload;
  onChangeDocType?: (nextType: PrintDocType) => void;
}

function fmtDateTime(iso?: string | null) {
  if (!iso) return "-";
  return new Date(iso).toLocaleString("id-ID", {
    day: "2-digit",
    month: "short",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

export function BookingPrintSheet({
  payload,
  onChangeDocType,
}: BookingPrintSheetProps) {
  const [paperMode, setPaperMode] = React.useState<"A4" | "THERMAL_80">(
    payload.document_type === "GATE_PASS" ? "THERMAL_80" : "A4"
  );

  React.useEffect(() => {
    setPaperMode(payload.document_type === "GATE_PASS" ? "THERMAL_80" : "A4");
  }, [payload.document_type]);

  const isThermal = paperMode === "THERMAL_80";
  const allowWaiver =
    payload.booking.trip_purpose === "PRIBADI" ||
    payload.driver.driver_mode === "EXTERNAL_DRIVER";

  return (
    <div className="space-y-4">
      {/* Toolbar kontrol cetak (otomatis tersembunyi saat print) */}
      <div className="no-print flex flex-wrap items-center justify-between gap-3 rounded-xl border border-border bg-card p-3">
        <div className="flex flex-wrap items-center gap-2">
          <Link href="/bookings">
            <Button type="button" size="sm" variant="outline">
              <ArrowLeft className="h-3.5 w-3.5" />
              Kembali
            </Button>
          </Link>

          {onChangeDocType && (
            <div className="flex flex-wrap items-center gap-1 rounded-md border border-border bg-secondary/40 p-1">
              <Button
                type="button"
                size="sm"
                variant={
                  payload.document_type === "SURAT_JALAN" ? "default" : "ghost"
                }
                onClick={() => onChangeDocType("SURAT_JALAN")}
              >
                Surat Jalan
              </Button>
              <Button
                type="button"
                size="sm"
                variant={
                  payload.document_type === "GATE_PASS" ? "default" : "ghost"
                }
                onClick={() => onChangeDocType("GATE_PASS")}
              >
                Gate Pass Security
              </Button>
              {allowWaiver && (
                <Button
                  type="button"
                  size="sm"
                  variant={
                    payload.document_type === "WAIVER" ? "default" : "ghost"
                  }
                  onClick={() => onChangeDocType("WAIVER")}
                >
                  Waiver Fisik
                </Button>
              )}
            </div>
          )}
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <Button
            type="button"
            size="sm"
            variant={paperMode === "A4" ? "default" : "outline"}
            onClick={() => setPaperMode("A4")}
          >
            Format A4 / A5
          </Button>
          {payload.document_type === "GATE_PASS" && (
            <Button
              type="button"
              size="sm"
              variant={paperMode === "THERMAL_80" ? "default" : "outline"}
              onClick={() => setPaperMode("THERMAL_80")}
            >
              Thermal 80mm
            </Button>
          )}
          <Button type="button" size="sm" onClick={() => window.print()}>
            <Printer className="h-3.5 w-3.5" />
            Cetak / Simpan PDF
          </Button>
        </div>
      </div>

      {/* Kanvas dokumen resmi */}
      <article
        className={cn(
          "mx-auto rounded-xl border border-border bg-card text-foreground print:rounded-none print:border-0",
          isThermal
            ? "print-thermal-80mm max-w-[330px] p-4 font-mono text-xs"
            : "max-w-[794px] p-8 text-sm"
        )}
      >
        <header
          className={cn(
            "border-b-2 border-foreground pb-3",
            isThermal
              ? "space-y-1 text-center"
              : "flex items-start justify-between gap-4"
          )}
        >
          <div>
            <p className="font-heading text-base font-bold uppercase tracking-tight">
              {payload.tenant.name}
            </p>
            <p className="text-xs text-muted-foreground">
              {payload.tenant.pool_name} · Hotline GA:{" "}
              {payload.tenant.emergency_phone}
            </p>
          </div>
          <div className={cn(!isThermal && "text-right")}>
            <p className="font-heading text-sm font-bold uppercase text-primary print:text-foreground">
              {payload.document_type === "GATE_PASS"
                ? "SLIP GATE PASS SECURITY"
                : payload.document_type === "WAIVER"
                  ? "SURAT PERNYATAAN TANGGUNG JAWAB"
                  : "SURAT JALAN KENDARAAN"}
            </p>
            <p className="font-mono text-xs tabular-nums">
              {payload.document_number}
            </p>
          </div>
        </header>

        {/* Identitas Booking + QR Validasi */}
        <section
          className={cn(
            "mt-4 gap-4 border-b border-border pb-4",
            isThermal ? "space-y-3" : "grid grid-cols-3 items-center"
          )}
        >
          <div className={cn(!isThermal && "col-span-2", "space-y-1.5")}>
            <div className="flex justify-between gap-2">
              <span className="text-muted-foreground">Kode Booking</span>
              <span className="font-mono font-semibold tabular-nums">
                {payload.booking.booking_code}
              </span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-muted-foreground">Status Sistem</span>
              <span className="font-semibold">{payload.booking.status}</span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-muted-foreground">Plat Nomor</span>
              <span className="font-heading text-base font-bold tabular-nums">
                {payload.vehicle.plate_number}
              </span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-muted-foreground">Unit</span>
              <span className="text-right font-medium">
                {payload.vehicle.brand_model} ({payload.vehicle.ownership_type})
              </span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-muted-foreground">Odometer Terakhir</span>
              <span className="font-mono tabular-nums">
                {payload.vehicle.last_odometer_km.toLocaleString("id-ID")} km
              </span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-muted-foreground">Jadwal</span>
              <span className="text-right font-mono text-xs tabular-nums">
                {fmtDateTime(payload.booking.start_time)} –{" "}
                {fmtDateTime(payload.booking.end_time)}
              </span>
            </div>
          </div>

          <div className="flex flex-col items-center justify-center rounded-lg border border-border p-2.5">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img
              src={payload.qr_image_data_url}
              alt={`QR Validasi ${payload.booking.booking_code}`}
              className="h-24 w-24 object-contain"
            />
            <span className="mt-1 font-mono text-[10px] text-muted-foreground tabular-nums">
              {payload.qr_verify_token}
            </span>
            <span className="text-[10px] text-muted-foreground">
              Scan Validasi Pos Security
            </span>
          </div>
        </section>

        {/* Data Pemohon, Pengemudi & Tujuan */}
        <section
          className={cn(
            "mt-4 gap-4 border-b border-border pb-4",
            isThermal ? "space-y-3" : "grid grid-cols-2"
          )}
        >
          <div className="space-y-1">
            <p className="text-xs font-semibold uppercase text-muted-foreground">
              Pemohon & Perjalanan
            </p>
            <p>
              <strong>{payload.booking.requester_name}</strong> (
              {payload.booking.requester_department})
            </p>
            <p className="text-xs">
              Kategori: <strong>{payload.booking.trip_purpose}</strong>
              {payload.booking.cost_center_code
                ? ` · CC: ${payload.booking.cost_center_code}`
                : ""}
            </p>
            <p className="text-xs">
              Tujuan: {payload.booking.destination} (
              {payload.booking.passenger_count} org)
            </p>
            {payload.vehicle.vendor_emergency_phone && (
              <p className="text-xs text-muted-foreground">
                Darurat Vendor Rental: {payload.vehicle.vendor_emergency_phone}
              </p>
            )}
          </div>

          <div className="space-y-1">
            <p className="text-xs font-semibold uppercase text-muted-foreground">
              Pengemudi ({payload.driver.driver_mode})
            </p>
            <p>
              <strong>{payload.driver.full_name}</strong> ({payload.driver.phone}
              )
            </p>
            <p className="font-mono text-xs tabular-nums">
              SIM: {payload.driver.sim_number_masked}
            </p>
            {payload.driver.relation && (
              <p className="text-xs">Hubungan: {payload.driver.relation}</p>
            )}
            {payload.driver.ktp_number_masked && (
              <p className="text-xs text-muted-foreground">
                KTP: {payload.driver.ktp_number_masked}
              </p>
            )}
          </div>
        </section>

        {/* Klausul Waiver Fisik */}
        {payload.document_type === "WAIVER" && (
          <section className="mt-4 space-y-2 border-b border-border pb-4 text-xs leading-relaxed">
            <p className="font-semibold uppercase">
              Pernyataan Tanggung Jawab Peminjam:
            </p>
            <ol className="list-decimal space-y-1 pl-4">
              <li>
                Pemohon bertanggung jawab penuh atas keselamatan unit,
                kelengkapan (STNK/KIR/kartu e-toll), dan seluruh risiko selama
                masa peminjaman.
              </li>
              <li>
                Biaya BBM, e-toll, parkir, serta denda tilang/E-TLE untuk
                perjalanan pribadi merupakan tanggungan pribadi pemohon.
              </li>
              <li>
                Segala kerusakan atau klaim asuransi yang timbul akibat
                kelalaian pengemudi tunduk pada kebijakan armada perusahaan.
              </li>
            </ol>
            <div className="grid grid-cols-2 gap-6 pt-6 text-center">
              <div className="space-y-12">
                <p>Pemohon / Penanggung Jawab</p>
                <p className="border-t border-foreground pt-1 font-semibold">
                  {payload.booking.requester_name}
                </p>
              </div>
              <div className="space-y-12">
                <p>Verifikasi Admin GA / Security</p>
                <p className="border-t border-foreground pt-1 font-semibold">
                  ( ________________________ )
                </p>
              </div>
            </div>
          </section>
        )}

        {/* Kotak Serah Terima & Verifikasi Pos Security */}
        <section className="mt-4 space-y-2 border-b border-border pb-4 text-xs">
          <p className="font-semibold uppercase text-muted-foreground">
            Verifikasi Gerbang (Pos Security)
          </p>
          <p>
            [ ] Kunci Utama &nbsp; [ ] STNK &nbsp; [ ] KIR (Box) &nbsp; [ ]
            Kartu E-Toll ({payload.vehicle.fleet_card_no || "-"})
          </p>
          <div
            className={cn(
              "grid gap-3 pt-1",
              isThermal ? "grid-cols-1" : "grid-cols-2"
            )}
          >
            <div className="space-y-1.5 rounded border border-border p-2.5">
              <p className="font-semibold">KELUAR POOL (CHECK-OUT)</p>
              <p>Jam / KM : ____:____ / __________ km</p>
              <p>BBM : [ ] E [ ] 1/4 [ ] 1/2 [ ] 3/4 [ ] F</p>
              <p>Paraf Security : ___________________</p>
            </div>
            <div className="space-y-1.5 rounded border border-border p-2.5">
              <p className="font-semibold">MASUK POOL (CHECK-IN)</p>
              <p>Jam / KM : ____:____ / __________ km</p>
              <p>BBM : [ ] E [ ] 1/4 [ ] 1/2 [ ] 3/4 [ ] F</p>
              <p>Paraf Security : ___________________</p>
            </div>
          </div>
          {payload.document_type === "GATE_PASS" && (
            <p className="pt-1 text-[11px] font-medium text-muted-foreground">
              *Serahkan & simpan slip ini di Pos Security sampai kendaraan
              kembali (Check-In).
            </p>
          )}
        </section>

        {/* Jejak Approval & Metadata Cetak */}
        <footer className="mt-4 flex flex-wrap items-end justify-between gap-4 text-[11px] text-muted-foreground">
          <div className="space-y-0.5">
            <p className="font-semibold text-foreground">
              Jejak Persetujuan Sistem:
            </p>
            {payload.approvals.length === 0 ? (
              <p>Disetujui via Direct / Emergency Override</p>
            ) : (
              payload.approvals.map((a, idx) => (
                <p key={idx} className="tabular-nums">
                  {idx + 1}. {a.step_label}: {a.approver_name} — {a.decision}
                  {a.decided_at ? ` (${fmtDateTime(a.decided_at)})` : ""}
                </p>
              ))
            )}
            {payload.booking.override_reason && (
              <p>Catatan Override: {payload.booking.override_reason}</p>
            )}
          </div>
          <div className="text-right tabular-nums">
            <p>Dicetak: {fmtDateTime(payload.printed_at)}</p>
            <p>Oleh: {payload.printed_by_name}</p>
          </div>
        </footer>
      </article>
    </div>
  );
}
