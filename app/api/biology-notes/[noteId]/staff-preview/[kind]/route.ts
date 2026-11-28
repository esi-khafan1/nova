import {requireProfile} from '@/lib/auth';
import {hasSuperAdminAccess} from '@/lib/super-admin';
import {NextResponse} from 'next/server';

export async function GET(_req:Request,{params}:{params:Promise<{noteId:string;kind:string}>}){
 const context=await requireProfile(['content_manager','admin']);
 const {noteId,kind}=await params;
 const noStore={'Cache-Control':'private, no-store','X-Content-Type-Options':'nosniff'};
 if(context.profile.role==='admin'&&!await hasSuperAdminAccess(context))return new NextResponse('Not found',{status:404,headers:noStore});
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(noteId)||!['cover','pdf'].includes(kind))return new NextResponse('Not found',{status:404,headers:noStore});
 const {data:path,error}=await context.supabase.rpc('biology_staff_preview_path',{target_note:noteId,target_kind:kind});
 if(error||typeof path!=='string')return new NextResponse('Not found',{status:404,headers:noStore});
 const mime=kind==='pdf'?'application/pdf':/\.png$/i.test(path)?'image/png':/\.webp$/i.test(path)?'image/webp':/\.jpg$/i.test(path)?'image/jpeg':null;
 if(!mime)return new NextResponse('Unavailable',{status:503,headers:noStore});
 const result=await context.supabase.storage.from(kind==='pdf'?'biology-notes-pdf':'biology-notes-covers').download(path);
 if(result.error||!result.data)return new NextResponse('Unavailable',{status:503,headers:noStore});
 return new NextResponse(result.data,{headers:{...noStore,'Content-Type':mime,'Content-Disposition':'inline','Referrer-Policy':'no-referrer'}});
}
