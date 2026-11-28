"use server";
import { requireSuperAdmin } from "@/lib/super-admin";
import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
export async function setBiologyPrice(fd:FormData){
 const {supabase}=await requireSuperAdmin();const id=String(fd.get("id")??"");const raw=String(fd.get("price")??"");
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)||!/^\d{4,10}$/.test(raw)||Number(raw)>1000000000)redirect("/dashboard/admin/biology-notes?error=1");
 const {error}=await supabase.rpc("biology_set_price",{target_id:id,target_price:Number(raw)});
 if(error)redirect("/dashboard/admin/biology-notes?error=1");revalidatePath("/");revalidatePath("/dashboard/admin/biology-notes");redirect("/dashboard/admin/biology-notes?saved=1");
}
