import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Kebijakan Privasi | SuksesCPNS",
  description: "Baca kebijakan privasi penggunaan layanan SuksesCPNS.",
  alternates: { canonical: "/kebijakan-privasi" },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
