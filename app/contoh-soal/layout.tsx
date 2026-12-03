import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Contoh Soal CPNS TWK, TIU, dan TKP | SuksesCPNS",
  description: "Coba contoh soal TWK, TIU, dan TKP beserta pembahasannya untuk persiapan seleksi CPNS.",
  alternates: { canonical: "/contoh-soal" },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
