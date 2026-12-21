import type { SupabaseClient } from "@supabase/supabase-js";

/**
 * Revoke the server-side OTP verification row before clearing the Supabase Auth
 * session. A failed revoke is surfaced so callers do not report a complete logout
 * while the privileged database session is still valid.
 */
export async function signOutAdmin(client: SupabaseClient): Promise<void> {
  const { data, error: userError } = await client.auth.getUser();
  if (userError) throw userError;

  if (data.user?.app_metadata?.role === "admin") {
    const { data: result, error } = await client.functions.invoke("admin-email-otp", {
      body: { action: "logout" },
    });
    if (error) throw new Error("Sesi admin belum berhasil dicabut. Periksa koneksi lalu coba keluar kembali.");
    if (!result || result.success !== true || result.revoked !== true) {
      throw new Error(
        result && typeof result.error === "string"
          ? result.error
          : "Sesi admin belum berhasil dicabut. Coba kembali.",
      );
    }
  }

  const { error: signOutError } = await client.auth.signOut();
  if (signOutError) throw signOutError;
}
