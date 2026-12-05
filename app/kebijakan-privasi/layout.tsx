import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Kebijakan Privasi",
  description: "Informasi tentang pengelolaan data dan privasi pengguna SuksesCPNS.",
  alternates: { canonical: "/kebijakan-privasi" },
};

export default function KebijakanPrivasiLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
