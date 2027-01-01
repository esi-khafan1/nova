// Server-side fetch for Supabase calls over an unstable international link.
// - Every attempt has its own timeout, so a stuck connection never hangs a page.
// - A request that never connected (connect timeout/refused/DNS) is retried:
//   it cannot have reached Supabase, so even a POST is safe to send again.
// - GET/HEAD are idempotent and are retried on any network failure or timeout.
const CONNECT_CODES = new Set(["UND_ERR_CONNECT_TIMEOUT", "ECONNREFUSED", "ENOTFOUND", "EAI_AGAIN", "ENETUNREACH", "EHOSTUNREACH"]);
const ATTEMPTS = 3;
const TIMEOUT_MS = 8000;

function errorCode(error: unknown): string | undefined {
  const e = error as { code?: string; cause?: { code?: string } } | undefined;
  return e?.cause?.code ?? e?.code;
}

export function isRetryableFetchError(error: unknown, method: string): boolean {
  if (CONNECT_CODES.has(errorCode(error) ?? "")) return true;
  return method === "GET" || method === "HEAD";
}

export const resilientFetch: typeof fetch = async (input, init) => {
  const method = (init?.method ?? (input instanceof Request ? input.method : "GET")).toUpperCase();
  const outer = init?.signal ?? undefined;
  let lastError: unknown;
  for (let attempt = 1; attempt <= ATTEMPTS; attempt++) {
    if (outer?.aborted) throw outer.reason;
    const signal = outer ? AbortSignal.any([outer, AbortSignal.timeout(TIMEOUT_MS)]) : AbortSignal.timeout(TIMEOUT_MS);
    try {
      return await fetch(input, { ...init, signal });
    } catch (error) {
      lastError = error;
      if (outer?.aborted || attempt === ATTEMPTS || !isRetryableFetchError(error, method)) throw error;
      await new Promise((r) => setTimeout(r, 300 * attempt));
    }
  }
  throw lastError;
};
