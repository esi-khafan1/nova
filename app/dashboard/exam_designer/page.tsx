import { DesignerWorkspace } from "@/components/dashboard/designer-workspace";
import type { DesignerExamTag } from "@/components/dashboard/designer-exam-list";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import type { ExamBox } from "@/lib/exam-boxes";
import type { ExamBuilderInitial } from "@/components/dashboard/exam-builder";
import type { ExamBooklet } from "@/lib/exams";
import type { StudyField } from "@/lib/study-catalog";
import { tehranDateTime } from "@/lib/exam-schedule";
import { requireProfile } from "@/lib/auth";
import { examSaveErrorMessage } from "@/lib/exam-save-errors";
import { formatExamSchedule } from "@/lib/exams";
export default async function ExamDesignerPage({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}) {
 const {supabase,profile}=await requireProfile(["exam_designer"]);const params=await searchParams;
 const [{data:exams,error},{data:boxesData,error:boxesError},{data:notesData,error:notesError},{data:tagsData},{data:studentsData}]=await Promise.all([
  supabase.from("exams").select("id,title,description,status,starts_at,duration_minutes,archive_level,archive_topics,archive_note,exam_booklets(title,sort_order,subject_ranges)").eq("counselor_id",profile.id).order("created_at",{ascending:false}),
  supabase.rpc("designer_exam_boxes"),
  supabase.rpc("designer_exam_box_notes"),
  supabase.rpc("designer_exam_archive_tags"),
  supabase.rpc("designer_exam_box_students"),
 ]);
 const tagsByExam=new Map<string,DesignerExamTag[]>();
 for(const row of (Array.isArray(tagsData)?tagsData:[]) as ({exam_id:string}&DesignerExamTag)[]){const list=tagsByExam.get(row.exam_id)??[];list.push({subject:row.subject,chapter:row.chapter});tagsByExam.set(row.exam_id,list);}
 const notes=new Map(((notesData??[]) as {item_id:string;note:string}[]).map(row=>[row.item_id,row.note]));
 const studentInfo=new Map(((Array.isArray(studentsData)?studentsData:[]) as {item_id:string;grade:number|null;study_field:string|null}[]).map(row=>[row.item_id,row]));
 const boxes=((Array.isArray(boxesData)?boxesData:[]) as ExamBox[]).map(box=>({...box,note:notes.get(box.item_id)??null,grade:studentInfo.get(box.item_id)?.grade??null,study_field:studentInfo.get(box.item_id)?.study_field??null}));
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
 const copyId=params.copy&&uuid.test(params.copy)?params.copy:null;
 let copyInitial:ExamBuilderInitial|undefined; let copyTitle:string|undefined; let takenIds:string[]=[]; let copyError=false;
 if(copyId){
  const [{data:source},{data:payload,error:payloadError},{data:attempts}]=await Promise.all([
   supabase.from("exams").select("id,title,description,exam_field").eq("id",copyId).eq("counselor_id",profile.id).maybeSingle(),
   supabase.rpc("designer_exam_details",{target_exam_id:copyId}),
   supabase.rpc("designer_exam_attempts",{target_exam_id:copyId}).range(0,4999),
  ]);
  if(!source||payloadError||!payload) copyError=true; else {
   copyTitle=source.title;
   takenIds=[...new Set(((attempts??[]) as {student_id:string}[]).map(a=>a.student_id))];
   copyInitial={id:"",title:source.title,description:source.description,examField:(source.exam_field??"") as StudyField|"",scheduledDate:tehranDateTime(new Date(Date.now()+86400000)).date,scheduledTime:"09:00",windowEndTime:null,students:[],boxIds:[],
    booklets:(Array.isArray(payload.booklets)?payload.booklets as ExamBooklet[]:[]).map((b,i)=>({id:`copy-${i}-${b.id}`,title:b.title,pdfUrl:b.pdf_url??"",explanationPdfUrl:b.explanation_pdf_url??"",questionCount:b.question_count,durationMinutes:b.duration_minutes,keyAnswers:b.key_answers??{}}))};
  }
 }
 return <DashboardShell role="exam_designer" name={profile.full_name}><section className="portal-heading"><div><span>پنل طراح آزمون</span><h1>طراحی و مدیریت آزمون</h1><p>دفترچه‌ها را آماده کن، کلید را وارد کن و دانش‌آموزان دارای مشاور را با جست‌وجوی نام به آزمون اضافه کن.</p></div></section>
 {params.saved&&<div className="portal-alert success">{params.saved==="published"?"آزمون منتشر شد و برای دانش‌آموزهای انتخاب‌شده قابل مشاهده است.":params.saved==="archived"?"آزمون در بایگانی ذخیره شد؛ برای هیچ دانش‌آموزی منتشر نشده است.":"پیش‌نویس ذخیره شد."}</div>}{params.error&&<div className="portal-alert error">{examSaveErrorMessage(params.error)}</div>}
 {(boxesError||notesError)&&<div className="portal-alert error" role="alert">باکس‌های آزمون مشاورها کامل دریافت نشد؛ صفحه را دوباره باز کن.</div>}
 {copyError&&<div className="portal-alert error" role="alert">اطلاعات آزمون قبلی دریافت نشد؛ دوباره تلاش کن.</div>}
 <DesignerWorkspace key={copyId??"new"} builder={{boxes,initialBoxId:copyId?undefined:params.box,initial:copyInitial,copiedFrom:copyTitle,takenStudentIds:takenIds}} examsError={Boolean(error)} exams={(exams??[]).map(e=>({id:e.id,title:e.title,status:e.status,description:e.description,archiveNote:e.archive_note??null,level:e.archive_level??null,topics:Array.isArray(e.archive_topics)?e.archive_topics:[],tags:tagsByExam.get(e.id)??[],statusLabel:e.status==="published"?"منتشرشده":e.status==="draft"?"پیش‌نویس":"بایگانی",schedule:formatExamSchedule(e.starts_at),duration:e.duration_minutes,subjects:[...new Set(((e.exam_booklets??[]) as {title:string;sort_order:number;subject_ranges:{title?:string}[]|null}[]).sort((a,b)=>a.sort_order-b.sort_order).flatMap(b=>[b.title,...(Array.isArray(b.subject_ranges)?b.subject_ranges.map(r=>r.title??""):[])]).filter(Boolean))]}))}/></DashboardShell>;
}
