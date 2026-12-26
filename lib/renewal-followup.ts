/** Renewal follow-up per review round (every 4 published plans). Sahar/owner, 2026-12-26. */
export const renewalFollowupStatuses = ["not_messaged", "messaged", "no_reply"] as const;
export type RenewalFollowupStatus = typeof renewalFollowupStatuses[number];
export const renewalFollowupLabels: Record<RenewalFollowupStatus, string> = {
  not_messaged: "پیام داده نشده",
  messaged: "پیام داده شد، منتظر جواب",
  no_reply: "جواب نداد",
};
/** Tabs above the renewal list; "leftover" = two or more rounds without renewal. */
export const renewalFollowupFilters = ["not_messaged", "messaged", "no_reply", "leftover"] as const;
export type RenewalFollowupFilter = typeof renewalFollowupFilters[number];
export const renewalFollowupFilterLabels: Record<RenewalFollowupFilter, string> = {
  not_messaged: "پیام داده نشده",
  messaged: "منتظر جواب",
  no_reply: "جواب نداد",
  leftover: "مونده از دور قبل",
};
export function parseRenewalFollowupFilter(value: unknown): RenewalFollowupFilter | undefined {
  return typeof value === "string" && (renewalFollowupFilters as readonly string[]).includes(value) ? value as RenewalFollowupFilter : undefined;
}
export function isRenewalFollowupStatus(value: unknown): value is RenewalFollowupStatus {
  return typeof value === "string" && (renewalFollowupStatuses as readonly string[]).includes(value);
}
