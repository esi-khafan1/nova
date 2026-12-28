"use client";
import { useEffect } from "react";
import { isDeploymentSkewError, reloadOnceForSkew } from "@/lib/transient-auth";

/** After a rolling deploy an old page can ask for files that only the old build had; reload once instead of crashing. */
export function DeploymentSkewReload() {
  useEffect(() => {
    const onError = (event: ErrorEvent) => { if (isDeploymentSkewError(event.error ?? event.message)) reloadOnceForSkew(); };
    const onRejection = (event: PromiseRejectionEvent) => { if (isDeploymentSkewError(event.reason)) reloadOnceForSkew(); };
    window.addEventListener("error", onError);
    window.addEventListener("unhandledrejection", onRejection);
    return () => { window.removeEventListener("error", onError); window.removeEventListener("unhandledrejection", onRejection); };
  }, []);
  return null;
}
