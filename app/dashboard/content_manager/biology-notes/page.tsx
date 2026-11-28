import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireProfile } from "@/lib/auth";
import { BiologyNoteEditor, type EditableBiologyNote } from "@/components/dashboard/biology-note-editor";
import { BiologyNotePreview } from "@/components/dashboard/biology-note-preview";
import { BnBadge } from "@/components/dashboard/biology-ui";
import "@/app/biology-flow.css";
const gradeLabel:Record<number,string>={10:"دهم",11:"یازدهم",12:"دوازدهم"};
function noteStatus(n:EditableBiologyNote){return !n.has_pdf?<BnBadge tone="red">فایل ثبت نشده</BnBadge>:n.price===null?<BnBadge tone="orange">در انتظار قیمت</BnBadge>:n.published?<BnBadge tone="green">در سایت</BnBadge>:<BnBadge tone="gray">پنهان</BnBadge>;}
export default async function ContentBiologyNotes({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const {supabase,profile}=await requireProfile(["content_manager"]);const params=await searchParams;const {data,error}=await supabase.rpc("biology_manage_list");
 return <DashboardShell role="content_manager" name={profile.full_name}><div className="bn-page">
 <section className="bn-hero"><div><span className="bn-eyebrow">مدیریت محتوا</span><h1>جزوه‌های زیست نووا</h1><p>نام، پایه، جلد و فایل جزوه را مدیریت کن. قیمت و نمایش را مدیر تعیین می‌کند.</p></div><Link href="/dashboard/content_manager">بازگشت ←</Link></section>
 {params.error&&<p className="bn-alert err" role="alert">ذخیره انجام نشد؛ نوع و حجم فایل‌ها را بررسی و دوباره تلاش کن.</p>}{params.saved&&<p className="bn-alert ok" role="status">جزوه ذخیره شد.</p>}
 <section className="bn-card"><div style={{marginBottom:16}}><h2>افزودن جزوه جدید</h2><p>بعد از ذخیره، جزوه برای تعیین قیمت به مدیر نمایش داده می‌شود.</p></div><BiologyNoteEditor uploader={profile.id}/></section>
 <div className="bn-section-title"><h2>جزوه‌های ثبت‌شده</h2>{Array.isArray(data)&&data.length>0&&<span>{data.length} جزوه</span>}</div>
 {error||!Array.isArray(data)?<p className="bn-alert err" role="alert">فهرست دریافت نشد.</p>:data.length?<div style={{display:"grid",gap:12}}>{(data as EditableBiologyNote[]).map(item=><details className="bn-details" key={item.id}><summary><span style={{display:"flex",gap:10,alignItems:"center",flexWrap:"wrap"}}>{item.title}<BnBadge tone="blue">پایه {gradeLabel[item.grade]??item.grade}</BnBadge>{noteStatus(item)}</span></summary><div><BiologyNotePreview id={item.id} hasCover={!!item.cover_path} hasPdf={item.has_pdf}/><BiologyNoteEditor item={item} uploader={profile.id}/></div></details>)}</div>:<div className="bn-empty">هنوز جزوه‌ای ثبت نشده است.</div>}
 </div></DashboardShell>;
}
