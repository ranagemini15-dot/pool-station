export type PrintDocType = "SURAT_JALAN" | "GATE_PASS" | "WAIVER";

export interface BookingPrintPayload {
  document_type: PrintDocType;
  document_number: string;
  printed_at: string;
  printed_by_name: string;
  qr_verify_token: string;
  qr_image_data_url: string;
  tenant: {
    name: string;
    pool_name: string;
    emergency_phone: string;
  };
  booking: {
    id: string;
    booking_code: string;
    status: string;
    trip_purpose: "OPERASIONAL" | "PRIBADI" | string;
    destination: string;
    cost_center_code?: string;
    start_time: string;
    end_time: string;
    passenger_count: number;
    requester_name: string;
    requester_department: string;
    override_reason?: string;
  };
  vehicle: {
    plate_number: string;
    brand_model: string;
    ownership_type: "OWNED" | "RENTED" | string;
    last_odometer_km: number;
    fleet_card_no?: string | null;
    vendor_emergency_phone?: string | null;
  };
  driver: {
    driver_mode: string;
    full_name: string;
    phone: string;
    sim_number_masked: string;
    ktp_number_masked?: string | null;
    relation?: string | null;
  };
  approvals: Array<{
    step_label: string;
    approver_name: string;
    decision: string;
    decided_at?: string | null;
    is_override?: boolean;
  }>;
}

export interface DocumentVerifyResult {
  valid: boolean;
  reason: string;
  booking_id?: string;
  booking_code?: string;
  status?: string;
  plate_number?: string;
  driver_mode?: string;
  driver_name?: string;
  destination?: string;
  planned_end_time?: string;
}

export interface DocAuthHeaders {
  tenantId: string;
  userId: string;
  userRole: string;
}

const API_BASE =
  process.env.NEXT_PUBLIC_API_BASE_URL || "http://localhost:8080/api/v1";

function buildHeaders(auth: DocAuthHeaders): Record<string, string> {
  const headers: Record<string, string> = {
    "Content-Type": "application/json",
    "X-Tenant-ID": auth.tenantId,
    "X-User-ID": auth.userId,
    "X-User-Role": auth.userRole,
    "X-Platform": "WEB",
  };
  if (typeof window !== "undefined") {
    const token =
      window.localStorage.getItem("pool_station_access_token") ||
      window.localStorage.getItem("access_token");
    if (token) {
      headers.Authorization = `Bearer ${token}`;
    }
  }
  return headers;
}

export async function getBookingDocumentPayload(
  bookingId: string,
  docType: PrintDocType,
  auth: DocAuthHeaders
): Promise<BookingPrintPayload> {
  const res = await fetch(
    `${API_BASE}/bookings/${encodeURIComponent(bookingId)}/documents/payload?type=${encodeURIComponent(docType)}`,
    {
      method: "GET",
      headers: buildHeaders(auth),
      cache: "no-store",
    }
  );
  const body = await res.json().catch(() => null);
  if (!res.ok || !body?.success) {
    const code = body?.error?.code || `HTTP_${res.status}`;
    const msg =
      body?.error?.message || "Gagal memuat payload dokumen cetak booking.";
    throw new Error(`[${code}] ${msg}`);
  }
  return body.data as BookingPrintPayload;
}

export async function verifyBookingDocumentQR(
  qrToken: string,
  auth: DocAuthHeaders
): Promise<DocumentVerifyResult> {
  const res = await fetch(
    `${API_BASE}/bookings/documents/verify?qr_token=${encodeURIComponent(qrToken)}`,
    {
      method: "GET",
      headers: buildHeaders(auth),
      cache: "no-store",
    }
  );
  const body = await res.json().catch(() => null);
  if (!res.ok || !body?.success) {
    const code = body?.error?.code || `HTTP_${res.status}`;
    const msg = body?.error?.message || "Gagal memverifikasi QR dokumen.";
    throw new Error(`[${code}] ${msg}`);
  }
  return body.data as DocumentVerifyResult;
}
