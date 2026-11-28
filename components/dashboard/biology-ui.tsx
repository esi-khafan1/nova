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

/** Styled wrapper around a native file input; keeps name/required/accept for the form. */
export function BnFile({name,accept,required,label,hint}:{name:string;accept:string;required?:boolean;label:string;hint:string}){
 const ref=useRef<HTMLInputElement>(null);const [file,setFile]=useState('');
 useEffect(()=>{const form=ref.current?.form;if(!form)return;const reset=()=>setFile('');form.addEventListener('reset',reset);return()=>form.removeEventListener('reset',reset);},[]);
 return <label className={`bn-file${file?' has-file':''}`}>
  <input ref={ref} type="file" name={name} accept={accept} required={required} onChange={e=>setFile(e.currentTarget.files?.[0]?.name??'')}/>
  <span className="bn-file-icon" aria-hidden="true">{file?'✓':'↑'}</span>
  <span className="bn-file-text"><strong>{label}</strong><small>{file||hint}</small></span>
  <span className="bn-file-action">{file?'تغییر فایل':'انتخاب فایل'}</span>
 </label>;
}

export function BnCopy({label,value}:{label:string;value:string}){
 const [done,setDone]=useState(false);
 return <div className="bn-copy"><span>{label}</span><div><bdi dir="ltr">{value}</bdi><button type="button" onClick={async()=>{try{await navigator.clipboard.writeText(value);setDone(true);setTimeout(()=>setDone(false),1600);}catch{}}}>{done?'کپی شد':'کپی'}</button></div></div>;
}
