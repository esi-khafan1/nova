import { cache } from "react";
import { createClient } from "@/lib/supabase/server";

export const getRequestClient = cache(createClient);

/** React request memoization only: never persist users in a process/global cache. */
export const getRequestUser = cache(async () => {
  const supabase = await getRequestClient();
  const started = performance.now();
  const { data: { user }, error } = await supabase.auth.getUser();
  if (process.env.AUTH_PERF_LOG === "1") {
    // Operational timings only; no identities, cookies, passwords or tokens.
    console.info(JSON.stringify({ event: "auth_timing", operation: "getUser", ms: Math.round(performance.now() - started) }));
  }
  // Supabase unreachable from the server (Iran↔EU link drops): not the same as signed out.
  return { supabase, user, unreachable: isAuthUnreachable(error) };
});

export function isAuthUnreachable(error: unknown): boolean {
  const e = error as { name?: string; status?: number } | null | undefined;
  // 5xx from Auth (gateway/timeout while a server or Supabase restarts) is transient too.
  return Boolean(e && (e.name === "AuthRetryableFetchError" || e.status === 0 || (typeof e.status === "number" && e.status >= 500)));
}
