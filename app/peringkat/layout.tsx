import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Peringkat Latihan CPNS | SuksesCPNS",
  description: "Lihat peringkat hasil latihan dan simulasi CPNS di SuksesCPNS.",
  alternates: { canonical: "/peringkat" },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
