"use client";
import {useState} from 'react';
import {PdfViewer} from '@/components/dashboard/pdf-viewer';

export function BiologyNotePreview({id,hasCover,hasPdf}:{id:string;hasCover:boolean;hasPdf:boolean}){
 const [cover,setCover]=useState(false),[pdf,setPdf]=useState(false);
 const url=`/api/biology-notes/${encodeURIComponent(id)}/staff-preview`;
 return <div style={{display:'grid',gap:12,margin:'14px 0'}}>
  <div style={{display:'flex',gap:8,flexWrap:'wrap'}}>
   {hasCover&&<button className="button button-secondary" type="button" aria-expanded={cover} onClick={()=>setCover(!cover)}>{cover?'بستن جلد':'مشاهده جلد'}</button>}
   {hasPdf&&<button className="button button-secondary" type="button" aria-expanded={pdf} onClick={()=>setPdf(!pdf)}>{pdf?'بستن جزوه':'مشاهده PDF'}</button>}
  </div>
  {cover&&<div><img src={`${url}/cover`} alt="جلد جزوه ثبت‌شده" style={{maxWidth:'100%',maxHeight:400,objectFit:'contain'}} /></div>}
  {pdf&&<PdfViewer url={`${url}/pdf`} title="پیش‌نمایش جزوه" viewOnly />}
 </div>;
}
