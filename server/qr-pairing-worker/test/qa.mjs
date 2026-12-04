// QA verification of /relay/phone, tenant isolation and limits. BASE=<origin> node test/qa.mjs [--limits]
import { webcrypto as C, randomBytes } from "node:crypto";
const B = process.env.BASE; const HOST = new URL(B).host; const enc = new TextEncoder(); const b64u = (x) => Buffer.from(x).toString("base64url");
const sha = async (s) => b64u(await C.subtle.digest("SHA-256", enc.encode(s)));
let pass = 0, fail = 0; const ok = (c, m) => { c ? pass++ : fail++; console.log(c ? "PASS" : "FAIL", m); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function phone() {
  const kp = await C.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const pub = b64u(await C.subtle.exportKey("raw", kp.publicKey)); const id = b64u(await C.subtle.digest("SHA-256", Buffer.from(pub, "base64url"))).slice(0, 22);
  const hdr = async (method, path, body = "", o = {}) => { const ts = String(o.ts ?? Date.now()); const sig = b64u(await C.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, kp.privateKey, enc.encode(`${method}\n${o.host ?? HOST}\n${o.signPath ?? path}\n${ts}\n${o.bodyHash ?? await sha(body)}`))); return { "x-phone-pub": pub, "x-ts": ts, "x-sig": sig }; };
  const req = async (method, path, body = "", o = {}) => fetch(B + path, { method, body: body || undefined, headers: await hdr(method, path, body, o) });
  const ws = (o = {}) => new Promise(async (res) => { const w = new WebSocket(B.replace("http", "ws") + "/relay/phone", { headers: await hdr("GET", "/relay/phone", "", o) }); w.onopen = () => res({ w, opened: true }); w.onerror = () => res({ opened: false }); });
  return { id, pub, req, ws, hdr };
}
const tokOf = async (p) => (await (await p.req("POST", "/account/assistant-token")).json()).assistant_token;
const A = await phone(), Bp = await phone(), N = await phone();
// (2) no mailbox -> upgrade rejected
ok(!(await N.ws()).opened, "(2) phone with no mailbox: /relay/phone upgrade rejected");
const ta = await tokOf(A), tb = await tokOf(Bp);
// (1) signature checks
const good = await A.ws(); ok(good.opened, "(1) valid signed upgrade accepted");
ok(!(await A.ws({ host: "evil.example" })).opened, "(1) wrong Host in signed string rejected");
ok(!(await A.ws({ host: HOST + ":443" })).opened || HOST.includes(":"), "(1) Host with port added to signed string rejected");
ok(!(await A.ws({ signPath: "/relay/phonex" })).opened, "(1) wrong path in signature rejected");
ok(!(await A.ws({ bodyHash: await sha("x") })).opened, "(1) non-empty-body hash rejected");
ok(!(await A.ws({ ts: Date.now() - 120000 })).opened, "(1) old ts (120 s) rejected");
ok(!(await A.ws({ ts: Date.now() + 120000 })).opened, "(1) future ts (+120 s) rejected");
const r401 = await new Promise(async (res) => { const u = new URL(B); const mod = await import(u.protocol === "https:" ? "node:https" : "node:http"); const q = mod.request({ host: u.hostname, port: u.port || (u.protocol === "https:" ? 443 : 80), path: "/relay/phone", method: "GET", headers: { ...(await A.hdr("GET", "/relay/phone", "", { ts: Date.now() - 120000 })), connection: "Upgrade", upgrade: "websocket", "sec-websocket-version": "13", "sec-websocket-key": b64u(randomBytes(16)) } }, (r) => res({ status: r.statusCode })); q.on("upgrade", () => res({ status: 101 })); q.on("error", () => res({ status: 0 })); q.end(); });
ok(r401.status === 401, `(1) old ts returns HTTP 401 (got ${r401.status})`);
// (3) cross tenant
const bsock = await Bp.ws(); const bmsgs = []; bsock.w.onmessage = (e) => bmsgs.push(e.data);
const amsgs = []; good.w.onmessage = (e) => amsgs.push(e.data);
await fetch(`${B}/box/${A.id}/cmd`, { method: "POST", headers: { authorization: "Bearer " + ta }, body: JSON.stringify({ frame: b64u(randomBytes(20)) }) });
await sleep(800); ok(amsgs.length === 1 && bmsgs.length === 0, "(3) nudge for A reaches A's socket only, not B's");
const st = async (r) => r.status;
ok(await st(await fetch(`${B}/box/${Bp.id}/cmd`, { method: "POST", headers: { authorization: "Bearer " + ta }, body: JSON.stringify({ frame: "AAAA" }) })) === 401, "(3) A's assistant token cannot write B's mailbox");
ok(await st(await fetch(`${B}/box/${Bp.id}/reply`, { headers: { authorization: "Bearer " + ta } })) === 401, "(3) A's assistant token cannot read B's replies");
ok(await st(await fetch(`${B}/box/${Bp.id}/mem`, { headers: { authorization: "Bearer " + ta } })) === 401, "(3) A's assistant token cannot read B's memory");
ok(await st(await fetch(`${B}/box/${Bp.id}/cmd`, { method: "POST", headers: await A.hdr("POST", `/box/${Bp.id}/cmd`, "{}"), body: "{}" })) === 401, "(3) A's phone signature is not an assistant credential on B's box");
// A's phone credentials always act on A: /box/me, /devices, /account resolve from A's own key
await A.req("POST", "/box/me/reply", JSON.stringify({ frame: "QUJD" }));
const bReplies = await (await fetch(`${B}/box/${Bp.id}/reply?after=0`, { headers: { authorization: "Bearer " + tb } })).json();
ok(bReplies.messages.length === 0, "(3) A's /box/me/reply landed in A's box, B's box empty");
const hx = await A.hdr("GET", "/account"); hx["x-phone-pub"] = Bp.pub;
ok(await st(await fetch(B + "/account", { headers: hx })) === 401, "(3) A's signature with B's public key rejected");
ok(await st(await fetch(B + "/account", { headers: { ...(await A.hdr("GET", "/account")), "x-phone-id": Bp.id } })) === 400, "(3) forged internal x-phone-id header rejected");
const ok2 = await fetch(B + "/account/assistant-token", { method: "DELETE", headers: await A.hdr("DELETE", "/account/assistant-token") });
ok(ok2.status === 204 && await st(await fetch(`${B}/box/${Bp.id}/mem`, { headers: { authorization: "Bearer " + tb } })) === 404 , "(3) A revoking its token does not touch B's (B token still valid: 404 = no memory, not 401)");
// (2b) deleted phone's open socket is closed
const closed = new Promise((r) => { bsock.w.onclose = (e) => r(e.code); setTimeout(() => r("TIMEOUT"), 5000); });
ok((await Bp.req("DELETE", "/account")).status === 204, "(2) DELETE /account 204");
const cc = await closed; ok(cc === 4002, "(2) deleted phone socket closed, code " + cc);
ok(!(await Bp.ws()).opened, "(2) after deletion, upgrade rejected again (no mailbox)");
ok(await st(await fetch(`${B}/box/${Bp.id}/mem`, { headers: { authorization: "Bearer " + tb } })) === 401, "(2) deleted phone's assistant token dead");
await A.req("DELETE", "/account");
// (4) limits
if (process.argv.includes("--limits")) {
  const L = await phone(); const tl = await tokOf(L); let rl = 0, first = -1;
  for (let i = 0; i < 70; i++) { const x = await fetch(`${B}/box/${L.id}/mem`, { headers: { authorization: "Bearer " + tl } }); if (x.status === 429) { rl++; if (first < 0) first = i; } }
  ok(first >= 55 && first <= 62 && rl >= 8, `(4) assistant limit: first 429 at request #${first + 1} (expected 61), ${rl} blocked of 70`);
  let issued = 0, blocked = 0; for (let i = 0; i < 14; i++) { const q = await phone(); const x = await q.req("POST", "/account/assistant-token"); if (x.status === 200) issued++; else if (x.status === 429) blocked++; }
  ok(blocked >= 3, `(4) token issue limit 10/h/IP: ${issued} issued, ${blocked} blocked (this run already used some of the window)`);
  await L.req("DELETE", "/account");
}
console.log(`\n${pass} passed, ${fail} failed`); process.exit(fail ? 1 : 0);
