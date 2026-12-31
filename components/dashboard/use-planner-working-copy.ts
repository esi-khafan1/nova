"use client";
import { useCallback, useEffect, useRef, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { createPlannerDraftSession, type PlannerDraftContext, type PlannerDraftEvent } from '@/lib/planner-draft-session';
import { createPlannerDraftTransport } from '@/lib/planner-draft-transport';
import { createPlannerPublicationPreflight, type PlannerEditorSnapshot } from '@/lib/planner-publication-preflight';
import { loadFreshPlannerState } from '@/lib/planner-fresh-state';
import { restorePlannerDraft } from '@/lib/planner-draft-restore';
import { plannerGridFromPlan, plannerSnapshotFromEditor } from '@/lib/planner-plan-adapter';
import { builderItems, builderSnapshot } from '@/lib/planner-builder-adapter';
import { tehranToday } from '@/lib/student-planning';
import type { PlanItem, PlanRoutine } from './weekly-plan-builder';

type Value={title:string;notes:string;items:PlanItem[];routines:PlanRoutine[];weekExtra:Record<string,unknown>};
type Session=ReturnType<typeof createPlannerDraftSession<PlannerEditorSnapshot,string>>;
type Props={enabled:boolean;context:PlannerDraftContext;counselorId:string;planStatus:'published'|'draft'|null;value:Value;onRestore:(value:Value,status:'published'|'draft'|null)=>void;onPublished:(id:string)=>void};
const same=(a:PlannerDraftContext,b:PlannerDraftContext)=>a.studentId===b.studentId&&a.weekStart===b.weekStart&&a.planId===b.planId;
// Compare the same top-level shape for restored and rendered values. Object key
// insertion order must not turn merely opening a draft into an autosave.
const valueSignature=(value:Value)=>JSON.stringify({title:value.title,notes:value.notes,routines:value.routines,weekExtra:value.weekExtra,items:value.items});
// Local copy of unsaved edits (2026-12-31). During a redeploy a save can fail and
// the page can reload; without this the counselor lost the changes since the last
// save. The copy is applied only when the server draft is still the revision it
// was made on, so a newer draft from another tab or device is never overwritten.
type LocalBackup={v:1;value:Value;baseRevision:string|null;at:number};
const BACKUP_MAX_AGE=7*24*60*60*1000;
const backupKey=(counselorId:string,c:PlannerDraftContext)=>`nova-planner-backup:v1:${counselorId}:${c.studentId}:${c.weekStart}:${c.planId??'new'}`;
function readBackup(key:string):LocalBackup|null{
 try{const raw=JSON.parse(localStorage.getItem(key)??'null');
  if(!raw||raw.v!==1||typeof raw.at!=='number'||!raw.value||typeof raw.value!=='object'||!Array.isArray(raw.value.items)||!(raw.baseRevision===null||typeof raw.baseRevision==='string'))return null;
  return raw as LocalBackup;}catch{return null;}
}
function writeBackup(key:string,backup:LocalBackup){try{localStorage.setItem(key,JSON.stringify(backup));}catch{/* storage full or blocked */}}
function clearBackup(key:string){try{localStorage.removeItem(key);}catch{/* blocked */}}
// Connection failures (redeploy, Iran↔EU link) are retried on their own; conflicts are not.
const isConnectionError=(error:unknown)=>Boolean(error&&typeof error==='object'&&'code' in error&&(error as {code?:unknown}).code==='PLANNER_CONNECTION');
const RETRY_DELAYS=[3000,8000,15000,30000,60000,60000];
// These operations are reads only. A stalled request must not leave the entire
// editor permanently in its opening phase. Late responses cannot open a draft.
async function withOpenTimeout<T>(operation:Promise<T>):Promise<T> {
 let timer:ReturnType<typeof setTimeout>|undefined;
 try{return await Promise.race([operation,new Promise<never>((_,reject)=>{timer=setTimeout(()=>reject(new Error('Planner read timed out')),15000);})]);}
 finally{if(timer)clearTimeout(timer);}
}
function normalizeRoutines(routines:PlanRoutine[]|undefined):PlanRoutine[] {
 return Array.from({length:7},(_,dayOfWeek)=>{const r=routines?.find(x=>x.dayOfWeek===dayOfWeek);return {dayOfWeek,subject:r?.subject??'',details:r?.details??'',secondSubject:r?.secondSubject??'',secondDetails:r?.secondDetails??'',durationMinutes:r?.durationMinutes??null,secondDurationMinutes:r?.secondDurationMinutes??null};});
}
/** The legacy form is disabled while a working copy is opening. Context changes
 * must use beforeSwitch so an unsaved revision cannot be abandoned silently. */
export function usePlannerWorkingCopy(props:Props) {
 const latest=useRef(props);latest.current=props;
 const session=useRef<Session|null>(null),active=useRef<PlannerDraftContext|null>(null),baseline=useRef('');
 const [phase,setPhase]=useState<'opening'|'ready'|'error'|'switching'|'publishing'>(props.enabled?'opening':'ready');
 const phaseRef=useRef(phase);phaseRef.current=phase;
 const [status,setStatus]=useState(''),[warning,setWarning]=useState('');
 const [openAttempt,setOpenAttempt]=useState(0);
 const serverRevision=useRef<string|null>(null),backupRef=useRef<string|null>(null),retryTimer=useRef<ReturnType<typeof setTimeout>|null>(null),retryCount=useRef(0);
 const contextKey=JSON.stringify(props.context);
 useEffect(()=>{
  if(!props.enabled)return;
  const context=JSON.parse(contextKey) as PlannerDraftContext,counselorId=props.counselorId;
  if(!context.studentId||!counselorId)return;
  let cancelled=false;
  setPhase('opening');setStatus('در حال دریافت پیش‌نویس خصوصی...');setWarning('');active.current=null;
  let draft:Session|null=null;
  let stage: 'config'|'fresh'|'draft'|'restore' = 'config';
  void (async()=>{
   try{
    const client=createClient({planner:true});
    const transport=createPlannerDraftTransport<PlannerEditorSnapshot>(client,value=>value as PlannerEditorSnapshot);
    stage='fresh';
    const fresh=await withOpenTimeout(loadFreshPlannerState(client,context,counselorId));
    if(cancelled)return;
    const current=latest.current.value;
    const grid=fresh.plan?plannerGridFromPlan(fresh.plan,fresh.completed,fresh.extras,fresh.today):null;
    // A new plan has no published grid; retain the initial form's own blocks.
    const initialSnapshot=grid?plannerSnapshotFromEditor({title:fresh.plan!.title,notes:fresh.plan!.notes??'',weekStart:context.weekStart,today:fresh.today,planStatus:fresh.plan!.status,grid,routines:normalizeRoutines(fresh.plan!.routines),weekExtra:fresh.extras.week}):latestSnapshot(current,context,null);
    let opened:Extract<PlannerDraftEvent<PlannerEditorSnapshot>,{type:'opened'}>|null=null;
    // open emits synchronously after load; use a dedicated transport wrapper to
    // capture the response without ever writing over a stored draft on failure.
    stage='draft';
    const loaded=await withOpenTimeout(transport.load(context));
    if(cancelled)return;
    stage='restore';
    const restored=loaded?restorePlannerDraft({snapshot:loaded.snapshot,context,today:fresh.today,freshPlan:fresh.plan,freshPlanUpdatedAt:fresh.planUpdatedAt,basePlanUpdatedAt:loaded.basePlanUpdatedAt,completed:fresh.completed,publishedExtras:fresh.extras}):null;
    // Reuse the already-loaded value; a second network load could observe a
    // different revision. CAS still rejects concurrent changes after this read.
    let firstLoad=true;
    serverRevision.current=loaded?.revision??null;
    const oneShotTransport={...transport,load:async(c:PlannerDraftContext)=>{if(firstLoad){firstLoad=false;return loaded;}return transport.load(c);},
     save:async(...args:Parameters<typeof transport.save>)=>{const result=await transport.save(...args);serverRevision.current=result.revision;return result;}};
    const real=createPlannerDraftSession<PlannerEditorSnapshot,string>({transport:oneShotTransport,preparePublication:createPlannerPublicationPreflight(c=>loadFreshPlannerState(client,c,counselorId)),onEvent:event=>{
     if(cancelled)return;
     if(event.type==='opened')opened=event;
     if(event.type==='save-state') {
      if(event.state==='saved'){retryCount.current=0;if(backupRef.current){if(!real.hasPendingWork()&&valueSignature(latest.current.value)===baseline.current)clearBackup(backupRef.current);else if(readBackup(backupRef.current))writeBackup(backupRef.current,{v:1,value:latest.current.value,baseRevision:serverRevision.current,at:Date.now()});}}
      // Keep the copy's base revision current so a later open still accepts it.
      if(event.state==='error'&&backupRef.current&&readBackup(backupRef.current))writeBackup(backupRef.current,{v:1,value:latest.current.value,baseRevision:serverRevision.current,at:Date.now()});
      if(event.state==='error'&&isConnectionError(event.error)&&retryCount.current<RETRY_DELAYS.length){
       const delay=RETRY_DELAYS[retryCount.current++];
       if(retryTimer.current)clearTimeout(retryTimer.current);
       retryTimer.current=setTimeout(()=>{retryTimer.current=null;if(!cancelled&&session.current===real&&phaseRef.current==='ready')void real.retry().catch(()=>{});},delay);
      }
      setStatus(event.state==='saved'?'پیش‌نویس خصوصی ذخیره شد.':event.state==='saving'?'در حال ذخیرهٔ پیش‌نویس...':event.state==='dirty'?'تغییرات در انتظار ذخیره است.':event.state==='error'?'ذخیرهٔ پیش‌نویس انجام نشد.':'');
      if(event.state==='error')setWarning('تغییرات هنوز در این صفحه هستند، اما ذخیره نشده‌اند. دوباره تلاش کن یا پس از بررسی، پیش‌نویس را حذف کن.');
     }
     if(event.type==='error')setWarning(event.error && typeof event.error==='object' && 'code' in event.error && event.error.code==='PZ003' ? 'روتین انجام‌شده محافظت می‌شود و تغییر آن یا پنهان‌کردنش با برنامهٔ جدید ممکن نیست؛ پیش‌نویس حفظ شد.' : event.error instanceof Error?event.error.message:'عملیات انجام نشد؛ پیش‌نویس حفظ شده است.');
    }});
    draft=real;session.current=real;
    if(!(await real.open(context,initialSnapshot,fresh.planUpdatedAt))||cancelled||!opened)throw new Error('دریافت پیش‌نویس انجام نشد.');
    let value:Value=restored?{title:restored.title,notes:restored.notes,items:builderItems(restored.grid),routines:restored.routines,weekExtra:restored.weekExtra}:{title:initialSnapshot.title,notes:initialSnapshot.notes,items:builderItems(initialSnapshot.editor.grid),routines:initialSnapshot.routines,weekExtra:initialSnapshot.editor.weekExtra};
    if(restored?.conflicts.length)setWarning('برنامه یا وضعیت فعالیت‌ها تغییر کرده است. پیش‌نویس حفظ شد؛ پیش از انتشار تعارض‌ها را بررسی کن.');
    const key=backupKey(counselorId,context);backupRef.current=key;
    const local=readBackup(key);
    baseline.current=valueSignature(value);
    if(local&&(Date.now()-local.at>BACKUP_MAX_AGE||local.baseRevision!==(loaded?.revision??null)))clearBackup(key);
    else if(local&&valueSignature(local.value)!==baseline.current){
     // Baseline stays the server value, so the autosave effect saves the restored edits.
     value={title:local.value.title,notes:local.value.notes,items:local.value.items,routines:normalizeRoutines(local.value.routines),weekExtra:local.value.weekExtra??{}};
     setWarning('تغییرات ذخیره‌نشدهٔ قبلی از همین مرورگر بازیابی شد و در حال ذخیره است.');
    }else if(local)clearBackup(key);
    active.current=context;latest.current.onRestore(value,fresh.plan?.status??null);setPhase('ready');setStatus(loaded?'پیش‌نویس خصوصی بازیابی شد.':'آمادهٔ ذخیرهٔ خصوصی تغییرات');
   }catch{if(!cancelled){
    const reason={config:'تنظیمات اتصال مرورگر در دسترس نیست.',fresh:'دریافت یا بررسی اطلاعات به‌روز برنامه و حساب انجام نشد.',draft:'دریافت پیش‌نویس خصوصی انجام نشد.',restore:'بازکردن اطلاعات برنامه یا پیش‌نویس انجام نشد.'}[stage];
    setPhase('error');setStatus('');setWarning(`دریافت اطلاعات یا پیش‌نویس انجام نشد. ${reason} برای حفاظت از اطلاعات ویرایش موقتاً غیرفعال است؛ می‌توانی دوباره تلاش کنی یا دانش‌آموز و هفتهٔ دیگری انتخاب کنی. هیچ تغییری منتشر نشده است.`);
   }}
  })();
  return()=>{cancelled=true;if(retryTimer.current){clearTimeout(retryTimer.current);retryTimer.current=null;}retryCount.current=0;draft?.dispose();if(session.current===draft)session.current=null;active.current=null;};
 },[props.enabled,contextKey,props.counselorId,openAttempt]);
 useEffect(()=>{
  if(!props.enabled||phase!=='ready'||!active.current||!same(active.current,props.context)||!session.current)return;
  const signature=valueSignature(props.value);if(signature===baseline.current)return;
  if(backupRef.current)writeBackup(backupRef.current,{v:1,value:props.value,baseRevision:serverRevision.current,at:Date.now()});
  try{const snapshot=latestSnapshot(props.value,props.context,props.planStatus);session.current.update(snapshot);baseline.current=signature;}
  catch{setWarning('ذخیرهٔ خودکار ممکن نشد؛ مقادیر برنامه را بررسی کن.');}
 },[props.enabled,props.value,props.context,props.planStatus,phase]);
 useEffect(()=>{
  if(!props.enabled)return;
  const handler=(event:BeforeUnloadEvent)=>{if(session.current?.hasPendingWork()||valueSignature(latest.current.value)!==baseline.current){event.preventDefault();event.returnValue='';}};
  const navigate=(event:MouseEvent)=>{
   if(event.defaultPrevented||event.button!==0||event.metaKey||event.ctrlKey||event.shiftKey||event.altKey||!session.current||(!session.current.hasPendingWork()&&valueSignature(latest.current.value)===baseline.current))return;
   const link=event.target instanceof Element?event.target.closest('a[href]') as HTMLAnchorElement|null:null;
   if(!link||link.target&&link.target!=='_self'||link.hasAttribute('download'))return;
   const target=new URL(link.href,location.href);
   if(target.origin!==location.origin)return; // The browser's beforeunload guard handles external navigation.
   event.preventDefault();event.stopPropagation();
   if(phaseRef.current!=='ready'){setWarning('ابتدا منتظر پایان عملیات بمان.');return;}
   const selected=session.current;phaseRef.current='switching';setPhase('switching');
   void Promise.resolve().then(()=>{
    if(valueSignature(latest.current.value)!==baseline.current){selected.update(latestSnapshot(latest.current.value,latest.current.context,latest.current.planStatus));baseline.current=valueSignature(latest.current.value);}
    return selected.flush();
   }).then(ok=>{if(ok)window.location.assign(target.href);else{setPhase('ready');setWarning('تغییرات ذخیره نشده‌اند؛ ابتدا مشکل ذخیره را برطرف کن.');}}).catch(()=>{setPhase('ready');setWarning('تغییرات ذخیره نشده‌اند؛ مقادیر برنامه را بررسی کن.');});
  };
  window.addEventListener('beforeunload',handler);document.addEventListener('click',navigate,true);
  return()=>{window.removeEventListener('beforeunload',handler);document.removeEventListener('click',navigate,true);};
 },[props.enabled]);
 const beforeSwitch=useCallback(async()=>{
  if(!latest.current.enabled)return true;
  // An open failure cannot contain new edits: all previous contexts were
  // flushed before switching. Allow choosing another context without writing
  // or deleting the failed context's private draft.
  if(phaseRef.current==='error')return true;
  if(phase!=='ready'||phaseRef.current!=='ready'||!session.current)return false;
  phaseRef.current='switching';setPhase('switching');
  try{
   if(valueSignature(latest.current.value)!==baseline.current){session.current.update(latestSnapshot(latest.current.value,latest.current.context,latest.current.planStatus));baseline.current=valueSignature(latest.current.value);}
   const ok=await session.current.flush();setPhase('ready');
   if(!ok)setWarning('تغییرات ذخیره نشده‌اند؛ ابتدا مشکل ذخیره را برطرف کن.');return ok;
  }catch{setPhase('ready');setWarning('تغییرات ذخیره نشده‌اند؛ دوباره تلاش کن.');return false;}
 },[phase]);
 const retryOpen=useCallback(()=>{
  if(phaseRef.current!=='error')return;
  phaseRef.current='opening';setPhase('opening');setOpenAttempt(attempt=>attempt+1);
 },[]);
 const retry=useCallback(async()=>{if(session.current){setWarning('');await session.current.retry();}},[]);
 const discard=useCallback(async()=>{
  if(!session.current||phaseRef.current!=='ready')return;
  phaseRef.current='switching';setPhase('switching');setWarning('');
  try{if(await session.current.discard()){if(backupRef.current)clearBackup(backupRef.current);baseline.current=valueSignature(latest.current.value);window.location.reload();return;}}
  catch{/* Keep the editor and draft intact. */}
  setPhase('ready');setWarning('حذف پیش‌نویس انجام نشد؛ تغییرات حفظ شده‌اند.');
 },[]);
 const publish=useCallback(async()=>{
  if(!session.current||phase!=='ready'||phaseRef.current!=='ready')return;
  try{session.current.update(latestSnapshot(latest.current.value,latest.current.context,latest.current.planStatus));baseline.current=valueSignature(latest.current.value);}
  catch{setWarning('مقادیر برنامه برای ذخیره معتبر نیست.');return;}
  phaseRef.current='publishing';setPhase('publishing');setWarning('');const id=await session.current.publish();
  if(id){if(backupRef.current)clearBackup(backupRef.current);setStatus('برنامه منتشر شد.');latest.current.onPublished(id);}else setPhase('ready');
 },[phase]);
 return {phase,status,warning,beforeSwitch,retryOpen,retry,publish,discard};
}
function latestSnapshot(value:Value,context:PlannerDraftContext,status:'published'|'draft'|null):PlannerEditorSnapshot {
 return builderSnapshot({...value,weekStart:context.weekStart,today:tehranToday(),planStatus:status});
}
