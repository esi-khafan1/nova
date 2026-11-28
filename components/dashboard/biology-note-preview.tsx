"use client";
import {useState} from 'react';
import {PdfViewer} from '@/components/dashboard/pdf-viewer';

export function BiologyNotePreview({id,hasCover,hasPdf}:{id:string;hasCover:boolean;hasPdf:boolean}){
 const [cover,setCover]=useState(false),[pdf,setPdf]=useState(false);
 const url=`/api/biology-notes/${encodeURIComponent(id)}/staff-preview`;
 if(!hasCover&&!hasPdf)return null;
 return <div className="bn-preview">
  <div className="bn-actions">
   {hasCover&&<button className="bn-btn bn-ghost bn-sm" type="button" aria-expanded={cover} onClick={()=>setCover(!cover)}>{cover?'بستن جلد':'مشاهده جلد'}</button>}
   {hasPdf&&<button className="bn-btn bn-ghost bn-sm" type="button" aria-expanded={pdf} onClick={()=>setPdf(!pdf)}>{pdf?'بستن جزوه':'مشاهده PDF'}</button>}
  </div>
  {cover&&<img src={`${url}/cover`} alt="جلد جزوه ثبت‌شده" />}
  {pdf&&<div className="bn-viewer"><PdfViewer url={`${url}/pdf`} title="پیش‌نمایش جزوه" viewOnly /></div>}
 </div>;
}
