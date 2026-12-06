// Accounts build tests. Usage:
//   node test/accounts.mjs strict  (BIND_CUTOVER=0: enforcement, removed routes, bind auth rejects)
//   node test/accounts.mjs dev     (far-future cutover: grandfather issue works, ws rate limit)
import { webcrypto as C, randomBytes } from "node:crypto";
const B = process.env.BASE; const HOST = new URL(B).host; const MODE = process.argv[2];
const enc = new TextEncoder(); const b64u = (x) => Buffer.from(x).toString("base64url");
const sha = async (s) => b64u(await C.subtle.digest("SHA-256", enc.encode(s)));
let pass = 0, fail = 0; const ok = (c, m) => { c ? pass++ : fail++; console.log(c ? "PASS" : "FAIL", m); };
async function phone() {
  const kp = await C.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const pub = b64u(await C.subtle.exportKey("raw", kp.publicKey));
  const id = b64u(await C.subtle.digest("SHA-256", Buffer.from(pub, "base64url"))).slice(0, 22);
  const hdr = async (method, path, body = "", o = {}) => { const ts = String(o.ts ?? Date.now()); const sig = b64u(await C.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, kp.privateKey, enc.encode(`${method}\n${o.host ?? HOST}\n${o.signPath ?? path}\n${ts}\n${o.bodyHash ?? await sha(body)}`))); return { "x-phone-pub": pub, "x-ts": ts, "x-sig": sig }; };
  const req = async (method, path, body = "", o = {}) => fetch(B + path, { method, body: body || undefined, headers: await hdr(method, path, body, o) });
  const ws = (o = {}) => new Promise(async (res) => { const w = new WebSocket(B.replace("http", "ws") + "/relay/phone", { headers: await hdr("GET", "/relay/phone", "", o) }); w.onopen = () => res({ w, opened: true }); w.onerror = () => res({ opened: false }); });
  return { id, pub, req, ws, hdr };
}
const garbageJwt = b64u(enc.encode(JSON.stringify({ alg: "RS256", kid: "x" }))) + "." + b64u(enc.encode(JSON.stringify({ iss: "x" }))) + "." + b64u(randomBytes(16));

if (MODE === "strict") {
  const P = await phone();
  ok((await P.req("POST", "/account/assistant-token")).status === 403, "strict: new phone token issue refused (403 bind_required)");
  ok((await (await fetch(B + "/account/assistant-token", { method: "POST" })).status) === 401, "strict: unsigned token issue 401");
  ok((await P.req("GET", "/box/me/cmd")).status === 404, "strict: fresh phone /box/me/cmd 404 (no account materialized)");
  ok((await P.req("PUT", "/box/me/push", JSON.stringify({ push_token: "x".repeat(20) }))).status === 404, "strict: fresh phone push PUT 404 (no account materialized)");
  ok(!(await P.ws()).opened, "strict: fresh phone /relay/phone rejected");
  const g = await (await P.req("GET", "/account")).json();
  ok(g.bound === false, "strict: GET /account on fresh phone reads bound:false (read-only, no materialization)");
  ok((await P.req("POST", "/account/bind", JSON.stringify({ id_token: garbageJwt }))).status === 401, "strict: bind with garbage id_token 401");
  ok((await fetch(B + "/account/bind", { method: "POST", body: "{}" })).status === 401, "strict: unsigned bind 401");
  ok((await P.req("POST", "/account/recover", JSON.stringify({ id_token: garbageJwt }))).status === 401, "strict: recover with garbage id_token 401");
  ok((await fetch(B + "/pair/new", { method: "POST" })).status === 404, "removed: /pair/new 404");
  ok((await fetch(B + "/pair/resolve/ABCD2345")).status === 404, "removed: /pair/resolve 404");
  ok((await fetch(B + "/")).status === 404, "removed: / 404 (no pairing page)");
  ok((await fetch(B + "/pairing.html")).status === 404, "removed: /pairing.html 404");
  ok((await fetch(B + "/site/devices", { headers: { authorization: "Bearer x" } })).status === 404, "removed: /site/devices 404");
  ok((await fetch(B + "/relay/site/" + P.id, { headers: { authorization: "Bearer x" } })).status === 404, "removed: /relay/site 404");
  ok((await fetch(B + "/devices")).status === 404, "removed: /devices 404");
  ok((await P.req("POST", "/account/wallet", JSON.stringify({ total: 5, lifetime: 5, updatedAt: 1 }))).status === 403, "strict: wallet on unbound phone 403 account_required");
  ok((await P.req("POST", "/account/wallet", JSON.stringify({ total: -1, lifetime: 5 }))).status === 400, "strict: wallet negative total 400");
  ok((await P.req("POST", "/account/wallet", "not json")).status === 400, "strict: wallet garbage body 400");
  ok((await fetch(B + "/account/wallet", { method: "POST", body: "{}" })).status === 401, "strict: unsigned wallet 401");
} else if (MODE === "dev") {
  const P = await phone();
  const tr = await P.req("POST", "/account/assistant-token");
  ok(tr.status === 200, "dev: grandfathered (pre-cutover) fresh phone still issues a token");
  const s = await P.ws(); ok(s.opened, "dev: socket opens after token issue");
  let closeCode = null; s.w.onclose = (e) => { closeCode = e.code; };
  for (let i = 0; i < 35; i++) s.w.send("x"); // M2: 30 msgs/10s -> close 1008
  await new Promise((r) => setTimeout(r, 1500));
  ok(closeCode === 1008, "dev: ws rate limit closes with 1008 (got " + closeCode + ")");
  await P.req("DELETE", "/account");
} else { console.log("usage: node test/accounts.mjs strict|dev"); process.exit(1); }
console.log(`== ${pass} pass, ${fail} fail`);
process.exit(fail ? 1 : 0);
