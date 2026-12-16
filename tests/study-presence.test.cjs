// Pure presence rules: away after 2 minutes, back after 3 seconds, capped back-dating.
const assert=require('node:assert/strict'),esbuild=require('esbuild'),Module=require('node:module'),path=require('node:path');
const built=esbuild.buildSync({entryPoints:['lib/study-presence.ts'],bundle:true,platform:'node',format:'cjs',write:false});
const file=path.join(process.cwd(),'virtual-study-presence.cjs'),m=new Module(file,module);m.filename=file;m._compile(built.outputFiles[0].text,file);
const {initialTracker,observePresence,absentSeconds,AWAY_AFTER_SECONDS}=m.exports;
let s=initialTracker(),e;
const feed=(seen,t)=>{const r=observePresence(s,seen,t);s=r.state;return r.event;};
assert.equal(feed(true,0).type,'none');
assert.equal(feed(false,1000).type,'none');
assert.equal(absentSeconds(s,61000),60);
assert.equal(feed(false,1000+(AWAY_AFTER_SECONDS-1)*1000).type,'none','Not away before two minutes.');
e=feed(false,1000+AWAY_AFTER_SECONDS*1000);assert.deepEqual(e,{type:'away',awaySeconds:120});
assert.equal(feed(false,200000).type,'none','Away fires once.');
assert.equal(feed(true,201000).type,'none','A glimpse is not back yet.');
assert.equal(feed(false,202000).type,'none');
assert.equal(feed(true,203000).type,'none');
assert.equal(feed(true,206000).type,'back','Three seconds seen means back.');
assert.equal(s.away,false);
// A short absence resets when seen again.
s=initialTracker();feed(false,0);feed(true,60000);assert.equal(feed(false,130000).type,'none');
// Long stretches without samples cap the back-dating at 300 s.
s=initialTracker();feed(false,0);assert.deepEqual(feed(false,900000),{type:'away',awaySeconds:300});
console.log('study-presence: ok');
