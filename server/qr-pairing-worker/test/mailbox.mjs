// Mailbox e2e. Run after wrangler dev: BASE=... node test/mailbox.mjs  (uses its own phone key)
import { webcrypto as C } from "node:crypto";
const B = process.env.BASE || "http://127.0.0.1:8799"; const HOST = new URL(B).host; const enc = new TextEncoder();
const b64u = (x) => Buffer.from(x).toString("base64url"); const sha = async (s) => b64u(await C.subtle.digest("SHA-256", enc.encode(s)));
let pass = 0, fail = 0; const ok = (c, m) => { c ? pass++ : fail++; console.log(c ? "PASS" : "FAIL", m); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const kp = await C.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
const pub = b64u(await C.subtle.exportKey("raw", kp.publicKey)); const pid = (await sha(Buffer.from(pub, "base64url").toString("binary"))).slice(0, 0);
const pidReal = b64u(await C.subtle.digest("SHA-256", Buffer.from(pub, "base64url"))).slice(0, 22);
async function ph(method, path, body = "", extra = {}) {
  const ts = String(Date.now()); const sig = b64u(await C.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, kp.privateKey, enc.encode(`${method}\n${HOST}\n${path}\n${ts}\n${await sha(body)}`)));
  return fetch(B + path + (extra.q || ""), { method, body: body || undefined, headers: { "x-phone-pub": pub, "x-ts": ts, "x-sig": sig, ...(extra.h || {}) } });
}
const as = (tok, method, path, body) => fetch(B + path, { method, body, headers: { authorization: "Bearer " + tok } });
import { randomBytes } from "node:crypto"; const frame = (n) => b64u(randomBytes(n));
let r = await ph("POST", "/account/assistant-token"); const t1 = (await r.json()).assistant_token; ok(r.status === 200 && t1.length >= 40, "phone issues assistant token (shown once)");
r = await as("bad", "POST", `/box/${pidReal}/cmd`, JSON.stringify({ frame: frame(30) })); ok(r.status === 401, "wrong assistant token 401");
r = await as(t1, "POST", `/box/${pidReal}/cmd`, JSON.stringify({ frame: frame(30) })); const c1 = await r.json(); ok(r.status === 200 && c1.seq >= 1, "assistant posts a command frame");
r = await as(t1, "POST", `/box/${pidReal}/cmd`, JSON.stringify({ frame: frame(70000) })); ok(r.status === 400, "frame over 64 KB cap rejected");
r = await as(t1, "POST", `/box/${pidReal}/cmd`, JSON.stringify({ frame: "not base64 !!" })); ok(r.status === 400, "non-base64url frame rejected");
r = await ph("GET", "/box/me/cmd", "", { q: "?after=0" }); const m = await r.json(); ok(m.messages.length === 1 && m.messages[0].seq === c1.seq, "phone fetches command (signed)");
r = await ph("POST", "/box/me/ack", JSON.stringify({ upto: c1.seq })); ok(r.status === 200, "phone acks");
r = await ph("GET", "/box/me/cmd", "", { q: "?after=0" }); ok((await r.json()).messages.length === 0, "acked command is gone");
r = await as(t1, "GET", `/box/${pidReal}/cmdstate`); const cs = await r.json(); ok(r.status === 200 && cs.count === 0, "cmdstate: acked command no longer pending");
r = await as("bad", "GET", `/box/${pidReal}/cmdstate`); ok(r.status === 401, "cmdstate needs the assistant token");
// long poll: start waiting, then post
const t0 = Date.now(); const lp = ph("GET", "/box/me/cmd", "", { q: `?after=${c1.seq}&wait=10` }).then((x) => x.json());
await sleep(500); await as(t1, "POST", `/box/${pidReal}/cmd`, JSON.stringify({ frame: frame(40) })); const lj = await lp;
ok(lj.messages.length === 1 && Date.now() - t0 < 5000, "long-poll returns as soon as a command arrives");
r = await ph("POST", "/box/me/reply", JSON.stringify({ frame: frame(50) })); ok(r.status === 200, "phone posts reply");
r = await as(t1, "GET", `/box/${pidReal}/reply?after=0`); const rj = await r.json(); ok(rj.messages.length === 1, "assistant reads reply");
r = await as(t1, "POST", `/box/${pidReal}/reply/ack`, JSON.stringify({ upto: rj.next })); ok(r.status === 200, "assistant acks reply");
// scope: assistant token cannot touch devices/account
r = await as(t1, "GET", "/devices"); ok(r.status === 404, "/devices removed (assistant gets 404 too)");
r = await as(t1, "DELETE", `/box/${pidReal}/mem`); ok(r.status === 404 || r.status === 401, "assistant cannot delete memory");
// another phone's id with my token
const other = "A".repeat(22); r = await as(t1, "GET", `/box/${other}/mem`); ok(r.status === 401, "token is scoped to its own phone");
// memory
r = await ph("PUT", "/box/me/mem", JSON.stringify({ data: frame(2000) }), { h: { "x-version": "1" } }); ok(r.status === 200, "memory v1 stored");
r = await ph("PUT", "/box/me/mem", JSON.stringify({ data: frame(2000) }), { h: { "x-version": "1" } }); ok(r.status === 409, "stale memory version rejected");
r = await ph("PUT", "/box/me/mem", JSON.stringify({ data: frame(2000) }), { h: { "x-version": "2" } }); ok(r.status === 200, "memory v2 stored");
r = await as(t1, "GET", `/box/${pidReal}/mem`); const mj = await r.json(); ok(mj.version === 2 && mj.data.length > 2000, "assistant reads memory");
// reissue kills old
r = await ph("POST", "/account/assistant-token"); const t2 = (await r.json()).assistant_token;
r = await as(t1, "GET", `/box/${pidReal}/mem`); ok(r.status === 401, "re-issue kills the old token");
r = await as(t2, "GET", `/box/${pidReal}/mem`); ok(r.status === 200, "new token works");
r = await ph("DELETE", "/account/assistant-token"); ok(r.status === 204, "revoke token");
r = await as(t2, "GET", `/box/${pidReal}/mem`); ok(r.status === 401, "revoked token dead");
// assistant per-phone rate limit (60/min)
r = await ph("POST", "/account/assistant-token"); const t3 = (await r.json()).assistant_token; let rl = 0;
for (let i = 0; i < 70; i++) { const x = await as(t3, "GET", `/box/${pidReal}/mem`); if (x.status === 429) rl++; }
ok(rl >= 5, `assistant per-phone rate limit (429 x${rl})`);
// header spoof attempt
r = await fetch(B + "/box/me/cmd", { headers: { "x-phone-id": pidReal } }); ok(r.status === 400 || r.status === 401, "client-supplied internal header never grants phone auth");
// pending cap: fresh minute for the IP limiter
console.log("waiting 62 s for rate windows..."); await sleep(62000);
let full = 0; for (let i = 0; i < 205; i++) { const x = await ph("POST", "/box/me/reply", JSON.stringify({ frame: frame(10) })); if (x.status === 429) full++; }
ok(full >= 4, `pending cap 200/direction (429 x${full})`);
r = await ph("DELETE", "/account"); ok(r.status === 204, "delete-my-data 204");
r = await ph("GET", "/box/me/cmd", "", { q: "?after=0" }); ok(r.status === 404, "wiped phone /box/me/cmd 404 (account gone, M1)");
r = await as(t3, "GET", `/box/${pidReal}/mem`); ok(r.status === 401, "assistant token gone after wipe");
r = await ph("GET", "/devices"); ok(r.status === 404, "/devices removed (browser pairing gone)");
console.log(`\n${pass} passed, ${fail} failed`); process.exit(fail ? 1 : 0);
