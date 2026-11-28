import Link from 'next/link';import {notFound} from 'next/navigation';import {DashboardShell} from '@/components/dashboard/dashboard-shell';import {PdfViewer} from '@/components/dashboard/pdf-viewer';import {requireProfile} from '@/lib/auth';
import '@/app/biology-flow.css';
export default async function ViewBiologyNote({params}:{params:Promise<{noteId:string}>}){
 const {supabase,profile}=await requireProfile(['student'],true);const {noteId}=await params;if(!/^[0-9a-f-]{36}$/i.test(noteId))notFound();
 const {data,error}=await supabase.rpc('biology_owned_pdf',{target_note:noteId});if(error||typeof data!=='string')notFound();
 return <DashboardShell role="student" name={profile.full_name}><div className="bn-page">
 <section className="bn-hero"><div><span className="bn-eyebrow">کتابخانه من</span><h1>مشاهده جزوه</h1><p>جزوه فقط برای مطالعه در همین صفحه نمایش داده می‌شود.</p></div><Link href="/dashboard/student/biology-notes">بازگشت به جزوه‌های من ←</Link></section>
 <section className="bn-card bn-viewer" style={{padding:0}}><PdfViewer url={`/api/biology-notes/${noteId}/pdf`} title="جزوه زیست نووا" viewOnly /></section>
 </div></DashboardShell>;
}
