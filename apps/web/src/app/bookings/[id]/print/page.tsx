"use client";

import * as React from "react";
import Link from "next/link";
import { useParams, useRouter, useSearchParams } from "next/navigation";
import { AlertCircle, ArrowLeft, RefreshCw } from "lucide-react";
import {
  getBookingDocumentPayload,
  type BookingPrintPayload,
  type PrintDocType,
} from "@/lib/bookingDocumentsApi";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { BookingPrintSheet } from "@/components/domain/BookingPrintSheet";
import { useRole } from "@/components/domain/RoleContext";

function parseDocType(raw: string | null): PrintDocType {
  const upper = (raw || "").toUpperCase();
  if (upper === "GATE_PASS" || upper === "WAIVER" || upper === "SURAT_JALAN") {
    return upper;
  }
  return "SURAT_JALAN";
}

function PrintPageInner() {
  const params = useParams<{ id: string }>();
  const searchParams = useSearchParams();
  const router = useRouter();
  const { persona, tenantId } = useRole();

  const bookingId = params?.id || "";
  const docType = parseDocType(searchParams.get("type"));

  const [payload, setPayload] = React.useState<BookingPrintPayload | null>(
    null
  );
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const loadPayload = React.useCallback(async () => {
    if (!bookingId) return;
    setLoading(true);
    setErrorMsg(null);
    try {
      const data = await getBookingDocumentPayload(bookingId, docType, {
        tenantId,
        userId: persona.id,
        userRole: persona.role,
      });
      setPayload(data);
    } catch (err) {
      setPayload(null);
      setErrorMsg(
        err instanceof Error ? err.message : "Gagal memuat dokumen cetak."
      );
    } finally {
      setLoading(false);
    }
  }, [bookingId, docType, tenantId, persona.id, persona.role]);

  React.useEffect(() => {
    loadPayload();
  }, [loadPayload]);

  const handleChangeDocType = (nextType: PrintDocType) => {
    router.replace(`/bookings/${bookingId}/print?type=${nextType}`);
  };

  if (loading) {
    return (
      <div className="mx-auto max-w-[794px] space-y-4">
        <div className="h-12 animate-pulse rounded-lg bg-secondary" />
        <div className="h-[540px] animate-pulse rounded-xl bg-secondary" />
      </div>
    );
  }

  if (errorMsg || !payload) {
    return (
      <Card className="mx-auto max-w-xl space-y-4 p-6">
        <div className="flex items-start gap-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-5 w-5 shrink-0" />
          <div className="space-y-1">
            <p className="font-semibold">Dokumen Belum Dapat Dicetak</p>
            <p className="text-xs text-muted-foreground">
              {errorMsg || "Payload dokumen tidak tersedia."}
            </p>
          </div>
        </div>
        <div className="flex items-center gap-2">
          <Link href="/bookings">
            <Button variant="outline" size="sm">
              <ArrowLeft className="h-3.5 w-3.5" />
              Kembali ke Bookings
            </Button>
          </Link>
          <Button size="sm" onClick={loadPayload}>
            <RefreshCw className="h-3.5 w-3.5" />
            Coba Lagi
          </Button>
        </div>
      </Card>
    );
  }

  return (
    <BookingPrintSheet
      payload={payload}
      onChangeDocType={handleChangeDocType}
    />
  );
}

export default function BookingPrintPage() {
  return (
    <React.Suspense
      fallback={
        <div className="mx-auto max-w-[794px] h-[480px] animate-pulse rounded-xl bg-secondary" />
      }
    >
      <PrintPageInner />
    </React.Suspense>
  );
}
