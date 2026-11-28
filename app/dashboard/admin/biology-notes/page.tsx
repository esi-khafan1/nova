import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireSuperAdmin } from "@/lib/super-admin";
import { setBiologyPrice, setBiologyVisibility } from "./actions";
import { BiologyNotePreview } from "@/components/dashboard/biology-note-preview";

type Note={id:string;title:string;grade:number;price:number|null;published:boolean;has_pdf:boolean;cover_path:string|null};
export default async function BiologyPrices({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const {supabase,profile}=await requireSuperAdmin();const params=await searchParams;const {data,error}=await supabase.rpc("biology_manage_list");
 return <DashboardShell role="admin" name={profile.full_name} isSuperAdmin><section className="portal-heading"><div><span>مدیریت نووا</span><h1>قیمت و نمایش جزوه‌ها</h1></div><Link href="/dashboard/admin">بازگشت</Link></section>
 {params.error&&<p role="alert">ثبت قیمت انجام نشد؛ مبلغ را با اعداد انگلیسی وارد کن.</p>}{params.saved&&<p role="status">قیمت ثبت شد.</p>}
 {params.visibility_error&&<p role="alert">تغییر نمایش انجام نشد؛ قیمت و فایل جزوه را بررسی کن.</p>}
 {params.visibility==='hide'&&<p role="status">جزوه از نمایش در سایت برداشته شد.</p>}{params.visibility==='show'&&<p role="status">جزوه دوباره در سایت نمایش داده می‌شود.</p>}
 {error||!Array.isArray(data)?<p role="alert">دریافت فهرست انجام نشد.</p>:(data as Note[]).length?[...(data as Note[])].sort((a,b)=>Number(a.price!==null)-Number(b.price!==null)).map(n=><article className="portal-card" key={n.id}>
 <h2>{n.title} · پایه {n.grade}</h2>
 <p>{!n.has_pdf?"فایل ثبت نشده":n.price===null?"در انتظار تعیین قیمت":n.published?"در سایت نمایش داده می‌شود":"از نمایش در سایت برداشته شده"}</p>
 <BiologyNotePreview id={n.id} hasCover={!!n.cover_path} hasPdf={n.has_pdf}/>
 <form action={setBiologyPrice}><input type="hidden" name="id" value={n.id}/><label>قیمت به تومان <input type="number" name="price" required min={1000} max={1000000000} step="1" defaultValue={n.price??undefined}/></label> <button className="button">ثبت قیمت</button></form>
 {(n.published || (n.price!==null && n.has_pdf)) && <form action={setBiologyVisibility}><input type="hidden" name="id" value={n.id}/><input type="hidden" name="visibility" value={n.published?"hide":"show"}/><button className="button button-secondary" type="submit">{n.published?"برداشتن از نمایش":"نمایش دوباره"}</button></form>}
 </article>):<p>هنوز جزوه‌ای ثبت نشده است.</p>}
 </DashboardShell>;
}
