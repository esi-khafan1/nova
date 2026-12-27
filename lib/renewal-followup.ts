/** Renewal follow-up per review round (every 4 published plans). Sahar/owner, 2026-12-26; statuses changed 2026-12-27 (289). */
export const renewalFollowupStatuses = ["not_messaged", "messaged", "awaiting_payment", "not_renewed"] as const;
export type RenewalFollowupStatus = typeof renewalFollowupStatuses[number];
export const renewalFollowupLabels: Record<RenewalFollowupStatus, string> = {
  not_messaged: "پیام ندادم",
  messaged: "منتظر جواب",
  awaiting_payment: "منتظر واریزی",
  not_renewed: "تمدید نکرد",
};
/** Tabs above the renewal list; "leftover" = two or more rounds without renewal. */
export const renewalFollowupFilters = ["not_messaged", "messaged", "awaiting_payment", "not_renewed", "leftover"] as const;
export type RenewalFollowupFilter = typeof renewalFollowupFilters[number];
export const renewalFollowupFilterLabels: Record<RenewalFollowupFilter, string> = {
  not_messaged: "پیام ندادم",
  messaged: "منتظر جواب",
  awaiting_payment: "منتظر واریزی",
  not_renewed: "تمدید نکرد",
  leftover: "مونده از دور قبل",
};
export function parseRenewalFollowupFilter(value: unknown): RenewalFollowupFilter | undefined {
  return typeof value === "string" && (renewalFollowupFilters as readonly string[]).includes(value) ? value as RenewalFollowupFilter : undefined;
}
export function isRenewalFollowupStatus(value: unknown): value is RenewalFollowupStatus {
  return typeof value === "string" && (renewalFollowupStatuses as readonly string[]).includes(value);
}
