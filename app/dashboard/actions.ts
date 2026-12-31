"use server";

import { curriculumBooks, routineSubjectOptions, type Grade, type PreparationTrack } from "@/lib/planning-curriculum";
import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { requireProfile } from "@/lib/auth";
import { activityTypes } from "@/lib/study-catalog";
import { makeupActivity, makeupTitle } from "@/lib/makeup-plan-box";
import { externalSimulationActivity, simulationProvider } from "@/lib/external-simulation";
import { canRecommendPublisher, cleanRecommendedPublisher } from "@/lib/recommended-publishers";
import { adminUserDirectoryUrl, adminUserFilter, adminUserSearch, parseAdminUserPage } from "@/lib/admin-user-pagination";
const clean = (v: FormDataEntryValue | null, max = 500) =>
  String(v ?? "")
    .trim()
    .slice(0, max);
export async function signOut() {
  const s = await createClient();
  // Local: sign out this browser only. The default (global) also ended the user's
  // sessions on every other device, so a student pressing خروج on a phone was
  // thrown out of the laptop running the timer (2026-12-31, ~27 global sign-outs a day).
  await s.auth.signOut({ scope: "local" });
  redirect("/");
}
export async function updateStudentProfile(fd: FormData) {
  const {supabase:s} = await requireProfile(["student"]);
  const {
    data: { user },
  } = await s.auth.getUser();
  if (!user) redirect("/auth/sign-in");
  const full_name = clean(fd.get("full_name"), 100),
    n = Number(fd.get("grade")),
    grade = [9, 10, 11, 12].includes(n) ? n : null,
    field = clean(fd.get("study_field"), 40),
    study_field = [
      "mathematics",
      "experimental_sciences",
      "humanities",
      "arts",
      "foreign_languages",
    ].includes(field) && grade !== 9
      ? field
      : null;
  if (full_name.length < 2) redirect("/dashboard/student?error=profile");
  const { error } = await s
    .from("profiles")
    .update({ full_name, grade, study_field })
    .eq("id", user.id);
  if (error) redirect("/dashboard/student?error=profile");
  revalidatePath("/dashboard");
  redirect("/dashboard/student?saved=profile");
}

const uuidPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

type WeeklyPlanRoutineInput = {
  dayOfWeek: number;
  subject: string;
  details: string;
  secondSubject?: string;
  secondDetails?: string;
  durationMinutes?: number | null;
  secondDurationMinutes?: number | null;
};

type WeeklyPlanItemInput = {
  id?: string | null;
  dayOfWeek: number;
  durationMinutes: number;
  subject: string;
  chapter: string;
  activityType: string;
  targetTestCount: number | null;
  details: string;
  sourceGrade?:Grade|null;
  preparationTrack?:PreparationTrack;
  recommendedPublisher?:string|null;
  examYear?:number|null;
};

async function saveWeeklyPlanCore(fd: FormData) {
  const s = await createClient();
  const studentId = clean(fd.get("student_id"), 50);
  const planId = clean(fd.get("plan_id"), 50);
  // These independent reads are protected by the caller's Supabase session and
  // RLS. Start them together, but do not use any result until getUser has
  // independently confirmed the current user. The save RPC remains authoritative.
  const [authResult, directoryResult, existingPlanResult] = await Promise.all([
    s.auth.getUser(),
    uuidPattern.test(studentId) ? s.rpc("counselor_student_directory") : Promise.resolve({data:null,error:null}),
    uuidPattern.test(planId) ? s.from("weekly_plans").select("counselor_id,routines").eq("id",planId).maybeSingle() : Promise.resolve({data:null,error:null}),
  ]);
  const user = authResult.data.user;
  if (!user) redirect("/auth/sign-in");
  const weekStart = clean(fd.get("week_start"), 10);
  const title = clean(fd.get("title"), 120);
  const notes = clean(fd.get("notes"), 2000);
  const status = clean(fd.get("status"), 20);
  const rawItems = clean(fd.get("items"), 100_000);
  const rawRoutines = clean(fd.get("routines"), 20_000);
  const planUrl = (key: "error" | "saved", value: string, savedId = planId) => {
    const params = new URLSearchParams({ [key]: value });
    if (uuidPattern.test(studentId)) params.set("student", studentId);
    if (uuidPattern.test(savedId)) params.set("plan", savedId);
    if (/^\d{4}-\d{2}-\d{2}$/.test(weekStart)) params.set("week_start", weekStart);
    return `/dashboard/counselor/plans?${params.toString()}`;
  };
  function planError(reason: string): never { redirect(planUrl("error", reason)); }

  if (
    !uuidPattern.test(studentId) ||
    (planId.length > 0 && !uuidPattern.test(planId)) ||
    !/^\d{4}-\d{2}-\d{2}$/.test(weekStart) ||
    !["draft", "published"].includes(status)
  ) {
    planError("plan");
  }

  const tehranParts = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Tehran",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(new Date());
  const tehranPart = (type: Intl.DateTimeFormatPartTypes) =>
    tehranParts.find((part) => part.type === type)?.value ?? "";
  const today = new Date(
    `${tehranPart("year")}-${tehranPart("month")}-${tehranPart("day")}T12:00:00Z`,
  );
  const selectedWeek = new Date(`${weekStart}T12:00:00Z`);
  const endOfPeriod = new Date(selectedWeek); endOfPeriod.setUTCDate(endOfPeriod.getUTCDate()+6);
  if (Number.isNaN(selectedWeek.getTime()) || selectedWeek.toISOString().slice(0,10)!==weekStart || (!planId && selectedWeek<today) || endOfPeriod<today) planError("week");

  let items: WeeklyPlanItemInput[] = [];
  try {
    const parsed = JSON.parse(rawItems);
    if (!Array.isArray(parsed) || parsed.some(item => !item || typeof item!=="object" || Array.isArray(item))) throw new Error("Invalid items");
    items = parsed;
  } catch {
    planError("plan");
  }

  let rawRoutineList: unknown[] = [];
  try {
    const parsed = JSON.parse(rawRoutines);
    if (!Array.isArray(parsed) || parsed.length !== 7) throw new Error("Invalid routines");
    rawRoutineList = parsed;
  } catch {
    planError("routines");
  }

  const safeRoutines: WeeklyPlanRoutineInput[] = rawRoutineList.map((routine) => {
    const value = routine as Record<string, unknown> | null;
    return {
      dayOfWeek: Number(value?.dayOfWeek),
      subject: clean(String(value?.subject ?? "") as FormDataEntryValue, 100),
      details: clean(String(value?.details ?? "") as FormDataEntryValue, 500),
      ...(value && Object.hasOwn(value, "secondSubject") ? {secondSubject: clean(String(value.secondSubject ?? ""), 100)} : {}),
      ...(value && Object.hasOwn(value, "secondDetails") ? {secondDetails: clean(String(value.secondDetails ?? ""), 500)} : {}),
      ...(value && Object.hasOwn(value, "durationMinutes") ? {durationMinutes:value.durationMinutes as number | null} : {}),
      ...(value && Object.hasOwn(value, "secondDurationMinutes") ? {secondDurationMinutes:value.secondDurationMinutes as number | null} : {}),
    };
  });
  const routineDays = new Set(safeRoutines.map((routine) => routine.dayOfWeek));
  if (
    safeRoutines.some((routine) => !Number.isInteger(routine.dayOfWeek) || routine.dayOfWeek < 0 || routine.dayOfWeek > 6) ||
    safeRoutines.some(routine=>[routine.durationMinutes,routine.secondDurationMinutes].some(v=>v!=null && (typeof v!=="number" || !Number.isInteger(v) || v<1 || v>1440))) ||
    routineDays.size !== 7
  ) {
    planError("routines");
  }

  const allowedActivityTypes = new Set<string>(
    activityTypes.map((activity) => activity.value),
  );
  allowedActivityTypes.add(externalSimulationActivity);
  allowedActivityTypes.add(makeupActivity);

  const safeItems = items
    .slice(0, 100)
    .map((item) => ({
      id: item.id == null ? null : String(item.id),
      dayOfWeek: Number(item.dayOfWeek),
      startTime: "",
      durationMinutes: Number(item.durationMinutes),
      subject: clean(item.subject as unknown as string, 100),
      chapter: clean(item.chapter as unknown as string, 160),
      activityType: clean(item.activityType as unknown as string, 30),
      targetTestCount:
        item.targetTestCount === null ? null : Number(item.targetTestCount),
      details: clean(item.details as unknown as string, 500),
      sourceGrade:item.sourceGrade==null?null:Number(item.sourceGrade),
      preparationTrack:item.preparationTrack??"konkur",
      recommendedPublisher:cleanRecommendedPublisher(item.recommendedPublisher),
      examYear:item.examYear??null,
    }))
    .filter(
      (item) =>
        (item.id === null || uuidPattern.test(item.id)) &&
        Number.isInteger(item.dayOfWeek) &&
        item.dayOfWeek >= 0 &&
        item.dayOfWeek <= 6 &&
        Number.isInteger(item.durationMinutes) &&
        item.durationMinutes >= 15 &&
        item.durationMinutes <= 720 &&
        item.subject.length > 0 &&
        allowedActivityTypes.has(item.activityType) &&
        item.recommendedPublisher !== undefined &&
        (item.recommendedPublisher === null || canRecommendPublisher(item.preparationTrack, item.activityType)) &&
        (item.activityType === "practice_tests"
          ? Number.isInteger(item.targetTestCount) &&
            Number(item.targetTestCount) >= 1 &&
            Number(item.targetTestCount) <= 5000
          : item.targetTestCount === null) &&
        item.startTime === "" &&
        (() => {
          const plannedDay = new Date(selectedWeek);
          plannedDay.setUTCDate(plannedDay.getUTCDate() + item.dayOfWeek);
          return plannedDay >= today;
        })(),
    );

  if (
    safeItems.length !== items.length ||
    (!safeItems.length && !(planId && status === "published"))
  )
    planError("items");

  const {data:directory,error:directoryError}=directoryResult;
  const student=(directory as {student_id:string;is_selected:boolean;grade:number|null;study_field:import("@/lib/study-catalog").StudyField|null}[]|null)?.find(row=>row.student_id===studentId&&row.is_selected);
  if(directoryError||!student)planError("items");
  if(safeItems.some(item=>item.activityType===externalSimulationActivity && (
    !simulationProvider(item.subject) || item.chapter!=="" || item.sourceGrade!==null ||
    item.preparationTrack!=="konkur" || item.recommendedPublisher!==null || item.examYear!==null || item.targetTestCount!==null
  )))planError("items");
  if(safeItems.some(item=>item.activityType===makeupActivity && (
    item.subject!==makeupTitle || item.chapter!=="" || item.sourceGrade!==null ||
    item.preparationTrack!=="konkur" || item.recommendedPublisher!==null || item.examYear!==null || item.targetTestCount!==null
  )))planError("items");
  if(safeItems.some(item=>item.activityType===externalSimulationActivity || item.activityType===makeupActivity ? false : !['konkur','final_exam'].includes(item.preparationTrack)|| (item.sourceGrade!==null&&![9,10,11,12].includes(item.sourceGrade)) || (item.preparationTrack==='final_exam'&&(item.examYear!==null||!item.sourceGrade||!curriculumBooks(student.study_field,item.sourceGrade as Grade,'final_exam').some(book=>book.subject===item.subject))) || (item.preparationTrack==='konkur'&&(item.examYear!==null || (item.sourceGrade===9 && (item.subject!=="هوش و استعداد تحلیلی" || item.recommendedPublisher!==null))))))planError("items");
  let savedRoutineSubjects:string[]=[];
  if(planId){
    const {data:existingPlan,error:existingPlanError}=existingPlanResult;
    if(existingPlanError)planError("plan");
    // Previous counselors' published plans may be readable through RLS; only
    // the owner's own routines are eligible for this existing-plan validation.
    const savedRoutines:unknown=existingPlan?.counselor_id===user.id?existingPlan.routines:null;
    savedRoutineSubjects=(Array.isArray(savedRoutines)?savedRoutines:[])
      .flatMap((routine)=>[routine?.subject, routine?.secondSubject].map(subject=>typeof subject==="string"?subject.trim():""))
      .filter(Boolean);
  }
  const allowedRoutineSubjects=new Set([...routineSubjectOptions(student.study_field,student.grade),...savedRoutineSubjects]);
  if(safeRoutines.some(routine=>[routine.subject,routine.secondSubject].some(subject=>subject&&!allowedRoutineSubjects.has(subject))))planError("routines");
  const { data: savedId, error } = await s.rpc("save_weekly_plan_v9", {
    target_plan_id: planId || null,
    target_student_id: studentId,
    target_week_start: weekStart,
    target_title: title,
    target_notes: notes,
    target_status: status,
    target_items: safeItems,
    target_routines: safeRoutines,
  });

  if (error) planError(error.code === "23P01" ? "overlap" : error.code === "PZ001" ? "protected" : error.code === "PZ002" ? "exam-identity" : error.code === "PZ003" ? "routine-protected" : "plan");
  revalidatePath("/dashboard/counselor");
  revalidatePath("/dashboard/counselor/plans");
  revalidatePath("/dashboard/student");
  return {savedId:String(savedId ?? planId),url:planUrl("saved", status === "published" ? "published" : "draft", String(savedId ?? planId))};
}

// Keep the redirect path for first saves and changed selections.
export async function saveWeeklyPlan(fd: FormData) {
  const result = await saveWeeklyPlanCore(fd);
  redirect(result.url);
}

// For a repeated save of the currently displayed plan, Next can stream the
// revalidated page with the action result, avoiding a second navigation GET.
export async function saveCurrentWeeklyPlan(_previous: {savedId:string;revision:string}|null, fd: FormData) {
  const result = await saveWeeklyPlanCore(fd);
  return {savedId:result.savedId,revision:crypto.randomUUID()};
}

export async function togglePlanItemCompletion(
  itemId: string,
  completed: boolean,
  completedTestCount: number | null = null,
  completedMinutes: number | null = null,
) {
  // requireProfile already verifies the fresh user and active service.
  const {supabase:s} = await requireProfile(["student"]);
  if (!uuidPattern.test(itemId)) return { ok: false };

  if (
    completedTestCount !== null &&
    (!Number.isInteger(completedTestCount) ||
      completedTestCount < 1 ||
      completedTestCount > 5000)
  )
    return { ok: false };

  if (
    (completedMinutes !== null && (!Number.isInteger(completedMinutes) || completedMinutes < 1 || completedMinutes > 1440)) ||
    (!completed && (completedTestCount !== null || completedMinutes !== null))
  ) return { ok: false };

  const { error } = await s.rpc("set_weekly_plan_item_progress_with_duration", {
    target_item_id: itemId,
    target_completed: completed,
    target_completed_test_count: completedTestCount,
    target_completed_minutes: completedMinutes,
  });

  if (error) return { ok: false };
  // The checkbox updates its local report immediately. Avoid invalidating and
  // refetching the entire dashboard (plans, account and exams) for one tick.
  return { ok: true };
}

export async function toggleRoutineCompletion(planId:string, day:number, slot:number, subject:string, details:string, completed:boolean, duration:number|null = null) {
  const {supabase} = await requireProfile(["student"]);
  if (!uuidPattern.test(planId) || !Number.isInteger(day) || day<0 || day>6 || (slot!==1 && slot!==2) ||
      typeof subject!=='string' || subject.length>100 || typeof details!=='string' || details.length>500 || typeof completed!=='boolean' || (duration!==null && (!Number.isInteger(duration)||duration<1||duration>1440))) return {ok:false};
  const {error}=await supabase.rpc('set_weekly_routine_progress_v2',{target_plan_id:planId,target_day:day,target_slot:slot,target_subject:subject,target_details:details,target_completed:completed,target_duration:duration});
  return {ok:!error};
}

export async function saveStudentDailyNote(day: string, note: string) {
  const { supabase } = await requireProfile(["student"]);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || typeof note !== "string" || note.length > 2000) return { ok: false };
  const { error } = await supabase.rpc("save_student_daily_note", { target_day: day, target_note: note });
  return { ok: !error };
}
export async function changeUserRole(fd: FormData) {
  const s = await createClient();
  const {
    data: { user },
  } = await s.auth.getUser();
  if (!user) redirect("/auth");

  const user_id = clean(fd.get("user_id"), 50);
  const target_role = clean(fd.get("target_role"), 20);
  const search = adminUserSearch(fd.get("directory_search"));
  const page = parseAdminUserPage(clean(fd.get("directory_page"), 12));
  const filter = adminUserFilter(fd.get("directory_filter"));
  if (
    !uuidPattern.test(user_id) ||
    !["student", "counselor", "exam_designer", "admin", "content_manager", "support_agent"].includes(target_role)
  )
    redirect(adminUserDirectoryUrl(search,page,"error",filter));

  if (["admin", "content_manager"].includes(target_role)) {
    const { data: superAdmins, error: permissionError } = await s.rpc("admin_list_super_admins");
    if (permissionError || !(superAdmins ?? []).some((row: { user_id: string }) => row.user_id === user.id)) {
      redirect(adminUserDirectoryUrl(search,page,"error",filter));
    }
  }
  const { error } = await s.rpc("admin_set_user_role", {
    target_user_id: user_id,
    target_role,
  });
  if (error) redirect(adminUserDirectoryUrl(search,page,"error",filter));

  revalidatePath("/dashboard/admin");
  revalidatePath("/dashboard/admin/users");
  redirect(adminUserDirectoryUrl(search,page,"updated",filter));
}

export async function changeStudentAccountBlock(fd: FormData) {
  const { supabase } = await requireProfile(["admin"]);
  const userId = clean(fd.get("user_id"), 50);
  const blocked = clean(fd.get("blocked"), 5);
  const search = adminUserSearch(fd.get("directory_search"));
  const page = parseAdminUserPage(clean(fd.get("directory_page"), 12));
  const filter = adminUserFilter(fd.get("directory_filter"));
  if (!uuidPattern.test(userId) || !["true", "false"].includes(blocked)) redirect(adminUserDirectoryUrl(search,page,"block-error",filter));
  const { data, error } = await supabase.functions.invoke("student-account-block", {body:{target_id:userId,blocked:blocked === "true"}});
  if (error || data?.ok !== true) redirect(adminUserDirectoryUrl(search,page,"block-error",filter));
  revalidatePath("/dashboard/admin/users");
  revalidatePath("/dashboard/admin/registrations");
  revalidatePath("/dashboard/counselor/students");
  revalidatePath("/dashboard/counselor/plans");
  redirect(adminUserDirectoryUrl(search,page,blocked === "true" ? "blocked" : "unblocked",filter));
}
