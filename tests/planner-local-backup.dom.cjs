const assert=require('node:assert/strict'),esbuild=require('esbuild'),Module=require('node:module'),path=require('node:path'),{JSDOM}=require('jsdom'),React=require('react'),{act}=React;
const dom=new JSDOM('<div id="root"></div>',{url:'https://nova.test/',pretendToBeVisual:true});
global.window=dom.window;global.document=dom.window.document;global.navigator=dom.window.navigator;global.localStorage=dom.window.localStorage;global.IS_REACT_ACT_ENVIRONMENT=true;
const {createRoot}=require('react-dom/client');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const result=await esbuild.build({entryPoints:['components/dashboard/use-planner-working-copy.ts'],bundle:true,platform:'node',format:'cjs',jsx:'automatic',write:false,external:['react','react/jsx-runtime'],plugins:[{name:'mock-config',setup(b){b.onResolve({filter:/^@\/lib\/supabase\/client$/},()=>({path:'client',namespace:'mock'}));b.onLoad({filter:/.*/,namespace:'mock'},()=>({contents:'export function createClient(){return globalThis.mockPlannerClient()}',loader:'js'}));}}]});
 const filename=path.join(process.cwd(),'virtual-working-copy2.cjs'),m=new Module(filename,module);m.filename=filename;m.paths=Module._nodeModulePaths(process.cwd());m._compile(result.outputFiles[0].text,filename);
 const context={studentId:'student',weekStart:'2030-01-01',planId:null};
 let saves=[],failSaves=0,restoredTitle=null;
 global.mockPlannerClient=()=>({auth:{getUser:async()=>({data:{user:{id:'counselor'}},error:null})},rpc:async(name,args)=>{
  if(name==='counselor_plan_for_week')return {data:{counselor_id:'counselor',plans:[]},error:null};
  if(name==='counselor_week_completed_item_ids')return {data:[],error:null};
  if(name==='planner_get_working_draft')return {data:null,error:null};
  if(name==='planner_save_working_draft_checked'){ if(failSaves>0){failSaves--;return {data:null,error:{code:'PLANNER_CONNECTION',message:'x'}};} saves.push(args.target_snapshot.title);return {data:{revision:String(saves.length),base_plan_updated_at:null},error:null};}
  throw Error('unexpected '+name);
 }});
 let value={title:'',notes:'',items:[],routines:[],weekExtra:{}},state,setV;
 function Test(){const [v,sv]=React.useState(value);setV=sv;state=m.exports.usePlannerWorkingCopy({enabled:true,context,counselorId:'counselor',planStatus:null,value:v,onRestore(val){restoredTitle=val.title;sv(val);},onPublished(){}});return React.createElement('div',null,`${state.phase}:${state.warning}`)}
 const key='nova-planner-backup:v1:counselor:student:2030-01-01:new';
 // 1) a backup made on "no server draft" is restored and saved
 localStorage.setItem(key,JSON.stringify({v:1,value:{title:'از بکاپ',notes:'',items:[],routines:[],weekExtra:{}},baseRevision:null,at:Date.now()}));
 const root=createRoot(document.getElementById('root'));
 await act(async()=>root.render(React.createElement(Test)));
 await act(async()=>{await sleep(1500);});
 assert.equal(state.phase,'ready');assert.equal(restoredTitle,'از بکاپ');
 assert.deepEqual(saves,['از بکاپ'],'restored edits saved');
 assert.equal(localStorage.getItem(key),null,'backup cleared after save');
 // 2) failed save keeps backup and auto-retries
 failSaves=1;
 await act(async()=>{setV(v=>({...v,title:'ویرایش جدید'}));await sleep(100);});
 assert.ok(localStorage.getItem(key),'backup written on edit');
 await act(async()=>{await sleep(1200);});
 assert.match(state.warning,/ذخیره نشده/);
 await act(async()=>{await sleep(3500);});
 assert.deepEqual(saves,['از بکاپ','ویرایش جدید'],'auto retry saved');
 assert.equal(localStorage.getItem(key),null);
 await act(async()=>root.unmount());
 console.log('OK');process.exit(0);
})().catch(e=>{console.error(e);process.exit(1);});
