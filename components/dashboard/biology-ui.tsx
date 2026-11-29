"use client";
import {useEffect,useRef,useState,type ReactNode} from 'react';

const steps=['انتخاب جزوه','رزرو و واریز','بررسی فیش','دسترسی به جزوه'];
/** Purchase progress, 1-based. */
export function BnSteps({current}:{current:1|2|3|4}){
 return <ol className="bn-steps" aria-label="مراحل خرید جزوه">{steps.map((s,i)=><li key={s} className={i+1<current?'done':i+1===current?'current':undefined} aria-current={i+1===current?'step':undefined}><span>{i+1<current?'✓':i+1}</span>{s}</li>)}</ol>;
}

export type BnTone='blue'|'orange'|'green'|'red'|'gray';
export function BnBadge({tone,children}:{tone:BnTone;children:ReactNode}){return <span className={`bn-badge bn-${tone}`}>{children}</span>;}

export function BnPrice({base,discount,payable}:{base:number;discount:number;payable?:number}){
 const final=payable??Math.round(base*(100-discount)/100);
 return <div className="bn-price">{discount>0&&<del>{base.toLocaleString('en-US')}</del>}<strong>{final.toLocaleString('en-US')} <small>تومان</small></strong>{discount>0&&<BnBadge tone="orange">{discount}٪ تخفیف</BnBadge>}</div>;
}

/** Shrink a phone photo to a JPEG under ~1.5 MB so receipts never hit the 5 MB cap or the HEIC filter. */
async function shrinkImage(file:File):Promise<File|null>{
 const okType=['image/jpeg','image/png','image/webp'].includes(file.type);
 if(okType&&file.size<=1.5*1024*1024)return file;
 try{
  const url=URL.createObjectURL(file);
  const img=await new Promise<HTMLImageElement>((res,rej)=>{const i=new Image();i.onload=()=>res(i);i.onerror=rej;i.src=url;});
  const scale=Math.min(1,2000/Math.max(img.naturalWidth,img.naturalHeight));
  const c=document.createElement('canvas');c.width=Math.round(img.naturalWidth*scale);c.height=Math.round(img.naturalHeight*scale);
  const ctx=c.getContext('2d');if(!ctx)return okType&&file.size<=5*1024*1024?file:null;
  ctx.fillStyle='#fff';ctx.fillRect(0,0,c.width,c.height);ctx.drawImage(img,0,0,c.width,c.height);URL.revokeObjectURL(url);
  for(const q of [0.85,0.7,0.55]){const blob=await new Promise<Blob|null>(r=>c.toBlob(r,'image/jpeg',q));if(blob&&blob.size<=4.5*1024*1024)return new File([blob],(file.name.replace(/\.[^.]+$/,'')||'receipt')+'.jpg',{type:'image/jpeg'});}
 }catch{}
 return okType&&file.size<=5*1024*1024?file:null;
}

/** Styled wrapper around a native file input; keeps name/required/accept for the form. With `shrink`, photos are compressed on the device first. */
export function BnFile({name,accept,required,label,hint,shrink}:{name:string;accept:string;required?:boolean;label:string;hint:string;shrink?:boolean}){
 const ref=useRef<HTMLInputElement>(null);const [file,setFile]=useState('');const [busy,setBusy]=useState(false);const [err,setErr]=useState('');
 useEffect(()=>{const input=ref.current,form=input?.form;if(!form)return;const reset=()=>{setFile('');setErr('');};form.addEventListener('reset',reset);
  // Block submit while a photo is still being compressed.
  const guard=(e:Event)=>{if(input?.dataset.busy==='1')e.preventDefault();};form.addEventListener('submit',guard,true);
  return()=>{form.removeEventListener('reset',reset);form.removeEventListener('submit',guard,true);};},[]);
 async function onChange(e:React.ChangeEvent<HTMLInputElement>){
  const input=e.currentTarget;const f=input.files?.[0];setErr('');
  if(!f){setFile('');return;}
  if(!shrink){setFile(f.name);return;}
  setBusy(true);input.dataset.busy='1';setFile('در حال آماده‌سازی تصویر…');
  const out=await shrinkImage(f);
  input.dataset.busy='0';setBusy(false);
  if(!out){input.value='';setFile('');setErr('این فایل خوانده نشد؛ از فیش اسکرین‌شات بگیر یا عکس JPG/PNG بفرست.');return;}
  if(out!==f){const dt=new DataTransfer();dt.items.add(out);input.files=dt.files;}
  setFile(out.name);
 }
 return <><label className={`bn-file${file&&!busy?' has-file':''}`}>
  <input ref={ref} type="file" name={name} accept={shrink?'image/*':accept} required={required} onChange={onChange}/>
  <span className="bn-file-icon" aria-hidden="true">{busy?'…':file?'✓':'↑'}</span>
  <span className="bn-file-text"><strong>{label}</strong><small>{file||hint}</small></span>
  <span className="bn-file-action">{file?'تغییر فایل':'انتخاب فایل'}</span>
 </label>{err&&<p className="bn-alert err" role="alert">{err}</p>}</>;
}

export function BnCopy({label,value}:{label:string;value:string}){
 const [done,setDone]=useState(false);
 return <div className="bn-copy"><span>{label}</span><div><bdi dir="ltr">{value}</bdi><button type="button" onClick={async()=>{try{await navigator.clipboard.writeText(value);setDone(true);setTimeout(()=>setDone(false),1600);}catch{}}}>{done?'کپی شد':'کپی'}</button></div></div>;
}
