import Link from 'next/link';import {DashboardShell} from '@/components/dashboard/dashboard-shell';import {requireProfile} from '@/lib/auth';import {BiologyReservation} from '@/components/dashboard/biology-reservation';
import {BnBadge,BnPrice,BnSteps,type BnTone} from '@/components/dashboard/biology-ui';
import '@/app/biology-flow.css';
type Order={id:string;note_id:string;title:string;base_price:number;discount_percent:number;payable:number;status:'reserved'|'pending'|'approved'|'rejected'|'expired';expires_at:string;rejection_reason:string|null};
const statusView:Record<Order['status'],[BnTone,string]>={approved:['green','تأیید شده'],pending:['orange','در انتظار بررسی فیش'],rejected:['red','فیش رد شده'],expired:['gray','رزرو منقضی شده'],reserved:['blue','رزرو در انتظار ارسال فیش']};
export default async function MyBiologyNotes({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const {supabase,profile}=await requireProfile(['student'],true);const params=await searchParams;const {data,error}=await supabase.rpc('biology_student_orders');const orders=Array.isArray(data)?data as Order[]:[];const reservation=orders.find(x=>x.id===params.order&&x.status==='reserved');
 return <DashboardShell role="student" name={profile.full_name}><div className="bn-page">
 <section className="bn-hero"><div><span className="bn-eyebrow">کتابخانه من</span><h1>جزوه‌های زیست نووا</h1><p>وضعیت سفارش‌ها و جزوه‌هایی که خریده‌ای را اینجا ببین.</p></div><Link href="/#biology-notes">مشاهده جزوه‌ها ←</Link></section>
 {params.submitted&&<p className="bn-alert ok" role="status">فیش ارسال شد و پس از بررسی مدیر نتیجه در همین صفحه نمایش داده می‌شود.</p>}
 {params.error&&<p className="bn-alert err" role="alert">عملیات انجام نشد؛ ممکن است رزرو منقضی شده باشد. اگر وجه واریز کرده‌ای، پیش از تلاش دوباره با پشتیبانی تماس بگیر.</p>}
 {reservation&&<><BnSteps current={2}/><BiologyReservation order={reservation} codeStatus={params.code}/></>}
 <div className="bn-section-title"><h2>سفارش‌های من</h2>{orders.length>0&&<span>{orders.length} سفارش</span>}</div>
 {error||!Array.isArray(data)?<p className="bn-alert err" role="alert">دریافت وضعیت سفارش‌ها انجام نشد.</p>:orders.length?<div className="bn-list">{orders.map(o=>{const [tone,label]=statusView[o.status]??statusView.reserved;return <article key={o.id} className="bn-item">
  <div className="bn-item-head"><h3>{o.title}</h3><BnBadge tone={tone}>{label}</BnBadge></div>
  <BnPrice base={o.base_price} discount={o.discount_percent} payable={o.payable}/>
  {o.rejection_reason&&<p className="bn-alert err">دلیل رد: {o.rejection_reason}</p>}
  {o.status==='pending'&&<p className="bn-muted">فیش تو رسیده و در صف بررسی است؛ نیازی به ارسال دوباره نیست.</p>}
  {o.status==='approved'&&<Link className="bn-btn" href={`/dashboard/student/biology-notes/${o.note_id}`}>مشاهده جزوه</Link>}
  {o.status==='reserved'&&o.id!==params.order&&<Link className="bn-btn bn-accent" href={`/dashboard/student/biology-notes?order=${o.id}`}>مشاهده مبلغ و ارسال فیش</Link>}
  {o.status==='rejected'&&<><p className="bn-muted">اگر قبلاً واریز کرده‌ای، دوباره وجه واریز نکن. برای ارسال مجدد فیش، جزوه را دوباره انتخاب کن؛ اگر مبلغ جدید با مبلغ واریزشده تفاوت دارد، با پشتیبانی تماس بگیر.</p><Link className="bn-btn bn-ghost" href='/#biology-notes'>انتخاب دوباره و ارسال فیش</Link></>}
 </article>;})}</div>:<div className="bn-empty"><p>هنوز سفارشی ثبت نکرده‌ای.</p><Link className="bn-btn bn-accent" href="/#biology-notes">دیدن جزوه‌ها</Link></div>}
 </div></DashboardShell>;
}
