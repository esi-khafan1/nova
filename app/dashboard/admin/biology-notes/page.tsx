import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireSuperAdmin } from "@/lib/super-admin";
import { setBiologyPrice, setBiologyVisibility } from "./actions";
import { BiologyNotePreview } from "@/components/dashboard/biology-note-preview";
import { BnBadge } from "@/components/dashboard/biology-ui";
import "@/app/biology-flow.css";

type Note={id:string;title:string;grade:number;price:number|null;published:boolean;has_pdf:boolean;cover_path:string|null};
const gradeLabel:Record<number,string>={10:"دهم",11:"یازدهم",12:"دوازدهم"};
export default async function BiologyPrices({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const {supabase,profile}=await requireSuperAdmin();const params=await searchParams;const {data,error}=await supabase.rpc("biology_manage_list");
 return <DashboardShell role="admin" name={profile.full_name} isSuperAdmin><div className="bn-page">
 <section className="bn-hero"><div><span className="bn-eyebrow">مدیریت نووا</span><h1>قیمت و نمایش جزوه‌ها</h1><p>برای هر جزوه قیمت بگذار و تعیین کن در سایت دیده شود یا نه.</p></div><Link href="/dashboard/admin">بازگشت ←</Link></section>
 {params.error&&<p className="bn-alert err" role="alert">ثبت قیمت انجام نشد؛ مبلغ را با اعداد انگلیسی وارد کن.</p>}{params.saved&&<p className="bn-alert ok" role="status">قیمت ثبت شد.</p>}
 {params.visibility_error&&<p className="bn-alert err" role="alert">تغییر نمایش انجام نشد؛ قیمت و فایل جزوه را بررسی کن.</p>}
 {params.visibility==='hide'&&<p className="bn-alert ok" role="status">جزوه از نمایش در سایت برداشته شد.</p>}{params.visibility==='show'&&<p className="bn-alert ok" role="status">جزوه دوباره در سایت نمایش داده می‌شود.</p>}
 {error||!Array.isArray(data)?<p className="bn-alert err" role="alert">دریافت فهرست انجام نشد.</p>:(data as Note[]).length?<div className="bn-list">{[...(data as Note[])].sort((a,b)=>Number(a.price!==null)-Number(b.price!==null)).map(n=><article className="bn-item" key={n.id}>
 <div className="bn-item-head"><h3>{n.title}</h3><BnBadge tone="blue">پایه {gradeLabel[n.grade]??n.grade}</BnBadge></div>
 <div className="bn-meta">{!n.has_pdf?<BnBadge tone="red">فایل ثبت نشده</BnBadge>:n.price===null?<BnBadge tone="orange">در انتظار تعیین قیمت</BnBadge>:n.published?<BnBadge tone="green">در سایت نمایش داده می‌شود</BnBadge>:<BnBadge tone="gray">از نمایش برداشته شده</BnBadge>}</div>
 <BiologyNotePreview id={n.id} hasCover={!!n.cover_path} hasPdf={n.has_pdf}/>
 <form action={setBiologyPrice} className="bn-inline"><input type="hidden" name="id" value={n.id}/><label className="bn-field">قیمت (تومان)<input type="number" name="price" required min={1000} max={1000000000} step="1" defaultValue={n.price??undefined} placeholder="مثلاً 100000"/></label><button className="bn-btn">ثبت قیمت</button></form>
 {(n.published || (n.price!==null && n.has_pdf)) && <form action={setBiologyVisibility}><input type="hidden" name="id" value={n.id}/><input type="hidden" name="visibility" value={n.published?"hide":"show"}/><button className={`bn-btn bn-sm ${n.published?"bn-danger":"bn-ghost"}`} type="submit">{n.published?"برداشتن از نمایش":"نمایش دوباره در سایت"}</button></form>}
 </article>)}</div>:<div className="bn-empty">هنوز جزوه‌ای ثبت نشده است.</div>}
 </div></DashboardShell>;
}
