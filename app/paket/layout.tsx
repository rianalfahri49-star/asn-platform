import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Paket Belajar CPNS Gratis",
  description: "Kenali fasilitas belajar SuksesCPNS untuk persiapan CPNS dan PPPK, termasuk materi, latihan soal, dan simulasi CAT.",
  alternates: { canonical: "/paket" },
};

export default function PaketLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
