// Renewal prompt: after this many published plans since the latest approval
// or reviewed renewal, the student and counselor see the renewal cue.
// Keep in sync with private.student_renewal_state (migration renewal_prompt.sql).
export const RENEWAL_PLAN_THRESHOLD = 4;
export const RENEWAL_DISCOUNT_CODE = "TAMDID";
export type RenewalState = "ok" | "due" | "pending" | "renewed";
export type RenewalStatus = { plans_since: number; state: RenewalState };

export function parseRenewalStatus(value: unknown): RenewalStatus | null {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const v = value as Record<string, unknown>;
  const state = v.state;
  if (typeof v.plans_since !== "number" || !Number.isSafeInteger(v.plans_since) || v.plans_since < 0) return null;
  if (state !== "ok" && state !== "due" && state !== "pending" && state !== "renewed") return null;
  return { plans_since: v.plans_since, state };
}

export const renewalBadge: Record<RenewalState, { label: string; tone: "green" | "yellow" | "red" | "none" }> = {
  ok: { label: "", tone: "none" },
  due: { label: "نیاز به تمدید", tone: "red" },
  pending: { label: "فیش تمدید در انتظار بررسی", tone: "yellow" },
  // After admin approval the counselor sees no badge; the student is back to normal.
  renewed: { label: "", tone: "none" },
};
