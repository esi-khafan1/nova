// Pure presence rules: pause 1.5 s after leaving, resume 1.5 s after sitting back, capped back-dating.
const assert=require('node:assert/strict'),esbuild=require('esbuild'),Module=require('node:module'),path=require('node:path');
const built=esbuild.buildSync({entryPoints:['lib/study-presence.ts'],bundle:true,platform:'node',format:'cjs',write:false});
const file=path.join(process.cwd(),'virtual-study-presence.cjs'),m=new Module(file,module);m.filename=file;m._compile(built.outputFiles[0].text,file);
const {initialTracker,observePresence}=m.exports;
let s=initialTracker();
const feed=(seen,t)=>{const r=observePresence(s,seen,t);s=r.state;return r.event;};
assert.equal(feed(true,0).type,'none');
assert.equal(feed(false,1000).type,'none');
assert.equal(feed(false,2250).type,'none','Not away before 1.5 s.');
assert.deepEqual(feed(false,2500),{type:'away',awaySeconds:2});
assert.equal(feed(false,2750).type,'none','Away fires once.');
assert.equal(feed(true,3000).type,'none');
assert.equal(feed(false,3250).type,'none','A glimpse is not back.');
assert.equal(feed(true,3500).type,'none');
assert.equal(feed(true,4750).type,'none','Not back before 1.5 s.');
assert.equal(feed(true,5000).type,'back','Seen for 1.5 s means back.');
// A short absence resets when seen again.
s=initialTracker();feed(false,0);feed(true,1000);assert.equal(feed(false,2000).type,'none');
// Long gaps between samples (throttled tab) cap the back-dating at 10 s.
s=initialTracker();feed(false,0);assert.deepEqual(feed(false,60000),{type:'away',awaySeconds:10});
console.log('study-presence: ok');
