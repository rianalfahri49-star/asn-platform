import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Syarat dan Ketentuan",
  description: "Ketentuan penggunaan layanan belajar SuksesCPNS.",
  alternates: { canonical: "/syarat-ketentuan" },
};

export default function SyaratKetentuanLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return children;
}
