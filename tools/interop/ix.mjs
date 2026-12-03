import { webcrypto as C } from "node:crypto";
import { execSync } from "node:child_process";
import fs from "node:fs";
import { verifyP256, verifyCode } from "/downloads/src/server/qr-pairing-worker/src/util.js";
const b64u = (b) => Buffer.from(b).toString("base64url"), un = (s) => new Uint8Array(Buffer.from(s, "base64url"));
let pass = 0, fail = 0; const ok = (c, m) => { c ? pass++ : fail++; console.log(c ? "PASS" : "FAIL", m); };
const bk = await C.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]);
const bpub = b64u(await C.subtle.exportKey("raw", bk.publicKey));
fs.writeFileSync("/tmp/ix/in.txt", bpub);
console.log(execSync("java -cp /tmp/ix/cls com.instinct.relay.Harness /tmp/ix/in.txt /tmp/ix/out/v.json").toString().trim());
const v = JSON.parse(fs.readFileSync("/tmp/ix/out/v.json", "utf8"));
// 1. page-side unwrap of the phone's wrapped_key (contract: eph_pub(65)||iv(12)||ct+tag, HKDF salt=sid info=instinct-pair-v1, AAD=sid)
const w = un(v.wrapped); ok(w.length === 65 + 12 + 32 + 16, "wrapped_key is 125 bytes (65+12+32+16)");
const eph = await C.subtle.importKey("raw", w.slice(0, 65), { name: "ECDH", namedCurve: "P-256" }, false, []);
const shared = await C.subtle.deriveBits({ name: "ECDH", public: eph }, bk.privateKey, 256);
const hk = await C.subtle.importKey("raw", shared, "HKDF", false, ["deriveKey"]);
const aes = await C.subtle.deriveKey({ name: "HKDF", hash: "SHA-256", salt: new TextEncoder().encode(v.sid), info: new TextEncoder().encode("instinct-pair-v1") }, hk, { name: "AES-GCM", length: 256 }, false, ["decrypt"]);
const pt = new Uint8Array(await C.subtle.decrypt({ name: "AES-GCM", iv: w.slice(65, 77), additionalData: new TextEncoder().encode(v.sid) }, aes, w.slice(77)));
ok(b64u(pt) === v.data_key, "site unwraps the exact data key the phone generated");
// 2. approve signature vs the server's own verifier + its exact message template
const A = v.approve, msg = `approve\n${v.sid}\n${bpub}\n${v.wrapped}\n${A.name}\n${A.secs}\n${A.ts}`;
ok(await verifyP256(v.phone_pub, msg, A.sig), "server verifier accepts the approve signature (raw r||s, Arabic device name)");
ok(!(await verifyP256(v.phone_pub, msg + "x", A.sig)), "server verifier rejects a tampered approve message");
// 3. 300 signatures incl. short r/s padding edge cases, host-bound string
let good = 0; for (const [m, s] of v.sigs) if (await verifyP256(v.phone_pub, m, s)) good++;
ok(good === v.sigs.length, `server verifier accepts all ${v.sigs.length} host-bound signatures (${good})`);
// 4. 8-digit code
const sv = await verifyCode(bpub, v.phone_pub);
ok(sv === v.code && /^\d{8}$/.test(v.code), `verify code matches server formula (${v.code} vs ${sv})`);
console.log(`${pass} passed, ${fail} failed`); process.exit(fail ? 1 : 0);
