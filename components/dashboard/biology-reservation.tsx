"use client";
import {useEffect,useState} from 'react';
import {submitBiologyReceipt} from '@/app/dashboard/student/biology-notes/actions';
export function BiologyReservation({order}:{order:{id:string;title:string;base_price:number;discount_percent:number;payable:number;expires_at:string}}){
 const [now,setNow]=useState<number|null>(null);
 useEffect(()=>{setNow(Date.now());const id=setInterval(()=>setNow(Date.now()),1000);return()=>clearInterval(id);},[]);
 const expires=Date.parse(order.expires_at),valid=now!==null&&Number.isFinite(expires)&&now<expires;
 const left=valid?Math.ceil((expires-now)/1000):0;
 return <section className="portal-card"><h2>رزرو {order.title}</h2><p>قیمت اصلی: {order.base_price.toLocaleString('en-US')} تومان · تخفیف: {order.discount_percent}٪</p><p>مبلغ قابل واریز: <strong>{order.payable.toLocaleString('en-US')} تومان</strong></p>
 {now===null?<p>در حال بررسی زمان رزرو؛ هنوز وجهی واریز نکن.</p>:valid?<><p>زمان باقی‌مانده رزرو: <strong dir="ltr">{Math.floor(left/60)}:{String(left%60).padStart(2,'0')}</strong>. پیش از پایان آن واریز و فیش را ارسال کن. ساعت دستگاه باید درست باشد.</p>
 <dl><dt>شماره کارت</dt><dd dir="ltr">6219861870360897</dd><dt>شماره شبا</dt><dd dir="ltr">IR300560611828006622585901</dd><dt>صاحب حساب</dt><dd>یاسمین شریفی نسب</dd></dl>
 <form action={submitBiologyReceipt}><input type="hidden" name="order" value={order.id}/><label>عکس فیش <input type="file" name="receipt" accept="image/jpeg,image/png,image/webp" required/></label><p>تصویر JPG، PNG یا WebP تا 5 مگابایت.</p><button className="button">ارسال فیش برای بررسی</button></form></>:<p role="alert">زمان رزرو پایان یافته است؛ وجهی واریز نکن. اگر قبلاً واریز کرده‌ای، قبل از تلاش دوباره با پشتیبانی تماس بگیر.</p>}
 </section>;
}
