import { randomUUID } from "node:crypto";
import { NextRequest } from "next/server";
import { createClient } from "@/lib/supabase/server";

export const dynamic = "force-dynamic";

export async function GET(request: NextRequest) {
  const supabase = await createClient();
  // Database identity is resolved by auth.uid(); do not trust session metadata.
  // Still wait for fresh getUser before issuing any upload signature.
  const [{data:{user}},{data:profile}]=await Promise.all([
    supabase.auth.getUser(),supabase.rpc("own_dashboard_profile").maybeSingle<{id:string;role:string}>(),
  ]);
  if (!user) return Response.json({ error: "ابتدا وارد حساب شو." }, { status: 401 });

  const purpose = request.nextUrl.searchParams.get("purpose") || "content";
  if (!profile || profile.id !== user.id) return Response.json({error:"برای این نوع آپلود دسترسی نداری."},{status:403});
  let allowed = false;
  if (profile?.role === "content_manager") {
    allowed = ["content", "podcast-audio"].includes(purpose);
  } else if (profile?.role === "counselor") {
    const { data: counselor } = await supabase.from("counselor_profiles").select("approval_status").eq("user_id", user.id).single();
    allowed = counselor?.approval_status === "approved" && ["content", "podcast-audio"].includes(purpose);
  } else if (profile?.role === "exam_designer" && ["exam-question", "exam-explanation"].includes(purpose)) {
    allowed = true;
  } else if (profile?.role === "student" && purpose === "exam-answer") {
    const { count } = await supabase.from("counselor_students").select("id", { count: "exact", head: true }).eq("student_id", user.id);
    allowed = Boolean(count);
  }
  if (!allowed) return Response.json({ error: "برای این نوع آپلود دسترسی نداری." }, { status: 403 });

  // Files live in Nova's own storage in Iran (bucket "media"), not ImageKit.
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  const internal = (process.env.SUPABASE_INTERNAL_URL || "http://supa-jyr-service").replace(/\/$/, "");
  const publicBase = (process.env.NEXT_PUBLIC_SUPABASE_URL || "https://api.nova-academy.ir").replace(/\/$/, "");
  if (!serviceKey) return Response.json({ error: "فضای آپلود هنوز تنظیم نشده است." }, { status: 503 });
  const folders: Record<string, string> = {
    content: "nova/resources",
    "podcast-audio": "nova/podcasts/audio",
    "exam-question": "nova/exams/questions",
    "exam-explanation": "nova/exams/explanations",
    "exam-answer": "nova/exams/answers",
  };
  const rawExt = (request.nextUrl.searchParams.get("ext") || "").toLowerCase().replace(/[^a-z0-9]/g, "").slice(0, 5);
  const ext = rawExt ? `.${rawExt}` : "";
  const path = `2936832/${folders[purpose]}/${randomUUID()}${ext}`;
  const signed = await fetch(`${internal}/storage/v1/object/upload/sign/media/${path}`, {
    method: "POST",
    headers: { Authorization: `Bearer ${serviceKey}`, apikey: serviceKey },
    cache: "no-store",
  }).catch(() => null);
  if (!signed?.ok) return Response.json({ error: "فضای آپلود در دسترس نیست. کمی بعد دوباره امتحان کن." }, { status: 503 });
  const { url } = (await signed.json()) as { url: string };
  return Response.json({
    signedUrl: `${publicBase}/storage/v1${url}`,
    publicUrl: `${publicBase}/storage/v1/object/public/media/${path}`,
    // Legacy fields kept so existing client checks stay satisfied.
    token: "storage",
    expire: Math.floor(Date.now() / 1000) + 7200,
    signature: "storage",
    publicKey: "storage",
  });
}
