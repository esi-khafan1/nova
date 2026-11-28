const assert=require('node:assert/strict');const esbuild=require('esbuild');const React=require('react');const {renderToStaticMarkup}=require('react-dom/server');
(async()=>{const b=await esbuild.build({entryPoints:['components/dashboard/pdf-viewer.tsx'],bundle:true,platform:'node',format:'cjs',jsx:'automatic',write:false,external:['react','react/jsx-runtime']});const mod={exports:{}};new Function('module','exports','require',b.outputFiles[0].text)(mod,mod.exports,require);
 const props={url:'/api/biology-notes/11111111-1111-4111-8111-111111111111/pdf',title:'جزوه',viewOnly:true};const html=renderToStaticMarkup(React.createElement(mod.exports.PdfViewer,props));
 assert.doesNotMatch(html,/دانلود PDF|باز کردن مستقیم فایل PDF|نمای مرورگر \(اصلی\)/);assert.doesNotMatch(html,/href="\/api\/biology-notes/);
 const defaultHtml=renderToStaticMarkup(React.createElement(mod.exports.PdfViewer,{url:'/test.pdf'}));assert.match(defaultHtml,/دانلود PDF/);assert.match(defaultHtml,/نمای مرورگر/);
 console.log('PASS: notes view-only controls hidden; existing exam viewer unchanged');
})().catch(e=>{console.error(e);process.exitCode=1});
