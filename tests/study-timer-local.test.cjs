// Offline-first timer: local event application mirrors the server rules (migration 272).
const assert=require('node:assert/strict'),esbuild=require('esbuild'),Module=require('node:module'),path=require('node:path');
const built=esbuild.buildSync({entryPoints:['lib/study-timer-local.ts'],bundle:true,platform:'node',format:'cjs',write:false});
const file=path.join(process.cwd(),'virtual-study-timer-local.cjs'),m=new Module(file,module);m.filename=file;m._compile(built.outputFiles[0].text,file);
const {applyEvents,newSessionId}=m.exports;
const T=ms=>new Date(Date.UTC(2026,11,18,10,0,0)+ms).toISOString(),min=60000;
const id=newSessionId();assert.match(id,/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/);
let s=applyEvents([],[
 {kind:'start',session_id:id,at:T(0),item_id:null,label:'x',planned_minutes:60},
 {kind:'pause',session_id:id,at:T(10*min)},{kind:'resume',session_id:id,at:T(15*min)},
 {kind:'presence_pause',session_id:id,at:T(30*min)},{kind:'resume',session_id:id,at:T(31*min)},
 {kind:'stop',session_id:id,at:T(40*min)}],'2026-12-18');
assert.equal(s.length,1);assert.equal(s[0].paused_seconds,360);assert.equal(s[0].ended_at,T(40*min));assert.equal(s[0].end_reason,'student');
// Replays change nothing.
assert.deepEqual(applyEvents(s,[{kind:'start',session_id:id,at:T(50*min),label:'y',planned_minutes:30},{kind:'stop',session_id:id,at:T(55*min)}],'2026-12-18'),s);
// A pause over 20 minutes closes at the pause start; overtime caps at planned + 30.
s=applyEvents([],[{kind:'start',session_id:id,at:T(0),planned_minutes:30,label:'x'},{kind:'pause',session_id:id,at:T(5*min)},{kind:'resume',session_id:id,at:T(30*min)}],'d');
assert.equal(s[0].end_reason,'auto_pause');assert.equal(s[0].ended_at,T(5*min));
s=applyEvents([],[{kind:'start',session_id:id,at:T(0),planned_minutes:30,label:'x'},{kind:'stop',session_id:id,at:T(120*min)}],'d');
assert.equal(s[0].end_reason,'auto_overtime');assert.equal(s[0].ended_at,T(60*min));
// An event dated before an earlier one (clock moved back) never goes back in time.
s=applyEvents([],[{kind:'start',session_id:id,at:T(0),planned_minutes:30,label:'x'},{kind:'pause',session_id:id,at:T(-60*min)}],'d');
assert.equal(s[0].paused_at,T(0));
// A new start closes an open timer where it starts.
const id2=newSessionId();
s=applyEvents([],[{kind:'start',session_id:id,at:T(0),planned_minutes:30,label:'a'},{kind:'start',session_id:id2,at:T(10*min),planned_minutes:30,label:'b'}],'d');
assert.equal(s[0].ended_at,T(10*min));assert.equal(s[1].ended_at,null);
console.log('study-timer-local: ok');
