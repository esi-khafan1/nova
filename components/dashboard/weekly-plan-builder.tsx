"use client";

import { startTransition, useActionState, useCallback, useEffect, useId, useMemo, useRef, useState, type FormEvent } from "react";
import { useFormStatus } from "react-dom";
import Link from "next/link";
import { dayIso, tehranToday, overlapsWindow, plannerEditFloor } from "@/lib/student-planning";
import { plannerOverlapMessage } from "@/lib/planner-overlap-message";
import { formatPersianFullDate, formatPersianWeekRange, formatPersianWeekday, parseIsoDate } from "@/lib/persian-date";
import { saveCurrentWeeklyPlan, saveWeeklyPlan } from "@/app/dashboard/actions";
import { PersianDatePicker } from "@/components/dashboard/persian-date-picker";
import { PlannerWeekGrid } from "@/components/dashboard/planner-week-grid";
import { PlannerAnalysis } from "@/components/dashboard/planner-insights";
import { PlannerPublishedReviews } from "@/components/dashboard/planner-published-reviews";
import { PlannerWeekTemplates } from "@/components/dashboard/planner-week-templates";
import { PlannerReadyBlocks } from "@/components/dashboard/planner-ready-blocks";
import { PlannerDraftPrint } from "@/components/dashboard/planner-draft-print";
import { PlannerTopicEditor } from "@/components/dashboard/planner-topic-editor";
import { PlannerBankChapterInput } from "@/components/dashboard/planner-bank-chapter-input";
import { PlannerReviewSettings } from "@/components/dashboard/planner-review-settings";
import { CHAPTER_MAX_LENGTH, chapterLabel, isMultiChapterReview, joinReviewChapters, splitReviewChapters } from "@/lib/review-chapters";
import { PlanRulesPanel } from "@/components/dashboard/plan-rules-panel";
import { applyRuleFix, checkPlanRules, rulesApply, type RuleFix } from "@/lib/plan-rules";
import { normalizeReviewKind } from "@/lib/planner-review-settings";
import { usePlannerSpacedReviews } from "@/components/dashboard/use-planner-spaced-reviews";
import { usePlannerWorkingCopy } from "@/components/dashboard/use-planner-working-copy";
import { CounselorWakeStrip } from "@/components/dashboard/counselor-wake-strip";
import { ExamExtensionBoxFields, readExamExtension } from "@/components/dashboard/exam-extension-box-fields";
import { plannerGridToItems, plannerItemsToGrid, type PlannerTopic } from "@/lib/planner-grid";
import {
  activityTypes,
  studyFieldLabels,
  weekDays,
  type StudyField,
} from "@/lib/study-catalog";

import { planningGrades, curriculumBooks, inferItemGrade, routineSubjectOptions, type Grade, type PreparationTrack } from "@/lib/planning-curriculum";
import { canRecommendPublisher, recommendedPublishers } from "@/lib/recommended-publishers";
import { planNumbers, nextPlanNumber, numberedPlanTitle, type NumberablePlan } from "@/lib/plan-numbering";
import { makeupActivity, makeupTitle } from "@/lib/makeup-plan-box";
import { externalSimulationActivity, externalSimulationPrefix, externalSimulationTitle, simulationProvider, simulationProviderDraft, simulationProviders, simulationSubject } from "@/lib/external-simulation";

type Student = {
  student_id: string;
  full_name: string;
  grade: number | null;
  study_field: StudyField | null;
};

export type PlanItem = {
  id?: string | null;
  sourceItemId?: string | null;
  sourceDayOfWeek?: number | null;
  key: string;
  dayOfWeek: number;
  durationMinutes: number;
  subject: string;
  chapter: string;
  activityType: (typeof activityTypes)[number]["value"] | typeof externalSimulationActivity | typeof makeupActivity;
  targetTestCount: number | null;
  details: string;
  sourceGrade: Grade|null;
  preparationTrack: PreparationTrack;
  recommendedPublisher: string | null;
  otherPublisher: boolean;
  otherSimulationProvider?: boolean;
  previousSourceGrade?: Grade | null;
  previousPreparationTrack?: PreparationTrack;
  linkedExamId?: string|null;
  completed?: boolean;
  locked?: boolean;
  examYear?: number | null;
  extra?: Record<string, unknown> | null;
  topics?: PlannerTopic[];
};

export type PlanRoutine = {
  dayOfWeek: number;
  subject: string;
  details: string;
  secondSubject?: string;
  secondDetails?: string;
  durationMinutes?: number | null;
  secondDurationMinutes?: number | null;
};

export type CounselorWeeklyPlan = {
  id: string;
  student_id: string;
  week_start: string;
  title: string;
  notes: string | null;
  status: "draft" | "published";
  updated_at?: string;
  routines?: PlanRoutine[];
  weekly_plan_items: Array<{
    id: string;
    day_of_week: number;
    duration_minutes: number;
    subject: string;
    chapter: string | null;
    activity_type: PlanItem["activityType"];
    target_test_count: number | null;
    details: string | null;
    sort_order: number;
    source_grade?:Grade|null;
    preparation_track?:PreparationTrack;
    recommended_publisher?:string|null;
    exam_year?:number|null;
    linked_exam_id?:string|null;
  }>;
};

export type RecentCounselorPlan = Pick<CounselorWeeklyPlan, "id" | "student_id" | "week_start" | "title" | "status"> & { counselor_id: string };

type SaveNotice = {status: "draft" | "published"; revision: string};
function PlanSaveFeedback({notice, saving, matchesSubmission}: {notice: SaveNotice | null; saving: boolean; matchesSubmission: boolean}) {
  const {pending} = useFormStatus();
  const inProgress = matchesSubmission && (pending || saving);
  const message = inProgress ? "در حال ثبت تغییرات..." : notice?.status === "draft"
    ? "پیش‌نویس با موفقیت ذخیره شد."
    : notice ? "تغییرات برنامه با موفقیت ثبت شد." : "";
  return <span className="plan-save-feedback" role="status" aria-live="polite" aria-atomic="true">
    {message && <span key={inProgress ? "pending" : notice?.revision} className={inProgress ? "plan-save-pending" : "plan-save-success"}>{message}</span>}
  </span>;
}

const newItem = (
  dayOfWeek = 0,
  key = `${Date.now()}-${Math.random()}`,
): PlanItem => ({
  key,
  dayOfWeek,
  durationMinutes: 90,
  subject: "",
  chapter: "",
  activityType: "lesson",
  targetTestCount: null,
  details: "",
  sourceGrade:null,
  preparationTrack:"konkur",
  recommendedPublisher:null,
  otherPublisher:false,
});
const newStudentItem=(day:number,key:string|undefined,grade:number|null|undefined):PlanItem=>({...newItem(day,key),preparationTrack:grade===9?"final_exam":"konkur"});

const defaultRoutines = (): PlanRoutine[] =>
  weekDays.map((_, dayOfWeek) => ({ dayOfWeek, subject: "", details: "", secondSubject: "", secondDetails: "", durationMinutes:null, secondDurationMinutes:null }));

const planRoutines = (plan?: CounselorWeeklyPlan | null): PlanRoutine[] => {
  const source = Array.isArray(plan?.routines) ? plan!.routines : [];
  return defaultRoutines().map((routine) => {
    const match = source.find((item) => Number(item?.dayOfWeek) === routine.dayOfWeek);
    return {
      dayOfWeek: routine.dayOfWeek,
      subject: typeof match?.subject === "string" ? match.subject : "",
      details: typeof match?.details === "string" ? match.details : "",
      secondSubject: typeof match?.secondSubject === "string" ? match.secondSubject : "",
      secondDetails: typeof match?.secondDetails === "string" ? match.secondDetails : "",
      durationMinutes: match?.durationMinutes ?? null, secondDurationMinutes: match?.secondDurationMinutes ?? null,
    };
  });
};

const faNumber = (value: number) => value.toLocaleString("fa-IR");

function dayDate(weekStart:string,dayIndex:number){return parseIsoDate(dayIso(weekStart,dayIndex));}
// Days older than the counselor's edit window (PLANNER_PAST_EDIT_DAYS) are locked.
function isPastDay(start:string,offset:number){return dayIso(start,offset)<plannerEditFloor(tehranToday());}
function isBeforeToday(start:string,offset:number){return dayIso(start,offset)<tehranToday();}
function firstAvailableDay(start:string){const today=weekDays.findIndex((_,i)=>dayIso(start,i)===tehranToday());return today>=0?today:Math.max(0,weekDays.findIndex((_,i)=>!isPastDay(start,i)));}
function planItems(plan: CounselorWeeklyPlan, completedItemIds: ReadonlySet<string>): PlanItem[] {
  return [...plan.weekly_plan_items]
    .sort(
      (first, second) =>
        first.day_of_week - second.day_of_week ||
        first.sort_order - second.sort_order,
    )
    .map((item) => ({
      id: item.id,
      sourceItemId: item.id,
      sourceDayOfWeek: item.day_of_week,
      key: item.id,
      dayOfWeek: item.day_of_week,
      durationMinutes: item.duration_minutes,
      subject: item.subject,
      chapter: item.chapter ?? "",
      activityType: item.activity_type,
      targetTestCount: item.target_test_count,
      details: item.details ?? "",
      sourceGrade:item.source_grade??null,
      preparationTrack:item.preparation_track??"konkur",
      recommendedPublisher:item.recommended_publisher??null,
      otherPublisher:Boolean(item.recommended_publisher && !(recommendedPublishers as readonly string[]).includes(item.recommended_publisher)),
      otherSimulationProvider:item.activity_type === externalSimulationActivity && Boolean(simulationProvider(item.subject) && !(simulationProviders as readonly string[]).includes(simulationProvider(item.subject)!)),
      linkedExamId:item.linked_exam_id??null,
      completed:completedItemIds.has(item.id),
      // A past exam box keeps its exam link and cannot be changed or removed.
      locked:Boolean(item.linked_exam_id) && isBeforeToday(plan.week_start,item.day_of_week),
    }));
}

export function WeeklyPlanBuilder({
  students,
  plans,
  initialStudentId,
  initialPlanId,
  initialWeekStart,
  initialSaved,
  completedItemIds,
  numberingPlans = [],
  recentPlans = [],
  overlapPlans = plans,
  counselorId,
  counselorName = "",
  privateDrafts = false,
}: {
  students: Student[];
  plans: CounselorWeeklyPlan[];
  initialStudentId?: string;
  initialPlanId?: string;
  initialWeekStart?: string;
  initialSaved?: string;
  completedItemIds: string[];
  numberingPlans?: NumberablePlan[];
  recentPlans?: RecentCounselorPlan[];
  overlapPlans?: Array<Pick<CounselorWeeklyPlan, "id" | "student_id" | "week_start" | "status"> & {weekly_plan_items:{day_of_week:number}[]}>;
  counselorId?: string;
  counselorName?: string;
  privateDrafts?: boolean;
}) {
  const completedIdSet = new Set(completedItemIds);
  const formId = useId();
  const publishButton = useRef<HTMLButtonElement>(null);
  const selectedStudentIndex = Math.max(0, students.findIndex(s => s.student_id === initialStudentId));
  const [studentIndex, setStudentIndex] = useState(selectedStudentIndex);
  const selectedStudentId = students[selectedStudentIndex]?.student_id;
  const selectedStart = initialWeekStart && /^\d{4}-\d{2}-\d{2}$/.test(initialWeekStart) ? initialWeekStart : tehranToday();
  const initialPlan = plans.find(plan => plan.student_id === selectedStudentId && plan.id === initialPlanId)
    ?? plans.find(plan => plan.student_id === selectedStudentId && plan.week_start === selectedStart);
  const initialStart = initialPlan?.week_start ?? selectedStart;
  const [weekStart, setWeekStart] = useState(initialStart);
  const [planId, setPlanId] = useState(initialPlan?.id ?? "");
  const [planStatus, setPlanStatus] = useState<"draft" | "published" | null>(
    initialPlan?.status ?? null,
  );
  const [title, setTitle] = useState(initialPlan?.title ?? "برنامه هفتگی");
  const [notes, setNotes] = useState(initialPlan?.notes ?? "");
  const [showDraftPrint,setShowDraftPrint] = useState(false);
  const [editor, setEditor] = useState<{kind: "item"; key: string} | {kind: "routine"; day: number} | null>(null);
  const closeDraftPrint = useCallback(()=>setShowDraftPrint(false),[]);
  const [weekExtra, setWeekExtra] = useState<Record<string, unknown>>({});
  const [routines, setRoutines] = useState<PlanRoutine[]>(() => planRoutines(initialPlan));
  const [items, setItems] = useState<PlanItem[]>(() => [
    ...(initialPlan
      ? planItems(initialPlan, completedIdSet)
      : [newStudentItem(firstAvailableDay(initialStart), "initial-item", students[selectedStudentIndex]?.grade)]),
  ]);

  const student = students[studentIndex] ?? students[0];
  const [saveResult, saveCurrentAction, savingCurrent] = useActionState(saveCurrentWeeklyPlan, null);
  const [saveNotice, setSaveNotice] = useState<SaveNotice | null>(() =>
    initialPlan && initialPlan.id === initialPlanId && initialPlan.student_id === initialStudentId && initialPlan.week_start === initialWeekStart &&
    (initialSaved === "draft" || initialSaved === "published") && initialPlan.status === initialSaved
      ? {status: initialSaved, revision: "initial"} : null,
  );
  const [saveContext, setSaveContext] = useState<{studentId: string; weekStart: string; planId: string} | null>(null);
  const lastAppliedSave = useRef<string | null>(null);
  useEffect(() => {
    if (!saveResult || lastAppliedSave.current === saveResult.revision) return;
    const saved = plans.find(plan => plan.id === saveResult.savedId);
    if (!saved) return; // Wait for the freshly revalidated authoritative plan.
    lastAppliedSave.current = saveResult.revision;
    // Do not overwrite a different student/week the counselor selected while
    // the request was in flight.
    if (saved.student_id !== student?.student_id || saved.week_start !== weekStart) return;
    setPlanId(saved.id);
    setPlanStatus(saved.status);
    setTitle(saved.title);
    setNotes(saved.notes ?? "");
    setRoutines(planRoutines(saved));
    setItems(planItems(saved, new Set(completedItemIds)));
    setSaveNotice({status: "published", revision: saveResult.revision});
  }, [saveResult, plans, completedItemIds, student?.student_id, weekStart]);
  const currentUrlPlan = Boolean(initialSaved === "published" && planStatus === "published" && planId && planId===initialPlanId && student?.student_id===initialStudentId && weekStart===initialWeekStart);
  function submitCurrentPlan(event: FormEvent<HTMLFormElement>) {
    // All editors stay mounted so an unselected activity cannot bypass required
    // fields. Reveal the first invalid one before asking the browser to focus it.
    const form = event.currentTarget;
    const invalid = [...form.querySelectorAll<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>("input, select, textarea")].find(input => input.willValidate && !input.validity.valid);
    if (invalid) {
      event.preventDefault();
      const item = invalid.closest<HTMLElement>("[data-plan-item-key]");
      if (item?.dataset.planItemKey) setEditor({kind:"item", key:item.dataset.planItemKey});
      // A required field may be inside multiple collapsed sections. Open them
      // before React reveals the item, then bring the actual field into view.
      for (let parent=invalid.parentElement; parent && parent!==form; parent=parent.parentElement) {
        if (parent instanceof HTMLDetailsElement) parent.open = true;
      }
      requestAnimationFrame(() => {
        if (!invalid.isConnected || !form.contains(invalid) || !invalid.willValidate || invalid.validity.valid) return;
        invalid.scrollIntoView?.({block:"center",inline:"nearest",behavior:"instant"});
        invalid.focus({preventScroll:true});
        invalid.reportValidity();
      });
      return;
    }
    if (rulesBlocked) { event.preventDefault(); return; }
    if (privateDrafts) {
      event.preventDefault();
      if (workingCopy.phase === 'ready' && event.currentTarget.reportValidity()) void workingCopy.publish();
      return;
    }
    if (!currentUrlPlan) {
      setSaveNotice(null);
      setSaveContext({studentId: student?.student_id ?? "", weekStart, planId});
      return;
    }
    // React automatically resets a form after a successful action. Avoid that:
    // the counselor may have switched students or edited a field during save.
    event.preventDefault();
    if (savingCurrent || !event.currentTarget.reportValidity()) return;
    setSaveNotice(null);
    setSaveContext({studentId: student?.student_id ?? "", weekStart, planId});
    const fd = new FormData(event.currentTarget);
    fd.set("status", "published"); // This fast path only has the publish button.
    startTransition(() => saveCurrentAction(fd));
  }
  const numbers = planNumbers(numberingPlans.length ? numberingPlans : plans);
  const studentRecentPlans = recentPlans.filter(plan => plan.student_id === student?.student_id).slice(0, 8);
  const itemGrade=(item:PlanItem):Grade=>item.sourceGrade??inferItemGrade({subject:item.subject,source_grade:null},student?.study_field??null,student?.grade??null)??([9,10,11,12].includes(student?.grade??0)?student.grade as Grade:10);
  const spacedReviews=usePlannerSpacedReviews(student?.student_id??"",weekStart,Boolean(privateDrafts));
  const workingCopy=usePlannerWorkingCopy({
    enabled:privateDrafts && Boolean(student?.student_id && counselorId),
    context:{studentId:student?.student_id??'',weekStart,planId:planId||null},counselorId:counselorId??'',planStatus,
    value:{title,notes,routines,weekExtra,items:items.map(item=>({...item,
      sourceGrade:item.activityType===externalSimulationActivity||item.activityType===makeupActivity?null:item.completed?item.sourceGrade:itemGrade(item),
      recommendedPublisher:item.completed?item.recommendedPublisher:itemGrade(item)!==9&&canRecommendPublisher(item.preparationTrack,item.activityType)?item.recommendedPublisher?.trim()||null:null,
    }))},
    onRestore:(value,status)=>{setTitle(value.title);setNotes(value.notes);setItems(value.items);setRoutines(value.routines);setWeekExtra(value.weekExtra);setPlanStatus(status);},
    onPublished:id=>{const params=new URLSearchParams({student:student.student_id,plan:id,week_start:weekStart,saved:'published'});window.location.assign(`/dashboard/counselor/plans?${params.toString()}`);},
  });
  const itemBooks=(item:PlanItem)=>curriculumBooks(student?.study_field??null,itemGrade(item),item.preparationTrack);
  const chapters=(item:PlanItem)=>itemBooks(item).find(b=>b.subject===item.subject)?.chapters??[];
  const routineSubjects=routineSubjectOptions(student?.study_field??null,student?.grade??null);
  const confirmTopicScope=(item:PlanItem)=>!item.topics?.length || window.confirm('با تغییر درس، پایه یا فصل، زیرمبحث‌های این فعالیت پاک می‌شوند. ادامه می‌دهی؟');
  const chooseExternalSimulation=(key:string)=>setItems(current=>current.map(item=>item.key===key?{
    ...item,previousSourceGrade:item.activityType===makeupActivity?item.previousSourceGrade:itemGrade(item),previousPreparationTrack:item.activityType===makeupActivity?item.previousPreparationTrack:item.preparationTrack,
    activityType:externalSimulationActivity,subject:externalSimulationTitle,chapter:"",topics:[],targetTestCount:null,
    sourceGrade:null,preparationTrack:"konkur",recommendedPublisher:null,otherPublisher:false,otherSimulationProvider:false,
  }:item));
  const chooseMakeup=(key:string)=>setItems(current=>current.map(item=>item.key===key?{
    ...item,previousSourceGrade:item.activityType===externalSimulationActivity?item.previousSourceGrade:itemGrade(item),
    previousPreparationTrack:item.activityType===externalSimulationActivity?item.previousPreparationTrack:item.preparationTrack,
    activityType:makeupActivity,subject:makeupTitle,chapter:"",topics:[],targetTestCount:null,details:"",
    sourceGrade:null,preparationTrack:"konkur",recommendedPublisher:null,otherPublisher:false,otherSimulationProvider:false,
  }:item));
  const leaveMakeup=(key:string,subject="")=>setItems(current=>current.map(item=>item.key===key?{
    ...item,activityType:"lesson",subject,chapter:"",sourceGrade:item.previousSourceGrade??null,
    preparationTrack:item.previousPreparationTrack??(student?.grade===9?"final_exam":"konkur"),
    previousSourceGrade:undefined,previousPreparationTrack:undefined,
  }:item));
  const leaveExternalSimulation=(key:string,subject="")=>{
    if(subject==="__makeup__") {chooseMakeup(key);return;}
    setItems(current=>current.map(item=>item.key===key?{
      ...item,activityType:"lesson",subject,chapter:"",sourceGrade:item.previousSourceGrade??null,
      preparationTrack:item.previousPreparationTrack??(student?.grade===9?"final_exam":"konkur"),
      previousSourceGrade:undefined,previousPreparationTrack:undefined,otherSimulationProvider:false,
    }:item));
  };
  const changeCurriculum=(key:string,grade:Grade,track:PreparationTrack)=>setItems(current=>current.map(item=>item.key===key?{...item,sourceGrade:grade,preparationTrack:track==='final_exam'&&!curriculumBooks(student?.study_field??null,grade,track).length?'konkur':track,subject:"",chapter:"",topics:[],recommendedPublisher:track==='konkur'?item.recommendedPublisher:null,otherPublisher:track==='konkur'&&item.otherPublisher}:item));

  const durationField=(item:PlanItem)=>(
      <label className="plan-field-duration">
        مدت (دقیقه)
        <select
          value={item.durationMinutes}
          onChange={(event) =>
            updateItem(
              item.key,
              "durationMinutes",
              Number(event.target.value),
            )
          }
        >
          {[30, 45, 60, 75, 90, 120, 150, 180].map(
            (duration) => (
              <option key={duration} value={duration}>
                {faNumber(duration)} دقیقه
              </option>
            ),
          )}
        </select>
      </label>
  );

  const loadPlan = (studentId: string, nextWeek: string) => {
    setSaveNotice(null);
    setEditor(null);
    setWeekExtra({});
    const plan = plans.find(
      (item) => item.student_id === studentId && item.week_start === nextWeek,
    );
    setPlanId(plan?.id ?? "");
    setPlanStatus(plan?.status ?? null);
    setTitle(plan?.title ?? "برنامه هفتگی");
    setNotes(plan?.notes ?? "");
    setRoutines(planRoutines(plan));
    setItems(
      plan
        ? planItems(plan, completedIdSet)
        : [newStudentItem(firstAvailableDay(nextWeek), `week-${nextWeek}`, students.find(s=>s.student_id===studentId)?.grade)],
    );
  };

  const plannedWeeks = Object.fromEntries(
    plans
      .filter((plan) => plan.student_id === student?.student_id)
      .map((plan) => [plan.week_start, plan.status]),
  );

  const isLockedDay = (dayIndex: number) => isPastDay(weekStart, dayIndex);

  const periodEnded = dayIso(weekStart, 6) < plannerEditFloor(tehranToday());
  const hasOverlap = overlapsWindow(weekStart, overlapPlans, student?.student_id ?? "", planId, items.map(item => item.dayOfWeek));
  const editableItems = items.filter((item) => !isLockedDay(item.dayOfWeek));
  const weekGrid = useMemo(()=>plannerItemsToGrid(items),[items]);
  const analysisReady = items.every(item => Number.isFinite(item.durationMinutes) && item.durationMinutes >= 0 &&
    (item.targetTestCount === null || (Number.isFinite(item.targetTestCount) && item.targetTestCount >= 0)));
  const focusPlanItem = (key: string) => setEditor({kind:"item",key});
  // Grade 12 «تجربی» plan rules (owner 2026-12-25); the server checks the same at publication.
  const rulesReport = useMemo(()=>checkPlanRules(items,rulesApply(student?.grade,student?.study_field,weekStart)),[items,student?.grade,student?.study_field,weekStart]);
  const rulesBlocked = rulesReport.applies && rulesReport.issues.length>0;
  const fixRule = (fix: RuleFix) => { setSaveNotice(null); setItems(current=>applyRuleFix(current,fix,(day,base)=>({...newStudentItem(day,undefined,student?.grade),...base}),isLockedDay)); };
  const editorDay = editor?.kind === "routine" ? editor.day : editor?.kind === "item" ? items.find(item=>item.key===editor.key)?.dayOfWeek : undefined;

  const updateRoutine = <K extends keyof PlanRoutine>(
    dayOfWeek: number,
    property: K,
    value: PlanRoutine[K],
  ) =>
    setRoutines((current) =>
      current.map((routine) =>
        routine.dayOfWeek === dayOfWeek ? { ...routine, [property]: value } : routine,
      ),
    );

  const updateItem = <K extends keyof PlanItem>(
    key: string,
    property: K,
    value: PlanItem[K],
  ) =>
    setItems((current) =>
      current.map((item) =>
        item.key === key ? {
          ...item, [property]: value,
          ...((property === 'subject' || property === 'chapter') && value!==item[property] ? {topics:[]} : {}),
          ...(property === 'subject' && typeof value === 'string' && value ? {extra:normalizeReviewKind(item.extra,value,itemGrade({...item,subject:value}),student?.study_field??null)} : {}),
          ...(property === "activityType" && !canRecommendPublisher(item.preparationTrack, String(value))
            ? { recommendedPublisher: null, otherPublisher: false } : {}),
        } : item,
      ),
    );

  if (!students.length) {
    return (
      <section className="portal-card portal-empty plan-empty">
        <div className="portal-empty-icon">✦</div>
        <h2>هنوز دانش‌آموزی به شما اختصاص داده نشده است</h2>
      </section>
    );
  }

  return (
    <>
      {showDraftPrint && <PlannerDraftPrint plan={{id:planId,student_id:student.student_id,week_start:weekStart,title,notes,status:"draft",routines,weekly_plan_items:items.map((item,index)=>({id:item.key,day_of_week:item.dayOfWeek,duration_minutes:item.durationMinutes,subject:item.subject,chapter:item.chapter,activity_type:item.activityType,target_test_count:item.targetTestCount,details:item.details,sort_order:index,topics:item.topics}))}} student={student} counselorName={counselorName} weekDetails={{goal:typeof weekExtra.goal==='string'?weekExtra.goal:'',wakeTime:typeof weekExtra.wakeTime==='string'?weekExtra.wakeTime:'',sleepTime:typeof weekExtra.sleepTime==='string'?weekExtra.sleepTime:'',mobileLimit:typeof weekExtra.mobileLimit==='string'?weekExtra.mobileLimit:''}} grid={weekGrid} onBack={closeDraftPrint}/>}
    <form id={formId} action={currentUrlPlan ? saveCurrentAction : saveWeeklyPlan} onSubmit={submitCurrentPlan} onChange={() => setSaveNotice(null)} className="weekly-builder" noValidate>
      <div className="planner-context">
      <section className="portal-card counselor-plan-student">
        <div className="counselor-plan-student-row">
          <label className="portal-form">
            دانش‌آموز
            <select
              name="student_id"
              form={formId}
              value={student?.student_id ?? ""}
              onChange={(event) => {
                const nextStudent=event.target.value;
                const change=()=>{const nextIndex=students.findIndex(item=>item.student_id===nextStudent);setStudentIndex(nextIndex>=0?nextIndex:0);loadPlan(nextStudent,weekStart);};
                if(!privateDrafts){change();return;}
                void workingCopy.beforeSwitch().then(ok=>{if(ok)change();});
              }}
              disabled={privateDrafts && !['ready','error'].includes(workingCopy.phase)}
              required
            >
              {students.map((item) => (
                <option key={item.student_id} value={item.student_id}>
                  {item.full_name || "دانش‌آموز نووا"}
                </option>
              ))}
            </select>
          </label>
        </div>
      </section>
      <div className="plan-basics planner-context-fields">
        <label>ادامه یا ویرایش برنامهٔ موجود<select aria-label="انتخاب برنامهٔ موجود" value={planId} disabled={privateDrafts && !['ready','error'].includes(workingCopy.phase)} onChange={event=>{const chosen=plans.find(p=>p.id===event.target.value);const start=chosen?.week_start??tehranToday();const change=()=>{setWeekStart(start);loadPlan(student.student_id,start);};if(!privateDrafts){change();return;}void workingCopy.beforeSwitch().then(ok=>{if(ok)change();});}}><option value="">ساخت برنامهٔ {faNumber(nextPlanNumber(numberingPlans.length ? numberingPlans : plans, student?.student_id ?? "", weekStart))}</option>{plans.filter(p=>p.student_id===student?.student_id).map(p=><option key={p.id} value={p.id}>{numberedPlanTitle(p.title,numbers.get(p.id)??1)} · {formatPersianFullDate(parseIsoDate(p.week_start))}</option>)}</select></label>
          <fieldset className="planner-working-fields" disabled={privateDrafts && !['ready','error'].includes(workingCopy.phase)}>
          <label>
            شروع برنامهٔ هفت‌روزه
            <PersianDatePicker
              name="week_start"
              value={weekStart}
              plannedWeeks={plannedWeeks}
              selectionMode="range"
              minDate={plannerEditFloor(tehranToday())}
              onChange={(nextWeek) => {
                const change=()=>{setWeekStart(nextWeek);loadPlan(student.student_id,nextWeek);};
                if(!privateDrafts){change();return;}
                void workingCopy.beforeSwitch().then(ok=>{if(ok)change();});
              }}
            />
          </label>
          </fieldset>
        <details className="planner-settings"><summary>تنظیمات برنامه</summary>
          <Link className="planner-student-report" href={`/dashboard/counselor/students/${student.student_id}`}>گزارش دانش‌آموز</Link>
          <label>
            عنوان برنامه
            <input
              name="title"
              value={title}
              onChange={(event) => setTitle(event.target.value)}
              disabled={privateDrafts && workingCopy.phase !== 'ready'}
              maxLength={120}
              required
            />
          </label>
        <div className="student-study-meta">
          <span>
            پایه:{" "}
            {student?.grade ? `پایه ${faNumber(student.grade)}` : "ثبت نشده"}
          </span>
          <span>
            رشته:{" "}
            {student?.study_field
              ? studyFieldLabels[student.study_field]
              : "ثبت نشده"}
          </span>
          {(!student?.grade || (student.grade !== 9 && !student.study_field)) && (
            <strong>
              <Link href={`/dashboard/counselor/students#student-${student.student_id}`}>ثبت پایه و رشته در فهرست دانش‌آموزان</Link>
            </strong>
          )}
        </div>
        {student?.study_field&&["arts","foreign_languages"].includes(student.study_field)&&<p className="sp-notice">دروس مدرسه برای رشته‌های ریاضی، تجربی و انسانی در دسترس است؛ برای هنر یا زبان، رشتهٔ دیپلم باید مشخص باشد.</p>}
        {planStatus && (
          <div className={`plan-edit-notice ${planStatus}`}>
            <strong>
              {planStatus === "published"
                ? "این هفته قبلاً منتشر شده است."
                : "برای این هفته یک پیش‌نویس داری."}
            </strong>
            <span>
              {planStatus === "published"
                ? "حالت تغییر برنامه فعال است؛ روزهای قدیمی‌تر از ۴ هفته ثابت می‌مانند. فعالیت‌های انجام‌شده قابل تغییر یا حذف نیستند؛ حذف باکس متصل به آزمون نیاز به تأیید دارد."
                : "اطلاعات پیش‌نویس بارگذاری شد و می‌توانی ادامه‌اش بدهی."}
            </span>
          </div>
        )}
        </details>
      </div>
      <div className="planner-context-actions">
        {privateDrafts && <button type="button" className="button button-secondary" disabled={!analysisReady || workingCopy.phase!=="ready"} onClick={()=>setShowDraftPrint(true)}>پیش‌نمایش و چاپ پیش‌نویس</button>}
        {privateDrafts ? <span role="status">{workingCopy.status}</span> : <PlanSaveFeedback notice={saveNotice} saving={savingCurrent} matchesSubmission={Boolean(saveContext && saveContext.studentId === student?.student_id && saveContext.weekStart === weekStart && saveContext.planId === planId)} />}
        <button type="button" className="button" onClick={event=>event.currentTarget.form?.requestSubmit(publishButton.current ?? undefined)} disabled={savingCurrent || periodEnded || hasOverlap || rulesBlocked || (!editableItems.length && !planId) || (privateDrafts && workingCopy.phase !== 'ready')}>{planStatus === "published" ? "انتشار دوباره تغییرات" : "انتشار برای دانش‌آموز"}</button>
      </div>
      </div>
      {privateDrafts && (workingCopy.warning || workingCopy.phase === 'error') && <div className="portal-card planner-draft-notice" aria-live="polite">
        <strong>پیش‌نویس خصوصی</strong><p>{workingCopy.status}</p>
        {workingCopy.warning && <p role="alert">{workingCopy.warning}</p>}
        {workingCopy.phase==='error' && <button type="button" className="button button-secondary" onClick={workingCopy.retryOpen}>تلاش دوباره برای دریافت پیش‌نویس</button>}
        {workingCopy.phase==='ready' && <div className="plan-publish-buttons">
          <button type="button" className="button button-secondary" onClick={()=>void workingCopy.retry()}>تلاش دوباره برای ذخیره</button>
          {workingCopy.warning && <button type="button" className="button button-secondary" onClick={()=>{if(window.confirm('پیش‌نویس خصوصی و تغییرات ذخیره‌نشدهٔ این هفته حذف و آخرین برنامهٔ منتشرشده دوباره بارگذاری شود؟ این کار قابل بازگشت نیست.'))void workingCopy.discard();}}>حذف پیش‌نویس و بارگذاری دوباره</button>}
        </div>}
      </div>}

        <fieldset className="planner-working-fields" disabled={privateDrafts && workingCopy.phase !== 'ready'}>
      {hasOverlap && <div className="portal-alert error" role="alert">{plannerOverlapMessage(weekStart, overlapPlans, student?.student_id ?? "", planId, items.map(item => item.dayOfWeek), plannerEditFloor(tehranToday()))}</div>}
      {privateDrafts && workingCopy.phase !== 'ready' && <div className="portal-alert error" role="status">
        {workingCopy.phase === 'error' ? <>{workingCopy.warning} برای تلاش دوباره به بخش «پیش‌نویس خصوصی» در بالای صفحه برو.</> : 'ویرایش گرید تا پایان دریافت یا ذخیرهٔ پیش‌نویس موقتاً غیرفعال است.'}
      </div>}
      <div className="planner-workspace">
      {spacedReviews.error && <div className="portal-alert error" role="alert">{spacedReviews.error} <button type="button" onClick={spacedReviews.retry}>تلاش دوباره</button></div>}
      <PlannerWeekGrid
        reviews={spacedReviews.rows}
        reviewPending={spacedReviews.pending}
        onDeleteReview={spacedReviews.remove}
        key={`${student.student_id}:${weekStart}:${planId}`}
        weekStart={weekStart}
        grid={weekGrid}
        lockedDays={weekDays.map((_, day) => isLockedDay(day))}
        onChange={next => { setSaveNotice(null); setItems(plannerGridToItems(next)); if (editor?.kind === "item" && !next.flat().some(item => item?.key === editor.key)) setEditor(null); }}
        routines={routines}
        selectedKey={editor?.kind === "item" ? editor.key : null}
        onEditRoutine={day => setEditor({kind:"routine", day})}
        onEdit={item => focusPlanItem(item.key)}
        onAdd={day => {
          const item = newStudentItem(day, undefined, student.grade);
          setSaveNotice(null);
          setItems(current => [...current, item]);
          focusPlanItem(item.key);
        }}
      />
      <aside className="portal-card planner-editor" aria-label="ویرایشگر برنامه">
        <div className="planner-editor-heading"><strong>{editor?.kind === "routine" ? "روتین‌های روز" : "ویرایش فعالیت"}</strong>{editor && <button type="button" onClick={()=>setEditor(null)} aria-label="بستن ویرایشگر">×</button>}</div>
        {!editor && <p>برای ویرایش، یک باکس یا روتین را از جدول انتخاب کن.</p>}
      <div className="weekly-days">
        {weekDays.map((_, dayIndex) => {
          const dayIsLocked = isLockedDay(dayIndex);
          const dayItems = items.filter((item) => item.dayOfWeek === dayIndex);
          const realWeekday = formatPersianWeekday(dayDate(weekStart, dayIndex));
          return (
            <section
              className={`portal-card plan-day${dayIsLocked ? " past" : ""}`}
              key={dayIndex}
              hidden={editorDay !== dayIndex}
              aria-label={realWeekday}
            >
              <header>
                <div>
                  <span>روز {faNumber(dayIndex + 1)}</span>
                  <h2>{formatPersianFullDate(dayDate(weekStart, dayIndex))}</h2>
                </div>

              </header>

              {dayIsLocked ? (
                <div className="plan-locked-day">
                  <p className="plan-day-empty">
                    این روز بیش از ۴ هفته پیش بوده و دیگر قابل تغییر نیست.
                  </p>
                  {dayItems.map((item) => (
                    <article className="plan-item-readonly" key={item.key} data-plan-item-key={item.key} hidden={editor?.kind !== "item" || editor.key !== item.key} tabIndex={-1}>
                      <strong>{item.subject}</strong>
                      <span>
                        {item.activityType === makeupActivity ? "" : item.activityType === externalSimulationActivity ? `برگزارکننده: ${simulationProvider(item.subject) ?? "ثبت نشده"} · ` : item.activityType === "exam" ? item.chapter || "بدون مبحث" : `${chapterLabel(item.chapter, item.activityType) || "بدون مبحث"} · `}{" "}
                        {item.activityType !== "exam" && `${faNumber(item.durationMinutes)} دقیقه`}
                        {item.activityType === "practice_tests" &&
                          item.targetTestCount &&
                          ` · هدف ${faNumber(item.targetTestCount)} تست`}
                      </span>
                      {item.recommendedPublisher && <small>منبع پیشنهادی کنکور: {item.recommendedPublisher}</small>}
                      {item.details && <small>{item.details}</small>}
                    </article>
                  ))}
                  {(() => {
                    const routine = routines[dayIndex];
                    return <article className="plan-routine-readonly" key={`routine-${dayIndex}`} hidden={editor?.kind !== "routine"}>
                      <strong>روتین ۱</strong>
                      <span>{routine.subject || "درس انتخاب نشده"}</span>
                      {routine.details && <small>{routine.details}</small>}{routine.durationMinutes!=null&&<small>{faNumber(routine.durationMinutes)} دقیقه</small>}
                      <strong>روتین ۲</strong>
                      <span>{routine.secondSubject || "درس انتخاب نشده"}</span>
                      {routine.secondDetails && <small>{routine.secondDetails}</small>}{routine.secondDurationMinutes!=null&&<small>{faNumber(routine.secondDurationMinutes)} دقیقه</small>}
                    </article>;
                  })()}
                </div>
              ) : dayItems.length === 0 ? (
                <p className="plan-day-empty" hidden={editor?.kind === "routine"}>برای این روز فعالیتی ثبت نشده.</p>
              ) : (
                <div className="plan-item-list">
                  {dayItems.map((item, index) => item.completed || item.locked ? (
                    <article className="plan-item-readonly" key={item.key} data-plan-item-key={item.key} hidden={editor?.kind !== "item" || editor.key !== item.key} tabIndex={-1}>
                      <strong>{item.activityType === externalSimulationActivity ? externalSimulationTitle : item.subject}</strong>
                      <span>{item.activityType === makeupActivity ? "" : item.activityType === externalSimulationActivity ? `برگزارکننده: ${simulationProvider(item.subject) ?? "ثبت نشده"} · ` : item.activityType === "exam" ? item.chapter || "بدون مبحث" : `${chapterLabel(item.chapter, item.activityType) || "بدون مبحث"} · `}{item.activityType !== "exam" && `${faNumber(item.durationMinutes)} دقیقه`}
                        {item.activityType === "practice_tests" && item.targetTestCount && ` · هدف ${faNumber(item.targetTestCount)} تست`}
                      </span>
                      {item.recommendedPublisher && <small>منبع پیشنهادی کنکور: {item.recommendedPublisher}</small>}
                      {item.details && <small>{item.details}</small>}
                      <p className="plan-exam-box-status" role="status">{item.completed ? "این باکس انجام شده و قابل تغییر یا حذف نیست." : "این باکس آزمونِ روز گذشته است و قابل تغییر یا حذف نیست."}</p>
                    </article>
                  ) : (
                    <article className="plan-item-editor" key={item.key} data-plan-item-key={item.key} hidden={editor?.kind !== "item" || editor.key !== item.key} tabIndex={-1}>
                      <div className="plan-item-number">
                        {faNumber(index + 1)}
                      </div>
                      <div className={`plan-item-fields${item.activityType===externalSimulationActivity?" plan-item-fields--external":""}`}>
                        {item.linkedExamId && (
                          <p className="plan-exam-box-status">
                            این باکس به آزمون متصل است؛ با تأیید هشدار می‌توانی آن را حذف کنی، اما اتصال دانش‌آموز از این باکس به آزمون از بین می‌رود.
                          </p>
                        )}
                        {item.activityType === makeupActivity ? <>
                          <label className="plan-field-makeup">باکس
                            <select aria-label="نوع باکس" value="__makeup__" onChange={event=>{
                              if(event.target.value==="__external_simulation__") chooseExternalSimulation(item.key);
                              else leaveMakeup(item.key,event.target.value);
                            }} required>
                              <option value="">انتخاب درس</option>
                              <option value="__makeup__">{makeupTitle}</option>
                              <option value="__external_simulation__">{externalSimulationTitle}</option>
                              {curriculumBooks(student?.study_field??null,item.previousSourceGrade??itemGrade(item),item.previousPreparationTrack??(student?.grade===9?"final_exam":"konkur")).map(book=><option key={book.subject} value={book.subject}>{book.subject}</option>)}
                            </select>
                          </label>
                          {durationField(item)}
                        </> : item.activityType === externalSimulationActivity ? <>
                          <label className="plan-simulation-subject">درس
                            <select
                              aria-label="درس"
                              value="__external_simulation__"
                              onChange={event=>leaveExternalSimulation(item.key,event.target.value)}
                              required
                            >
                              <option value="">انتخاب درس</option>
                              <option value="__external_simulation__">{externalSimulationTitle}</option>
                              <option value="__makeup__">{makeupTitle}</option>
                              {curriculumBooks(
                                student?.study_field??null,
                                item.previousSourceGrade??itemGrade(item),
                                item.previousPreparationTrack??(student?.grade===9?"final_exam":"konkur"),
                              ).map(book=><option key={book.subject} value={book.subject}>{book.subject}</option>)}
                            </select>
                          </label>
                          <label className="plan-simulation-provider">برگزارکنندهٔ آزمون
                            <select
                              value={item.otherSimulationProvider || (simulationProvider(item.subject) && !(simulationProviders as readonly string[]).includes(simulationProvider(item.subject)!)) ? "other" : simulationProvider(item.subject) ?? ""}
                              onChange={event=>setItems(current=>current.map(currentItem=>currentItem.key===item.key?{
                                ...currentItem,otherSimulationProvider:event.target.value==="other",
                                subject:simulationSubject(event.target.value==="other"?"":event.target.value),
                              }:currentItem))}
                              required
                            >
                              <option value="">انتخاب برگزارکننده</option>
                              {simulationProviders.map(name=><option key={name} value={name}>{name}</option>)}
                              <option value="other">سایر</option>
                            </select>
                          </label>
                          {durationField(item)}
                          {item.otherSimulationProvider && <label className="plan-simulation-other">نام برگزارکنندهٔ دیگر
                            <input
                              value={simulationProviderDraft(item.subject)} maxLength={60} minLength={2} required
                              onChange={event=>updateItem(item.key,"subject",`${externalSimulationPrefix}${event.target.value}`)}
                              placeholder="نام برگزارکننده را بنویس"
                            />
                          </label>}
                        </> : <>
                        <label className="plan-field-grade" title="پایهٔ درس می‌تواند مستقل از پایهٔ دانش‌آموز باشد">پایهٔ درس<span className="planner-sr-only"> (مستقل از پایهٔ دانش‌آموز)</span><select value={itemGrade(item)??""} disabled={Boolean(item.linkedExamId)} onChange={e=>{if(confirmTopicScope(item))changeCurriculum(item.key,Number(e.target.value) as Grade,Number(e.target.value)===9?"final_exam":item.preparationTrack)}}>{planningGrades.map(g=><option value={g} key={g}>پایه {faNumber(g)}</option>)}</select></label>
                        <label className="plan-field-track">مسیر آمادگی<select value={item.preparationTrack} disabled={Boolean(item.linkedExamId)} onChange={e=>{if(confirmTopicScope(item))changeCurriculum(item.key,itemGrade(item),e.target.value as PreparationTrack)}}><option value="konkur">{itemGrade(item)===9?"هوش و استعداد تحلیلی":"کنکور"}</option><option value="final_exam" disabled={!curriculumBooks(student?.study_field??null,itemGrade(item),'final_exam').length}>دروس مدرسه</option></select></label>
                        <label className="plan-field-subject">
                          درس
                          {itemBooks(item).length ? (
                            <select
                              value={item.subject}
                              disabled={Boolean(item.linkedExamId)}
                              onChange={(event) => {
                                if (event.target.value!==item.subject && !confirmTopicScope(item)) return;
                                if(event.target.value === "__external_simulation__") {chooseExternalSimulation(item.key);return;}
                                if(event.target.value === "__makeup__") {chooseMakeup(item.key);return;}
                                updateItem(
                                  item.key,
                                  "subject",
                                  event.target.value,
                                );
                                updateItem(item.key, "chapter", "");
                              }}
                              required
                            >
                              <option value="">انتخاب درس</option>
                              <option value="__external_simulation__">{externalSimulationTitle}</option>
                              <option value="__makeup__">{makeupTitle}</option>
                              {item.subject&&!itemBooks(item).some(b=>b.subject===item.subject)&&<option value={item.subject}>{item.subject} (ثبت قبلی)</option>}
                              {itemBooks(item).map((book) => (
                                <option key={book.subject} value={book.subject}>
                                  {book.subject}{item.preparationTrack==="final_exam"?" — مدرسه":""}
                                </option>
                              ))}
                            </select>
                          ) : (
                            <input
                              value={item.subject}
                              disabled={Boolean(item.linkedExamId)}
                              onChange={(event) => {
                                if(event.target.value!==item.subject && !confirmTopicScope(item))return;
                                if(event.target.value===externalSimulationTitle)chooseExternalSimulation(item.key);
                                else if(event.target.value===makeupTitle)chooseMakeup(item.key);
                                else updateItem(item.key,"subject",event.target.value);
                              }}
                              placeholder="نام درس را وارد کن یا آزمون شبیه‌ساز را انتخاب کن"
                              list={`subjects-${item.key}`}
                              maxLength={100}
                              required
                            />
                          )}
                          {!itemBooks(item).length && <datalist id={`subjects-${item.key}`}><option value={externalSimulationTitle}/><option value={makeupTitle}/></datalist>}
                        </label>
                        {item.activityType === "review" && chapters(item).length ? (
                          <fieldset className="plan-field-chapter plan-review-chapters" disabled={!item.subject || Boolean(item.linkedExamId)}>
                            <legend>فصل‌ها، برای مرور می‌شه چندتا انتخاب کرد</legend>
                            {(()=>{
                              const chosen = splitReviewChapters(item.chapter);
                              const options = [...chapters(item), ...chosen.filter(chapter => !chapters(item).includes(chapter))];
                              return options.map(chapter => {
                                const checked = chosen.includes(chapter);
                                const tooLong = !checked && joinReviewChapters([...chosen, chapter], chapters(item)).length > CHAPTER_MAX_LENGTH;
                                return <label key={chapter} className="plan-review-chapter">
                                  <input type="checkbox" checked={checked} disabled={tooLong} onChange={event => {
                                    const next = event.target.checked ? [...chosen, chapter] : chosen.filter(value => value !== chapter);
                                    const value = joinReviewChapters(next, chapters(item));
                                    if (value !== item.chapter && !confirmTopicScope(item)) return;
                                    updateItem(item.key, "chapter", value);
                                  }}/>
                                  <span>{chapter}</span>
                                </label>;
                              });
                            })()}
                          </fieldset>
                        ) : (
                        <label className="plan-field-chapter">
                          فصل یا مبحث
                          {chapters(item).length ? (
                            <select
                              value={item.chapter}
                              onChange={(event) => {
                                if(event.target.value!==item.chapter && !confirmTopicScope(item))return;
                                updateItem(item.key,"chapter",event.target.value);
                              }}
                              disabled={!item.subject || Boolean(item.linkedExamId)}
                            >
                              <option value="">
                                {item.subject
                                  ? "انتخاب فصل یا مبحث"
                                  : "ابتدا درس را انتخاب کن"}
                              </option>
                              {item.chapter&&!chapters(item).includes(item.chapter)&&<option value={item.chapter}>{item.chapter} (ثبت قبلی)</option>}
                              {chapters(item).map((chapter) => (
                                <option key={chapter} value={chapter}>
                                  {chapter}
                                </option>
                              ))}
                            </select>
                          ) : (
                            <PlannerBankChapterInput
                              enabled={privateDrafts}
                              field={itemGrade(item)===9?'all':student.study_field??'all'}
                              grade={itemGrade(item)} track={item.preparationTrack} subject={item.subject}
                              value={item.chapter} disabled={Boolean(item.linkedExamId)}
                              onChange={(value) => {
                                if(value!==item.chapter && !confirmTopicScope(item))return;
                                updateItem(item.key,"chapter",value);
                              }}
                            />
                          )}
                        </label>
                        )}
                        <label className="plan-field-activity">
                          نوع فعالیت
                          <select
                            value={item.activityType}
                            disabled={Boolean(item.linkedExamId)}
                            onChange={(event) => {
                              const activityType = event.target
                                .value as PlanItem["activityType"];
                              updateItem(
                                item.key,
                                "activityType",
                                activityType,
                              );
                              if (activityType !== "review" && isMultiChapterReview(item.chapter, item.activityType)) {
                                updateItem(item.key, "chapter", splitReviewChapters(item.chapter)[0] ?? "");
                              }
                              updateItem(
                                item.key,
                                "targetTestCount",
                                activityType === "practice_tests" ? 20 : null,
                              );
                            }}
                          >
                            {activityTypes.map((activity) => (
                              <option
                                key={activity.value}
                                value={activity.value}
                              >
                                {activity.label}
                              </option>
                            ))}
                          </select>
                        </label>
                        {/* Exam boxes: the exam carries its own time (Yas, 2026-12-24). */}
                        {item.activityType !== "exam" && durationField(item)}
                        {itemGrade(item)!==9 && canRecommendPublisher(item.preparationTrack, item.activityType) && (
                          <>
                            <label className="plan-field-publisher">منبع پیشنهادی (اختیاری)
                              <select
                                aria-label="ناشر پیشنهادی کنکور"
                                value={item.otherPublisher ? "other" : item.recommendedPublisher ?? ""}
                                onChange={(event) => {
                                  const other = event.target.value === "other";
                                  setItems(current => current.map(currentItem => currentItem.key === item.key
                                    ? { ...currentItem, otherPublisher: other, recommendedPublisher: other ? null : event.target.value || null }
                                    : currentItem));
                                }}
                              >
                                <option value="">بدون منبع</option>
                                {recommendedPublishers.map(publisher => <option key={publisher} value={publisher}>{publisher}</option>)}
                                <option value="other">ناشر دیگر</option>
                              </select>
                              {item.recommendedPublisher && !item.otherPublisher && <small className="plan-selected-publisher">{item.recommendedPublisher}</small>}
                            </label>
                            {item.otherPublisher && <label>نام ناشر دیگر
                              <input
                                aria-label="نام ناشر دیگر"
                                value={item.recommendedPublisher ?? ""}
                                maxLength={80}
                                onChange={event => updateItem(item.key, "recommendedPublisher", event.target.value)}
                                placeholder="نام ناشر را بنویس"
                              />
                            </label>}
                          </>
                        )}
                        {item.activityType === "exam" && (privateDrafts && !item.linkedExamId
                          ? <ExamExtensionBoxFields studentId={student.student_id} boxDate={dayIso(weekStart, item.dayOfWeek)} extra={item.extra} onChange={extra => updateItem(item.key, "extra", extra)} />
                          : <p className="plan-exam-box-status" role="status">
                            {item.linkedExamId
                              ? "این باکس آزمون برای طراح آزمون ارسال شده و آزمون به آن متصل است؛ دانش‌آموز از داخل برنامه وارد آزمون می‌شود."
                              : "این باکس با روز و درس برای طراح آزمون ارسال می‌شود تا آزمون مناسب آن ساخته شود."}
                          </p>
                        )}
                        {item.activityType === "practice_tests" && (
                          <label className="plan-field-test-count">
                            تعداد تست هدف
                            <input
                              type="number"
                              inputMode="numeric"
                              min={1}
                              max={5000}
                              value={item.targetTestCount ?? ""}
                              onChange={(event) =>
                                updateItem(
                                  item.key,
                                  "targetTestCount",
                                  event.target.value === ""
                                    ? null
                                    : Number(event.target.value),
                                )
                              }
                              required
                            />
                          </label>
                        )}
                        </>}
                        {privateDrafts && item.subject && ![externalSimulationActivity,makeupActivity].includes(item.activityType) && <PlannerReviewSettings subject={item.subject} grade={itemGrade(item)} field={student.study_field??null} extra={item.extra} onChange={extra=>updateItem(item.key,'extra',extra)}/>}
                        {privateDrafts && item.activityType!==makeupActivity && item.activityType!==externalSimulationActivity && !isMultiChapterReview(item.chapter,item.activityType) && <div className="plan-field-topics"><PlannerTopicEditor key={`${item.key}:${item.subject}:${item.chapter}`} topics={item.topics??[]} onChange={topics=>updateItem(item.key,'topics',topics)} selection={{studentId:student.student_id,field:itemGrade(item)===9?'all':student.study_field??'all',grade:itemGrade(item),track:item.preparationTrack,subject:item.subject,chapter:item.chapter,weekStart,date:dayIso(weekStart,item.dayOfWeek),order:index*2+1,uses:items.map((other)=>({studentId:student.student_id,subject:other.subject,grade:itemGrade(other),chapter:other.chapter,date:dayIso(weekStart,other.dayOfWeek),order:items.filter(x=>x.dayOfWeek===other.dayOfWeek).findIndex(x=>x.key===other.key)*2,topicIds:(other.topics??[]).flatMap(topic=>topic.bankId?[topic.bankId]:[])}))}}/></div>}
                        {item.activityType !== makeupActivity && !(item.activityType === "exam" && readExamExtension(item.extra)) && <label className="plan-details">
                          {item.activityType==="exam"?"راهنمای طراح آزمون (فقط برای طراح)":"توضیح تکمیلی"}
                          <input
                            value={item.details}
                            onChange={(event) =>
                              updateItem(
                                item.key,
                                "details",
                                event.target.value,
                              )
                            }
                            placeholder={item.activityType==="exam"?"راهنمای ساخت آزمون برای طراح را بنویس":item.activityType===externalSimulationActivity?"مثلاً ساعت شروع یا توضیح آزمون":"مثلاً ۳۰ تست زمان‌دار و تحلیل پاسخ‌ها"}
                            maxLength={500}
                          />
                        </label>}
                        <details className="plan-field-more"><summary>گزینه‌های بیشتر</summary>
                        {privateDrafts && item.activityType!==makeupActivity && item.activityType!==externalSimulationActivity && <PlannerReadyBlocks kind="pattern" item={item} onApply={next=>{
                          if(item.topics?.length && !window.confirm('زیرمبحث‌های فعلی با اطلاعات الگو جایگزین می‌شوند. ادامه می‌دهی؟'))return false;
                          setSaveNotice(null);
                          setItems(current=>current.map(existing=>existing.key===item.key && !existing.completed && !existing.linkedExamId && !existing.locked
                            ? {...next,extra:normalizeReviewKind(next.extra,next.subject,itemGrade(next),student.study_field??null),key:existing.key,id:existing.id,sourceItemId:existing.sourceItemId,sourceDayOfWeek:existing.sourceDayOfWeek,dayOfWeek:existing.dayOfWeek}
                            : existing));
                        }}/>}
                        </details>
                      </div>
                      <button
                        type="button"
                        className="plan-remove"
                        aria-label="حذف فعالیت"
                        onClick={() => {
                          if (item.linkedExamId && !window.confirm("این باکس به آزمون متصل است. با حذف آن، دسترسی دانش‌آموز به آزمون از طریق این باکس قطع می‌شود. آزمون و پاسخ‌های ثبت‌شده حذف نمی‌شوند. آیا از حذف باکس مطمئنی؟")) return;
                          setSaveNotice(null);
                          setItems(current => current.filter(currentItem => currentItem.key !== item.key));
                          setEditor(null);
                        }}
                      >
                        حذف
                      </button>
                    </article>
                  ))}
                </div>
              )}
              {!dayIsLocked && (() => {
                const routine = routines[dayIndex];
                return <section className="plan-routine" hidden={editor?.kind !== "routine"} aria-label={`روتین ${realWeekday}`}>
                  {[{number: 1, subject: routine.subject, details: routine.details, duration:routine.durationMinutes, durationKey:"durationMinutes", subjectKey: "subject", detailsKey: "details"},
                    {number: 2, subject: routine.secondSubject ?? "", details: routine.secondDetails ?? "", duration:routine.secondDurationMinutes, durationKey:"secondDurationMinutes", subjectKey: "secondSubject", detailsKey: "secondDetails"}].map(entry => (
                    <div className="plan-routine-entry" key={entry.number}>
                      <h3>روتین {faNumber(entry.number)}</h3>
                      <div className="plan-routine-fields">
                        <label>درس روتین {faNumber(entry.number)}
                          <select value={entry.subject} onChange={event=>updateRoutine(dayIndex,entry.subjectKey as "subject" | "secondSubject",event.target.value)}>
                            <option value="">انتخاب درس</option>
                            {entry.subject&&!routineSubjects.includes(entry.subject)&&<option value={entry.subject}>{entry.subject} (ثبت قبلی)</option>}
                            {routineSubjects.map(subject=><option key={subject} value={subject}>{subject}</option>)}
                          </select>
                        </label>
                        <label>توضیح روتین {faNumber(entry.number)}
                          <textarea value={entry.details} maxLength={500} rows={2} onChange={event=>updateRoutine(dayIndex,entry.detailsKey as "details" | "secondDetails",event.target.value)} placeholder="مثلاً مرور فرمول‌های پرتکرار" />
                        </label>
                        <label>مدت روتین {faNumber(entry.number)} (دقیقه، اختیاری)
                          <input type="number" min={1} max={1440} step={1} value={entry.duration ?? ""} onChange={event=>updateRoutine(dayIndex,entry.durationKey as "durationMinutes" | "secondDurationMinutes",event.target.value===""?null:Number(event.target.value))} />
                        </label>
                      </div>
                    </div>
                  ))}
                </section>;
              })()}
            </section>
          );
        })}
      </div>
      </aside>
      </div>
      <div className="planner-tools">
      {privateDrafts && <details className="portal-card plan-basics planner-fold"><summary>جزئیات هفته و هدف روزانه</summary>
        <div className="plan-basics-grid">
          <label>هدف هفته<input value={typeof weekExtra.goal==='string'?weekExtra.goal:''} maxLength={300} onChange={e=>setWeekExtra(current=>({...current,goal:e.target.value}))}/></label>
          <label>ساعت بیداری<input type="time" value={typeof weekExtra.wakeTime==='string'?weekExtra.wakeTime:''} onChange={e=>setWeekExtra(current=>({...current,wakeTime:e.target.value}))}/></label>
          <label>ساعت خواب<input type="time" value={typeof weekExtra.sleepTime==='string'?weekExtra.sleepTime:''} onChange={e=>setWeekExtra(current=>({...current,sleepTime:e.target.value}))}/></label>
          <label>محدودیت استفاده از موبایل<input value={typeof weekExtra.mobileLimit==='string'?weekExtra.mobileLimit:''} maxLength={100} onChange={e=>setWeekExtra(current=>({...current,mobileLimit:e.target.value}))} placeholder="مثلاً روزی یک ساعت"/></label>
        </div>
        <CounselorWakeStrip studentId={student.student_id}/>
      </details>}
      <details className="portal-card planner-fold"><summary>قالب‌های هفته</summary><PlannerWeekTemplates key={`templates:${student.student_id}:${weekStart}:${planId}`} weekStart={weekStart} items={items} routines={routines} lockedDays={weekDays.map((_, day)=>isLockedDay(day))} onApply={(nextItems,nextRoutines)=>{setSaveNotice(null);const existingKeys=new Set(items.map(item=>item.key));setItems(nextItems.map(item=>existingKeys.has(item.key)?item:{...item,extra:normalizeReviewKind(item.extra,item.subject,itemGrade(item),student.study_field??null)}));setRoutines(nextRoutines);setEditor(null)}} /></details>
      <details className="portal-card planner-fold"><summary>تحلیل و مرورها</summary>{analysisReady ? <PlannerAnalysis weekStart={weekStart} grid={weekGrid} /> : <div className="portal-alert error" role="status">برای نمایش تحلیل، مقادیر فعالیت‌ها را معتبر کن.</div>}
      <PlannerPublishedReviews key={`${student.student_id}:${weekStart}`} studentId={student.student_id} weekStart={weekStart} canToggle={false} includeSpaced={false} /></details>
      </div>

      <section className="portal-card plan-publish">
        <input type="hidden" name="plan_id" value={planId} />
        <details className="planner-note"><summary>یادداشت کلی برای دانش‌آموز</summary><label>
          یادداشت کلی برای دانش‌آموز
          <textarea
            name="notes"
            rows={4}
            maxLength={2000}
            value={notes}
            onChange={(event) => setNotes(event.target.value)}
            placeholder="هدف هفته، نکات اجرایی یا روتین ثابت را بنویس..."
          />
        </label></details>
        <input
          type="hidden"
          name="items"
          value={JSON.stringify(
            editableItems.map((item) => ({
              id: planStatus === "published" && dayIso(weekStart, item.dayOfWeek) <= tehranToday() && item.sourceDayOfWeek === item.dayOfWeek ? item.id ?? null : null,
              dayOfWeek: item.dayOfWeek,
              durationMinutes: item.durationMinutes,
              subject: item.subject,
              chapter: item.chapter,
              activityType: item.activityType,
              targetTestCount: item.targetTestCount,
              details: item.details,
              sourceGrade:item.activityType===externalSimulationActivity||item.activityType===makeupActivity?null:item.completed ? item.sourceGrade : itemGrade(item),
              preparationTrack:item.preparationTrack,
              recommendedPublisher:itemGrade(item)!==9&&canRecommendPublisher(item.preparationTrack,item.activityType)?item.recommendedPublisher?.trim()||null:null,
              examYear:null,
            })),
          )}
        />
        <input type="hidden" name="routines" value={JSON.stringify(routines)} />
        <PlanRulesPanel report={rulesReport} onFix={fixRule} disabled={privateDrafts && workingCopy.phase !== 'ready'} />
        <div className="plan-publish-actions">
          <PlanSaveFeedback notice={saveNotice} saving={savingCurrent} matchesSubmission={Boolean(saveContext && saveContext.studentId === student?.student_id && saveContext.weekStart === weekStart && saveContext.planId === planId)} />
          <div className="plan-publish-buttons">
            {!privateDrafts && planStatus !== "published" && (
              <button
                className="button button-secondary"
                name="status"
                value="draft"
                disabled={savingCurrent || periodEnded || hasOverlap || !editableItems.length}
              >
                ذخیره پیش‌نویس
              </button>
            )}
            <button
              ref={publishButton}
              className="button"
              name="status"
              value="published"
              disabled={savingCurrent || periodEnded || hasOverlap || rulesBlocked || (!editableItems.length && !planId)}
            >
              {planStatus === "published"
                ? "انتشار دوباره تغییرات"
                : "انتشار برای دانش‌آموز"}
            </button>
          </div>
        </div>
      </section>
      </fieldset>
    </form>
    {studentRecentPlans.length > 0 && (
      <section className="portal-card recent-plans">
        <div className="portal-card-title">
          <div><span>سوابق</span><h2>برنامه‌های اخیر</h2></div>
        </div>
        <div>
          {studentRecentPlans.map(plan => (
            <article key={plan.id}>
              <div>
                <strong>{student.full_name || "دانش‌آموز نووا"}</strong>
                <span>{numberedPlanTitle(plan.title, numbers.get(plan.id) ?? 1)} · {formatPersianWeekRange(plan.week_start)}</span>
              </div>
              <div className="recent-plan-actions">
                {plan.counselor_id !== counselorId && <small>برنامهٔ مشاور پیشین · فقط مشاهده</small>}
                <span className={`plan-status ${plan.status}`}>
                  {plan.status === "published" ? "منتشرشده" : "پیش‌نویس"}
                </span>
                <Link className="print-plan-link" href={`/dashboard/counselor/plans/${plan.id}/print`}>چاپ A4</Link>
              </div>
            </article>
          ))}
        </div>
      </section>
    )}
    </>
  );
}
