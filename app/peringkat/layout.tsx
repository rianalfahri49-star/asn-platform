import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Peringkat Peserta Latihan CPNS",
  description: "Lihat papan peringkat latihan SuksesCPNS dan jadikan progres belajar sebagai motivasi persiapan SKD CPNS.",
  alternates: { canonical: "/peringkat" },
  robots: { index: false, follow: true },
};

export default function PeringkatLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
