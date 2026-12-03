import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Syarat dan Ketentuan | SuksesCPNS",
  description: "Baca syarat dan ketentuan penggunaan layanan SuksesCPNS.",
  alternates: { canonical: "/syarat-ketentuan" },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
