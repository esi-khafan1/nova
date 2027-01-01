import { createClient } from "@supabase/supabase-js";
import { supabaseServerFetch } from "@/lib/supabase/internal-fetch";

export const recoveryCookie = "nova-password-recovery";
export function recoveryClient() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY ?? process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !key) throw new Error("Auth configuration missing");
  return createClient(url, key, {
    global: { fetch: supabaseServerFetch },
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
}
