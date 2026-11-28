"use client";
import {useState,type FormEvent} from 'react';
import {createClient} from '@/lib/supabase/client';
import {useRouter} from 'next/navigation';
import {receiptImageType} from '@/lib/registration';
import {BnFile} from '@/components/dashboard/biology-ui';
import {saveBiologyNote} from '@/app/dashboard/content_manager/biology-notes/actions';
export type EditableBiologyNote={id:string;title:string;grade:number;cover_path:string|null;has_pdf:boolean;published:boolean;price:number|null};
export function BiologyNoteEditor({item,uploader}:{item?:EditableBiologyNote;uploader:string}){
 const router=useRouter();
 const [busy,setBusy]=useState(false),[error,setError]=useState(''),[saved,setSaved]=useState(false);
 async function submit(e:FormEvent<HTMLFormElement>){
  e.preventDefault();if(busy||!e.currentTarget.reportValidity())return;
  const form=e.currentTarget;
  const data=new FormData(form),cover=data.get('cover'),pdf=data.get('pdf');
  const coverFile=cover instanceof File&&cover.size?cover:null,pdfFile=pdf instanceof File&&pdf.size?pdf:null;
  if((!item&&(!coverFile||!pdfFile))||(coverFile&&coverFile.size>5*1024*1024)||(pdfFile&&pdfFile.size>50*1024*1024)){setError('تصویر و PDF معتبر با حجم مجاز انتخاب کن.');return;}
  const coverType=coverFile?receiptImageType(new Uint8Array(await coverFile.slice(0,32).arrayBuffer())):null;
  if((coverFile&&!coverType)||(pdfFile&&await pdfFile.slice(0,5).text()!=='%PDF-')){setError('نوع فایل معتبر نیست.');return;}
  setBusy(true);setError('');setSaved(false);data.delete('cover');data.delete('pdf');
  const supabase=createClient();let coverPath='',pdfPath='';
  try{
   if(coverFile&&coverType){coverPath=`${uploader}/${crypto.randomUUID()}.${coverType.extension}`;const r=await supabase.storage.from('biology-notes-covers').upload(coverPath,coverFile,{contentType:coverType.mime,upsert:false});if(r.error)throw r.error;}
   if(pdfFile){pdfPath=`${uploader}/${crypto.randomUUID()}.pdf`;const r=await supabase.storage.from('biology-notes-pdf').upload(pdfPath,pdfFile,{contentType:'application/pdf',upsert:false});if(r.error)throw r.error;}
  }catch{
   if(coverPath)await supabase.storage.from('biology-notes-covers').remove([coverPath]);if(pdfPath)await supabase.storage.from('biology-notes-pdf').remove([pdfPath]);
   setBusy(false);setError('بارگذاری فایل انجام نشد؛ اتصال را بررسی و دوباره تلاش کن.');return;
  }
  data.set('cover_path',coverPath);data.set('pdf_path',pdfPath);
  // Clean up only after a confirmed failure. If the response is lost, the
  // write may have succeeded, so leave the files alone and ask the user to check.
  try{
   const result=await saveBiologyNote(data);
   if(!result.ok){
    if(coverPath)await supabase.storage.from('biology-notes-covers').remove([coverPath]);
    if(pdfPath)await supabase.storage.from('biology-notes-pdf').remove([pdfPath]);
    setError('ذخیره انجام نشد؛ دوباره تلاش کن.');
   }else{
    form.reset();setSaved(true);router.refresh();
   }
  }catch{
   setError('نتیجه ذخیره دریافت نشد؛ پیش از تکرار، فهرست جزوه‌ها را بررسی کن.');
  }finally{setBusy(false);}
 }
 return <form onSubmit={submit} className="bn-form">
 {item&&<input type="hidden" name="id" value={item.id}/>}
 <div className="bn-grid2">
  <label className="bn-field">نام جزوه <input name="title" required minLength={2} maxLength={160} defaultValue={item?.title} placeholder="مثلاً جزوه زیست دهم – فصل ۱"/></label>
  <label className="bn-field">پایه <select name="grade" defaultValue={item?.grade??10}><option value="10">دهم</option><option value="11">یازدهم</option><option value="12">دوازدهم</option></select></label>
 </div>
 <div className="bn-grid2">
  <BnFile name="cover" accept="image/jpeg,image/png,image/webp" required={!item} label="تصویر جلد" hint={`JPG، PNG یا WebP، حداکثر 5 مگابایت${item?'؛ برای حفظ تصویر فعلی خالی بگذار':''}`}/>
  <BnFile name="pdf" accept="application/pdf" required={!item} label="فایل جزوه" hint={`PDF، حداکثر 50 مگابایت${item?'؛ برای حفظ فایل فعلی خالی بگذار':''}`}/>
 </div>
 {error&&<p className="bn-alert err" role="alert">{error}</p>}{saved&&<p className="bn-alert ok" role="status">جزوه ذخیره شد.</p>}
 <div className="bn-actions"><button className="bn-btn" type="submit" disabled={busy}>{busy?'در حال بارگذاری و ذخیره…':item?'ذخیره تغییرات':'ذخیره جزوه'}</button></div>
 </form>;
}
