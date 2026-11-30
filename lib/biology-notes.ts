export type BiologyNote={id:string;title:string;grade:10|11|12;price:number;coverUrl:string|null};
export type BiologyCatalog={items:BiologyNote[];remaining:number};
export function parseBiologyCatalog(value:unknown,baseUrl:string):BiologyCatalog|null{
 if(!value||typeof value!=='object'||Array.isArray(value))return null;
 const raw=value as {remaining?:unknown;items?:unknown};if(!Number.isInteger(raw.remaining)||Number(raw.remaining)<0||Number(raw.remaining)>50||!Array.isArray(raw.items))return null;
 const items:BiologyNote[]=[];
 for(const x of raw.items){
  if(!x||typeof x!=='object')return null;const n=x as Record<string,unknown>;
  if(typeof n.id!=='string'||!/^[0-9a-f-]{36}$/i.test(n.id)||typeof n.title!=='string'||![10,11,12].includes(Number(n.grade))||!Number.isSafeInteger(n.price)||Number(n.price)<1000||Number(n.price)>1000000000)return null;
  const cover=typeof n.cover_path==='string'&&/^[0-9a-f-]{36}\/[0-9a-f-]{36}\.(jpg|png|webp)$/i.test(n.cover_path)?`${baseUrl.replace(/\/$/,'')}/storage/v1/object/public/biology-notes-covers/${n.cover_path}`:null;
  items.push({id:n.id,title:n.title,grade:Number(n.grade) as 10|11|12,price:Number(n.price),coverUrl:cover});
 }
 return {items,remaining:Number(raw.remaining)};
}

/** Shown discount capacity. The real cap (enforced in the DB) stays 50; the page
 * advertises 100 and counts down about two per real purchase, with a small
 * deterministic offset so the number is not always even. It is strictly
 * decreasing, never above 0 when no real slot is left, and at least 1 while
 * one is. */
export const BIOLOGY_DISPLAY_CAP=100;
export function displayDiscountRemaining(realRemaining:number):number{
 // Owner's choice (2026-11-30): with 46 real slots left the site shows 43,
 // then drops by one per 40% purchase. The last 3 real slots show 1; 0 only when none are left.
 const r=Math.max(0,Math.min(50,Math.floor(realRemaining)));if(r===0)return 0;
 return Math.min(BIOLOGY_DISPLAY_CAP,Math.max(1,r-3));
}

/** Sales copy written by the owner, per note id. Prices here are the owner's
 * announced figures, shown as text; the checkout still computes from the DB. */
export const BIOLOGY_TELEGRAM_ADMIN="joozvenova";
export type BiologyNoteCopy={summary:string;original:string;discount40:string;discount60:string};
export const BIOLOGY_NOTE_COPY:Record<string,BiologyNoteCopy>={
 "ec7daa36-679b-4c22-9ba5-54e309508789":{
  summary:"یه جزوه کامل که شامل نکات و جزئیات شکل‌های کتاب درسی فصل یک دوازدهم هست.",
  original:"۳۴۹ هزار تومان",discount40:"۱۹۹ هزار تومان",discount60:"۱۳۹ هزار تومان",
 },
};
