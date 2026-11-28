const assert=require('node:assert/strict');const esbuild=require('esbuild');
(async()=>{
 let role='content_manager',superAdmin=false,calls=[],fail=false;
 global.__preview={
  requireProfile:async roles=>{assert.deepEqual(roles,['content_manager','admin']);return {profile:{role},supabase:{rpc:async(name,args)=>{calls.push([name,args]);return fail?{error:'missing'}:{data:args.target_kind==='pdf'?'x/test.pdf':'x/test.png',error:null}},storage:{from:bucket=>({download:async path=>{calls.push([bucket,path]);return {data:new Blob(['sample']),error:null}}})}}}},
  hasSuperAdminAccess:async()=>superAdmin,
 };
 const compiled=await esbuild.build({entryPoints:['app/api/biology-notes/[noteId]/staff-preview/[kind]/route.ts'],bundle:true,write:false,format:'cjs',platform:'node',external:['next/server'],plugins:[{name:'mock',setup(b){b.onResolve({filter:/^@\/lib\/(auth|super-admin)$/},a=>({path:a.path,namespace:'mock'}));b.onLoad({filter:/.*/,namespace:'mock'},a=>({contents:a.path.endsWith('/auth')?'exports.requireProfile=global.__preview.requireProfile;':'exports.hasSuperAdminAccess=global.__preview.hasSuperAdminAccess;'}));}}]});
 const mod={exports:{}};new Function('module','exports','require',compiled.outputFiles[0].text)(mod,mod.exports,require);
 const id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';const request=(kind='pdf',noteId=id)=>mod.exports.GET(new Request('https://example.test'),{params:Promise.resolve({kind,noteId})});
 let r=await request();assert.equal(r.status,200);assert.equal(r.headers.get('content-type'),'application/pdf');assert.equal(r.headers.get('cache-control'),'private, no-store');assert.equal(await r.text(),'sample');assert.equal(calls[1][0],'biology-notes-pdf');
 calls=[];r=await request('cover');assert.equal(r.headers.get('content-type'),'image/png');assert.equal(calls[1][0],'biology-notes-covers');
 calls=[];role='admin';r=await request();assert.equal(r.status,404);assert.equal(calls.length,0);
 superAdmin=true;r=await request();assert.equal(r.status,200);
 calls=[];r=await request('bad');assert.equal(r.status,404);assert.equal(calls.length,0);
 fail=true;r=await request();assert.equal(r.status,404);
 delete global.__preview;console.log('biology staff preview route authorization: PASS');
})().catch(e=>{console.error(e);process.exitCode=1});
