import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Latihan Soal CPNS",
  description: "Latihan soal SKD CPNS berdasarkan kategori TWK, TIU, dan TKP.",
  alternates: { canonical: "/latihan" },
  robots: { index: false, follow: true },
};

export default function LatihanLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
