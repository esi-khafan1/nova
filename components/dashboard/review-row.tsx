"use client";

import { useState, type ReactNode } from "react";

/**
 * Renewal review list (Sahar 2026-12-31): admins scan a short line per
 * student on the phone and open the full row only for the one they need.
 * The full row stays mounted (hidden) so its forms keep working as before.
 */
export function ReviewRow({ review, rowClassName, summary, children }: { review: boolean; rowClassName: string; summary: ReactNode; children: ReactNode }) {
  const [open, setOpen] = useState(false);
  if (!review) return <tr className={rowClassName}>{children}</tr>;
  return <>
    <tr className={`review-summary-row${open ? " is-open" : ""}`}>
      <td>
        <button type="button" className="review-summary-button" aria-expanded={open} onClick={() => setOpen(value => !value)}>
          <span className="review-summary-info">{summary}</span>
          <span className="review-summary-toggle">{open ? "بستن" : "جزئیات"}</span>
        </button>
      </td>
    </tr>
    <tr className={`${rowClassName} review-detail-row`} hidden={!open}>{children}</tr>
  </>;
}
