import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Latihan Soal CPNS dan PPPK | SuksesCPNS",
  description: "Berlatih soal TWK, TIU, dan TKP untuk persiapan seleksi CPNS dan PPPK.",
  alternates: { canonical: "/latihan" },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
