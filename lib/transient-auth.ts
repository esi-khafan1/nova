/** Thrown when Supabase cannot be reached to confirm the session; never means signed out. */
export const TRANSIENT_AUTH_ERROR = "NOVA_TRANSIENT_AUTH";

/** Errors a reload fixes: assets or Server Actions from another deployment (rolling deploy behind the load balancer). */
export function isDeploymentSkewError(error: unknown): boolean {
  const text = error instanceof Error ? `${error.name} ${error.message}` : String(error ?? "");
  // Next 15.5 throws UnrecognizedActionError: 'Server Action "…" was not found on the server'
  // (the docs link says failed-to-find-server-action, with hyphens). Match all spellings.
  return /ChunkLoadError|Loading (CSS )?chunk|dynamically imported module|Failed to find Server Action|failed-to-find-server-action|UnrecognizedActionError|Server Action "[^"]*" was not found|older or newer deployment|Importing a module script failed/i.test(text);
}

const RELOAD_KEY = "nova_skew_reload_at";
/** Reload once per 30 s so a real bug can never loop. Returns true when a reload started. */
export function reloadOnceForSkew(): boolean {
  try {
    const last = Number(sessionStorage.getItem(RELOAD_KEY) || 0);
    if (Date.now() - last < 30_000) return false;
    sessionStorage.setItem(RELOAD_KEY, String(Date.now()));
  } catch { return false; }
  window.location.reload();
  return true;
}

/** Response header Next sets when a Server Action id belongs to another build. */
export const ACTION_NOT_FOUND_HEADER = "x-nextjs-action-not-found";
