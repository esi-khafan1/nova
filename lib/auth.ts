import { hasConfirmedContact } from "@/lib/phone-auth";
import { redirect } from "next/navigation";
import { cache } from "react";
import { getRequestClient, getRequestUser, isAuthUnreachable } from "@/lib/supabase/request-auth";
import { TRANSIENT_AUTH_ERROR } from "@/lib/transient-auth";
export type AppRole = "student" | "counselor" | "exam_designer" | "admin" | "content_manager" | "support_agent";
export type CurrentProfile = {
  id: string;
  full_name: string;
  role: AppRole;
  grade: number | null;
  phone: string | null;
  registration_status: "incomplete"|"pending"|"active"|"disabled";
  study_field:
    | "mathematics"
    | "experimental_sciences"
    | "humanities"
    | "arts"
    | "foreign_languages"
    | null;
};
// Memoize data, not authorization decisions. Every caller's allowed roles and
// registration requirements are still checked separately, including actions.
const getOwnProfile = cache(async () => {
  const supabase = await getRequestClient();
  const started = performance.now();
  const { data, error } = await supabase.rpc("own_dashboard_profile").maybeSingle();
  if (process.env.AUTH_PERF_LOG === "1") {
    console.info(JSON.stringify({ event: "auth_timing", operation: "profile", ms: Math.round(performance.now() - started) }));
  }
  return { supabase, profile: data as CurrentProfile | null, profileFailed: Boolean(error) };
});
const getRequestProfile = cache(async () => {
  // The own-row RPC derives auth.uid() inside PostgreSQL, so it can start
  // alongside getUser. Never authorize until fresh getUser has also succeeded.
  const [{ user, unreachable }, { supabase, profile, profileFailed }] = await Promise.all([
    getRequestUser(), getOwnProfile(),
  ]);
  if (user && profile && profile.id === user.id) return { supabase, user, profile };
  // A failed lookup is not a sign-out (2026-12-28: a student was sent to the
  // sign-in page mid-exam while a fresh server instance was starting). Retry,
  // and if Supabase is still unreachable throw instead of redirecting, so
  // actions keep their client state and pages show the dashboard error box.
  if (unreachable || (user && profileFailed)) {
    for (let attempt = 0; attempt < 2; attempt++) {
      await new Promise(resolve => setTimeout(resolve, 400 * (attempt + 1)));
      const [{ data: fresh, error: userError }, { data: row, error: rowError }] = await Promise.all([
        supabase.auth.getUser(), supabase.rpc("own_dashboard_profile").maybeSingle(),
      ]);
      const freshUser = fresh?.user ?? null;
      const freshProfile = row as CurrentProfile | null;
      if (freshUser && freshProfile && freshProfile.id === freshUser.id) return { supabase, user: freshUser, profile: freshProfile };
      if (!isAuthUnreachable(userError) && !(freshUser && rowError)) redirect("/auth/sign-in");
    }
    throw new Error(TRANSIENT_AUTH_ERROR);
  }
  redirect("/auth/sign-in");
});

export type HeaderAccount = { name: string; role: AppRole };
// Display only (navbar name chip). Never use it to authorize anything.
// Guests never call the RPC: it is granted to authenticated users only.
export async function getHeaderAccount(): Promise<HeaderAccount | null> {
  const { user } = await getRequestUser();
  if (!user) return null;
  const { profile } = await getOwnProfile();
  if (!profile || profile.id !== user.id) return null;
  return { name: profile.full_name, role: profile.role };
}

// Routing hint only: this endpoint returns a destination, not protected data.
// Every destination page/action still performs full requireProfile/getUser checks.
export async function getDashboardDestination() {
  const { profile } = await getOwnProfile();
  if (!profile || !["student","counselor","exam_designer","admin","content_manager","support_agent"].includes(profile.role)) return "/auth/sign-in";
  return `/dashboard/${profile.role}`;
}

export async function requireProfile(allowed?: AppRole[], allowInactive = false) {
  const { supabase, user, profile } = await getRequestProfile();
  if (profile.role === "student" && !hasConfirmedContact(user)) redirect("/auth?mode=signin&error=unconfirmed");
  if (allowed && !allowed.includes(profile.role)) redirect("/dashboard");
  if(profile.role === "student" && !allowInactive && profile.registration_status === "disabled") redirect("/dashboard/student");
  if(profile.role === "student" && profile.registration_status !== "active" && !allowInactive) redirect("/dashboard/registration");
  return { supabase, user, profile };
}
