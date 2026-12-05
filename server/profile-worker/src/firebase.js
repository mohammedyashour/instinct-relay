// Firebase ID token verification, no SDK: Google's JWKS for securetoken, cached per isolate.
// Enforces: alg RS256 with a known kid, iss/aud == project, exp/iat, auth_time not in the future,
// non-empty sub, provider google.com or password, email_verified for password accounts.
// The id_token itself is never stored; only uid (sub) + email reach storage.
const JWK_URL = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";
let cache = { keys: null, exp: 0 };

async function keys() {
  const now = Date.now();
  if (cache.keys && cache.exp > now) return cache.keys;
  const r = await fetch(JWK_URL);
  if (!r.ok) throw new Error("jwk fetch " + r.status);
  const cc = r.headers.get("cache-control") || ""; const m = /max-age=(\d+)/.exec(cc);
  const jwks = await r.json();
  const out = new Map();
  for (const k of jwks.keys || []) {
    if (k.kty === "RSA" && k.kid) out.set(k.kid, await crypto.subtle.importKey("jwk", k, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]));
  }
  cache = { keys: out, exp: now + Math.min(Number(m ? m[1] : 3600), 21600) * 1000 };
  return out;
}

const b64uJson = (s) => JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0))));

// Returns { uid, email } on success, "email_not_verified" for unverified password accounts, null otherwise.
export async function verifyIdToken(idToken, project) {
  try {
    if (typeof idToken !== "string" || idToken.length > 8192) return null;
    const parts = idToken.split(".");
    if (parts.length !== 3) return null;
    const header = b64uJson(parts[0]), payload = b64uJson(parts[1]);
    if (header.alg !== "RS256" || !header.kid) return null;
    const ks = await keys();
    const key = ks.get(header.kid);
    if (!key) return null;
    const enc = new TextEncoder();
    const sig = Uint8Array.from(atob(parts[2].replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
    if (!(await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, sig, enc.encode(parts[0] + "." + parts[1])))) return null;
    const now = Math.floor(Date.now() / 1000);
    if (payload.iss !== `https://securetoken.google.com/${project}`) return null;
    if (payload.aud !== project) return null;
    if (!payload.exp || payload.exp <= now) return null;
    if (!payload.iat || payload.iat > now + 60) return null; // 60 s future skew
    if (payload.auth_time && payload.auth_time > now + 60) return null;
    if (typeof payload.sub !== "string" || !payload.sub.length || payload.sub.length > 128) return null;
    const provider = payload.firebase && payload.firebase.sign_in_provider;
    if (provider !== "google.com" && provider !== "password") return null;
    if (provider === "password" && payload.email_verified !== true) return "email_not_verified";
    return { uid: payload.sub, email: typeof payload.email === "string" ? payload.email.slice(0, 320) : "" };
  } catch { return null; }
}
