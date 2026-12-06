"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { parseExamStartWindow, floatingExamErrorCode, floatingExamErrorMessage, type FloatingExamSession } from "@/lib/floating-exams";
import { examSaveErrorCode } from "@/lib/exam-save-errors";
import { hasCompleteExamKeys } from "@/lib/exam-key-validation";
import { matchesKonkurTemplate } from "@/lib/konkur-presets";
import type { StudyField } from "@/lib/study-catalog";
import { requireProfile } from "@/lib/auth";

const uuidPattern =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const clean = (value: FormDataEntryValue | null, max = 500) =>
  String(value ?? "").trim().slice(0, max);

type RawBooklet = {
  title?: string;
  pdfUrl?: string;
  explanationPdfUrl?: string;
  questionCount?: number;
  durationMinutes?: number;
  keyAnswers?: Record<string, number>;
};

const archiveLevelValues = ["آسان", "متوسط", "سخت"];
/** Level, subtopics and designer-only note of an archived exam, or null when invalid. */
function parseArchiveExtra(formData: FormData) {
  const level = clean(formData.get("archive_level"), 20);
  const note = clean(formData.get("archive_note"), 3001);
  let topics: unknown = [];
  try { topics = JSON.parse(String(formData.get("archive_topics") || "[]")); } catch { return null; }
  if (!Array.isArray(topics) || topics.length > 40 || topics.some(t => typeof t !== "string" || !t.trim() || t.trim().length > 120)) return null;
  if (level && !archiveLevelValues.includes(level)) return null;
  if (note.length > 3000) return null;
  return { level: level || null, topics: [...new Set((topics as string[]).map(t => t.replace(/\s+/g, " ").trim()))], note: note || null };
}

/** Subtopic names of one chapter for the archive picker. */
export async function loadArchiveTopics(subject: string, chapter: string): Promise<string[]> {
  const { supabase } = await requireProfile(["exam_designer"]);
  const s = String(subject ?? "").trim().slice(0, 120), c = String(chapter ?? "").trim().slice(0, 160);
  if (!s || !c) return [];
  const { data, error } = await supabase.rpc("designer_archive_topics", { target_subject: s, target_chapter: c });
  if (error || !Array.isArray(data)) return [];
  return (data as { title: string }[]).map(row => row.title).filter(Boolean);
}

/** Save a copy of an existing exam (PDFs, keys, explanations) to the archive; the exam itself is untouched. */
export async function archiveExistingExam(formData: FormData) {
  const { supabase } = await requireProfile(["exam_designer"]);
  const examId = clean(formData.get("source_exam_id"), 50);
  if (!uuidPattern.test(examId)) redirect("/dashboard/exam_designer?error=metadata");
  const back = `/dashboard/exam_designer/${examId}`;
  const subject = clean(formData.get("archive_subject"), 120);
  const chapter = clean(formData.get("archive_chapter"), 160);
  const extra = parseArchiveExtra(formData);
  if (!extra) redirect(`${back}?error=metadata#exam-archive-copy`);
  if (!subject) redirect(`${back}?error=archive_subject#exam-archive-copy`);
  const [{ data: source }, { data: payload, error: payloadError }] = await Promise.all([
    supabase.from("exams").select("id,title,description,exam_field,status").eq("id", examId).maybeSingle(),
    supabase.rpc("designer_exam_details", { target_exam_id: examId }),
  ]);
  if (!source || payloadError || !payload || source.status === "archived") redirect(`${back}?error=save_failed#exam-archive-copy`);
  type Row = { title: string; pdf_url: string | null; explanation_pdf_url: string | null; question_count: number; duration_minutes: number; key_answers: Record<string, number> | null };
  const booklets: RawBooklet[] = (Array.isArray(payload.booklets) ? payload.booklets as Row[] : []).map(b => ({
    title: b.title, pdfUrl: b.pdf_url ?? "", explanationPdfUrl: b.explanation_pdf_url ?? "",
    questionCount: b.question_count, durationMinutes: b.duration_minutes, keyAnswers: b.key_answers ?? {},
  }));
  if (!booklets.length || booklets.some(item => !item.pdfUrl || !String(item.pdfUrl).startsWith("https://"))) redirect(`${back}?error=booklet_pdf#exam-archive-copy`);
  if (!hasCompleteExamKeys(booklets)) redirect(`${back}?error=incomplete_key#exam-archive-copy`);
  const { data, error } = await supabase.rpc("save_designer_archive", {
    target_exam_id: null, target_title: source.title, target_description: source.description ?? null,
    target_booklets: booklets, target_exam_field: source.exam_field ?? null,
    target_subject: subject, target_chapter: chapter || null,
    target_level: extra.level, target_topics: extra.topics, target_note: extra.note,
  });
  if (error || !data) {
    const category = error?.message.toLowerCase().includes("archive subject") ? "archive_subject" : error ? examSaveErrorCode(error) : "save_failed";
    console.error("[nova:archive_existing_exam]", { code: error?.code, category });
    redirect(`${back}?error=${category}#exam-archive-copy`);
  }
  revalidatePath("/dashboard/exam_designer");
  redirect("/dashboard/exam_designer?saved=archived#exam-archive");
}

export async function saveExam(formData: FormData) {
  const {supabase} = await requireProfile(["exam_designer"]);

  const examId = clean(formData.get("exam_id"), 50);
  const title = clean(formData.get("title"), 160);
  const description = clean(formData.get("description"), 3000);
  let studentIds: string[] = [];
  try { studentIds=JSON.parse(String(formData.get("student_ids") || "[]")); } catch { redirect("/dashboard/exam_designer?error=students"); }
  if (!Array.isArray(studentIds) || studentIds.some(id=>typeof id!=="string" || !uuidPattern.test(id))) redirect("/dashboard/exam_designer?error=students");
  let boxIds: string[] = [];
  try { boxIds=JSON.parse(String(formData.get("box_ids") || "[]")); } catch { redirect("/dashboard/exam_designer?error=boxes"); }
  if (!Array.isArray(boxIds) || boxIds.length>200 || boxIds.some(id=>typeof id!=="string" || !uuidPattern.test(id))) redirect("/dashboard/exam_designer?error=boxes");
  const status = clean(formData.get("status"), 20);
  const scheduledDate = clean(formData.get("scheduled_date"), 10);
  const scheduledTime = clean(formData.get("scheduled_time"), 5);
  const rawBooklets = clean(formData.get("booklets"), 500_000);
  const examField = clean(formData.get("exam_field"), 40);
  if (status === "archived") {
    let archiveBooklets: RawBooklet[] = [];
    try {
      archiveBooklets = JSON.parse(rawBooklets || "[]");
      if (!Array.isArray(archiveBooklets) || archiveBooklets.length === 0 || archiveBooklets.some(item => !item || typeof item !== "object" || Array.isArray(item))) throw new Error("invalid");
    } catch { redirect("/dashboard/exam_designer?error=booklets"); }
    const subject = clean(formData.get("archive_subject"), 120);
    const chapter = clean(formData.get("archive_chapter"), 160);
    const extra = parseArchiveExtra(formData);
    if (!extra) redirect("/dashboard/exam_designer?error=metadata");
    if ((examId && !uuidPattern.test(examId)) || title.length < 3 || description.length > 3000 ||
      !["", "mathematics", "experimental_sciences", "humanities", "arts", "foreign_languages"].includes(examField))
      redirect("/dashboard/exam_designer?error=metadata");
    if (!subject) redirect("/dashboard/exam_designer?error=archive_subject");
    if (examField && !matchesKonkurTemplate(examField as StudyField, archiveBooklets)) redirect("/dashboard/exam_designer?error=template");
    if (archiveBooklets.some(item => !item.pdfUrl || !String(item.pdfUrl).startsWith("https://"))) redirect("/dashboard/exam_designer?error=booklet_pdf");
    if (!hasCompleteExamKeys(archiveBooklets)) redirect("/dashboard/exam_designer?error=incomplete_key");
    const { data, error } = await supabase.rpc("save_designer_archive", {
      target_exam_id: examId || null, target_title: title, target_description: description || null,
      target_booklets: archiveBooklets, target_exam_field: examField || null,
      target_subject: subject, target_chapter: chapter || null,
      target_level: extra.level, target_topics: extra.topics, target_note: extra.note,
    });
    if (error) {
      const category = error.message.toLowerCase().includes("archive subject") ? "archive_subject" : examSaveErrorCode(error);
      console.error("[nova:archive_exam]", { code: error.code, category });
      redirect(`/dashboard/exam_designer?error=${category}`);
    }
    if (!data) redirect("/dashboard/exam_designer?error=save_failed");
    revalidatePath("/dashboard/exam_designer");
    redirect("/dashboard/exam_designer?saved=archived#exam-archive");
  }
  // Every designer exam is floating: a start window on one day.
  const window = parseExamStartWindow(scheduledDate,scheduledTime,clean(formData.get("start_window_end_time"),5));
  const startsAt = new Date(`${scheduledDate}T${scheduledTime}:00+03:30`);

  if (
    (examId && !uuidPattern.test(examId)) ||
    title.length < 3 ||
    !["draft", "published"].includes(status) ||
    !["", "mathematics", "experimental_sciences", "humanities", "arts", "foreign_languages"].includes(examField) ||
    description.length > 3000
  ) redirect("/dashboard/exam_designer?error=metadata");

  if (Number.isNaN(startsAt.getTime()) || startsAt.getTime() <= Date.now() + 60_000)
    redirect("/dashboard/exam_designer?error=schedule");

  if (!window) redirect("/dashboard/exam_designer?error=window");

  let booklets: RawBooklet[] = [];
  try {
    booklets = JSON.parse(rawBooklets || "[]");
    if (!Array.isArray(booklets) || booklets.length === 0 || booklets.some(b => !b || typeof b !== "object" || Array.isArray(b))) throw new Error("invalid");
  } catch {
    redirect("/dashboard/exam_designer?error=booklets");
  }

  if (examField && !matchesKonkurTemplate(examField as StudyField,booklets)) redirect("/dashboard/exam_designer?error=template");
  if (status === "published" && studentIds.length === 0 && boxIds.length === 0) redirect("/dashboard/exam_designer?error=students");
  let totalDuration = 0;
  for (const b of booklets) {
    const qCount = Number(b.questionCount);
    const duration = Number(b.durationMinutes);
    if (!Number.isInteger(qCount) || qCount < 1 || qCount > 200 || !Number.isInteger(duration) || duration < 1 || duration > 360)
      redirect("/dashboard/exam_designer?error=booklet_params");
    totalDuration += duration;
    if (status === "published" && (!b.pdfUrl || !b.pdfUrl.startsWith("https://")))
      redirect("/dashboard/exam_designer?error=booklet_pdf");
    if (b.explanationPdfUrl && (typeof b.explanationPdfUrl !== "string" || b.explanationPdfUrl.length > 2048 || !b.explanationPdfUrl.startsWith("https://")))
      redirect("/dashboard/exam_designer?error=booklet_pdf");
  }

  if (totalDuration > 600) redirect("/dashboard/exam_designer?error=duration_total");

  if (status === "published" && !hasCompleteExamKeys(booklets))
    redirect("/dashboard/exam_designer?error=incomplete_key");

  const { data, error } = await supabase.rpc("save_designer_exam", {
    target_exam_id: examId || null,
    target_title: title,
    target_description: description || null,
    target_student_ids: studentIds,
    target_starts_at: startsAt.toISOString(),
    target_status: status,
    target_booklets: booklets,
    target_exam_field: examField || null,
    target_start_window_ends_at: window?.end.toISOString() || null,
    target_box_ids: boxIds,
  });
  if (error) {
    const category = examSaveErrorCode(error);
    console.error("[nova:save_exam]", { code: error.code, category });
    redirect(`/dashboard/exam_designer?error=${category}`);
  }
  if (!data) redirect("/dashboard/exam_designer?error=save_failed");

  revalidatePath("/dashboard/exam_designer");
  revalidatePath("/dashboard/counselor/exams");
  revalidatePath("/dashboard/counselor/plans");
  revalidatePath("/dashboard/student/exams");
  revalidatePath("/dashboard/student");
  redirect(`/dashboard/exam_designer?saved=${status}`);
}

export async function submitExam(formData: FormData) {
  const {supabase} = await requireProfile(["student"]);
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/auth/sign-in");

  const examId = clean(formData.get("exam_id"), 50);
  if (!uuidPattern.test(examId)) redirect("/dashboard/student/exams?error=exam");
  const answers: Record<string, number> = {};
  const rawAnswers = clean(formData.get("answers"), 500_000);
  if (rawAnswers) {
    try {
      const parsed = JSON.parse(rawAnswers);
      if (typeof parsed === "object" && parsed !== null) {
        for (const [k, v] of Object.entries(parsed)) {
          const opt = Number(v);
          if (Number.isInteger(opt) && opt >= 1 && opt <= 4) answers[k] = opt;
        }
      }
    } catch { redirect(`/dashboard/student/exams/${examId}?error=submit`); }
  } else {
    for (const [key, value] of formData.entries()) {
      if (!key.startsWith("q_")) continue;
      const selected = Number(value);
      if (Number.isInteger(selected) && selected >= 1 && selected <= 4) answers[key.slice(2)] = selected;
    }
  }
  const floatingIndex = clean(formData.get("floating_booklet_index"),10);
  const isFloating = floatingIndex !== "";
  const index = Number(floatingIndex);
  if (isFloating && (!Number.isInteger(index) || index<0 || index>=600)) redirect(`/dashboard/student/exams/${examId}?error=submit`);
  const { error } = isFloating
    ? await supabase.rpc("submit_floating_booklet_exam", {target_exam_id:examId,expected_booklet_index:index,target_answers:answers,use_saved_answers:false})
    : await supabase.rpc("submit_booklet_exam", {target_exam_id:examId,target_answers:answers});
  if (error) redirect(`/dashboard/student/exams/${examId}?error=submit`);
  revalidatePath("/dashboard/student/exams");
  revalidatePath("/dashboard/student");
  revalidatePath(`/dashboard/student/exams/${examId}`);
  revalidatePath(`/dashboard/counselor/exams/${examId}`);
  revalidatePath(`/dashboard/exam_designer/${examId}`);
  revalidatePath(`/dashboard/student/exams/${examId}/review`);
  redirect(`/dashboard/student/exams/${examId}/review`);
}


export async function beginFloatingExam(formData: FormData) {
  const {supabase}=await requireProfile(["student"]);
  const examId=clean(formData.get("exam_id"),50);
  if(!uuidPattern.test(examId)) redirect("/dashboard/student/exams?error=exam");
  const {error}=await supabase.rpc("begin_floating_exam",{target_exam_id:examId});
  if(error) redirect(`/dashboard/student/exams/${examId}?error=${floatingExamErrorCode(error.message)}`);
  revalidatePath("/dashboard/student/exams");
  redirect(`/dashboard/student/exams/${examId}`);
}
export async function updateFloatingExamProgress(examId: string, index: number, answers: Record<string,number>, advance = false): Promise<{session?:FloatingExamSession;error?:string}> {
  const {supabase}=await requireProfile(["student"]);
  if(!uuidPattern.test(examId) || !Number.isInteger(index) || index<0 || index>=600 || !answers || typeof answers!=="object" || Array.isArray(answers) || JSON.stringify(answers).length>500_000) return {error:"درخواست معتبر نیست."};
  const {data,error}=await supabase.rpc("update_floating_exam_progress",{target_exam_id:examId,expected_booklet_index:index,target_answers:answers,advance_booklet:advance});
  if(error || !data?.[0]) return {error:floatingExamErrorMessage(error ? floatingExamErrorCode(error.message):undefined)};
  return {session:data[0] as FloatingExamSession};
}
export async function submitSavedFloatingExam(formData: FormData) {
  const {supabase}=await requireProfile(["student"]);
  const examId=clean(formData.get("exam_id"),50);
  if(!uuidPattern.test(examId)) redirect("/dashboard/student/exams?error=exam");
  const {error}=await supabase.rpc("submit_floating_booklet_exam",{target_exam_id:examId,expected_booklet_index:null,target_answers:{},use_saved_answers:true});
  if(error) redirect(`/dashboard/student/exams/${examId}?error=submit`);
  revalidatePath("/dashboard/student/exams");
  revalidatePath("/dashboard/student");
  revalidatePath(`/dashboard/student/exams/${examId}/review`);
  revalidatePath(`/dashboard/exam_designer/${examId}`);
  redirect(`/dashboard/student/exams/${examId}/review`);
}

/** Update only the explanatory PDF; started exams keep their keys and attempts immutable. */
export async function saveExamExplanation(formData: FormData) {
  const { supabase } = await requireProfile(["exam_designer"]);
  const examId = clean(formData.get("exam_id"), 50);
  const bookletId = clean(formData.get("booklet_id"), 50);
  const url = clean(formData.get("explanation_pdf_url"), 2049);
  if (!uuidPattern.test(examId) || !uuidPattern.test(bookletId) || !url.startsWith("https://") || url.length > 2048)
    redirect("/dashboard/exam_designer?error=booklet_pdf");
  const { error } = await supabase.rpc("set_designer_exam_explanation", {
    target_exam_id: examId, target_booklet_id: bookletId, target_url: url,
  });
  if (error) {
    console.error("[nova:exam_explanation]", { code: error.code });
    redirect(`/dashboard/exam_designer/${examId}?error=explanation`);
  }
  revalidatePath(`/dashboard/exam_designer/${examId}`);
  revalidatePath(`/dashboard/student/exams/${examId}/review`);
  redirect(`/dashboard/exam_designer/${examId}?saved=explanation`);
}

/** Content of one of the designer's own exams, to load into an open builder as a fresh copy. */
export async function loadArchivedExam(examId: string) {
  const { supabase } = await requireProfile(["exam_designer"]);
  if (!uuidPattern.test(String(examId))) return { error: "آزمون معتبر نیست." };
  const [{ data: source }, { data: payload, error }, { data: attempts }] = await Promise.all([
    supabase.from("exams").select("id,title,description,exam_field").eq("id", examId).maybeSingle(),
    supabase.rpc("designer_exam_details", { target_exam_id: examId }),
    supabase.rpc("designer_exam_attempts", { target_exam_id: examId }).range(0, 4999),
  ]);
  if (!source || error || !payload) return { error: "اطلاعات آزمون دریافت نشد؛ دوباره تلاش کن." };
  type Row = { id: string; title: string; pdf_url: string | null; explanation_pdf_url: string | null; question_count: number; duration_minutes: number; key_answers: Record<string, number> | null };
  const booklets = (Array.isArray(payload.booklets) ? payload.booklets as Row[] : []).map((b, i) => ({
    id: `copy-${Date.now()}-${i}-${b.id}`, title: b.title, pdfUrl: b.pdf_url ?? "", explanationPdfUrl: b.explanation_pdf_url ?? "",
    questionCount: b.question_count, durationMinutes: b.duration_minutes, keyAnswers: b.key_answers ?? {},
  }));
  return {
    exam: {
      title: source.title as string, description: (source.description ?? null) as string | null,
      examField: (source.exam_field ?? "") as StudyField | "", booklets,
      takenStudentIds: [...new Set(((attempts ?? []) as { student_id: string }[]).map(a => a.student_id))],
    },
  };
}
