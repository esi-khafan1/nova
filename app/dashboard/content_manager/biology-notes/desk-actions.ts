"use server";
import {requireProfile} from "@/lib/auth";
import {receiptImageType} from "@/lib/registration";
import {revalidatePath} from "next/cache";
import {redirect} from "next/navigation";
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const base="/dashboard/content_manager/biology-notes";
/** Keep the desk's tab, filter, search and page across a redirect. */
function back(fd:FormData,extra:string){
 const p=new URLSearchParams();for(const k of ["tab","status","q","page"]){const v=String(fd.get(`_${k}`)??"").slice(0,80);if(v)p.set(k,v);}
 return `${base}?${p.toString()}${p.toString()?"&":""}${extra}`;
}
export async function deskReview(fd:FormData){
 const {supabase}=await requireProfile(["content_manager"]);
 const id=String(fd.get("id")??""),decision=String(fd.get("decision")??""),reason=String(fd.get("reason")??"").trim();
 if(!uuid.test(id)||!["approved","rejected"].includes(decision)||(decision==="rejected"&&(reason.length<5||reason.length>500)))redirect(back(fd,"err=review"));
 const {error}=await supabase.rpc("biology_desk_review",{target_order:id,decision,reason:decision==="rejected"?reason:null});
 if(error)redirect(back(fd,"err=review"));
 revalidatePath("/");revalidatePath(base);redirect(back(fd,`ok=${decision}`));
}
export async function deskGrant(fd:FormData){
 const {supabase}=await requireProfile(["content_manager"]);
 const student=String(fd.get("student")??""),note=String(fd.get("note")??""),discount=Number(fd.get("discount"));const file=fd.get("receipt");
 if(!uuid.test(student)||!uuid.test(note)||![0,40,60].includes(discount))redirect(back(fd,"err=grant"));
 if(!(file instanceof File)||!file.size||file.size>5*1024*1024)redirect(back(fd,"err=file"));
 const bytes=new Uint8Array(await (file as File).arrayBuffer());const type=receiptImageType(bytes);if(!type)redirect(back(fd,"err=file"));
 const path=`${student}/biology-notes/${crypto.randomUUID()}.${type!.extension}`;
 const bucket=supabase.storage.from("registration-receipts");
 const up=await bucket.upload(path,bytes,{contentType:type!.mime,upsert:false});if(up.error)redirect(back(fd,"err=file"));
 const name=((file as File).name.split(/[\\/]/).pop()??"").replace(/[\u0000-\u001f\u007f]/g,"").slice(0,150)||`receipt.${type!.extension}`;
 const {error}=await supabase.rpc("biology_desk_grant",{target_student:student,target_note:note,target_discount:discount,target_receipt:path,target_name:name});
 if(error){
  const code=/Already owned/.test(error.message)?"owned":/Pending exists/.test(error.message)?"pending":"grant";
  redirect(back(fd,`err=${code}`));
 }
 revalidatePath("/");revalidatePath(base);redirect(back(fd,"ok=granted"));
}
export async function deskArchive(fd:FormData){
 const {supabase}=await requireProfile(["content_manager"]);
 const id=String(fd.get("id")??""),archived=String(fd.get("archived")??"")==="1";
 if(!uuid.test(id))redirect(`${base}?tab=notes&err=archive`);
 const {error}=await supabase.rpc("biology_desk_archive",{target_id:id,target_archived:archived});
 if(error)redirect(`${base}?tab=notes&err=archive`);
 revalidatePath("/");revalidatePath(base);redirect(`${base}?tab=notes&ok=${archived?"archived":"restored"}`);
}
