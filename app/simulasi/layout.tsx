import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Simulasi CAT CPNS",
  description: "Kerjakan simulasi CAT untuk membiasakan diri dengan latihan soal SKD CPNS berbatas waktu.",
  alternates: { canonical: "/simulasi" },
  robots: { index: false, follow: true },
};

export default function SimulasiLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
