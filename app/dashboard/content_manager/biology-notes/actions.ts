"use server";
import { requireProfile } from "@/lib/auth";
import { revalidatePath } from "next/cache";
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export async function saveBiologyNote(fd:FormData){
 const {supabase,profile}=await requireProfile(["content_manager"]);
 const id=String(fd.get("id")??"");const title=String(fd.get("title")??"").trim();const grade=Number(fd.get("grade"));const published=fd.get("published")==="on";
 const coverPath=String(fd.get('cover_path')??'');const pdfPath=String(fd.get('pdf_path')??'');
 const fail=()=>({ok:false as const});
 const validPath=(path:string,ext:RegExp)=>!path||(path.startsWith(`${profile.id}/`)&&ext.test(path.slice(profile.id.length+1)));
 if((id&&!uuid.test(id))||title.length<2||title.length>160||![10,11,12].includes(grade)||(!id&&(!coverPath||!pdfPath))||!validPath(coverPath,/^[0-9a-f-]{36}\.(jpg|png|webp)$/i)||!validPath(pdfPath,/^[0-9a-f-]{36}\.pdf$/i))return fail();
 const {error}=await supabase.rpc("biology_save_content",{target_id:id||null,target_title:title,target_grade:grade,target_cover:coverPath||null,target_pdf:pdfPath||null,target_published:published});
 if(error)return fail();
 revalidatePath("/");revalidatePath("/dashboard/content_manager/biology-notes");return {ok:true as const};
}
