"use client";
import {useActionState,startTransition,type FormEvent} from 'react';
import {submitRenewal} from '@/app/dashboard/registration/renewal-actions';
import {courseDurationLabel,coursePrice,courseTypeLabel,type CourseSelection} from '@/lib/courses';
import type {CourseOffers} from '@/lib/course-offers';
import {studyFieldLabels} from '@/lib/study-catalog';

export function RenewalForm({selection,offers,studentName,phone}:{selection:CourseSelection;offers:CourseOffers;studentName?:string|null;phone?:string|null}){
 const telegramText=['سلام، فیش واریزی تمدید دوره:',studentName?`نام: ${studentName}`:'',phone?`شماره: ${phone}`:'',`دوره: ${courseTypeLabel(selection.course)} · ${courseDurationLabel(selection.months)} · پایهٔ ${selection.grade.toLocaleString('fa-IR')}${selection.field?` · ${studyFieldLabels[selection.field]}`:''}`].filter(Boolean).join('\n');
 const [state,action,pending]=useActionState(submitRenewal,{});
 const base=coursePrice(selection,offers),money=(n:number)=>n.toLocaleString('fa-IR');
 if(base===null)return <p role="alert">قیمت دوره در دسترس نیست؛ لطفاً وجهی واریز نکن.</p>;
 const submit=(event:FormEvent<HTMLFormElement>)=>{event.preventDefault();if(!event.currentTarget.reportValidity())return;startTransition(()=>action(new FormData(event.currentTarget)));};
 return <form className="registration-form" action={action} onSubmit={submit}>
  <section className="registration-course-summary" aria-label="دورهٔ انتخابی"><h2>درخواست تمدید</h2><dl><div><dt>پلن انتخابی</dt><dd>{courseTypeLabel(selection.course)}</dd></div><div><dt>بازهٔ انتخابی</dt><dd>{courseDurationLabel(selection.months)}</dd></div><div><dt>پایهٔ تحصیلی</dt><dd>{money(selection.grade)}</dd></div>{selection.field&&<div><dt>رشته</dt><dd>{studyFieldLabels[selection.field]}</dd></div>}</dl></section>
  <section className="registration-payment" aria-label="اطلاعات واریز"><h3>واریز و ارسال فیش</h3>
   <p>مبلغ قابل واریز: <strong>{money(base)} تومان</strong></p><p>این مبلغ پس از هماهنگی با نووا به کارت یا شبای زیر واریز شود؛ سپس عکس فیش را ارسال کن.</p>
   <dl><div><dt>شمارهٔ کارت</dt><dd dir="ltr">6219861870360897</dd></div><div><dt>شمارهٔ شبا</dt><dd dir="ltr">IR300560611828006622585901</dd></div><div><dt>صاحب کارت و حساب</dt><dd>یاسمین شریفی نسب</dd></div></dl><aside className="registration-receipt-alternative" aria-label="روش جایگزین ارسال فیش"><h4>روش جایگزین ارسال فیش</h4><p>فیش واریزی را برای این آیدی نیز می‌توانید ارسال بکنید تا خیال راحت تری داشته باشید</p><a className="button button-secondary" href={`https://t.me/NovaAcademy_Poshtibani?text=${encodeURIComponent(telegramText)}`} target="_blank" rel="noopener noreferrer"><span dir="ltr">@NovaAcademy_Poshtibani</span><span> · ارسال فیش در تلگرام</span></a></aside>
  </section>
  <input type="hidden" name="grade" value={selection.grade}/><input type="hidden" name="field" value={selection.field??''}/><input type="hidden" name="course" value={selection.course}/><input type="hidden" name="months" value={selection.months}/><input type="hidden" name="expected_price" value={base}/>
  <label className="registration-upload">عکس فیش تمدید<input name="receipt" type="file" accept="image/jpeg,image/png,image/webp" required/><small>JPG، PNG یا WebP تا ۵ مگابایت؛ فیش خصوصی است.</small></label>
  {state.error&&<p className="portal-alert error" role="alert">{state.error}</p>}{state.success&&<p className="portal-alert" role="status">{state.success}</p>}
  {!state.success&&<button className="button" disabled={pending}>{pending?'در حال ارسال…':'ارسال فیش تمدید برای بررسی'}</button>}
 </form>;
}
