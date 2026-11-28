"use server";
import {requireProfile} from "@/lib/auth";
import {receiptImageType} from "@/lib/registration";
import {revalidatePath} from "next/cache";
import {redirect} from "next/navigation";
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export async function reserveBiology(fd:FormData){
 const {supabase}=await requireProfile(["student"],true);const note=String(fd.get("note")??"");
 if(!uuid.test(note))redirect('/dashboard/student/biology-notes?error=reserve');
 const {data,error}=await supabase.rpc('biology_reserve',{target_note:note});
 if(error||!data||typeof data.order_id!=='string'||!uuid.test(data.order_id))redirect('/dashboard/student/biology-notes?error=reserve');
 revalidatePath('/');redirect(`/dashboard/student/biology-notes?order=${data.order_id}`);
}
export async function submitBiologyReceipt(fd:FormData){
 const {supabase,profile}=await requireProfile(['student'],true);const id=String(fd.get('order')??'');const file=fd.get('receipt');
 if(!uuid.test(id))redirect('/dashboard/student/biology-notes?error=receipt');
 const fail=()=>redirect(`/dashboard/student/biology-notes?order=${id}&error=receipt`);
 if(!(file instanceof File)||!file.size||file.size>5*1024*1024)return fail();
 const bytes=new Uint8Array(await file.arrayBuffer());const type=receiptImageType(bytes);if(!type)return fail();
 const path=`${profile.id}/biology-notes/${crypto.randomUUID()}.${type.extension}`;
 const bucket=supabase.storage.from('registration-receipts');const {error:uploadError}=await bucket.upload(path,bytes,{contentType:type.mime,upsert:false});if(uploadError)return fail();
 const name=(file.name.split(/[\\/]/).pop()??'').replace(/[\u0000-\u001f\u007f]/g,'').slice(0,150)||`receipt.${type.extension}`;
 const {error}=await supabase.rpc('biology_submit_receipt',{target_order:id,target_receipt:path,target_name:name});
 if(error){await bucket.remove([path]);return fail();}
 revalidatePath('/');revalidatePath('/dashboard/admin/registrations');revalidatePath('/dashboard/student/biology-notes');redirect('/dashboard/student/biology-notes?submitted=1');
}
export async function applyBiologyCode(fd:FormData){
 const {supabase}=await requireProfile(['student'],true);const id=String(fd.get('order')??'');const code=String(fd.get('code')??'').slice(0,40);
 if(!uuid.test(id))redirect('/dashboard/student/biology-notes?error=reserve');
 const {data,error}=await supabase.rpc('biology_apply_code',{target_order:id,code});
 if(error)redirect(`/dashboard/student/biology-notes?order=${id}&error=receipt`);
 revalidatePath('/');redirect(`/dashboard/student/biology-notes?order=${id}&code=${data?.status==='ok'?'ok':'bad'}`);
}
