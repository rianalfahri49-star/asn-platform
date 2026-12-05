import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Contoh Soal CPNS dan Pembahasan",
  description: "Coba contoh soal SKD CPNS untuk TWK, TIU, dan TKP. Asah pemahaman dengan latihan soal dan pembahasan.",
  alternates: { canonical: "/contoh-soal" },
  openGraph: { title: "Contoh Soal CPNS dan Pembahasan | SuksesCPNS", description: "Latihan contoh soal TWK, TIU, dan TKP untuk persiapan SKD CPNS.", url: "/contoh-soal", type: "website" },
};

export default function ContohSoalLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
