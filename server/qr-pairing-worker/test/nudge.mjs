import { webcrypto as C, randomBytes } from "node:crypto";
const B = process.env.BASE; const HOST = new URL(B).host; const enc = new TextEncoder(); const b64u = (x) => Buffer.from(x).toString("base64url");
const sha = async (s) => b64u(await C.subtle.digest("SHA-256", enc.encode(s)));
const kp = await C.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
const pub = b64u(await C.subtle.exportKey("raw", kp.publicKey)); const pid = b64u(await C.subtle.digest("SHA-256", Buffer.from(pub, "base64url"))).slice(0, 22);
async function hdr(method, path, body = "") { const ts = String(Date.now()); const sig = b64u(await C.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, kp.privateKey, enc.encode(`${method}\n${HOST}\n${path}\n${ts}\n${await sha(body)}`))); return { "x-phone-pub": pub, "x-ts": ts, "x-sig": sig }; }
const tok = (await (await fetch(B + "/account/assistant-token", { method: "POST", headers: await hdr("POST", "/account/assistant-token") })).json()).assistant_token;
let res = "";
const ws = new WebSocket(B.replace("http", "ws") + "/relay/phone", { headers: await hdr("GET", "/relay/phone") });
const got = new Promise((r) => { ws.onmessage = (e) => r(e.data); setTimeout(() => r("TIMEOUT"), 8000); });
await new Promise((r, j) => { ws.onopen = r; ws.onerror = (e) => j(new Error("upgrade failed")); });
console.log("PASS signed /relay/phone upgrade accepted");
const r = await fetch(`${B}/box/${pid}/cmd`, { method: "POST", headers: { authorization: "Bearer " + tok }, body: JSON.stringify({ frame: b64u(randomBytes(40)) }) });
const seq = (await r.json()).seq; const m = await got;
console.log(m === "!cmd:" + seq ? "PASS" : "FAIL", `nudge received: ${m} (expected !cmd:${seq})`);
// bad signature must not upgrade
const h2 = await hdr("GET", "/relay/phone"); h2["x-sig"] = h2["x-sig"].slice(0, -2) + "AA";
const bad = await new Promise((r) => { const w = new WebSocket(B.replace("http", "ws") + "/relay/phone", { headers: h2 }); w.onopen = () => r("OPENED"); w.onerror = () => r("rejected"); });
console.log(bad === "rejected" ? "PASS" : "FAIL", "tampered signature rejected: " + bad);
await fetch(B + "/account", { method: "DELETE", headers: await hdr("DELETE", "/account") }); ws.close(); process.exit(m === "!cmd:" + seq && bad === "rejected" ? 0 : 1);
