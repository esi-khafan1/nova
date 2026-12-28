"use client";
import { useEffect } from "react";
import { isDeploymentSkewError, reloadOnceForSkew } from "@/lib/transient-auth";

/** Shared fallback for dashboard and root errors (text approved by the owner 2026-12-28). */
export function TransientError({ error, reset }: { error: Error & { digest?: string }; reset?: () => void }) {
  useEffect(() => { if (isDeploymentSkewError(error)) reloadOnceForSkew(); }, [error]);
  return <section className="portal-card portal-alert error" role="alert" style={{ margin: "24px auto", maxWidth: 720 }}>
    <h1>اتصال لحظه‌ای قطع شد.</h1>
    <p>چند ثانیه دیگه صفحه رو دوباره باز کن.</p>
    <a href="#" onClick={event => { event.preventDefault(); if (reset) reset(); window.location.reload(); }}>تلاش دوباره</a>
  </section>;
}
