import Link from 'next/link';
import {requireProfile} from '@/lib/auth';
import {courseDurationLabel,courseTypeLabel} from '@/lib/courses';
import {markRenewalReviewed} from '@/app/dashboard/admin/registrations/renewal-actions';

type Row={id:string;student_id:string;full_name:string;phone:string|null;grade:number;course:string;months:number;base_price:number;discount_percent:number;payable_price:number;created_at:string};
// In the review list each row shows its own renewal receipt; this section only catches
// pending requests of students who are not in that list.
export async function StudentRenewalRequests({outsideReviewOnly=false}:{outsideReviewOnly?:boolean}={}){
 const {supabase}=await requireProfile(['admin']);
 const [{data,error},reviews]=await Promise.all([supabase.rpc('admin_list_student_renewals'),outsideReviewOnly?supabase.rpc('admin_student_plan_service_reviews'):Promise.resolve({data:[],error:null})]);
 if(reviews.error)return <section className="portal-card"><p role="alert">دریافت درخواست‌های تمدید انجام نشد؛ صفحه را تازه کن.</p></section>;
 const inReview=new Set(((reviews.data??[]) as {student_id:string}[]).map(r=>r.student_id));
 if(error||!Array.isArray(data))return <section className="portal-card"><p role="alert">دریافت درخواست‌های تمدید انجام نشد؛ صفحه را تازه کن.</p></section>;
 const rows=(data as Row[]).filter(r=>!inReview.has(r.student_id));if(!rows.length)return null;
 return <section className="portal-card renewal-requests" aria-label="درخواست‌های تمدید"><h2>درخواست‌های تمدید در انتظار بررسی</h2><p>این دانش‌آموزها در فهرست بالا نیستند ولی فیش تمدید فرستاده‌اند. با ثبت بررسی، پیام تمدید از پنل‌شان برداشته می‌شود.</p>
  {rows.map(row=><article key={row.id}><strong>{row.full_name||'دانش‌آموز'}</strong>{row.phone&&<small dir="ltr">{row.phone}</small>}<p>{courseTypeLabel(row.course)} · {courseDurationLabel(row.months)} · پایه {row.grade.toLocaleString('fa-IR')}</p><p>قیمت دوره: {row.base_price.toLocaleString('fa-IR')} تومان{row.discount_percent>0?` · تخفیف ${row.discount_percent.toLocaleString('fa-IR')}٪`:''} · مبلغ واریز: <strong>{row.payable_price.toLocaleString('fa-IR')} تومان</strong></p><div><Link href={`/api/renewals/${row.id}/receipt`} target="_blank" rel="noopener">مشاهده فیش واریزی</Link><form action={markRenewalReviewed}><input type="hidden" name="request_id" value={row.id}/><button type="submit" className="button button-secondary">ادامهٔ خدمات تأیید شد</button></form></div></article>)}
 </section>;
}
