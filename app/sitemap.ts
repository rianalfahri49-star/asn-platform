import type { MetadataRoute } from "next";

export default function sitemap(): MetadataRoute.Sitemap {
  const base = "https://suksescpns.vercel.app";
  const pages = [
    { path: "", priority: 1, changeFrequency: "weekly" as const },
    { path: "/materi", priority: 0.9, changeFrequency: "weekly" as const },
    { path: "/contoh-soal", priority: 0.9, changeFrequency: "weekly" as const },
    { path: "/latihan", priority: 0.8, changeFrequency: "weekly" as const },
    { path: "/simulasi", priority: 0.8, changeFrequency: "weekly" as const },
    { path: "/peringkat", priority: 0.7, changeFrequency: "daily" as const },
    { path: "/paket", priority: 0.6, changeFrequency: "monthly" as const },
    { path: "/kebijakan-privasi", priority: 0.3, changeFrequency: "yearly" as const },
    { path: "/syarat-ketentuan", priority: 0.3, changeFrequency: "yearly" as const },
  ];

  return pages.map(({ path, priority, changeFrequency }) => ({
    url: `${base}${path}`,
    changeFrequency,
    priority,
  }));
}
