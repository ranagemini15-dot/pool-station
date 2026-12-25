"use client";

import * as React from "react";
import Link from "next/link";
import { useParams, useRouter } from "next/navigation";

export default function MagicPostCheckinRedirectPage() {
  const params = useParams();
  const router = useRouter();
  const token = String(params?.token ?? "").trim();
  const target = `/book?tab=status&code=${encodeURIComponent(token)}`;

  React.useEffect(() => {
    if (token) {
      router.replace(target);
    }
  }, [token, target, router]);

  return (
    <div className="flex min-h-screen flex-col items-center justify-center gap-3 bg-background p-6 text-center">
      <p className="text-sm font-semibold text-foreground">
        Membuka halaman Inspeksi Akhir Parkiran (Post-Check-In)...
      </p>
      <Link
        href={target}
        className="rounded-lg bg-primary px-4 py-2 text-xs font-bold text-primary-foreground"
      >
        Lanjutkan Sekarang
      </Link>
    </div>
  );
}
