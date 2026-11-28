const assert=require('node:assert/strict');
const {JSDOM}=require('jsdom');
const esbuild=require('esbuild');
const React=require('react');const {act}=React;const {createRoot}=require('react-dom/client');
(async()=>{
 const dom=new JSDOM('<div id="root"></div>',{url:'https://example.test/'});
 Object.assign(global,{window:dom.window,self:dom.window,document:dom.window.document,IS_REACT_ACT_ENVIRONMENT:true});
 const compiled=await esbuild.build({entryPoints:['components/dashboard/biology-note-preview.tsx'],bundle:true,write:false,format:'cjs',platform:'node',jsx:'automatic',external:['react','react/jsx-runtime'],plugins:[{name:'mock-viewer',setup(build){build.onResolve({filter:/^@\/components\/dashboard\/pdf-viewer$/},()=>({path:'viewer',namespace:'test'}));build.onLoad({filter:/.*/,namespace:'test'},()=>({contents:'const React=require("react"); exports.PdfViewer=p=>React.createElement("div",{"data-pdf-url":p.url,"data-view-only":String(p.viewOnly)});'}));}}]});
 const mod={exports:{}};new Function('module','exports','require',compiled.outputFiles[0].text)(mod,mod.exports,require);
 const root=createRoot(document.getElementById('root'));
 const id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
 await act(async()=>root.render(React.createElement(mod.exports.BiologyNotePreview,{id,hasCover:true,hasPdf:true})));
 assert.equal(document.querySelector('img'),null);assert.equal(document.querySelector('[data-pdf-url]'),null);
 const [cover,pdf]=document.querySelectorAll('button');assert.match(cover.textContent,/مشاهده جلد/);assert.match(pdf.textContent,/مشاهده PDF/);
 await act(async()=>cover.click());assert.equal(document.querySelector('img').getAttribute('src'),`/api/biology-notes/${id}/staff-preview/cover`);assert.equal(cover.getAttribute('aria-expanded'),'true');
 await act(async()=>pdf.click());assert.equal(document.querySelector('[data-pdf-url]').getAttribute('data-pdf-url'),`/api/biology-notes/${id}/staff-preview/pdf`);assert.equal(document.querySelector('[data-pdf-url]').getAttribute('data-view-only'),'true');
 await act(async()=>pdf.click());assert.equal(document.querySelector('[data-pdf-url]'),null);
 await act(async()=>root.unmount());console.log('biology staff file preview toggles: PASS');
})().catch(e=>{console.error(e);process.exitCode=1});
