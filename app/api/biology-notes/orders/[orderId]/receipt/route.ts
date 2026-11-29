import {requireProfile} from '@/lib/auth';import {NextResponse} from 'next/server';
export async function GET(_req:Request,{params}:{params:Promise<{orderId:string}>}){
 const {supabase}=await requireProfile(['admin','student','content_manager'],true);const {orderId}=await params;if(!/^[0-9a-f-]{36}$/i.test(orderId))return new NextResponse('Not found',{status:404});
 const {data,error}=await supabase.rpc('biology_order_receipt',{target_order:orderId});if(error||typeof data!=='string')return new NextResponse('Not found',{status:404,headers:{'Cache-Control':'private, no-store'}});
 const signed=await supabase.storage.from('registration-receipts').createSignedUrl(data,60);if(signed.error||!signed.data)return new NextResponse('Unavailable',{status:503,headers:{'Cache-Control':'private, no-store'}});
 return new NextResponse(null,{status:307,headers:{Location:signed.data.signedUrl,'Cache-Control':'private, no-store','Referrer-Policy':'no-referrer'}});
}
