import type { Metadata } from "next";
import "./globals.css";
import { AppShell } from "@/components/domain/AppShell";

export const metadata: Metadata = {
  title: "Pool Station — Command Center Armada",
  description:
    "Pusat kendali pengelolaan aset kendaraan milik & rental, penjadwalan anti-bentrok, perawatan, dan audit log.",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="id">
      <body>
        <AppShell>{children}</AppShell>
      </body>
    </html>
  );
}
