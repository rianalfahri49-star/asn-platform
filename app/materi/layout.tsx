import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Materi CPNS: TWK, TIU, dan TKP",
  description: "Pelajari materi persiapan SKD CPNS dan PPPK, mulai dari wawasan kebangsaan, kemampuan intelegensia umum, hingga karakteristik pribadi.",
  alternates: { canonical: "/materi" },
  openGraph: { title: "Materi CPNS: TWK, TIU, dan TKP | SuksesCPNS", description: "Pelajari materi persiapan SKD CPNS dan PPPK secara terstruktur.", url: "/materi", type: "website" },
};

export default function MateriLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
