import {requireProfile} from '@/lib/auth';import {NextResponse} from 'next/server';
export async function GET(_req:Request,{params}:{params:Promise<{noteId:string}>}){
 const {supabase}=await requireProfile(['student'],true);const {noteId}=await params;if(!/^[0-9a-f-]{36}$/i.test(noteId))return new NextResponse('Not found',{status:404});
 const {data:path,error}=await supabase.rpc('biology_owned_pdf',{target_note:noteId});if(error||typeof path!=='string')return new NextResponse('Not found',{status:404,headers:{'Cache-Control':'private, no-store'}});
 const result=await supabase.storage.from('biology-notes-pdf').download(path);if(result.error||!result.data)return new NextResponse('Unavailable',{status:503,headers:{'Cache-Control':'private, no-store'}});
 return new NextResponse(result.data,{headers:{'Content-Type':'application/pdf','Content-Disposition':'inline','Cache-Control':'private, no-store','X-Content-Type-Options':'nosniff'}});
}
