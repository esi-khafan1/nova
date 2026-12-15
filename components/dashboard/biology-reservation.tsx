"use client";
import {useEffect,useState} from 'react';
import {submitBiologyReceipt} from '@/app/dashboard/student/biology-notes/actions';
import {BnCopy,BnFile} from '@/components/dashboard/biology-ui';
export function BiologyReservation({order,codeStatus}:{order:{id:string;title:string;base_price:number;discount_percent:number;payable:number;expires_at:string};codeStatus?:string}){
 const [now,setNow]=useState<number|null>(null);
 useEffect(()=>{setNow(Date.now());const id=setInterval(()=>setNow(Date.now()),1000);return()=>clearInterval(id);},[]);
 const expires=Date.parse(order.expires_at),valid=now!==null&&Number.isFinite(expires)&&now<expires;
 const left=valid?Math.ceil((expires-now)/1000):0;
 return <section className="bn-card"><div className="bn-split">
  <div className="bn-form">
   <div className="bn-item-head"><div><h2>رزرو {order.title}</h2><p>مبلغ را واریز کن و عکس فیش را بفرست.</p></div>{valid&&<span className="bn-timer">⏱ <bdi dir="ltr">{Math.floor(left/60)}:{String(left%60).padStart(2,'0')}</bdi></span>}</div>
   {now===null?<p className="bn-alert info">در حال بررسی زمان رزرو؛ هنوز وجهی واریز نکن.</p>:valid?<>
    <p className="bn-alert warn">پیش از پایان زمان رزرو واریز و فیش را ارسال کن. ساعت دستگاه باید درست باشد.</p>
    <div className="bn-bank"><BnCopy label="شماره کارت" value="6219861870360897"/><BnCopy label="شماره شبا" value="IR300560611828006622585901"/><div className="bn-copy"><span>صاحب حساب</span><div><b>یاسمین شریفی نسب</b></div></div></div>
    <form action={submitBiologyReceipt} className="bn-form"><input type="hidden" name="order" value={order.id}/><BnFile name="receipt" accept="image/jpeg,image/png,image/webp" required shrink label="عکس فیش واریزی" hint="عکس یا اسکرین‌شات فیش"/><button className="bn-btn bn-accent">ارسال فیش برای بررسی</button></form>
   </>:<p className="bn-alert err" role="alert">زمان رزرو پایان یافته است؛ وجهی واریز نکن. اگر قبلاً واریز کرده‌ای، قبل از تلاش دوباره با پشتیبانی تماس بگیر.</p>}
  </div>
  <aside className="bn-card bn-summary" style={{boxShadow:'none',background:'#fbfdff'}}>
   <h3>خلاصه مبلغ</h3>
   <div>{order.discount_percent>0&&<><div className="bn-row"><span>قیمت اصلی</span><b>{order.base_price.toLocaleString('en-US')} تومان</b></div><div className="bn-row"><span>تخفیف</span><b>{order.discount_percent}٪</b></div></>}<div className="bn-row total"><span>مبلغ قابل واریز</span><b>{order.payable.toLocaleString('en-US')} تومان</b></div></div>
  </aside>
 </div></section>;
}
