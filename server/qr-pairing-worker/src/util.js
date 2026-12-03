const enc = new TextEncoder();
export const b64u = {
  enc(buf) { const b = new Uint8Array(buf); let s = ""; for (const x of b) s += String.fromCharCode(x); return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, ""); },
  dec(str) { const s = atob(str.replace(/-/g, "+").replace(/_/g, "/")); const o = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) o[i] = s.charCodeAt(i); return o; },
};
export const rand = (n) => b64u.enc(crypto.getRandomValues(new Uint8Array(n)));
export async function sha256(data) { return b64u.enc(await crypto.subtle.digest("SHA-256", typeof data === "string" ? enc.encode(data) : data)); }
export const json = (obj, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });
// Uniform error replies: one body per class, never says WHY (unknown / expired / burned / bad sig all look the same).
export const E404 = () => json({ error: "invalid" }, 404);
export const E401 = () => json({ error: "unauthorized" }, 401);
export const E429 = () => json({ error: "slow_down" }, 429);
export const E400 = () => json({ error: "bad_request" }, 400);
export async function verifyP256(pubB64u, message, sigB64u) {
  try {
    const pub = b64u.dec(pubB64u);
    if (pub.length !== 65 || pub[0] !== 4) return false; // uncompressed point
    const key = await crypto.subtle.importKey("raw", pub, { name: "ECDSA", namedCurve: "P-256" }, false, ["verify"]);
    return await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, key, (() => { const g = b64u.dec(sigB64u); return g.length === 64 ? g : new Uint8Array(0); })(), enc.encode(message));
  } catch { return false; }
}
export const phoneIdOf = (pubB64u) => sha256(b64u.dec(pubB64u)).then((h) => h.slice(0, 22));
export function ctEq(a, b) { if (a.length !== b.length) return false; let d = 0; for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i); return d === 0; }
export async function readJson(req, max = 8192) {
  const t = await req.text(); if (t.length > max) throw new Error("big"); return t ? JSON.parse(t) : {};
}
// Signed request: phone signs "METHOD\nPATH\nTS\nSHA256(body)" with its ECDSA P-256 key.
// Headers: x-phone-pub, x-ts (ms), x-sig. Window 60 s. Returns {phoneId, pub} or null.
export async function authPhone(req, bodyText, url) {
  const pub = req.headers.get("x-phone-pub"), ts = req.headers.get("x-ts"), sig = req.headers.get("x-sig");
  if (!pub || !ts || !sig) return null;
  if (Math.abs(Date.now() - Number(ts)) > 60000) return null;
  const msg = `${req.method}\n${url.pathname}\n${ts}\n${await sha256(bodyText)}`;
  if (!(await verifyP256(pub, msg, sig))) return null;
  return { pub, phoneId: await phoneIdOf(pub) };
}
