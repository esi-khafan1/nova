// Forgot-password by phone for accounts whose mobile is only in profiles.phone.
// Mocked Supabase client: no network, no SMS, no database writes.
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),ts=require('typescript');
const {NextRequest,NextResponse}=require('next/server');
function load(file,requires,env={PHONE_SIGNUP_ENABLED:'true'}){const moduleStub={exports:{}};vm.runInNewContext(ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS}}).outputText,{module:moduleStub,exports:moduleStub.exports,require:n=>requires[n],URL,Buffer,process:{env}});return moduleStub.exports;}
const helpers=load('lib/phone-auth.ts',{}),password=load('lib/password-input.ts',{}),returns=load('lib/return-path.ts',{});
const originGuard=load('lib/auth-origin.ts',{'@/lib/auth-urls':{AUTH_SITE_ORIGIN:'https://nova-academy.ir'}});
let calls=[],rpcMode='ok',otpError=null,verifyUser=null,verifyError=null,me=null;
const client={
 rpc:(name,args)=>{calls.push(['rpc',name,args]);return rpcMode==='reject'?Promise.reject(new Error('network')):Promise.resolve({data:null,error:rpcMode==='error'?{code:'PGRST202'}:null});},
 auth:{
  signInWithOtp:async p=>{calls.push(['otp',p]);return {data:{user:null,session:null},error:otpError};},
  verifyOtp:async p=>{calls.push(['verify',p]);return {data:{user:verifyUser,session:verifyUser?{}:null},error:verifyError};},
  updateUser:async p=>{calls.push(['update',p]);return {data:{},error:null};},
  resend:async p=>{calls.push(['resend',p]);return {data:{},error:null};},
  getUser:async()=>({data:{user:me},error:me?null:{}}),
  signOut:async()=>{calls.push(['signout']);return {error:null};},
 }};
const deps={'next/server':{NextRequest,NextResponse},'@/lib/supabase/server':{createClient:async()=>client},'@/lib/phone-auth':helpers,'@/lib/password-input':password,'@/lib/return-path':returns,'@/lib/auth-origin':originGuard};
const route=load('app/api/auth/phone/route.ts',deps);
const same=(a,b,m)=>assert.equal(JSON.stringify(a),JSON.stringify(b),m);
const req=(body,cookie='')=>new NextRequest('https://nova.test/api/auth/phone',{method:'POST',headers:{origin:'https://nova.test','content-type':'application/json',cookie},body:JSON.stringify(body)});
const forgotCookie='nova_phone_pending=forgot:989121113503';
(async()=>{
 // 1. forgot: RPC runs first with the canonical number, then the OTP with shouldCreateUser:false.
 let r=await route.POST(req({action:'forgot',phone:'0912 111 3503'}));
 assert.equal(r.status,200);const okMessage=(await r.json()).message;
 same(calls.map(c=>c[0]),['rpc','otp']);
 assert.equal(calls[0][1],'prepare_phone_recovery');same(calls[0][2],{target_phone:'989121113503'});
 assert.equal(calls[1][1].phone,'989121113503');assert.equal(calls[1][1].options.shouldCreateUser,false);assert.equal(calls[1][1].options.channel,'sms');
 assert.match(r.headers.get('set-cookie'),/forgot%3A989121113503|forgot:989121113503/);assert.match(r.headers.get('set-cookie'),/HttpOnly/);
 // +98 form normalizes to the same number.
 calls=[];r=await route.POST(req({action:'forgot',phone:'+989121113503'}));assert.equal(r.status,200);same(calls[0][2],{target_phone:'989121113503'});
 // 2. RPC errors or rejects: same reply, OTP still sent exactly as before (no enumeration, no lockout).
 for(const mode of ['error','reject']){
  rpcMode=mode;calls=[];r=await route.POST(req({action:'forgot',phone:'09121113503'}));
  assert.equal(r.status,200);assert.equal((await r.json()).message,okMessage);same(calls.map(c=>c[0]),['rpc','otp']);
 }
 rpcMode='ok';
 // 3. GoTrue rate limit is still surfaced.
 otpError={status:429};calls=[];r=await route.POST(req({action:'forgot',phone:'09121113503'}));assert.equal(r.status,429);otpError=null;
 // 4. Persian digits / invalid numbers are rejected before any RPC or OTP.
 for(const phone of ['۰۹۱۲۱۱۱۳۵۰۳','0912','someone@example.com']){calls=[];r=await route.POST(req({action:'forgot',phone}));assert.equal(r.status,400);assert.equal(calls.length,0,phone);}
 // 5. Disabled phone auth: nothing runs.
 const off=load('app/api/auth/phone/route.ts',deps,{});calls=[];r=await off.POST(req({action:'forgot',phone:'09121113503'}));assert.equal(r.status,503);assert.equal(calls.length,0);
 // 6. forgot-verify: type 'sms', requires the pending cookie, a confirmed matching phone, then saves the password.
 calls=[];r=await route.POST(req({action:'forgot-verify',phone:'09121113503',token:'123456',password:'NewPassword1'}));assert.equal(r.status,400);assert.equal(calls.length,0,'no cookie, no verify');
 verifyUser={id:'u1',phone:'989121113503',phone_confirmed_at:'now'};calls=[];
 r=await route.POST(req({action:'forgot-verify',phone:'09121113503',token:'123456',password:'NewPassword1'},forgotCookie));
 assert.equal(r.status,200);assert.equal(calls[0][0],'verify');assert.equal(calls[0][1].type,'sms');assert.equal(calls[0][1].phone,'989121113503');
 same(calls[1],['update',{password:'NewPassword1'}]);assert.match(r.headers.get('set-cookie'),/Max-Age=0|Expires=/);
 for(const user of [{id:'u1',phone:'989121113503',phone_confirmed_at:null},{id:'u1',phone:'989120000000',phone_confirmed_at:'now'}]){
  verifyUser=user;calls=[];r=await route.POST(req({action:'forgot-verify',phone:'09121113503',token:'123456',password:'NewPassword1'},forgotCookie));
  assert.equal(r.status,400);assert.equal(calls.filter(c=>c[0]==='update').length,0,'never set a password without a confirmed matching phone');
 }
 verifyUser=null;verifyError={code:'otp_expired'};calls=[];r=await route.POST(req({action:'forgot-verify',phone:'09121113503',token:'123456',password:'NewPassword1'},forgotCookie));assert.equal(r.status,400);assert.equal(calls.filter(c=>c[0]==='update').length,0);verifyError=null;
 // 7. Signed-in link of the account's own pending (unconfirmed) number: resend 'sms', verify with 'sms'.
 me={id:'owner',phone:'989121113503',phone_confirmed_at:null};calls=[];
 r=await route.POST(req({action:'link',phone:'09121113503'}));assert.equal(r.status,200);same(calls,[['resend',{type:'sms',phone:'989121113503'}]]);
 verifyUser={id:'owner',phone:'989121113503',phone_confirmed_at:'now'};calls=[];
 r=await route.POST(req({action:'verify-link',phone:'09121113503',token:'123456'},'nova_phone_pending=link:owner:989121113503'));assert.equal(r.status,200);assert.equal(calls[0][1].type,'sms');
 verifyUser={id:'someone-else',phone:'989121113503',phone_confirmed_at:'now'};calls=[];
 r=await route.POST(req({action:'verify-link',phone:'09121113503',token:'123456'},'nova_phone_pending=link:owner:989121113503'));assert.equal(r.status,400,'link must stay on the signed-in account');
 // 8. Normal link (different / no phone) keeps updateUser + phone_change.
 me={id:'owner',phone:null,phone_confirmed_at:null};calls=[];
 r=await route.POST(req({action:'link',phone:'09121113503'}));assert.equal(r.status,200);same(calls,[['update',{phone:'989121113503'}]]);
 verifyUser={id:'owner',phone:'989121113503',phone_confirmed_at:'now'};calls=[];
 r=await route.POST(req({action:'verify-link',phone:'09121113503',token:'123456'},'nova_phone_pending=link:owner:989121113503'));assert.equal(r.status,200);assert.equal(calls[0][1].type,'phone_change');
 me={id:'owner',phone:'989121113503',phone_confirmed_at:'now'};calls=[];r=await route.POST(req({action:'link',phone:'09121113503'}));assert.equal(r.status,409);assert.equal(calls.length,0);
 console.log('Phone forgot (profile-only mobile): RPC before OTP, uniform reply, sms verify requires confirmed matching phone, own pending number links via sms (mocked Supabase; no SMS).');
})().catch(e=>{console.error(e);process.exitCode=1;});
