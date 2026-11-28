const assert = require('node:assert/strict');
const {JSDOM} = require('jsdom');
const esbuild = require('esbuild');
const React = require('react');
const {createRoot} = require('react-dom/client');
const {act} = React;

(async () => {
 const dom = new JSDOM('<div id="root"></div>', {url:'https://example.test/'});
 Object.assign(global,{window:dom.window,self:dom.window,document:dom.window.document,File:dom.window.File,FormData:dom.window.FormData,IS_REACT_ACT_ENVIRONMENT:true});
 let mode='success',refreshes=0,withFiles=false;
 const removed=[],uploads=[];
 const cover = new File(['cover'],'cover.png',{type:'image/png'});
 const pdf = new File(['%PDF- test'],'note.pdf',{type:'application/pdf'});
 cover.slice=()=>({arrayBuffer:async()=>new Uint8Array([137,80,78,71]).buffer});
 pdf.slice=()=>({text:async()=>'%PDF-'});
 const OriginalFormData=dom.window.FormData;
 global.FormData=class extends OriginalFormData {get(key){if(withFiles&&key==='cover')return cover;if(withFiles&&key==='pdf')return pdf;return super.get(key);}};
 global.crypto=require('node:crypto').webcrypto;
 global.__biologyTest={
  createClient:()=>({storage:{from:bucket=>({upload:async path=>{uploads.push([bucket,path]);return {error:null};},remove:async paths=>{removed.push([bucket,paths]);}})}}),
  useRouter:()=>({refresh:()=>refreshes++}),
  receiptImageType:()=>({extension:'png',mime:'image/png'}),
  saveBiologyNote:async()=>{if(mode==='unknown')throw Error('connection lost');return {ok:mode==='success'};},
 };
 const compiled=await esbuild.build({entryPoints:['components/dashboard/biology-note-editor.tsx'],bundle:true,write:false,format:'cjs',platform:'node',jsx:'automatic',external:['react','react/jsx-runtime'],plugins:[{name:'mock',setup(build){
  build.onResolve({filter:/^(next\/navigation|@\/lib\/supabase\/client|@\/lib\/registration|@\/app\/dashboard\/content_manager\/biology-notes\/actions)$/},args=>({path:args.path,namespace:'mock'}));
  build.onLoad({filter:/.*/,namespace:'mock'},args=>({contents:args.path==='next/navigation'?'exports.useRouter=global.__biologyTest.useRouter;':args.path.endsWith('/client')?'exports.createClient=global.__biologyTest.createClient;':args.path.endsWith('/registration')?'exports.receiptImageType=global.__biologyTest.receiptImageType;':'exports.saveBiologyNote=global.__biologyTest.saveBiologyNote;'}));
 }}]});
 const mod={exports:{}};new Function('module','exports','require',compiled.outputFiles[0].text)(mod,mod.exports,require);
 const root=createRoot(document.getElementById('root'));
 const item={id:'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',title:'جزوه تست',grade:10,cover_path:'cover',has_pdf:true,published:false,price:null};
 await act(async()=>root.render(React.createElement(mod.exports.BiologyNoteEditor,{item,uploader:'123'})));
 assert.equal(document.querySelector('input[type=checkbox]'),null);
 assert.doesNotMatch(document.querySelector('form').textContent,/سوپرادمین/);
 async function submit(){await act(async()=>{document.querySelector('form').dispatchEvent(new dom.window.Event('submit',{bubbles:true,cancelable:true}));});}
 await submit();
 assert.match(document.querySelector('[role=status]').textContent,/جزوه ذخیره شد/);
 assert.equal(refreshes,1);assert.equal(document.querySelector('[role=alert]'),null);
 withFiles=true;mode='fail';await submit();assert.equal(uploads.length,2);assert.equal(removed.length,2);assert.match(document.querySelector('[role=alert]').textContent,/ذخیره انجام نشد/);assert.equal(refreshes,1);
 mode='unknown';await submit();assert.equal(uploads.length,4);assert.equal(removed.length,2);assert.match(document.querySelector('[role=alert]').textContent,/پیش از تکرار/);assert.equal(refreshes,1);
 await act(async()=>root.unmount());delete global.__biologyTest;
 console.log('biology note editor confirmed success, failure, uncertain result: PASS');
})().catch(error=>{console.error(error);process.exit(1)});
