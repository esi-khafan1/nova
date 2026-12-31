"use client";
import { useEffect } from "react";
import { ACTION_NOT_FOUND_HEADER, isDeploymentSkewError, reloadOnceForSkew } from "@/lib/transient-auth";

/** After a rolling deploy an old page can ask for files or Server Actions that only the old build had; reload once instead of failing.
 *  Most Server Action calls sit inside try/catch (ticks, notes, timer), so their errors never reach the window
 *  handlers below. The fetch hook sees Next's own "action not found" header for every call, caught or not
 *  (2026-12-31: students could not tick boxes after a redeploy until they reloaded by hand). */
export function DeploymentSkewReload() {
  useEffect(() => {
    const onError = (event: ErrorEvent) => { if (isDeploymentSkewError(event.error ?? event.message)) reloadOnceForSkew(); };
    const onRejection = (event: PromiseRejectionEvent) => { if (isDeploymentSkewError(event.reason)) reloadOnceForSkew(); };
    window.addEventListener("error", onError);
    window.addEventListener("unhandledrejection", onRejection);
    const originalFetch = window.fetch;
    const watchedFetch: typeof window.fetch = async (...args) => {
      const response = await originalFetch(...args);
      try { if (response.headers.get(ACTION_NOT_FOUND_HEADER) === "1") reloadOnceForSkew(); } catch { /* opaque response */ }
      return response;
    };
    window.fetch = watchedFetch;
    return () => {
      window.removeEventListener("error", onError);
      window.removeEventListener("unhandledrejection", onRejection);
      if (window.fetch === watchedFetch) window.fetch = originalFetch;
    };
  }, []);
  return null;
}
