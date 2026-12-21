// Boxes of other days for the focus timer (migration 274).
const assert=require('node:assert/strict'),esbuild=require('esbuild'),Module=require('node:module'),path=require('node:path'),fs=require('node:fs');
const built=esbuild.buildSync({entryPoints:['lib/study-other-days.ts'],bundle:true,platform:'node',format:'cjs',write:false,alias:{'@':process.cwd()}});
const file=path.join(process.cwd(),'virtual-study-other-days.cjs'),m=new Module(file,module);m.filename=file;m._compile(built.outputFiles[0].text,file);
const {otherDayBoxes,otherDayHeading,otherDayPill}=m.exports;
const item=(id,day,extra={})=>({id,plan_id:'p',day_of_week:day,duration_minutes:60,subject:'S'+id,chapter:null,activity_type:'study',target_test_count:null,details:null,sort_order:day*10,...extra});
// week starts 2026-12-17 (Thu); today 2026-12-21 is offset 4.
const plan={id:'p',title:'t',week_start:'2026-12-17',notes:null,weekly_plan_items:[item('a',2),item('b',3),item('done',3),item('today',4),item('c',5),item('x',5,{activity_type:'exam',linked_exam_id:'e'})]};
const next={id:'q',title:'t',week_start:'2026-12-24',notes:null,weekly_plan_items:[{...item('d',6),plan_id:'q'}]};
const old={id:'o',title:'t',week_start:'2026-12-01',notes:null,weekly_plan_items:[{...item('far',0),plan_id:'o'}]};
const done=new Map([['done',{item_id:'done'}]]);
const days=otherDayBoxes([plan,next,old],done,'2026-12-21');
assert.deepEqual(days.map(d=>[d.date,d.offset,d.items.map(i=>i.id)]),[
 ['2026-12-19',-2,['a']],['2026-12-20',-1,['b']],['2026-12-22',1,['c']],['2026-12-30',9-0,['d']].slice(0,0).length?[]:['2026-12-30',9,['d']]].filter(r=>r[1]<=7));
// today, done boxes, linked exam boxes and days beyond 7 are never listed
assert.ok(!days.some(d=>d.items.some(i=>['today','done','x','far','d'].includes(i.id))));
assert.equal(otherDayHeading({date:'2026-12-20',offset:-1}),'دیروز، یکشنبه ۲۹ آذر');
assert.equal(otherDayHeading({date:'2026-12-19',offset:-2}),'شنبه ۲۸ آذر');
assert.equal(otherDayPill({date:'2026-12-22',offset:1}),'از فردا');
assert.equal(otherDayPill({date:'2026-12-20',offset:-1}),'از دیروز');
assert.equal(otherDayPill({date:'2026-12-19',offset:-2}),'از شنبه');
// migration contract
const sql=fs.readFileSync('supabase/migrations/274_study_timer_other_days.sql','utf8');
assert.equal((sql.match(/between today - 7 and today \+ 7/g)||[]).length,1);
assert.equal((sql.match(/between day - 7 and day \+ 7/g)||[]).length,1);
assert.equal((sql.match(/tehran_today \+ 7[\s\S]{0,200}private\.study_sessions/g)||[]).length,2);
assert.ok(fs.existsSync('supabase/rollbacks/274_study_timer_other_days.rollback.sql'));
console.log('study other days ok');
