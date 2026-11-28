"use client";
import {useState,type FormEvent} from 'react';
import {createClient} from '@/lib/supabase/client';
import {useRouter} from 'next/navigation';
import {receiptImageType} from '@/lib/registration';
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
 return <form onSubmit={submit} className="portal-card" style={{display:'grid',gap:12}}>
 {item&&<input type="hidden" name="id" value={item.id}/>}
 <label>نام جزوه <input name="title" required minLength={2} maxLength={160} defaultValue={item?.title}/></label>
 <label>پایه <select name="grade" defaultValue={item?.grade??10}><option value="10">دهم</option><option value="11">یازدهم</option><option value="12">دوازدهم</option></select></label>
 <label>تصویر جلد <input type="file" name="cover" accept="image/jpeg,image/png,image/webp" required={!item}/><small> JPG، PNG یا WebP، حداکثر 5 مگابایت{item?'؛ برای حفظ تصویر فعلی خالی بگذار':''}</small></label>
 <label>فایل جزوه <input type="file" name="pdf" accept="application/pdf" required={!item}/><small> PDF، حداکثر 50 مگابایت{item?'؛ برای حفظ فایل فعلی خالی بگذار':''}</small></label>
 <label><input type="checkbox" name="published" defaultChecked={item?.published}/> نمایش پس از تعیین قیمت توسط سوپرادمین</label>
 {error&&<p role="alert">{error}</p>}{saved&&<p role="status">جزوه ذخیره شد.</p>}<button className="button" type="submit" disabled={busy}>{busy?'در حال بارگذاری و ذخیره…':'ذخیره جزوه'}</button>
 </form>;
}
