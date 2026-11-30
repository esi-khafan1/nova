import Link from "next/link";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { requireProfile } from "@/lib/auth";
import { BiologyNoteEditor, type EditableBiologyNote } from "@/components/dashboard/biology-note-editor";
import { BiologyNotePreview } from "@/components/dashboard/biology-note-preview";
import { BnBadge, BnFile } from "@/components/dashboard/biology-ui";
import { deskArchive, deskGrant, deskReview } from "./desk-actions";
import { BIOLOGY_DISPLAY_CAP, displayDiscountRemaining } from "@/lib/biology-notes";
import "@/app/biology-flow.css";

const base="/dashboard/content_manager/biology-notes";
const gradeLabel:Record<number,string>={10:"دهم",11:"یازدهم",12:"دوازدهم"};
type Order={id:string;note_id:string;title:string;status:"pending"|"approved"|"rejected";payable:number;base_price:number;discount_percent:number;created_at:string;rejection_reason:string|null;manual:boolean};
type Student={id:string;full_name:string;phone:string|null;grade:number|null;created_at:string;blocked:boolean;orders:Order[]};
type DeskNote={id:string;title:string;grade:number;price:number;price_40:number|null;price_60:number|null;published:boolean;archived:boolean};
type Note=EditableBiologyNote&{archived?:boolean};
const statusBadge={pending:<BnBadge tone="orange">فیش در انتظار بررسی</BnBadge>,approved:<BnBadge tone="green">دسترسی فعال</BnBadge>,rejected:<BnBadge tone="red">فیش رد شده</BnBadge>};
const toman=(n:number)=>`${n.toLocaleString("en-US")} تومان`;
const fa=(n:number)=>n.toLocaleString("fa-IR");
function pay(n:DeskNote,d:0|40|60){if(d===40)return n.price_40!==null&&n.price_40<n.price?n.price_40:Math.floor((n.price*60+50)/100);if(d===60)return n.price_60!==null&&n.price_60<n.price?n.price_60:Math.floor((n.price*40+50)/100);return n.price;}
function noteStatus(n:Note){return n.archived?<BnBadge tone="gray">بایگانی‌شده</BnBadge>:!n.has_pdf?<BnBadge tone="red">فایل ثبت نشده</BnBadge>:n.price===null?<BnBadge tone="orange">در انتظار قیمت</BnBadge>:n.published?<BnBadge tone="green">در سایت</BnBadge>:<BnBadge tone="gray">پنهان</BnBadge>;}
const messages:Record<string,[string,string]>={
 approved:["ok","فیش تأیید شد و دسترسی دانش‌آموز فعال شد."],rejected:["ok","فیش رد شد و دلیل آن برای دانش‌آموز نمایش داده می‌شود."],granted:["ok","جزوه به دانش‌آموز اختصاص یافت و فیش ثبت شد."],
 archived:["ok","جزوه بایگانی شد و دیگر در سایت نمایش داده نمی‌شود؛ خریداران همچنان به آن دسترسی دارند."],restored:["ok","جزوه از بایگانی خارج شد."],
 review:["err","ثبت بررسی انجام نشد؛ اگر رد می‌کنی، دلیل حداقل ۵ حرف باشد."],grant:["err","اختصاص جزوه انجام نشد؛ دوباره تلاش کن."],file:["err","فایل فیش باید تصویر JPG، PNG یا WEBP و حداکثر ۵ مگابایت باشد."],
 owned:["err","این دانش‌آموز قبلاً به این جزوه دسترسی دارد."],pending:["err","این دانش‌آموز برای همین جزوه فیش در انتظار دارد؛ همان را تأیید کن."],archive:["err","بایگانی انجام نشد."],
};

export default async function BiologyDesk({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const {supabase,profile}=await requireProfile(["content_manager"]);const params=await searchParams;
 const tab=params.tab==="notes"?"notes":"students";
 const q=(params.q??"").trim().slice(0,80);const page=Math.max(0,Math.min(100000,Math.floor(Number(params.page)||0)));
 const msg=messages[params.ok??params.err??""];
 const hidden=<><input type="hidden" name="_tab" value={tab}/>{q&&<input type="hidden" name="_q" value={q}/>}{page>0&&<input type="hidden" name="_page" value={page}/>}</>;
 const link=(p:Record<string,string|number|undefined>)=>{const s=new URLSearchParams();for(const [k,v] of Object.entries(p))if(v!==undefined&&v!==""&&v!==0)s.set(k,String(v));const t=s.toString();return t?`${base}?${t}`:base;};

 let body;
 if(tab==="notes"){
  const {data,error}=await supabase.rpc("biology_manage_list");
  const notes=Array.isArray(data)?data as Note[]:[];
  body=<>
   <section className="bn-card"><div style={{marginBottom:16}}><h2>افزودن جزوه جدید</h2><p>بعد از ذخیره، جزوه برای تعیین قیمت به مدیر نمایش داده می‌شود.</p></div><BiologyNoteEditor uploader={profile.id}/></section>
   <div className="bn-section-title"><h2>جزوه‌های ثبت‌شده</h2>{notes.length>0&&<span>{fa(notes.length)} جزوه</span>}</div>
   {error?<p className="bn-alert err" role="alert">فهرست دریافت نشد.</p>:notes.length?<div style={{display:"grid",gap:12}}>{notes.map(item=><details className="bn-details" key={item.id}><summary><span style={{display:"flex",gap:10,alignItems:"center",flexWrap:"wrap"}}>{item.title}<BnBadge tone="blue">پایه {gradeLabel[item.grade]??item.grade}</BnBadge>{noteStatus(item)}</span></summary><div>
    <form action={deskArchive} className="bn-desk-archive"><input type="hidden" name="id" value={item.id}/><input type="hidden" name="archived" value={item.archived?"0":"1"}/><p className="bn-muted">{item.archived?"این جزوه بایگانی است و در سایت دیده نمی‌شود.":"با بایگانی، جزوه از سایت برداشته می‌شود ولی خریداران همچنان به آن دسترسی دارند."}</p><button className={`bn-btn bn-sm ${item.archived?"bn-ghost":"bn-danger"}`}>{item.archived?"خروج از بایگانی":"بایگانی جزوه"}</button></form>
    <BiologyNotePreview id={item.id} hasCover={!!item.cover_path} hasPdf={item.has_pdf}/><BiologyNoteEditor item={item} uploader={profile.id}/></div></details>)}</div>:<div className="bn-empty">هنوز جزوه‌ای ثبت نشده است.</div>}
  </>;
 }else{
  const [st,nt,cat]=await Promise.all([supabase.rpc("biology_desk_students",{search:q||null,page_no:page}),supabase.rpc("biology_desk_notes"),supabase.rpc("biology_public_catalog")]);
  // Same 40% slots the site counts: when they run out, a manual Telegram receipt is recorded at full price.
  const realLeft=typeof (cat.data as {remaining?:unknown}|null)?.remaining==="number"?(cat.data as {remaining:number}).remaining:null;const slotsOpen=realLeft===null||realLeft>0;
  const res=st.data as {total:number;rows:Student[];pending:number;buyers:number}|null;const notes=(Array.isArray(nt.data)?nt.data:[]) as DeskNote[];
  const pages=res?Math.max(1,Math.ceil(res.total/20)):1;
  body=<>
   <section className="bn-card bn-desk-bar">
    <div className="bn-desk-stats"><span><b>{fa(res?.pending??0)}</b> فیش در انتظار</span><span><b>{fa(res?.buyers??0)}</b> دانش‌آموز سفارش‌دار</span><span><b>{fa(res?.total??0)}</b> {q?"نتیجه":"دانش‌آموز"}</span>{realLeft!==null&&<span><b>{fa(displayDiscountRemaining(realLeft))}</b> از {fa(BIOLOGY_DISPLAY_CAP)} ظرفیت ۴۰٪</span>}</div>
    <form method="get" action={base} className="bn-desk-search" role="search"><input type="search" name="q" defaultValue={q} placeholder="جستجوی نام یا شماره دانش‌آموز" aria-label="جستجوی دانش‌آموز" maxLength={80}/><button className="bn-btn bn-sm">جستجو</button>{q&&<Link className="bn-btn bn-sm bn-ghost" href={base}>پاک کردن</Link>}</form>
   </section>
   {st.error||!res?<p className="bn-alert err" role="alert">دریافت فهرست دانش‌آموزان انجام نشد.</p>:!res.rows.length?<div className="bn-empty">دانش‌آموزی پیدا نشد.</div>:
   <div className="bn-desk-list">{res.rows.map(s=>{const owned=new Set(s.orders.filter(o=>o.status!=="rejected").map(o=>o.note_id));const free=notes.filter(n=>!owned.has(n.id)&&!n.archived);const used40=s.orders.some(o=>o.status==="approved"&&o.discount_percent===40);const can40=slotsOpen&&!used40;
    return <article className="bn-desk-row" key={s.id}>
     <div className="bn-desk-who"><div><h3>{s.full_name||"بدون نام"}</h3><p className="bn-muted">{s.phone&&<span dir="ltr">{s.phone}</span>}{s.grade&&<> · پایه {gradeLabel[s.grade]??s.grade}</>}</p></div><div className="bn-meta">{s.blocked&&<BnBadge tone="red">حساب مسدود</BnBadge>}{!s.orders.length&&<BnBadge tone="gray">بدون سفارش</BnBadge>}</div></div>
     {s.orders.length>0&&<div className="bn-desk-orders">{s.orders.map(o=><div className="bn-desk-order" key={o.id}>
      <div className="bn-desk-order-head"><b>{o.title}</b>{statusBadge[o.status]}{o.manual&&<BnBadge tone="blue">ثبت دستی</BnBadge>}</div>
      <p className="bn-muted">{o.discount_percent>0?<>{toman(o.base_price)} با {fa(o.discount_percent)}٪ تخفیف → </>:null}<b>{toman(o.payable)}</b>{o.rejection_reason&&<> · دلیل رد: {o.rejection_reason}</>}</p>
      <div className="bn-desk-actions"><Link className="bn-btn bn-sm bn-ghost" href={`/api/biology-notes/orders/${o.id}/receipt`} target="_blank" rel="noopener">مشاهده فیش ↗</Link>
       {o.status==="pending"&&<><form action={deskReview}>{hidden}<input type="hidden" name="id" value={o.id}/><input type="hidden" name="decision" value="approved"/><button className="bn-btn bn-sm">تأیید و فعال‌سازی</button></form>
        <details className="bn-reject"><summary className="bn-btn bn-sm bn-danger">رد فیش</summary><form action={deskReview}>{hidden}<input type="hidden" name="id" value={o.id}/><input type="hidden" name="decision" value="rejected"/><label className="bn-field">دلیل رد (به دانش‌آموز نمایش داده می‌شود)<textarea name="reason" minLength={5} maxLength={500} required/></label><button className="bn-btn bn-sm bn-danger">ثبت رد</button></form></details></>}
      </div></div>)}</div>}
     {free.length>0&&<details className="bn-desk-grant"><summary>+ اختصاص جزوه و ثبت فیش</summary><form action={deskGrant} encType="multipart/form-data" className="bn-form">{hidden}<input type="hidden" name="student" value={s.id}/>
      <div className="bn-grid"><label className="bn-field">جزوه<select name="note" required>{free.map(n=><option key={n.id} value={n.id}>{n.title}{!n.published?" (پنهان)":""}</option>)}</select></label>
      <label className="bn-field">مبلغ پرداختی<select name="discount" defaultValue={can40?"40":"0"}>{([0,40,60] as const).map(d=><option key={d} value={d} disabled={d===40&&!can40}>{d===0?"قیمت کامل":`${fa(d)}٪ تخفیف`} — {free.length===1?toman(pay(free[0],d)):"طبق جزوه"}{d===40&&!can40?(used40?" (قبلاً گرفته)":" (ظرفیت تمام شد)"):""}</option>)}</select></label></div>
      {!can40&&<p className="bn-muted">{used40?"این دانش‌آموز قبلاً با ۴۰٪ تخفیف خرید کرده است.":"ظرفیت ۴۰٪ تمام شده؛ فیش با قیمت کامل (یا کد ۶۰٪) ثبت می‌شود."}</p>}
      <BnFile name="receipt" accept="image/jpeg,image/png,image/webp" required shrink label="تصویر فیش واریزی" hint="عکس یا اسکرین‌شات فیش"/>
      <button className="bn-btn bn-accent">ثبت فیش و فعال‌سازی دسترسی</button></form></details>}
    </article>;})}</div>}
   {res&&pages>1&&<nav className="bn-desk-pages" aria-label="صفحه‌بندی">{page>0?<Link className="bn-btn bn-sm bn-ghost" href={link({q,page:page-1})}>صفحه قبل</Link>:<span/>}<span>صفحه {fa(page+1)} از {fa(pages)}</span>{page+1<pages?<Link className="bn-btn bn-sm bn-ghost" href={link({q,page:page+1})}>صفحه بعد</Link>:<span/>}</nav>}
  </>;
 }
 return <DashboardShell role="content_manager" name={profile.full_name}><div className="bn-page">
  <section className="bn-hero"><div><span className="bn-eyebrow">مدیریت محتوا</span><h1>مدیریت جزوه‌های زیست</h1><p>فیش‌ها را بررسی کن، به دانش‌آموزانی که از تلگرام پرداخت کرده‌اند دسترسی بده و جزوه‌ها را مدیریت کن.</p></div><Link href="/dashboard/content_manager">میز بررسی محتوا ←</Link></section>
  <nav className="bn-desk-tabs" aria-label="بخش‌ها"><Link href={base} aria-current={tab==="students"?"page":undefined}>دانش‌آموزان و فیش‌ها</Link><Link href={`${base}?tab=notes`} aria-current={tab==="notes"?"page":undefined}>جزوه‌ها</Link></nav>
  {msg&&<p className={`bn-alert ${msg[0]}`} role={msg[0]==="err"?"alert":"status"}>{msg[1]}</p>}
  {body}
 </div></DashboardShell>;
}
