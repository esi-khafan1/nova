// Synthetic data only: the real planner with mocked server actions, no production writes.
const assert=require('node:assert/strict'),esbuild=require('esbuild'),Module=require('node:module'),path=require('node:path'),{JSDOM}=require('jsdom'),React=require('react'),{act}=React;
const dom=new JSDOM('<div id="root"></div>',{url:'https://nova.test/',pretendToBeVisual:true});
global.window=dom.window;global.document=dom.window.document;global.navigator=dom.window.navigator;global.location=dom.window.location;global.localStorage=dom.window.localStorage;global.IS_REACT_ACT_ENVIRONMENT=true;
const {createRoot}=require('react-dom/client');
(async()=>{
 const built=await esbuild.build({entryPoints:['components/dashboard/study-day-planner.tsx'],bundle:true,platform:'node',format:'cjs',jsx:'automatic',write:false,external:['react','react/jsx-runtime','react-dom'],plugins:[{name:'mocks',setup(b){
  b.onResolve({filter:/\.css$/},()=>({path:'css',namespace:'css'}));b.onLoad({filter:/.*/,namespace:'css'},()=>({loader:'js',contents:''}));
  b.onResolve({filter:/^@\/app\/dashboard\/(actions|student\/study-timer-actions)$/},a=>({path:a.path,namespace:'mock'}));
  b.onLoad({filter:/.*/,namespace:'mock'},a=>({loader:'js',contents:a.path.endsWith('/actions')?'export const togglePlanItemCompletion=async(...args)=>{globalThis.calls.push(["complete",...args]);return {ok:true}};':`
   const now=()=>new Date().toISOString();
   export const loadWakeTime=async()=>({ok:true,data:{today:"2026-12-16",today_minutes:globalThis.wakeToday===undefined?420:globalThis.wakeToday,last_minutes:420}});
   export const saveWakeTime=async(m)=>{globalThis.calls.push(["wake",m]);return {ok:true,data:{today:"2026-12-16",today_minutes:m,last_minutes:m}}};
   export const loadStudyTimerToday=async()=>({ok:true,data:{today:"2026-12-16",server_now:now(),sessions:globalThis.sessions}});
   export const startStudyTimer=async(itemId,label,planned)=>{globalThis.calls.push(["start",itemId,label,planned]);const s={id:"00000000-0000-4000-8000-000000000001",item_id:itemId,label,study_day:"2026-12-16",planned_minutes:planned,started_at:new Date(Date.now()-60000*50).toISOString(),paused_at:null,paused_seconds:0,ended_at:null,end_reason:null,studied_seconds:3000};globalThis.sessions=[s];return {ok:true,data:s}};
   export const pauseStudyTimer=async(id)=>{globalThis.calls.push(["pause",id]);globalThis.sessions=globalThis.sessions.map(s=>({...s,paused_at:now()}));return {ok:true,data:globalThis.sessions[0]}};
   export const resumeStudyTimer=async(id)=>{globalThis.calls.push(["resume",id]);globalThis.sessions=globalThis.sessions.map(s=>({...s,paused_at:null}));return {ok:true,data:globalThis.sessions[0]}};
   export const presencePauseStudyTimer=async(id,away)=>{globalThis.calls.push(["presence",id,away]);return {ok:true,data:globalThis.sessions[0]}};
   export const syncStudyTimer=async(events)=>{for(const e of events){
     if(e.kind==="start"){globalThis.calls.push(["start",e.item_id,e.label,e.planned_minutes]);globalThis.sessions=[{id:e.session_id,item_id:e.item_id,label:e.label,study_day:"2026-12-16",planned_minutes:e.planned_minutes,started_at:new Date(Date.now()-60000*50).toISOString(),paused_at:null,paused_seconds:0,ended_at:null,end_reason:null,studied_seconds:3000,paused_by:null}];}
     else{globalThis.calls.push([e.kind==="presence_pause"?"presence":e.kind,e.session_id]);globalThis.sessions=globalThis.sessions.map(s=>e.kind==="stop"?{...s,ended_at:s.paused_at??now(),paused_at:null,end_reason:"student"}:e.kind==="resume"?{...s,paused_at:null,paused_by:null}:{...s,paused_at:now(),paused_by:"student"});}
    }return {ok:true,data:{today:"2026-12-16",server_now:now(),sessions:globalThis.sessions}}};
   export const stopStudyTimer=async(id)=>{globalThis.calls.push(["stop",id]);globalThis.sessions=globalThis.sessions.map(s=>({...s,ended_at:now(),end_reason:"student"}));return {ok:true,data:globalThis.sessions[0]}};`}));
 }}]});
 const file=path.join(process.cwd(),'virtual-study-day-planner.cjs'),m=new Module(file,module);m.filename=file;m.paths=Module._nodeModulePaths(process.cwd());m._compile(built.outputFiles[0].text,file);
 global.calls=[];global.sessions=[];
 const item=(id,subject,minutes,sort,type='lesson')=>({id,plan_id:'plan',day_of_week:0,duration_minutes:minutes,subject,chapter:null,activity_type:type,target_test_count:null,details:null,sort_order:sort});
 const items=[item('11111111-1111-4111-8111-111111111111','زیست ۳',180,0),item('22222222-2222-4222-8222-222222222222','شیمی ۳',90,1,'practice_tests')];
 const props={items,done:new Map(),exams:[],dailyExams:[],routines:[],studentId:'student',today:'2026-12-16'};
 const root=createRoot(document.getElementById('root'));
 const render=async(p)=>act(async()=>root.render(React.createElement(m.exports.StudyDayPlanner,p)));
 await render(props);
 const text=()=>document.querySelector('.sd-planner').textContent;
 const rows=()=>[...document.querySelectorAll('.sd-row')].map(r=>r.textContent);
 assert.ok(rows().some(r=>r.includes('زیست ۳، پارت ۱')&&r.includes('۰۷:۳۰ – ۰۹:۰۰')),'180 minutes become two 90-minute parts from 07:30.');
 assert.ok(rows().some(r=>r.includes('شیمی ۳')&&r.includes('۱۱:۳۰ – ۱۳:۰۰')));
 assert.ok(rows().some(r=>r.includes('ناهار')));
 assert.match(document.querySelector('.sd-focus').textContent,/FOCUS MODE/);
 assert.equal(document.querySelector('.sd-focus').getAttribute('dir'),'ltr','Focus UI is English, LTR.');
 assert.equal(document.querySelector('.sd-focus .sd-presence'),null,'Camera control sits under the focus card, not in it.');
 assert.equal(document.querySelector('.sd-camrow .sd-presence').textContent,'Presence Detection');
 assert.equal(document.querySelector('.sd-cam'),null,'Camera is off until the student chooses.');
 const button=label=>[...document.querySelectorAll('.sd-focus button')].find(b=>b.textContent===label);
 await act(async()=>button('Start Focus').click());
 assert.ok(document.querySelector('.sd-sheet'),'First Start Focus asks once about the camera.');
 assert.equal(calls.length,0,'Timer waits for the camera choice.');
 await act(async()=>[...document.querySelectorAll('.sd-sheet button')].find(b=>b.textContent==='Not now').click());
 assert.equal(localStorage.getItem('nova.presence.camera.v1'),'off','Choice is remembered on this device.');
 assert.equal(document.querySelector('.sd-sheet'),null);
 assert.equal(document.querySelector('.sd-cam-toggle').textContent,'Turn on');
 assert.deepEqual(calls.at(-1),['start',items[0].id,'زیست ۳',90]);
 assert.ok(button('Pause')&&button('End Part'));
 assert.match(document.querySelector('.sd-ring-text').textContent,/^(49|50):\d\d/,'Timer digits are Latin.');
 await act(async()=>button('Pause').click());assert.equal(calls.at(-1)[0],'pause');assert.ok(button('Resume'));
 await act(async()=>button('Resume').click());
 await act(async()=>button('End Part').click());assert.equal(calls.at(-1)[0],'stop');
 assert.match(text(),/ثبت انجام «زیست ۳» با ۵۰ دقیقهٔ تایمر؟/,'The timer suggests; it does not tick the box.');
 assert.ok(!calls.some(c=>c[0]==='complete'));
 assert.ok(button('Skip Break'),'A break follows the part.');
 await act(async()=>[...document.querySelectorAll('.sd-confirm button')].find(b=>b.textContent==='ثبت').click());
 assert.deepEqual(calls.at(-1),['complete',items[0].id,true,null,50]);
 // A day without a plan offers the free timer.
 global.sessions=[];
 dom.window.localStorage.removeItem('nova-study-break');
 await render({...props,items:[],key:'free'});
 assert.match(text(),/تایمر آزاد/);
 const free=document.querySelector('.sd-free input');
 await act(async()=>{Object.getOwnPropertyDescriptor(dom.window.HTMLInputElement.prototype,'value').set.call(free,'مرور فیزیک');free.dispatchEvent(new dom.window.Event('input',{bubbles:true}));});
 await act(async()=>[...document.querySelectorAll('.sd-lengths button')].find(b=>b.textContent==='60 min').click());
 await act(async()=>[...document.querySelectorAll('.sd-free button')].find(b=>b.textContent==='Start Focus').click());
 assert.deepEqual(calls.at(-1),['start',null,'مرور فیزیک',60]);
 // Overflow is never silent.
 global.sessions=[];
 dom.window.localStorage.setItem('nova-study-day:student',JSON.stringify({settings:{wake:18*60,end:22*60}}));
 global.wakeToday=18*60;
 await act(async()=>root.unmount());
 const root2=createRoot(document.getElementById('root'));await act(async()=>root2.render(React.createElement(m.exports.StudyDayPlanner,{...props,key:'tight'})));
 assert.match(document.querySelector('.sd-overflow').textContent,/دقیقه از باکس‌های امروز جا نشد/);
 assert.match(document.querySelector('.sd-overflow').textContent,/پایان روز/);
 global.wakeToday=null;
 await act(async()=>root2.unmount());
 const root3=createRoot(document.getElementById('root'));await act(async()=>root3.render(React.createElement(m.exports.StudyDayPlanner,{...props,key:'wake'})));
 assert.match(document.querySelector('.wake-card').textContent,/امروز ساعت چند بیدار شدی/);
 await act(async()=>document.querySelector('.wake-save').click());
 assert.deepEqual(calls.at(-1),['wake',420]);
 assert.equal(document.querySelector('.wake-card'),null);
 await act(async()=>root3.unmount());dom.window.close();console.log('PASS: study day planner, focus timer, confirm step, free timer, overflow');
})().catch(e=>{console.error(e);process.exitCode=1;dom.window.close()});
