// Counselor exam PDFs page (migration 273): grouping, day labels, and the SQL contract.
const assert=require('node:assert/strict'),esbuild=require('esbuild'),Module=require('node:module'),path=require('node:path'),fs=require('node:fs');
const built=esbuild.buildSync({entryPoints:['lib/exam-pdfs.ts'],bundle:true,platform:'node',format:'cjs',write:false,alias:{'@':process.cwd()}});
const file=path.join(process.cwd(),'virtual-exam-pdfs.cjs'),m=new Module(file,module);m.filename=file;m._compile(built.outputFiles[0].text,file);
const {daysUntilLabel,groupExamPdfs}=m.exports;
const now=new Date('2026-12-21T05:00:00Z'); // 08:30 Tehran
assert.equal(daysUntilLabel('2026-12-21T15:00:00Z',now),'امروز');
assert.equal(daysUntilLabel('2026-12-20T15:00:00Z',now),'امروز'); // open window that started earlier
assert.equal(daysUntilLabel('2026-12-21T21:00:00Z',now),'فردا'); // 00:30 Tehran next day
assert.equal(daysUntilLabel('2026-12-26T04:30:00Z',now),'۵ روز دیگر');
const row=(e,b,o)=>({exam_id:e,title:'T'+e,starts_at:'2026-12-23T04:30:00Z',ends_at:'2026-12-23T08:00:00Z',booklet_id:b,booklet_title:'B'+b,question_count:10,sort_order:o,pdf_url:'https://ik.imagekit.io/x/'+b+'.pdf'});
const g=groupExamPdfs([row('a','1',1),row('a','2',2),row('b','3',1)]);
assert.deepEqual(g.map(x=>[x.id,x.booklets.map(b=>b.booklet_id)]),[['a',['1','2']],['b',['3']]]);
// SQL contract: question PDFs only, assigned students only, not for anon.
const sql=fs.readFileSync('supabase/migrations/273_counselor_student_exam_pdfs.sql','utf8');
const body=sql.replace(/--.*$/gm,'');
assert.doesNotMatch(body,/explanation_pdf_url|key_answers/);
assert.match(body,/counselor_students[\s\S]*Student not assigned/);
assert.match(body,/revoke all on function public\.counselor_student_exam_pdfs\(uuid\) from public, anon/);
assert.match(body,/grant execute on function public\.counselor_student_exam_pdfs\(uuid\) to authenticated/);
assert.ok(fs.existsSync('supabase/rollbacks/273_counselor_student_exam_pdfs.rollback.sql'));
// Page uses the RPC and is reachable from the counselor tools.
assert.match(fs.readFileSync('app/dashboard/counselor/exam-pdfs/page.tsx','utf8'),/counselor_student_exam_pdfs/);
assert.match(fs.readFileSync('components/dashboard/dashboard-shell.tsx','utf8'),/"\/dashboard\/counselor\/exam-pdfs",\s*label: "PDF آزمون‌ها"/);
console.log('counselor exam pdfs ok');
