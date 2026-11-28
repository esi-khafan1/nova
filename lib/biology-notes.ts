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
