"use client";
import { chapterLabel } from "@/lib/review-chapters";
import Link from "next/link";
import { useEffect, useMemo, useState } from "react";
import { StudentPlanCheckbox } from "@/components/dashboard/student-plan-checkbox";
import { StudentRoutines } from "@/components/dashboard/student-routines";
import { StudyDayPlanner } from "@/components/dashboard/study-day-planner";
import { otherDayBoxes } from "@/lib/study-other-days";
import { StudentDailyNote } from "@/components/dashboard/student-daily-note";
import { PlannerPublishedReviews } from "@/components/dashboard/planner-published-reviews";
import { PlannerPublishedWeekDetails } from "@/components/dashboard/planner-published-week-details";
import { usePublishedPlannerTopics } from "@/components/dashboard/use-published-planner-topics";
import { displayPublishedTopic } from "@/lib/planner-published-topics";
import type { PlannerTopic } from "@/lib/planner-grid";
import type { StudentDailyNote as DailyNote } from "@/lib/load-daily-notes";
import { PersianDatePicker } from "@/components/dashboard/persian-date-picker";
import { StudyBudgetView } from "@/components/dashboard/study-budget-view";
import type { StudyBudget } from "@/lib/study-budget";
import { companionshipDuration, journeyGroups } from "@/lib/planning-curriculum";
import { activityTypes, studyFieldLabels, type StudyField } from "@/lib/study-catalog";
import { planNumbers, numberedPlanTitle } from "@/lib/plan-numbering";
import { makeupActivity } from "@/lib/makeup-plan-box";
import { externalSimulationActivity, externalSimulationTitle, simulationProvider } from "@/lib/external-simulation";
import { formatPersianFullDate, formatPersianWeekRange, parseIsoDate } from "@/lib/persian-date";
import { formatExamSchedule } from "@/lib/exams";
import { examPlanDay, standalonePlanExams, type StudentPlanExam } from "@/lib/student-plan-exams";
import { canEditStudentProgress, activityRatio, studiedMinutes, containsDay, dayIso, visiblePlanDays, summarizeItems, summarizeRoutineMinutes, completedTestBreakdown, routineEntries, type StudyPlan, type StudyItem, type StudyCompletion, type RoutineCompletion } from "@/lib/student-planning";
const fa=(value:number)=>value.toLocaleString("fa-IR");
const time=(minutes:number)=>`${fa(Math.floor(minutes/60))} ساعت${minutes%60?` و ${fa(minutes%60)} دقیقه`:""}`;
const hoursText=(hours:number)=>time(hours*60);
const tehranCheckFormatter=new Intl.DateTimeFormat("fa-IR",{timeZone:"Asia/Tehran",weekday:"long",day:"numeric",month:"long",hour:"2-digit",minute:"2-digit",hour12:false});
function formatCheckTime(value:string|null|undefined){
 if(!value)return "—";
 const date=new Date(value);
 return Number.isNaN(date.getTime())?"—":tehranCheckFormatter.format(date);
}
function SubjectTitle({subject,grade}:{subject:string;grade?:number|null}){
 const names:Record<number,string>={9:"نهم",10:"دهم",11:"یازدهم",12:"دوازدهم"};
 const suffix=grade&&grade>=10?String(grade-9):null;
 const normalized=subject.replace(/[۰-۹]/g,d=>String('۰۱۲۳۴۵۶۷۸۹'.indexOf(d)));
 const base=suffix&&normalized.endsWith(` ${suffix}`)?subject.replace(/\s+[۰-۹0-9]+$/u,''):subject;
 return <strong className="sp-subject-title">{grade&&names[grade]?`${base} ${names[grade]}`:subject}</strong>;
}
type Profile={full_name:string;grade:number|null;study_field:StudyField|null};
type Audience="student"|"counselor";
function Summary({items,done,label,audience,routines}:{items:StudyItem[];done:Map<string,StudyCompletion>;label:string;audience:Audience;routines:{minutes:number;plannedMinutes:number}}){
 const activities=summarizeItems(items,done);
 const s={...activities,minutes:activities.minutes+routines.minutes,weightedMinutes:activities.weightedMinutes+routines.minutes,
  hours:(activities.weightedMinutes+routines.minutes)/60,plannedMinutes:activities.plannedMinutes+routines.plannedMinutes,plannedHours:(activities.plannedMinutes+routines.plannedMinutes)/60};
 const counselor=audience==="counselor";
 const testGroups=counselor?completedTestBreakdown(items,done):[];
 return <section className="sp-summary" aria-label={`گزارش ${label}`}><article className="sp-progress"><span>{counselor?`ساعت مطالعهٔ ${label}`:`تحقق برنامهٔ ${label}`}</span><strong>{counselor?hoursText(s.hours):s.percent===null?"—":`${fa(s.percent)}٪`}</strong><meter min={0} max={counselor?Math.max(1,s.plannedHours,s.hours):100} value={counselor?s.hours:s.percent??0} aria-label={counselor?`ساعت مطالعه ${label}`:`درصد تحقق ${label}`}/><small>{counselor?`از ${hoursText(s.plannedHours)} زمان برنامه`:s.count?`${fa(s.checked)} از ${fa(s.count)} فعالیت علامت خورده`:"فعالیتی برای این بازه ثبت نشده"}</small></article><article><span>{counselor?"زمان معادل فعالیت‌ها":"زمان فعالیت‌های انجام‌شده"}</span><strong>{time(counselor?s.weightedMinutes:s.minutes)}</strong><small>از {time(s.plannedMinutes)} زمان برنامه</small></article><article><span>تست‌های انجام‌شده</span>{counselor?<details className="sp-test-breakdown"><summary title="نمایش تست‌ها به تفکیک درس و فصل">{fa(s.tests)} تست <span aria-hidden="true">⌄</span></summary>{testGroups.length?<ul>{testGroups.map(group=><li key={JSON.stringify([group.subject,group.chapter])}><span>{group.subject}{group.chapter?` · ${group.chapter}`:""}</span><strong>{fa(group.count)} تست</strong></li>)}</ul>:<p>تستی برای این بازه ثبت نشده است.</p>}</details>:<strong>{fa(s.tests)} <small>تست</small></strong>}<small>هدف برنامه: {fa(s.goal)} تست</small></article></section>;
}
function DesignerExamBox({ exam, submitted }: { exam: StudentPlanExam; submitted: boolean }) {
 return <article className="sp-task sp-task--designer-exam">
   <div className="sp-task-heading"><div><span className="sp-tag">{exam.extended ? "آزمون تمدیدشده" : "آزمون طراح"}</span><h3>{exam.title}</h3><p>شروع: {formatExamSchedule(exam.starts_at)}</p>{exam.extended && exam.start_window_ends_at && <p>مهلت شروع تا: {formatExamSchedule(exam.start_window_ends_at)}</p>}</div><div className="sp-task-result"><strong>{submitted ? "ثبت‌شده" : exam.extended ? "تمدیدشده توسط مشاور" : "آزمون اختصاصی"}</strong><span>{fa(exam.duration_minutes)} دقیقه</span></div></div>
   {exam.description && <p className="sp-exam-description">راهنمای طراح آزمون: {exam.description}</p>}
   <Link className="sp-exam-link" href={submitted ? `/dashboard/student/exams/${exam.id}/review` : `/dashboard/student/exams/${exam.id}`}>{submitted ? "مشاهدهٔ پاسخنامه" : "مشاهدهٔ آزمون"} ←</Link>
 </article>;
}
function Tasks({items,done,editable,date,today,audience,exams=[],assigned=[],submitted=new Set<string>(),topics={},onProgressSaved}:{items:StudyItem[];done:Map<string,StudyCompletion>;editable:boolean;date:string;today:string;audience:Audience;exams?:StudentPlanExam[];assigned?:StudentPlanExam[];submitted?:Set<string>;topics?:Record<string,PlannerTopic[]>;onProgressSaved?:(itemId:string,completed:boolean,count:number|null,minutes:number|null)=>void}){
 if(!items.length&&!assigned.length)return <div className="sp-empty"><h3>برای این روز فعالیتی تعیین نشده</h3><p>گزارش بدون فعالیت، به معنی انجام‌نشدن برنامه نیست.</p></div>;
 const counselor=audience==="counselor";
 const byId=new Map(exams.map(exam=>[exam.id,exam]));
 return <div className="sp-tasks">{[...items].sort((a,b)=>a.sort_order-b.sort_order).map(item=>{const completion=done.get(item.id);const pct=Math.round(activityRatio(item,completion)*100);const itemHours=studiedMinutes(item,completion)/60;return <article key={item.id} className="sp-task"><div className="sp-task-heading"><div>{item.activity_type!==makeupActivity&&<span className="sp-tag">{item.activity_type===externalSimulationActivity?externalSimulationTitle:activityTypes.find(a=>a.value===item.activity_type)?.label??"فعالیت درسی"}</span>}<h3><SubjectTitle subject={item.activity_type===externalSimulationActivity?externalSimulationTitle:item.subject} grade={item.activity_type===externalSimulationActivity||item.activity_type===makeupActivity?null:item.source_grade}/></h3>{item.activity_type!==makeupActivity&&<p>{item.activity_type===externalSimulationActivity?`برگزارکننده: ${simulationProvider(item.subject)??"نامشخص"}`:chapterLabel(item.chapter,item.activity_type)||"مبحث آزاد"}</p>}{topics[item.id]?.length>0&&<p>{topics[item.id].map(displayPublishedTopic).join('، ')}</p>}</div><div className="sp-task-result"><strong>{counselor?hoursText(itemHours):`${fa(pct)}٪ تحقق`}</strong><span>{completion?item.activity_type==='practice_tests'&&pct<100?"بخشی از هدف تست انجام شده":"علامت انجام ثبت شده":date>today?"هنوز موعدش نرسیده":"انجام ثبت نشده"}</span></div></div><div className="sp-task-meta">{item.activity_type!=="exam"&&<span>{fa(item.duration_minutes)} دقیقه در برنامه</span>}{item.activity_type==='practice_tests'&&<span>{completion&&completion.completed_test_count==null?item.target_test_count?"تعداد واقعی ثبت نشده؛ هدف برنامه کامل حساب شد":"تعداد واقعی و هدف ثبت نشده؛ باکس کامل حساب شد": `${fa(completion?.completed_test_count??0)} از ${fa(item.target_test_count??0)} تست`}</span>}{completion&&<span>{completion.completed_minutes==null?"زمان واقعی ثبت نشده؛ زمان برنامه کامل حساب شده":`${fa(completion.completed_minutes)} دقیقهٔ ثبت‌شده`}</span>}</div>{counselor&&completion&&<p className="sp-tick-time">زمان تیک: {formatCheckTime(completion.checked_at??completion.completed_at)}</p>}{item.recommended_publisher&&<p className="sp-recommended-publisher">منبع پیشنهادی کنکور: <strong>{item.recommended_publisher}</strong></p>}{item.details&&(item.activity_type!=="exam"||counselor)&&<p className="sp-instruction">{item.activity_type==="exam"?"راهنمای مشاور برای طراح":"راهنمای مشاور"}: {item.details}</p>}{item.activity_type==="exam"&&item.linked_exam_id&&byId.get(item.linked_exam_id)?.description&&<p className="sp-exam-description">راهنمای طراح آزمون: {byId.get(item.linked_exam_id)?.description}</p>}{item.activity_type==="exam"&&item.linked_exam_id&&(counselor?<p className="sp-exam-linked">آزمون این باکس توسط طراح آزمون متصل شده است.</p>:<Link className="sp-exam-link" href={submitted.has(item.linked_exam_id) ? `/dashboard/student/exams/${item.linked_exam_id}/review` : `/dashboard/student/exams/${item.linked_exam_id}`}>{submitted.has(item.linked_exam_id) ? "مشاهدهٔ پاسخنامه" : "ورود به آزمون"} ←</Link>)}{editable?<StudentPlanCheckbox key={item.id} itemId={item.id} defaultChecked={Boolean(completion)} canToggle activityType={item.activity_type} targetTestCount={item.target_test_count} defaultCompletedTestCount={completion?.completed_test_count??null} defaultCompletedMinutes={completion?.completed_minutes??null} onSaved={onProgressSaved}/>:<p className="sp-readonly">{completion?"✓ انجام داده‌ام":"— انجام علامت نخورده"}{date>today&&" · ثبت گزارش در روز فعالیت فعال می‌شود"}</p>}</article>})}{audience==="student"&&assigned.map(exam=><DesignerExamBox key={exam.id} exam={exam} submitted={submitted.has(exam.id)}/>)}</div>;
}
export function StudentPlanningPanel({plans,completions,routineCompletions,dailyNotes=[],exams=[],submittedExamIds=[],today,profile,audience="student",studentId,budget=null}:{budget?:StudyBudget|null;plans:StudyPlan[];completions:StudyCompletion[];routineCompletions?:RoutineCompletion[];dailyNotes?:DailyNote[];exams?:StudentPlanExam[];submittedExamIds?:string[];today:string;profile:Profile;audience?:Audience;studentId?:string}){
 const ordered=useMemo(()=>[...plans].sort((a,b)=>b.week_start.localeCompare(a.week_start)||a.id.localeCompare(b.id)),[plans]);
 const numbers=useMemo(()=>planNumbers(plans.map(p=>({...p,student_id:"current"}))),[plans]);
 const [localCompletions,setLocalCompletions]=useState(completions);
 useEffect(()=>setLocalCompletions(completions),[completions]);
 const done=useMemo(()=>new Map(localCompletions.map(c=>[c.item_id,c])),[localCompletions]);
 const reviewRevision=useMemo(()=>localCompletions.map(c=>c.item_id).sort().join(','),[localCompletions]);
 const [routineDone,setRoutineDone]=useState<RoutineCompletion[]>(routineCompletions??[]);
 useEffect(()=>{if(routineCompletions)setRoutineDone(routineCompletions);},[routineCompletions]);
 const onRoutineSaved=(plan:StudyPlan,day:number,slot:1|2,subject:string,details:string,completed:boolean)=>setRoutineDone(previous=>{
  const rest=previous.filter(c=>!(c.plan_id===plan.id&&c.day_of_week===day&&c.slot===slot));
  return completed?[...rest,{plan_id:plan.id,student_id:studentId??'',day_of_week:day,slot,subject,details,checked_at:new Date().toISOString()}]:rest;
 });
 const onProgressSaved=(itemId:string,completed:boolean,count:number|null,minutes:number|null)=>{
  setLocalCompletions(previous=>{
   const existing=previous.find(c=>c.item_id===itemId);
   const rest=previous.filter(c=>c.item_id!==itemId);
   if(!completed)return rest;
   const timestamp=new Date().toISOString();
   return [...rest,{item_id:itemId,completed_at:existing?.completed_at??timestamp,checked_at:existing?.checked_at??timestamp,completed_test_count:count,completed_minutes:minutes,test_duration_recorded:true}];
  });
 };
 const [localNotes,setLocalNotes]=useState(dailyNotes);
 useEffect(()=>setLocalNotes(dailyNotes),[dailyNotes]);
 const noteByDay=useMemo(()=>new Map(localNotes.map(entry=>[entry.day,entry.note])),[localNotes]);
 const onNoteSaved=(day:string,note:string)=>setLocalNotes(previous=>[
   ...previous.filter(entry=>entry.day!==day),...(note?[{day,note}]:[])
 ]);
 const noteFor=(day:string)=><StudentDailyNote key={day} day={day} initialNote={noteByDay.get(day)??""}
   editable={canEditStudentProgress(audience,day,today)} onSaved={onNoteSaved}/>;

 const current=ordered.find(p=>containsDay(p,today));
 const first=ordered.length?ordered[ordered.length-1].week_start:null;
 const [view,setView]=useState<'daily'|'weekly'|'journey'>('daily');
 const [date,setDate]=useState(today);
 const standalone=useMemo(()=>standalonePlanExams(exams,plans),[exams,plans]);
 const submitted=useMemo(()=>new Set(submittedExamIds),[submittedExamIds]);
 const [weekId,setWeekId]=useState(current?.id??ordered.find(p=>p.week_start<=today)?.id??ordered[0]?.id??'');
 const [weekDay,setWeekDay]=useState(current?Math.max(0,Array.from({length:7},(_,i)=>i).find(i=>dayIso(current.week_start,i)===today)??0):0);
 useEffect(()=>{const handle=()=>{if(location.hash==='#weekly-plan')setView('weekly');else if(location.hash==='#study-budget')setView('journey');else if(location.hash==='#daily-plan'){setView('daily');setDate(today);}};handle();window.addEventListener('hashchange',handle);return()=>window.removeEventListener('hashchange',handle);},[today]);
 const plan=ordered.find(p=>containsDay(p,date));
 const dailyItems=plan?.weekly_plan_items.filter(i=>dayIso(plan.week_start,i.day_of_week)===date)??[];
 const otherDays=useMemo(()=>audience==="student"?otherDayBoxes(ordered,done,today):[],[audience,ordered,done,today]);
 const routineDay=plan?Array.from({length:7},(_,day)=>day).find(day=>dayIso(plan.week_start,day)===date)??0:0;
 const dailyExams=standalone.filter(exam=>examPlanDay(exam.starts_at)===date);
 const week=ordered.find(p=>p.id===weekId);
 const topicData=usePublishedPlannerTopics(view==='daily'?plan?.id:view==='weekly'?week?.id:undefined);
 const visibleDays=week?visiblePlanDays(week,ordered):7;
 const activeWeekDay=Math.min(weekDay,visibleDays-1);
 const selectedWeekDate=week?dayIso(week.week_start,activeWeekDay):today;
 const weekItems=week?.weekly_plan_items??[];
 const totalItems=ordered.flatMap(p=>p.weekly_plan_items).filter((item,index,arr)=>arr.findIndex(i=>i.id===item.id)===index);
 const totals=summarizeItems(totalItems,done);
 const groups=journeyGroups(totalItems,profile.study_field,profile.grade);
 const conflict=ordered.some((p,i)=>ordered.slice(i+1).some(other=>p.week_start<=dayIso(other.week_start,6)&&(p.week_start===other.week_start||other.weekly_plan_items.some(item=>dayIso(other.week_start,item.day_of_week)>=p.week_start))));
 const counselor=audience==="counselor";
 return <div className="sp-panel"><section className="sp-welcome"><div><span className="sp-eyebrow">نوا، همراه مسیر تو</span><h1>{counselor?`برنامه و گزارش ${profile.full_name||"دانش‌آموز نووا"}`:`${profile.full_name||"دانش‌آموز نووا"}، مسیرت را روشن‌تر ببین`}</h1><p>{formatPersianFullDate(parseIsoDate(today))} {profile.study_field&&`· ${studyFieldLabels[profile.study_field]}`}</p></div><div className="sp-start"><span>شروع برنامه‌ریزی با مشاور</span><strong>{first?formatPersianFullDate(parseIsoDate(first)):"هنوز برنامه‌ای منتشر نشده"}</strong>{first&&<strong className="sp-companionship">{companionshipDuration(first,today)}</strong>}<small>بر اساس تاریخ شروع اولین برنامهٔ منتشرشده</small></div></section>
 <nav className="sp-tabs" aria-label="بخش‌های برنامه و گزارش">{([['daily','برنامه و گزارش روزانه'],['weekly','برنامه و گزارش هفتگی'],['journey','مسیر مطالعه و فصل‌ها']] as const).map(([key,label])=><button type="button" key={key} aria-current={view===key?'page':undefined} onClick={()=>setView(key)}>{label}</button>)}</nav>
 {conflict&&<div className="sp-notice">بعضی برنامه‌های قدیمی بازهٔ مشترک دارند. در نمایش روزانه، برنامه با تاریخ شروع جدیدتر نشان داده می‌شود؛ گزارش هر برنامه در بخش هفتگی جداگانه محفوظ است.</div>}
 {view==='daily'&&<section id="daily-plan"><div className="sp-section-heading"><div><span className="sp-eyebrow">هر روز، یک قدم روشن</span><h2>برنامه و گزارش روزانه</h2><p>{date===today?"برنامهٔ امروز و گزارش انجام فعالیت‌ها":"برنامه و گزارش روز انتخاب‌شده"}</p></div><div className="sp-date-tools"><label>انتخاب روز<PersianDatePicker name="report_day" selectionMode="day" minDate={first&&first<today?first:today} value={date} onChange={setDate}/></label>{date!==today&&<button type="button" onClick={()=>setDate(today)}>امروز</button>}</div></div>{audience==="student"&&studentId&&date===today&&<StudyDayPlanner items={dailyItems} done={done} exams={exams} dailyExams={dailyExams} routines={routineEntries(plan,routineDay).map(r=>({slot:r.slot,subject:r.subject||r.details,duration:r.duration}))} studentId={studentId} today={today} otherDays={otherDays} onProgressSaved={onProgressSaved}/>}<Summary items={dailyItems} done={done} label="روز" audience={audience} routines={summarizeRoutineMinutes(plan,[routineDay],routineDone)}/><div className="sp-content-heading"><h3>{formatPersianFullDate(parseIsoDate(date))}</h3><span>{plan?.title??"بدون برنامهٔ منتشرشده"}</span></div><Tasks items={dailyItems} done={done} editable={canEditStudentProgress(audience,date,today)} date={date} today={today} audience={audience} exams={exams} assigned={dailyExams} submitted={submitted} topics={topicData.topics} onProgressSaved={onProgressSaved}/><StudentRoutines plan={plan} day={routineDay} date={date} today={today} audience={audience} completions={routineDone} onSaved={onRoutineSaved}/>{topicData.failed&&<p role="status">زیرمبحث‌های برنامه دریافت نشد؛ صفحه را تازه‌سازی کن.</p>}{noteFor(date)}{audience==="student"&&studentId&&ordered.length>0&&date===today&&<PlannerPublishedReviews key={`${studentId}:${today}:${reviewRevision}`} studentId={studentId} weekStart={today} canToggle/>}</section>}
 {view==='weekly'&&<section id="weekly-plan"><div className="sp-section-heading"><div><span className="sp-eyebrow">هفت روز، یک مسیر مشخص</span><h2>برنامه و گزارش هفتگی</h2><p>گزارش هفته‌های قبل هم با انتخاب برنامه در دسترس است.</p></div><label className="sp-week-select">انتخاب برنامه و گزارش هفته<select aria-label="انتخاب برنامه و گزارش هفته" value={weekId} onChange={e=>{setWeekId(e.target.value);setWeekDay(0);}}>{!ordered.length&&<option value="">هنوز برنامه‌ای نیست</option>}{ordered.map(p=><option key={p.id} value={p.id}>{formatPersianWeekRange(p.week_start,visiblePlanDays(p,ordered))} · {numberedPlanTitle(p.title,numbers.get(p.id)??1)}{dayIso(p.week_start,visiblePlanDays(p,ordered)-1)<today?' · گذشته':p.week_start<=today&&dayIso(p.week_start,visiblePlanDays(p,ordered)-1)>=today?' · جاری':' · آینده'}</option>)}</select></label></div><Summary items={weekItems} done={done} label="هفته" audience={audience} routines={summarizeRoutineMinutes(week,Array.from({length:visibleDays},(_,i)=>i),routineDone)}/>{week?<><div className="sp-content-heading"><h3>{formatPersianWeekRange(week.week_start,visibleDays)}</h3><span>از روز شروع، {fa(visibleDays)} روز</span>{audience==="student"&&<Link className="button" href={`/dashboard/student/plans/${week.id}/print`} target="_blank" rel="noopener">چاپ برنامهٔ هفتگی</Link>}</div>{week.notes&&<p className="sp-instruction">راهنمای مشاور: {week.notes}</p>}<PlannerPublishedWeekDetails key={week.id} planId={week.id}/><div className="sp-week-days" role="group" aria-label="روزهای برنامهٔ هفت‌روزه">{Array.from({length:visibleDays},(_,offset)=>{const d=dayIso(week.week_start,offset);const dayItems=weekItems.filter(i=>i.day_of_week===offset);const s=summarizeItems(dayItems,done);const r=summarizeRoutineMinutes(week,[offset],routineDone);return <button type="button" key={d} aria-pressed={activeWeekDay===offset} onClick={()=>setWeekDay(offset)}><span>{new Intl.DateTimeFormat('fa-IR',{weekday:'long'}).format(parseIsoDate(d))}</span><strong>{new Intl.DateTimeFormat('fa-IR',{day:'numeric',month:'short'}).format(parseIsoDate(d))}</strong><small>{counselor&&(s.count>0||r.plannedMinutes>0)?hoursText((s.weightedMinutes+r.minutes)/60):s.percent===null?'بدون فعالیت':`${fa(s.percent)}٪ تحقق`}</small></button>})}</div><div className="sp-content-heading"><h3>{formatPersianFullDate(parseIsoDate(selectedWeekDate))}</h3><span>جزئیات برنامه و گزارش این روز</span></div><Tasks items={weekItems.filter(i=>i.day_of_week===activeWeekDay)} done={done} editable={canEditStudentProgress(audience,selectedWeekDate,today)} date={selectedWeekDate} today={today} audience={audience} exams={exams} assigned={standalone.filter(exam=>examPlanDay(exam.starts_at)===selectedWeekDate)} submitted={submitted} topics={topicData.topics} onProgressSaved={onProgressSaved}/><StudentRoutines plan={week} day={activeWeekDay} date={selectedWeekDate} today={today} audience={audience} completions={routineDone} onSaved={onRoutineSaved}/>{topicData.failed&&<p role="status">زیرمبحث‌های برنامه دریافت نشد؛ صفحه را تازه‌سازی کن.</p>}{noteFor(selectedWeekDate)}{audience==="student"&&studentId&&ordered.length>0&&selectedWeekDate===today&&<PlannerPublishedReviews key={`${studentId}:${today}:${reviewRevision}`} studentId={studentId} weekStart={today} canToggle/>}</>:<div className="sp-empty"><h3>هنوز برنامهٔ هفتگی منتشر نشده</h3><p>برنامه و گزارش هفته، بعد از انتشار مشاور اینجا نمایش داده می‌شوند.</p></div>}</section>}
 {view==='journey'&&<section id="study-journey"><div className="sp-section-heading"><div><span className="sp-eyebrow">تصویر کامل تلاش تو</span><h2>مسیر مطالعه به تفکیک درس و فصل</h2><p>مجموع تمام برنامه‌های منتشرشده، از شروع برنامه‌ریزی تا امروز</p></div></div><StudyBudgetView budget={budget} today={today} audience={audience}/><div className="sp-journey-totals"><article><span>{counselor?"ساعت مطالعه":"زمان فعالیت‌های انجام‌شده"}</span><strong>{counselor?hoursText(totals.hours):time(totals.minutes)}</strong></article><article><span>تست‌های انجام‌شده یا هدف کامل‌شده</span><strong>{fa(totals.tests)} تست</strong></article><article><span>برنامه‌های هفت‌روزه</span><strong>{fa(ordered.length)} برنامه</strong></article></div><p className="sp-method">{counselor?"در باکس‌های انجام‌شده، زمان خالی معادل زمان کامل برنامه و تعداد تست خالی معادل هدف کامل است؛ مقدارهای خالی، عدد واقعی ثبت‌شده نیستند.":"در باکس‌های انجام‌شده، زمان خالی معادل زمان کامل برنامه و تعداد تست خالی معادل هدف کامل است؛ این مقدارها واقعیِ ثبت‌شده نیستند. تحقق هر باکس حداکثر ۱۰۰٪ است و پیشرفت روز و هفته میانگین تحقق باکس‌هاست."}</p>{groups.length?groups.map(group=>{const {subject}=group;const subjectItems=group.items;const ss=summarizeItems(subjectItems,done);const chapters=[...new Set([...group.chapters,...subjectItems.map(i=>i.chapter||'مبحث آزاد')])];return <details className="sp-subject" key={group.key}><summary><SubjectTitle subject={subject}/><span className="sp-curriculum-label">{group.grade?`پایه ${fa(group.grade)}`:"پایهٔ ثبت‌نشده"}</span><span className="sp-subject-metrics"><span>{fa(ss.tests)} تست</span><span>{time(counselor?ss.weightedMinutes:ss.minutes)} مطالعه</span></span></summary>{!chapters.length&&<p className="sp-instruction">آمار فصل‌ها و مباحث، بعد از ثبت آنها در برنامهٔ مشاور نمایش داده می‌شود.</p>}<div className="sp-table-wrap"><table><caption>آمار فصل‌های {subject}</caption><thead><tr><th scope="col">فصل یا مبحث</th><th scope="col">تست انجام‌شده</th><th scope="col">زمان فعالیت انجام‌شده</th></tr></thead><tbody>{chapters.map(chapter=>{const s=summarizeItems(subjectItems.filter(i=>(i.chapter||'مبحث آزاد')===chapter),done);return <tr key={chapter}><th scope="row">{chapter}</th><td>{fa(s.tests)}</td><td>{time(counselor?s.weightedMinutes:s.minutes)}</td></tr>})}</tbody></table></div></details>}):<div className="sp-empty"><h3>هنوز آمار درسی نداریم</h3><p>برای نمایش فهرست فصل‌ها، پایه و رشته‌ات را در حساب کاربری ثبت کن.</p>{audience==="student"&&<Link href="/dashboard/student/account">تکمیل اطلاعات تحصیلی ←</Link>}</div>}</section>}
</div>;
}
