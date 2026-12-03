import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Simulasi CAT CPNS | SuksesCPNS",
  description: "Persiapkan seleksi CPNS dengan simulasi CAT dan evaluasi hasil latihan di SuksesCPNS.",
  alternates: { canonical: "/simulasi" },
};

export default function Layout({ children }: { children: React.ReactNode }) {
  return children;
}
