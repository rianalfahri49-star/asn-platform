import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Materi Belajar CPNS dan PPPK | SuksesCPNS",
  description: "Pelajari materi persiapan CPNS dan PPPK, termasuk TWK, TIU, dan TKP di SuksesCPNS.",
  alternates: { canonical: "/materi" },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
