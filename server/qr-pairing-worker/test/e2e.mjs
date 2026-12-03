// Run: npx wrangler dev --port 8799 (in another shell), then: node test/e2e.mjs
import { webcrypto as C } from "node:crypto";
const B = process.env.BASE || "http://127.0.0.1:8799";
const enc = new TextEncoder();
const b64u = (buf) => Buffer.from(buf).toString("base64url");
const sha = async (s) => b64u(await C.subtle.digest("SHA-256", enc.encode(s)));
let pass = 0, fail = 0;
const ok = (c, m) => { if (c) { pass++; console.log("PASS", m); } else { fail++; console.log("FAIL", m); } };
const kp = await C.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
const pub = b64u(await C.subtle.exportKey("raw", kp.publicKey));
const HOST = new URL(B).host;
const sign = async (m) => b64u(await C.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, kp.privateKey, enc.encode(m)));
const f = (path, o = {}) => fetch(B + path, o);
async function signed(method, path, body = "") {
  const ts = String(Date.now());
  const sig = await sign(`${method}\n${HOST}\n${path}\n${ts}\n${await sha(body)}`);
  return f(path, { method, body: body || undefined, headers: { "x-phone-pub": pub, "x-ts": ts, "x-sig": sig } });
}
const secret = b64u(C.getRandomValues(new Uint8Array(16))); const wh = await sha(secret); const WS = { "x-wait-secret": secret };
async function newSession() {
  const r = await f("/pair/new", { method: "POST", body: JSON.stringify({ browser_pub: b64u(C.getRandomValues(new Uint8Array(65))) }) });
  return { r, j: await r.json() };
}
async function approveBody(sid, browser_pub, tamper) {
  const ts = String(Date.now()), wrapped_key = b64u(C.getRandomValues(new Uint8Array(80))), device_name = "Chrome on laptop";
  const sig = await sign(`approve\n${sid}\n${browser_pub}\n${wrapped_key}\n${device_name}\nrelay,chat\n${ts}`);
  return JSON.stringify({ phone_pub: pub, sections: ["relay","chat"], wrapped_key: tamper ? wrapped_key + "x" : wrapped_key, device_name, ts, sig });
}
// 1. happy path
const bpub = b64u(C.getRandomValues(new Uint8Array(65)));
{ const bad = await f("/pair/new", { method: "POST", body: JSON.stringify({ browser_pub: "abc", wait_hash: wh }) }); ok(bad.status === 400, "invalid browser_pub format rejected at /pair/new"); }
let r = await f("/pair/new", { method: "POST", body: JSON.stringify({ browser_pub: bpub, wait_hash: wh, sections: ["relay","chat"] }) });
const s1 = await r.json();
ok(r.status === 200 && s1.sid.length === 22 && s1.ttl_seconds === 120 && s1.qr_payload.startsWith("instinctpair://v1?") && s1.expires_at.includes("T") && s1.code.length === 8, "pair/new returns sid+exp, no secret");
r = await f(`/pair/${s1.sid}/wait`); ok(r.status === 404, "wait WITHOUT secret (QR holder) rejected");
r = await f(`/pair/${s1.sid}/wait`, { headers: { "x-wait-secret": "A".repeat(30) } }); ok(r.status === 404, "wait with wrong secret rejected");
const waitP = f(`/pair/${s1.sid}/wait`, { headers: WS }).then((x) => x.json());
await new Promise((x) => setTimeout(x, 300));
r = await f(`/pair/${s1.sid}/approve`, { method: "POST", body: await approveBody(s1.sid, bpub, true) });
ok(r.status === 401, "tampered approve body rejected (signature bound to wrapped key)");
r = await f(`/pair/${s1.sid}/approve`, { method: "POST", body: await approveBody(s1.sid, bpub) });
ok(r.status === 200, "valid signed approve accepted");
const got = await waitP;
ok(got.status === "approved" && got.device_token?.length >= 40 && got.wrapped_key && got.device.name, "waiting site receives device token + wrapped key");
const vc = got.verify_code; ok(/^\d{8}$/.test(vc) && got.phone_pub === pub, "verify_code 8 digits + phone_pub returned");
r = await f(`/pair/${s1.sid}/wait`, { headers: WS }); ok(r.status === 404, "session consumed: second wait is uniform 404");
r = await f(`/pair/${s1.sid}/approve`, { method: "POST", body: await approveBody(s1.sid, bpub) }); ok(r.status === 404, "single use: re-approve after burn is 404");
// 2. devices
r = await signed("GET", "/devices"); let dj = await r.json();
ok(r.status === 200 && dj.devices.length === 1 && dj.devices[0].sections.join() === "relay,chat" && dj.devices[0].created_at.includes("T") && !JSON.stringify(dj).includes(got.device_token), "GET /devices lists device, default sections as approved (relay,chat), no token leaked");
r = await f("/devices"); ok(r.status === 401, "unsigned /devices is 401");
// 3. relay: site + phone sockets, ciphertext only, sections gate
const phoneId = got.phone_id, dev = got.device.id;
const wsurl = B.replace("http", "ws");
const open = (url, headers, protos) => new Promise((res, rej) => { const w = new WebSocket(url, headers ? { headers } : protos); w.onopen = () => res(w); w.onerror = rej; });
const ts = String(Date.now()); const rp = "/relay/phone";
const psig = await sign(`GET\n${HOST}\n${rp}\n${ts}\n${await sha("")}`);
const phoneWs = await open(wsurl + rp, { "x-phone-pub": pub, "x-ts": ts, "x-sig": psig });
const siteWs = await open(`${wsurl}/relay/site/${phoneId}`, undefined, ["instinct.v1", "bearer." + got.device_token]);
const inbox = (w) => { const a = []; w.onmessage = (e) => a.push(e.data); return a; };
const pi = inbox(phoneWs), si = inbox(siteWs);
siteWs.send("whoever:chat:CIPHERTEXT1");
await new Promise((x) => setTimeout(x, 300));
ok(pi[0] === `${dev}:chat:CIPHERTEXT1`, "site->phone forwarded, deviceId forced to the authenticated one");
siteWs.send("x:health:SECRET");
await new Promise((x) => setTimeout(x, 300));
ok(pi.length === 1, "health section dropped while not opted in");
r = await signed("PUT", `/devices/${dev}/sections`, JSON.stringify({ sections: ["relay","chat","health"] }));
siteWs.send("x:health:H2"); await new Promise((x) => setTimeout(x, 300));
ok(pi[1] === `${dev}:health:H2`, "health flows after phone opt-in");
phoneWs.send(`${dev}:chat:REPLY`); await new Promise((x) => setTimeout(x, 300));
ok(si[0] === "chat:REPLY", "phone->site forwarded");
r = await f(`/site/devices?phone=${phoneId}`, { headers: { authorization: `Bearer ${got.device_token}` } });
const sd = await r.json(); ok(r.status === 200 && sd.self === dev && sd.devices[0].last_seen, "site lists devices incl. last_seen ISO");
r = await f(`/site/devices/other?phone=${phoneId}`, { method: "DELETE", headers: { authorization: `Bearer ${got.device_token}` } }); ok(r.status === 404, "site cannot revoke other devices");
r = await f("/pair/new", { method: "OPTIONS", headers: { origin: "https://evil.example" } }); ok(!r.headers.get("access-control-allow-origin"), "CORS not granted to unlisted origin");
// 4. bad token + revoke
try { await open(`${wsurl}/relay/site/${phoneId}`, undefined, ["instinct.v1", "bearer.nope"]); ok(false, "bad token rejected"); } catch { ok(true, "bad token rejected"); }
const closed = new Promise((res) => (siteWs.onclose = (e) => res(e.code)));
r = await signed("DELETE", `/devices/${dev}`); ok(r.status === 204, "DELETE /devices/{id} ok");
ok((await Promise.race([closed, new Promise((x) => setTimeout(() => x(0), 2000))])) === 4001, "live site socket kicked on revoke");
try { await open(`${wsurl}/relay/site/${phoneId}`, undefined, ["instinct.v1", "bearer." + got.device_token]); ok(false, "revoked token rejected"); } catch { ok(true, "revoked token rejected"); }
r = await signed("GET", "/devices"); ok((await r.json()).devices.length === 0, "device gone from list");
// 5. uniform errors + rate limit
const e1 = await (await f("/pair/AAAAAAAAAAAAAAAAAAAAAA/wait", { headers: WS })).text();
const e2 = await (await f(`/pair/${s1.sid}/wait`, { headers: WS })).text();
ok(e1 === e2, "unknown vs consumed session: identical error body");
// page + CSP
r = await f("/"); const csp = r.headers.get("content-security-policy") || ""; const html = await r.text();
ok(r.status === 200 && html.includes("<html") && csp.includes("default-src 'none'") && /script-src 'sha256-/.test(csp) && !/script-src[^;]*unsafe/.test(csp) && csp.includes("connect-src 'self'") && r.headers.get("referrer-policy") === "no-referrer", "page served same-origin with strict CSP (hash-only scripts)");
// extra: security fixes
r = await f("/pair/new", { method: "POST", body: "x".repeat(5000) }); ok(r.status === 400, "oversized body rejected up front");
{ const x = await (await f("/pair/new", { method: "POST", body: JSON.stringify({ browser_pub: bpub, wait_hash: wh }) })).json();
  const bodies = await Promise.all([approveBody(x.sid, bpub), approveBody(x.sid, bpub), approveBody(x.sid, bpub)]);
  // approveBody signs sections relay,chat but session requested relay only: fine, phone decides
  const rs = await Promise.all(bodies.map((b) => f(`/pair/${x.sid}/approve`, { method: "POST", body: b })));
  ok(rs.filter((q) => q.status === 200).length === 1, "3 concurrent approves: exactly one wins"); }
{ const x = await (await f("/pair/new", { method: "POST", body: JSON.stringify({ browser_pub: bpub, wait_hash: wh }) })).json();
  const b = JSON.parse(await approveBody(x.sid, bpub)); b.ts = "NaN";
  r = await f(`/pair/${x.sid}/approve`, { method: "POST", body: JSON.stringify(b) }); ok(r.status === 401, "NaN ts rejected"); }
r = await f("/relay/site/not-a-valid-id"); ok(r.status === 404 || r.status === 400, "malformed phone id rejected before DO lookup");
{ // signature with wrong host must fail
  const ts2 = String(Date.now()); const sg = await sign(`GET\nevil.example\n/devices\n${ts2}\n${await sha("")}`);
  r = await f("/devices", { headers: { "x-phone-pub": pub, "x-ts": ts2, "x-sig": sg } }); ok(r.status === 401, "signature bound to Host"); }
// revoke-all: pair a fresh device then DELETE /devices
{ const x = await (await f("/pair/new", { method: "POST", body: JSON.stringify({ browser_pub: bpub, wait_hash: wh }) })).json();
  await f(`/pair/${x.sid}/approve`, { method: "POST", body: await approveBody(x.sid, bpub) });
  r = await signed("GET", "/devices"); ok((await r.json()).devices.length >= 1, "new device present");
  r = await signed("DELETE", "/devices"); ok(r.status === 204, "revoke-all 204");
  r = await signed("GET", "/devices"); ok((await r.json()).devices.length === 0, "revoke-all leaves none"); }
{ const x = await (await f("/pair/new", { method: "POST", body: JSON.stringify({ browser_pub: bpub, wait_hash: wh }) })).json();
  ok(/^[A-HJ-NP-Z2-9]{8}$/.test(x.code), "short 8-char manual code");
  r = await f(`/pair/resolve/${x.code.toLowerCase()}`); const rj = await r.json(); ok(r.status === 200 && rj.sid === x.sid && rj.browser_pub === bpub, "phone resolves short code -> sid + browser_pub");
  r = await f("/pair/resolve/AAAAAAAA"); ok(r.status === 404, "unknown code 404"); }
let lim = 0; for (let i = 0; i < 14; i++) { const x = await f("/pair/new", { method: "POST", body: JSON.stringify({ browser_pub: bpub, wait_hash: wh }) }); if (x.status === 429) lim++; }
ok(lim >= 3, `rate limit on /pair/new per IP (429 x${lim})`);
console.log(`\n${pass} passed, ${fail} failed`); process.exit(fail ? 1 : 0);
