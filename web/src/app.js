"use strict";
/* ===== config ===== */
var CFG=Object.assign({API_BASE:"",ROTATE:60,mock:false},window.PAIR_CONFIG||{});
var QS=new URLSearchParams(location.search);
var SECTIONS={relay:"أوامر الجوال",chat:"المحادثة",health:"الصحة",memory:"الذاكرة"};
var $=function(id){return document.getElementById(id)};
function el(tag,cls,txt){var e=document.createElement(tag);if(cls)e.className=cls;if(txt!=null)e.textContent=txt;return e}
/* ===== encoding ===== */
function b64u(buf){var s="";new Uint8Array(buf).forEach(function(c){s+=String.fromCharCode(c)});return btoa(s).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/,"")}
function unb64u(s){s=s.replace(/-/g,"+").replace(/_/g,"/");while(s.length%4)s+="=";var r=atob(s),u=new Uint8Array(r.length);for(var i=0;i<r.length;i++)u[i]=r.charCodeAt(i);return u}
var enc=new TextEncoder();
/* ===== session store: memory by default; optional non-extractable IndexedDB ("remember this browser").
   Never localStorage. Holds {token, phone_id, deviceId, dataKey(CryptoKey, non-extractable)}. ===== */
var S={token:null,phone:null,deviceId:null,dataKey:null};
function idb(){return new Promise(function(res,rej){var r=indexedDB.open("relay-pair",1);r.onupgradeneeded=function(){r.result.createObjectStore("s")};r.onsuccess=function(){res(r.result)};r.onerror=function(){rej(r.error)}})}
async function idbPut(v){var d=await idb();return new Promise(function(res,rej){var tx=d.transaction("s","readwrite");tx.objectStore("s").put(v,"session");tx.oncomplete=res;tx.onerror=function(){rej(tx.error)}})}
async function idbGet(){var d=await idb();return new Promise(function(res,rej){var q=d.transaction("s").objectStore("s").get("session");q.onsuccess=function(){res(q.result||null)};q.onerror=function(){rej(q.error)}})}
async function idbDel(){try{var d=await idb();await new Promise(function(res){var tx=d.transaction("s","readwrite");tx.objectStore("s").delete("session");tx.oncomplete=res;tx.onerror=res})}catch(e){}}
async function wipe(){S={token:null,phone:null,deviceId:null,dataKey:null};try{await Promise.race([idbDel(),new Promise(function(r){setTimeout(r,1500)})])}catch(e){}}
/* ===== API (contract v1.1) ===== */
var api={
 async j(path,opt,auth){opt=Object.assign({},opt);var h=Object.assign({"Content-Type":"application/json"},opt.headers||{});delete opt.headers;
  if(auth&&S.token)h.Authorization="Bearer "+S.token;
  var r=await fetch(CFG.API_BASE+path,Object.assign({headers:h,credentials:"omit",referrerPolicy:"no-referrer"},opt));
  if(!r.ok){var e=new Error("http "+r.status);e.status=r.status;throw e}return r.status===204?null:r.json()},
 newPair:function(pub,waitHash){return this.j("/pair/new",{method:"POST",body:JSON.stringify({browser_pub:pub,wait_hash:waitHash})})},
 wait:function(sid,waitSecret,signal){return this.j("/pair/"+encodeURIComponent(sid)+"/wait",{signal:signal,headers:{"x-wait-secret":waitSecret}})},
 devices:function(){return this.j("/site/devices?phone="+encodeURIComponent(S.phone),{},true)},
 signOut:function(){return this.j("/site/devices/"+encodeURIComponent(S.deviceId)+"?phone="+encodeURIComponent(S.phone),{method:"DELETE"},true)}
};
/* ===== crypto ===== */
async function genKeys(){var kp=await crypto.subtle.generateKey({name:"ECDH",namedCurve:"P-256"},false,["deriveBits"]);
 return {priv:kp.privateKey,pub:b64u(await crypto.subtle.exportKey("raw",kp.publicKey))}}
/* wait-secret: 24 random bytes as b64u (32 chars), only its SHA-256 hash leaves the page in /pair/new */
async function newWait(){var s=b64u(crypto.getRandomValues(new Uint8Array(24)));
 var h=b64u(await crypto.subtle.digest("SHA-256",enc.encode(s)));return {secret:s,hash:h}}
async function hkdfKey(sharedBits,sid){var base=await crypto.subtle.importKey("raw",sharedBits,"HKDF",false,["deriveBits"]);
 var bits=await crypto.subtle.deriveBits({name:"HKDF",hash:"SHA-256",salt:enc.encode(sid),info:enc.encode("instinct-pair-v1")},base,256);
 return crypto.subtle.importKey("raw",bits,"AES-GCM",false,["encrypt","decrypt"])}
/* wrapped_key = eph_pub(65) || iv(12) || AES-GCM(data_key 32B)+tag16 = 48 bytes ciphertext incl tag */
async function unwrap(wrapped,priv,sid){var w=unb64u(wrapped);if(w.length!==65+12+48)throw new Error("bad wrapped_key");
 var eph=await crypto.subtle.importKey("raw",w.slice(0,65),{name:"ECDH",namedCurve:"P-256"},false,[]);
 var shared=await crypto.subtle.deriveBits({name:"ECDH",public:eph},priv,256);
 var k=await hkdfKey(shared,sid);
 var raw=await crypto.subtle.decrypt({name:"AES-GCM",iv:w.slice(65,77),additionalData:enc.encode(sid)},k,w.slice(77));
 var dk=await crypto.subtle.importKey("raw",raw,"AES-GCM",false,["encrypt","decrypt"]); /* non-extractable */
 new Uint8Array(raw).fill(0);return dk}
/* verify code = uint32_be(SHA-256(browser_pub_raw || phone_pub_raw)[0..4]) mod 1e8, zero padded to 8 (computed locally) */
async function verifyCode(bpub,ppub){var a=unb64u(bpub),b=unb64u(ppub);if(a.length!==65||b.length!==65)throw new Error("bad pub");var both=new Uint8Array(130);both.set(a,0);both.set(b,65);
 var d=new Uint8Array(await crypto.subtle.digest("SHA-256",both));var v=(((d[0]<<24)|(d[1]<<16)|(d[2]<<8)|d[3])>>>0)%1e8;
 return ("00000000"+v).slice(-8)}
/*__MOCK_BEGIN__*/
/* ===== mock, DEV ONLY (pairing.mock.html): never shipped in production pairing.html ===== */
var mock={fail:false,approve:null,expire:false,self:null,n:0,pubs:{}};
if(CFG.mock){
 var sc=QS.get("mock");
 var sleep=function(ms,sig){return new Promise(function(res,rej){var t=setTimeout(res,ms);if(sig)sig.addEventListener("abort",function(){clearTimeout(t);rej(new DOMException("aborted","AbortError"))})})};
 var mdevs=function(){return [{id:"d1",name:"Xiaomi 15T Pro",sections:["relay","chat"],created_at:new Date(Date.now()-864e5*9).toISOString(),last_seen:new Date(Date.now()-6e4*4).toISOString(),expires_at:null},
  {id:"d2",name:"جوال قديم",sections:["relay"],created_at:new Date(Date.now()-864e5*40).toISOString(),last_seen:null,expires_at:null}]};
 mock.devs=sc==="empty"?[]:mdevs();
 if(sc==="error")mock.fail=true;
 if(sc==="approved"||sc==="empty"||sc==="mismatch"||sc==="verify"||sc==="401"||sc==="badkey")setTimeout(function(){mock.approve="جوالي"},2500);
 if(sc==="approved"||sc==="401"||sc==="empty")setTimeout(function(){var b=$("vyes");if(b&&$("vfy").classList.contains("show"))b.click()},4800);
 if(sc==="mismatch")setTimeout(function(){var b=$("vno");if(b&&$("vfy").classList.contains("show"))b.click()},4800);
 if(sc==="expired")setTimeout(function(){mock.expire=true},2500);
 var chars="ABCDEFGHJKLMNPQRSTUVWXYZ23456789abcdefghijkmnpqrstuvwxyz";
 var cchars="ABCDEFGHJKMNPQRSTUVWXYZ23456789"; /* short-code alphabet: A-H J-N P-Z 2-9 */
 api.newPair=async function(pub,waitHash){await sleep(250);if(mock.fail){var e=new Error("x");e.status=503;throw e}
  var sid="";for(var i=0;i<22;i++)sid+=chars[Math.floor(Math.random()*chars.length)];
  var code="";for(var j=0;j<8;j++)code+=cchars[Math.floor(Math.random()*cchars.length)];
  if(!waitHash)throw new Error("missing wait_hash");
  mock.n++;mock.pubs[sid]=pub;mock.expire=false;mock.approve=null;
  return {sid:sid,code:code,qr_payload:"instinctpair://v1?s=https%3A%2F%2Frelay.example&sid="+sid+"&k="+pub,ttl_seconds:120}};
 api.wait=async function(sid,waitSecret,sig){for(var i=0;i<25;i++){await sleep(1000,sig);
   if(mock.approve){var eph=await crypto.subtle.generateKey({name:"ECDH",namedCurve:"P-256"},true,["deriveBits"]);
    var bp=await crypto.subtle.importKey("raw",unb64u(mock.pubs[sid]),{name:"ECDH",namedCurve:"P-256"},false,[]);
    var sh=await crypto.subtle.deriveBits({name:"ECDH",public:bp},eph.privateKey,256);var k=await hkdfKey(sh,sc==="badkey"?"wrong-sid":sid);
    var dk=crypto.getRandomValues(new Uint8Array(32));var iv=crypto.getRandomValues(new Uint8Array(12));
    var ct=new Uint8Array(await crypto.subtle.encrypt({name:"AES-GCM",iv:iv,additionalData:enc.encode(sid)},k,dk));
    var ep=new Uint8Array(await crypto.subtle.exportKey("raw",eph.publicKey));var all=new Uint8Array(65+12+ct.length);all.set(ep,0);all.set(iv,65);all.set(ct,77);
    var pp=new Uint8Array(65);crypto.getRandomValues(pp);pp[0]=4; /* phone_pub (random point, mock only) */
    var vcode=await verifyCode(mock.pubs[sid],b64u(pp));
    var d={id:"dself",name:mock.approve,sections:["relay"]};mock.approve=null;mock.self=d;
    mock.devs.unshift({id:d.id,name:d.name,sections:d.sections,created_at:new Date().toISOString(),last_seen:new Date().toISOString(),expires_at:null});
    return {status:"approved",device:d,device_token:"mock-token",phone_id:"MOCKPHONEID0000000000",wrapped_key:b64u(all),phone_pub:b64u(pp),verify_code:vcode}}
   if(mock.expire)return {status:"expired"}}return {status:"waiting"}};
 api.devices=async function(){await sleep(300);if(mock.fail){var e=new Error("x");e.status=503;throw e}if(sc==="401"){var e2=new Error("x");e2.status=401;throw e2}return {self:S.deviceId,devices:mock.devs.slice()}};
 api.signOut=async function(){await sleep(200);mock.devs=mock.devs.filter(function(d){return d.id!==S.deviceId});return null};
 $("mockbar").classList.add("show");
 $("mApprove").onclick=function(){mock.approve="جوالي"};
 $("mExpire").onclick=function(){mock.expire=true};
 $("mFail").onclick=function(){mock.fail=!mock.fail;this.textContent=mock.fail?"إيقاف محاكاة الخطأ":"محاكاة خطأ بالسيرفر"};
}
/*__MOCK_END__*/
/* ===== helpers ===== */
function ago(iso){if(!iso)return"لسا ما اتصل";var s=Math.max(0,(Date.now()-new Date(iso).getTime())/1000);if(s<90)return"قبل لحظات";if(s<3600)return"قبل "+Math.round(s/60)+" دقيقة";if(s<86400)return"قبل "+Math.round(s/3600)+" ساعة";return"قبل "+Math.round(s/86400)+" يوم"}
function setStatus(kind,text){$("status").className="pill "+kind;$("statustx").textContent=text}
function fmtCode(c){return c.replace(/(.{4})/g,"$1 ").trim()}
function fmtVer(c){return c.slice(0,4)+" "+c.slice(4)}
function btn(t,fn,cls){var b=el("button","btn "+(cls||"p"),t);b.onclick=fn;return b}
/* ===== pairing state machine ===== */
var cur=null,keys=null,waitSec=null,timer=null,ac=null,expiresAt=0,total=CFG.ROTATE,busy=false,approved=false,rotateErrs=0;
function stopAll(){clearInterval(timer);timer=null;if(ac){ac.abort();ac=null}}
function showQR(p){var q=qrcode(0,"M");q.addData(p);q.make();$("qrsvg").innerHTML=q.createSvgTag({cellSize:4,margin:2,scalable:true});$("qr").classList.remove("dim")}
function overlay(nodes){$("qr").classList.add("dim");var o=$("qrov");o.textContent="";nodes.forEach(function(n){o.appendChild(n)})}
function dead(){stopAll();cur=null;keys=null;waitSec=null;$("sec").textContent="0";$("barfill").style.width="0%";$("code").textContent="---- ----";$("copy").disabled=true}
async function newPair(){
 if(busy)return;busy=true;stopAll();clearConfirm();approved=false;$("done").classList.remove("show");$("vfy").classList.remove("show");$("qrbox").style.display="";
 setStatus("","جاري تجهيز الرمز...");$("copy").disabled=true;
 try{
  keys=await genKeys();
  var w=await newWait();waitSec=w.secret;
  var r=await api.newPair(keys.pub,w.hash);cur=r;
  total=Math.min(CFG.ROTATE,r.ttl_seconds||CFG.ROTATE);expiresAt=Date.now()+total*1000;
  showQR(r.qr_payload);$("code").textContent=fmtCode(r.code);setStatus("wait","بانتظار المسح");$("copy").disabled=false;rotateErrs=0;
  timer=setInterval(tick,1000);tick();busy=false;waitLoop(r.sid)
 }catch(e){busy=false;dead();
  if(e&&e.status===429){overlay([el("div",null,"طلبات كتير، استنى شوي"),btn("إعادة المحاولة",newPair)]);setStatus("bad","استنى شوي وجرّب");setTimeout(function(){if(!cur&&!approved&&!document.hidden)newPair()},15000)}
  else{overlay([el("div",null,"ما قدرنا نجهز الرمز"),btn("إعادة المحاولة",newPair)]);setStatus("bad","خطأ بالاتصال بالسيرفر")}}
}
function tick(){var left=Math.max(0,Math.ceil((expiresAt-Date.now())/1000));$("sec").textContent=left;
 $("barfill").style.width=Math.min(100,left/total*100)+"%";$("bar").classList.toggle("low",left<=10);
 if(left<=0){if(document.hidden){dead();overlay([el("div",null,"الرمز متوقف"),btn("رمز جديد",newPair)]);setStatus("bad","انتهت صلاحية الرمز");return}newPair()}}
async function waitLoop(sid){ac=new AbortController();var my=ac;var ws=waitSec;
 try{while(!my.signal.aborted){var r=await api.wait(sid,ws,my.signal);if(my.signal.aborted)return;
  if(r.status==="approved"){await onApproved(r,sid,keys);return}
  if(r.status==="expired"){dead();overlay([el("div",null,"انتهت صلاحية الرمز"),btn("رمز جديد",newPair)]);setStatus("bad","انتهت صلاحية الرمز");return}}}
 catch(e){if(e&&e.name==="AbortError")return;
  if(e&&e.status===404){dead();overlay([el("div",null,"الرمز ما عاد صالح"),btn("رمز جديد",newPair)]);setStatus("bad","الرمز ما عاد صالح");return}
  setStatus("bad","انقطع الاتصال، جاري إعادة المحاولة");setTimeout(function(){if(cur&&cur.sid===sid&&!approved&&!my.signal.aborted)waitLoop(sid)},3000)}}
/* approved: unwrap the data key, then GATE activation on the user matching the 8-digit code with the phone */
var CONFIRM_MS=120000,confirmTimer=null,pendingConfirm=false;
function clearConfirm(){clearTimeout(confirmTimer);confirmTimer=null;pendingConfirm=false}
async function cancelLink(msg){clearConfirm();approved=false;
 $("vfy").classList.remove("show");$("devcard").style.display="none";$("done").classList.remove("show");
 $("qrbox").style.display="";dead();
 overlay([el("div",null,msg),btn("رمز جديد",newPair)]);
 setStatus("bad","ألغي الربط");
 try{await api.signOut()}catch(e){}
 await wipe()}
async function onApproved(r,sid,k){approved=true;stopAll();
 var dk;try{dk=await unwrap(r.wrapped_key,k.priv,sid)}catch(e){S.token=r.device_token;S.phone=r.phone_id;S.deviceId=r.device&&r.device.id; /* revoke so a failed unwrap never leaves a live device+token */
  await cancelLink("فشل فك مفتاح الربط. ألغينا الربط.");return}
 var vcode="",localOk=false;
 try{vcode=await verifyCode(k.pub,r.phone_pub);localOk=true}catch(e){}
 keys=null;waitSec=null;
 S.token=r.device_token;S.phone=r.phone_id;S.deviceId=r.device&&r.device.id;S.dataKey=dk; /* held, not active: no devices shown until confirm */
 /* refuse when the local computation fails or disagrees with the server's code: unlink and wipe */
 if(!localOk||(r.verify_code&&r.verify_code!==vcode)){await cancelLink("في مشكلة بالتحقق من الجهاز. ألغينا الربط.");return}
 $("qrbox").style.display="none";$("done").classList.remove("show");
 $("vfycode").textContent=fmtVer(vcode);
 $("vfyname").textContent=r.device&&r.device.name?"الجهاز: "+r.device.name:"";
 $("vyes").disabled=!(vcode&&vcode.length===8);$("vno").disabled=false;
 $("vfy").classList.add("show");setStatus("wait","بانتظار تأكيد الرقم");
 pendingConfirm=true;
 confirmTimer=setTimeout(function(){if(pendingConfirm)cancelLink("انتهى وقت التأكيد. ألغينا الربط.")},CONFIRM_MS)}
/* closed tab with an unconfirmed gate: best-effort unlink so no device stays linked server-side */
window.addEventListener("pagehide",function(){if(pendingConfirm&&S.token&&S.deviceId){
 try{fetch(CFG.API_BASE+"/site/devices/"+encodeURIComponent(S.deviceId)+"?phone="+encodeURIComponent(S.phone),{method:"DELETE",headers:{Authorization:"Bearer "+S.token},keepalive:true,credentials:"omit",referrerPolicy:"no-referrer"})}catch(e){}}});
/* user confirms the digits match the phone -> activate the session */
$("vyes").onclick=async function(){if(this.disabled)return;clearConfirm();$("vfy").classList.remove("show");
 setStatus("ok","تمت الموافقة");$("doneTx").textContent="";$("done").classList.add("show");
 $("devcard").style.display="";loadDevices()};
/* mismatch -> DELETE the just-created device, wipe, back to pairing with an error */
$("vno").onclick=async function(){this.disabled=true;$("vyes").disabled=true;
 await cancelLink("الرقم مش متطابق. ألغينا الربط من الجهازين.")};
/* remember this browser: store non-extractable CryptoKey + token in IndexedDB; unticking removes it */
$("remember").onchange=async function(){if(this.checked&&S.dataKey){try{await idbPut({token:S.token,phone:S.phone,deviceId:S.deviceId,dataKey:S.dataKey})}catch(e){this.checked=false}}else await idbDel()};
/* ===== devices (read-only sections; self sign-out only) ===== */
async function loadDevices(){var box=$("devices");box.textContent="";box.appendChild(el("div","skel"));box.appendChild(el("div","skel"));
 try{var r=await api.devices();var list=r.devices||[];box.textContent="";
  if(!list.length){box.appendChild(el("div","empty","ما في أجهزة."));return}
  list.forEach(function(d){var mine=d.id===(r.self||S.deviceId);var row=el("div","dev");var t=el("div","tile");t.style.background="#E9EEEB";t.style.color="#46564E";
   t.innerHTML='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M11 18.5h2"/></svg>';
   var tx=el("div","tx");var b=el("b",null,d.name||"جهاز بدون اسم");if(mine)b.appendChild(el("span","me","هذا المتصفح"));tx.appendChild(b);
   tx.appendChild(el("span",null,"آخر نشاط: "+ago(d.last_seen)));
   var ch=el("div","chips");(d.sections||[]).forEach(function(s){ch.appendChild(el("span","chip",SECTIONS[s]||s))});tx.appendChild(ch);
   row.appendChild(t);row.appendChild(tx);
   if(mine){var so=el("button","btn d","تسجيل خروج هالمتصفح");so.onclick=confirmSignOut;row.appendChild(so)}
   box.appendChild(row)})
 }catch(e){box.textContent="";
  if(e&&e.status===401){await wipe();$("devcard").style.display="none";box.textContent="";newPair();return}
  box.appendChild(el("div","err","ما قدرنا نجيب قائمة الأجهزة."));var rb=el("button","btn s","إعادة المحاولة");rb.onclick=loadDevices;box.appendChild(rb)}}
function confirmSignOut(){$("dt").textContent="تسجيل خروج هالمتصفح؟";$("dd").textContent="رح نمسح المفتاح من هالمتصفح وبتحتاج تربطه من جديد.";$("dyes").textContent="تسجيل خروج";$("dlg").classList.add("show");$("dno").focus()}
$("dno").onclick=function(){$("dlg").classList.remove("show")};
$("dyes").onclick=async function(){$("dlg").classList.remove("show");try{await api.signOut()}catch(e){if(!(e&&e.status===401)){/* keep local session if server failed */ $("devices").prepend(el("div","err","ما انسجل الخروج، جرّب مرة ثانية."));return}}
 await wipe();$("devcard").style.display="none";$("remember").checked=false;newPair()};
document.addEventListener("keydown",function(e){if(e.key==="Escape")$("dlg").classList.remove("show")});
$("renew").onclick=newPair;$("another").onclick=function(){$("devcard").style.display="none";newPair()};
$("copy").onclick=function(){if(!cur)return;var b=this;(navigator.clipboard?navigator.clipboard.writeText(cur.code):Promise.reject()).then(function(){b.textContent="تم النسخ"},function(){b.textContent="انسخ يدويا"});setTimeout(function(){b.textContent="نسخ الرمز"},1800)};
document.addEventListener("visibilitychange",function(){if(!document.hidden&&!approved&&!timer&&!busy&&!S.token)newPair()});
/* ===== boot ===== */
(async function(){$("devcard").style.display="none";
 try{var saved=await Promise.race([idbGet(),new Promise(function(r){setTimeout(function(){r(null)},1500)})]);if(saved&&saved.token){S=saved;$("remember").checked=true;$("qrbox").style.display="none";$("done").classList.add("show");$("doneTx").textContent="هذا المتصفح مربوط";$("devcard").style.display="";loadDevices();return}}catch(e){}
 newPair()})();
