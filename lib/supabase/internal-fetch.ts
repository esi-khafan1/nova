// Server-side fetch for Supabase calls.
// The site and the self-hosted Supabase ("supa") run in the same Runflare project,
// so server code reaches it over Runflare's internal network instead of the public
// domain. This keeps logins working even when public DNS for api.nova-academy.ir
// misbehaves (2027-01-01 outage). Browsers, cookie names and storage URLs still use
// the public NEXT_PUBLIC_SUPABASE_URL; only the server's outgoing requests change.
// If the internal address is unreachable (e.g. local dev), it falls back to the public URL.
// supa-jyr-service is supa's internal HTTP (port 80) service; supa-yjj-service is Postgres only.
const DEFAULT_INTERNAL = "http://supa-jyr-service";

function trimSlash(value: string | undefined): string {
  return (value ?? "").trim().replace(/\/+$/, "");
}

export const supabaseServerFetch: typeof fetch = async (input, init) => {
  const publicUrl = trimSlash(process.env.NEXT_PUBLIC_SUPABASE_URL);
  const internalUrl = trimSlash(process.env.SUPABASE_INTERNAL_URL) || DEFAULT_INTERNAL;
  if (!publicUrl || process.env.SUPABASE_INTERNAL_URL === "off") return fetch(input, init);
  const href = typeof input === "string" ? input : input instanceof URL ? input.href : input.url;
  if (!href.startsWith(publicUrl + "/")) return fetch(input, init);
  const target = internalUrl + href.slice(publicUrl.length);
  try {
    return input instanceof Request ? await fetch(new Request(target, input), init) : await fetch(target, init);
  } catch (error) {
    if (init?.signal?.aborted) throw error;
    return fetch(input, init);
  }
};
