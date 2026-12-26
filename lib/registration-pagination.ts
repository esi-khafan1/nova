import type { RegistrationRow } from "@/lib/registration";
import type { createClient } from "@/lib/supabase/server";
import type { RenewalFollowupFilter, RenewalFollowupStatus } from "@/lib/renewal-followup";

export type RegistrationPage = {
  rows: (RegistrationRow & {review_plan_count: number | null; renewal_pending?: boolean; last_plan_week_start?: string | null; last_plan_saved_at?: string | null;
    rounds_without_renewal?: number | null; followup_status?: RenewalFollowupStatus | null; followup_at?: string | null; followup_by_name?: string | null;
    previous_followup_status?: RenewalFollowupStatus | null; previous_followup_at?: string | null; previous_followup_by_name?: string | null})[];
  total: number; waiting: number; assigned: number; unassigned: number;
  review_count: number; page: number; pages: number;
  followup_counts?: Record<RenewalFollowupFilter, number> | null;
};

export function parseRegistrationPage(value?: string) {
  if (!value || !/^[1-9]\d*$/.test(value)) return 1;
  const parsed = Number(value);
  return Number.isSafeInteger(parsed) ? Math.min(parsed, 2147483647) : 1;
}

export async function loadRegistrationPage(supabase: Awaited<ReturnType<typeof createClient>>, options: {search: string; province?: string; reviewOnly: boolean; page: number; followup?: RenewalFollowupFilter}): Promise<RegistrationPage> {
  const {data,error} = await supabase.rpc("admin_registration_directory_page", {
    search_query: options.search, province_filter: options.province ?? null,
    review_only: options.reviewOnly, requested_page: options.page,
    ...(options.reviewOnly && options.followup ? {followup_filter: options.followup} : {}),
  });
  if (error || !data || !Array.isArray(data.rows)) throw new Error("Registration directory unavailable");
  return data as RegistrationPage;
}

// Show first and last pages and neighbors, without generating thousands of links.
export function registrationPageNumbers(page: number, pages: number): (number | "ellipsis")[] {
  const numbers = [...new Set([1, pages, page - 1, page, page + 1].filter(n => n >= 1 && n <= pages))].sort((a,b) => a-b);
  return numbers.flatMap((n,i) => i && n - numbers[i-1] > 1 ? ["ellipsis" as const,n] : [n]);
}
