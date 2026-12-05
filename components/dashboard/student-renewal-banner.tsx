import { requireProfile } from "@/lib/auth";
import { parseRenewalStatus } from "@/lib/renewal-status";
import { studentCourseCatalogPath } from "@/lib/courses";
import { StudentRenewalPrompt } from "@/components/dashboard/student-renewal-prompt";

// Renewal cue on every student page (the shell renders it); any failure shows nothing.
export async function StudentRenewalBanner() {
  try {
    const { supabase, profile } = await requireProfile(["student"], true);
    if (profile.registration_status !== "active") return null;
    const { data, error } = await supabase.rpc("student_renewal_status");
    if (error) return null;
    return <StudentRenewalPrompt status={parseRenewalStatus(data)} href={studentCourseCatalogPath(profile.grade, profile.study_field)}/>;
  } catch (e) {
    if (e && typeof e === "object" && "digest" in e) throw e; // keep Next redirects
    return null;
  }
}
