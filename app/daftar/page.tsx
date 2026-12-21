import { redirect } from "next/navigation";

type Props = {
  searchParams: Promise<{ next?: string | string[] }>;
};

export default async function DaftarPage({ searchParams }: Props) {
  const params = await searchParams;
  const requested = Array.isArray(params.next) ? params.next[0] : params.next;
  const next = requested?.startsWith("/") && !requested.startsWith("//")
    ? requested
    : null;

  redirect(next
    ? `/masuk?mode=signup&next=${encodeURIComponent(next)}`
    : "/masuk?mode=signup");
}
