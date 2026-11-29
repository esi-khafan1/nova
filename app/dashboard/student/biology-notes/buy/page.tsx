import Link from 'next/link';import {redirect} from 'next/navigation';
import {DashboardShell} from '@/components/dashboard/dashboard-shell';import {getRequestUser} from '@/lib/supabase/request-auth';import {requireProfile} from '@/lib/auth';import {parseBiologyCatalog} from '@/lib/biology-notes';import {reserveBiology} from '../actions';
import {BiologyNoteCopy} from '@/components/biology-note-copy';
import {BnSteps} from '@/components/dashboard/biology-ui';
import '@/app/biology-flow.css';
const gradeLabel:Record<number,string>={10:'دهم',11:'یازدهم',12:'دوازدهم'};
export default async function BiologyBuy({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const params=await searchParams;const id=params.note??'';if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id))redirect('/#biology-notes');
 const {user}=await getRequestUser();if(!user)redirect(`/auth?next=${encodeURIComponent(`/dashboard/student/biology-notes/buy?note=${id}`)}`);
 const {profile,supabase}=await requireProfile(['student'],true);const {data,error}=await supabase.rpc('biology_public_catalog');const catalog=error?null:parseBiologyCatalog(data,process.env.NEXT_PUBLIC_SUPABASE_URL??'');const note=catalog?.items.find(x=>x.id===id);
 return <DashboardShell role="student" name={profile.full_name}><div className="bn-page">
 <section className="bn-hero"><div><span className="bn-eyebrow">خرید جزوه</span><h1>خرید جزوه زیست نووا</h1><p>مبلغ نهایی در مرحله بعد برای 30 دقیقه برایت رزرو می‌شود.</p></div><Link href="/dashboard/student/biology-notes">جزوه‌های من ←</Link></section>
 <BnSteps current={1}/>
 {note?<section className="bn-card"><div className="bn-split">
  <div className="bn-summary"><div><h2>{note.title}</h2><p>جزوه زیست پایه {gradeLabel[note.grade]}</p><BiologyNoteCopy id={note.id}/></div>
   <div><div className="bn-row"><span>قیمت اصلی</span><b>{note.price.toLocaleString('en-US')} تومان</b></div><div className="bn-row"><span>تخفیف</span><b>در مرحله رزرو محاسبه می‌شود</b></div></div>
   <p className="bn-alert warn">در مرحله بعد مبلغ و وضعیت تخفیف برای 30 دقیقه رزرو می‌شود. تا تأیید رزرو هیچ وجهی واریز نکن.</p>
   <form action={reserveBiology}><input type="hidden" name="note" value={id}/><button className="bn-btn bn-accent">بررسی مبلغ و رزرو</button></form>
  </div>
  <div className="bn-cover">{note.coverUrl?<img src={note.coverUrl} alt={`جلد ${note.title}`}/>:<span>زیست نووا</span>}</div>
 </div></section>:<p className="bn-alert err" role="alert">جزوه در دسترس نیست؛ لطفاً وجهی واریز نکن.</p>}
 </div></DashboardShell>;
}
