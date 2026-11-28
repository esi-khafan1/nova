"use server";
import {requireProfile} from '@/lib/auth';import {revalidatePath} from 'next/cache';import {redirect} from 'next/navigation';
export async function reviewBiologyOrder(fd:FormData){
 const {supabase}=await requireProfile(['admin']);const id=String(fd.get('id')??''),decision=String(fd.get('decision')??''),reason=String(fd.get('reason')??'').trim();
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)||!['approved','rejected'].includes(decision)||(decision==='rejected'&&(reason.length<5||reason.length>500)))redirect('/dashboard/admin/registrations?biology_error=1');
 const {error}=await supabase.rpc('biology_admin_review',{target_order:id,decision,reason:decision==='rejected'?reason:null});
 if(error)redirect('/dashboard/admin/registrations?biology_error=1');revalidatePath('/');revalidatePath('/dashboard/admin/registrations');redirect('/dashboard/admin/registrations?biology_reviewed=1');
}
