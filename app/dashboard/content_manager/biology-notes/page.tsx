import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireProfile } from "@/lib/auth";
import { BiologyNoteEditor, type EditableBiologyNote } from "@/components/dashboard/biology-note-editor";
import { BiologyNotePreview } from "@/components/dashboard/biology-note-preview";
export default async function ContentBiologyNotes({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const {supabase,profile}=await requireProfile(["content_manager"]);const params=await searchParams;const {data,error}=await supabase.rpc("biology_manage_list");
 return <DashboardShell role="content_manager" name={profile.full_name}><section className="portal-heading"><div><span>مدیریت محتوا</span><h1>جزوه‌های زیست نووا</h1><p>نام، پایه، جلد و فایل جزوه را مدیریت کن.</p></div><Link href="/dashboard/content_manager">بازگشت</Link></section>
 {params.error&&<p className="portal-alert error" role="alert">ذخیره انجام نشد؛ نوع و حجم فایل‌ها را بررسی و دوباره تلاش کن.</p>}{params.saved&&<p role="status">جزوه ذخیره شد.</p>}
 <h2>جزوه جدید</h2><BiologyNoteEditor uploader={profile.id}/>
 <h2>جزوه‌های ثبت‌شده</h2>{error||!Array.isArray(data)?<p role="alert">فهرست دریافت نشد.</p>:data.length?(data as EditableBiologyNote[]).map(item=><details className="portal-card" key={item.id}><summary>{item.title} · پایه {item.grade}</summary><BiologyNotePreview id={item.id} hasCover={!!item.cover_path} hasPdf={item.has_pdf}/><BiologyNoteEditor item={item} uploader={profile.id}/></details>):<p>هنوز جزوه‌ای ثبت نشده است.</p>}
 </DashboardShell>;
}
