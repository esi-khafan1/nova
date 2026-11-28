import Link from 'next/link';import {requireProfile} from '@/lib/auth';import {reviewBiologyOrder} from '@/app/dashboard/admin/registrations/biology-actions';
import {BnBadge} from '@/components/dashboard/biology-ui';
import '@/app/biology-flow.css';
type Row={id:string;student_name:string;phone:string|null;title:string;base_price:number;discount_percent:number;payable:number};
export async function BiologyOrders(){
 const {supabase}=await requireProfile(['admin']);const {data,error}=await supabase.rpc('biology_admin_orders');
 if(error||!Array.isArray(data))return <section className="bn-page"><div className="bn-card"><h2>درخواست‌های جزوه</h2><p className="bn-alert err" role="alert">دریافت درخواست‌های جزوه انجام نشد.</p></div></section>;
 if(!data.length)return null;
 return <section className="bn-page" aria-label="درخواست‌های جزوه" style={{marginBottom:24}}>
 <div className="bn-card" style={{display:'flex',justifyContent:'space-between',alignItems:'center',gap:12,flexWrap:'wrap'}}><div><h2>درخواست‌های جزوه در انتظار بررسی</h2><p>فیش و مبلغ را بررسی کن؛ تأیید تنها دسترسی به این جزوه را فعال می‌کند.</p></div><BnBadge tone="orange">{data.length} درخواست</BnBadge></div>
 <div className="bn-list">{(data as Row[]).map(row=><article className="bn-item" key={row.id}>
  <div className="bn-item-head"><div><h3>{row.student_name||'دانش‌آموز'}</h3>{row.phone&&<p className="bn-muted" dir="ltr" style={{textAlign:'right'}}>{row.phone}</p>}</div><BnBadge tone="orange">در انتظار</BnBadge></div>
  <div className="bn-bank" style={{gap:0,padding:'6px 14px'}}><div className="bn-row"><span>جزوه</span><b>{row.title}</b></div><div className="bn-row"><span>قیمت اصلی</span><b>{row.base_price.toLocaleString('en-US')} تومان</b></div><div className="bn-row"><span>تخفیف</span><b>{row.discount_percent}٪</b></div><div className="bn-row total"><span>مبلغ واریز</span><b>{row.payable.toLocaleString('en-US')} تومان</b></div></div>
  <Link className="bn-btn bn-ghost bn-sm" href={`/api/biology-notes/orders/${row.id}/receipt`} target="_blank" rel="noopener">مشاهده فیش ↗</Link>
  <div style={{display:"grid",gap:10}}><form action={reviewBiologyOrder}><input type="hidden" name="id" value={row.id}/><input type="hidden" name="decision" value="approved"/><button className="bn-btn" style={{width:'100%'}}>تأیید فیش و دسترسی</button></form>
  <details className="bn-reject"><summary className="bn-btn bn-danger" style={{width:"100%"}}>رد فیش</summary><form action={reviewBiologyOrder}><input type="hidden" name="id" value={row.id}/><input type="hidden" name="decision" value="rejected"/><label className="bn-field">دلیل رد (برای دانش‌آموز نمایش داده می‌شود)<textarea name="reason" minLength={5} maxLength={500} required/></label><button className="bn-btn bn-danger">ثبت رد فیش</button></form></details></div>
 </article>)}</div></section>;
}
