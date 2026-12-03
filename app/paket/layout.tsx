import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Paket Belajar dan Aplikasi Android | SuksesCPNS",
  description: "Jelajahi paket belajar SuksesCPNS untuk persiapan CPNS dan PPPK serta informasi aplikasi Android.",
  alternates: { canonical: "/paket" },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
