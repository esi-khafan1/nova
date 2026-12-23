"use client";

import { useFormStatus } from "react-dom";

/** A form submit button that turns disabled with a "working" label right after the click, so a slow round trip never looks dead and isn't clicked twice. */
export function PendingSubmitButton({ label, pendingLabel, className = "button" }: { label: string; pendingLabel: string; className?: string }) {
  const { pending } = useFormStatus();
  return <button className={className} type="submit" disabled={pending} aria-busy={pending}>{pending ? pendingLabel : label}</button>;
}
