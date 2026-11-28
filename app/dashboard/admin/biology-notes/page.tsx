import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireSuperAdmin } from "@/lib/super-admin";
import { setBiologyPrice } from "./actions";
type Note={id:string;title:string;grade:number;price:number|null;published:boolean;has_pdf:boolean};
export default async function BiologyPrices({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const {supabase,profile}=await requireSuperAdmin();const params=await searchParams;const {data,error}=await supabase.rpc("biology_manage_list");
 return <DashboardShell role="admin" name={profile.full_name} isSuperAdmin><section className="portal-heading"><div><span>مدیریت نووا</span><h1>قیمت جزوه‌ها</h1></div><Link href="/dashboard/admin">بازگشت</Link></section>
 {params.error&&<p role="alert">ثبت قیمت انجام نشد؛ مبلغ را با اعداد انگلیسی وارد کن.</p>}{params.saved&&<p role="status">قیمت ثبت شد.</p>}
 {error||!Array.isArray(data)?<p role="alert">دریافت فهرست انجام نشد.</p>:(data as Note[]).length?[...(data as Note[])].sort((a,b)=>Number(a.price!==null)-Number(b.price!==null)).map(n=><form className="portal-card" action={setBiologyPrice} key={n.id}><h2>{n.title} · پایه {n.grade}</h2><p>{!n.has_pdf?"فایل ثبت نشده":n.price===null?"در انتظار تعیین قیمت":n.published?"در سایت نمایش داده می‌شود":"با ثبت قیمت، در سایت نمایش داده می‌شود"}</p><input type="hidden" name="id" value={n.id}/><label>قیمت به تومان <input type="number" name="price" required min={1000} max={1000000000} step="1" defaultValue={n.price??undefined}/></label> <button className="button">ثبت قیمت</button></form>):<p>هنوز جزوه‌ای ثبت نشده است.</p>}
 </DashboardShell>;
}
