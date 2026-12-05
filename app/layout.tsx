import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "SuksesCPNS — Latihan Soal dan Persiapan CPNS & PPPK",
  description: "Persiapkan SKD CPNS dan PPPK dengan materi TWK, TIU, TKP, contoh soal, latihan, dan simulasi CAT gratis di SuksesCPNS.",
  applicationName: "SuksesCPNS",
  metadataBase: new URL("https://suksescpns.vercel.app"),
  alternates: { canonical: "/" },
  verification: {
    google: "vWVSRvXOGqwzlY81uvd-e9fKkKHw5T8dQO0SiJQSxbQ",
  },
  openGraph: {
    title: "SuksesCPNS — Latihan Soal dan Persiapan CPNS & PPPK",
    description: "Belajar materi TWK, TIU, TKP, kerjakan contoh soal, dan persiapkan diri dengan simulasi CAT.",
    url: "https://suksescpns.vercel.app/",
    siteName: "SuksesCPNS",
    locale: "id_ID",
    type: "website",
  },
  twitter: {
    card: "summary_large_image",
    title: "SuksesCPNS — Persiapan CPNS & PPPK",
    description: "Platform belajar independen untuk persiapan seleksi ASN.",
  },
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="id">
      <body>{children}</body>
    </html>
  );
}
