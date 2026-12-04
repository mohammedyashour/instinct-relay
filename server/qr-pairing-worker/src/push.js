// FCM HTTP v1 push: data-only high-priority nudges so a closed app wakes and fetches its box.
// Service account JSON arrives as the Worker secret FCM_SA_JSON (never in code, chat or files).
// No SDK: RS256 JWT -> Google OAuth access token, cached in DO storage; then messages:send.
const enc = new TextEncoder();
const b64u = (b) => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const b64uStr = (s) => b64u(enc.encode(s));

function pemToDer(pem) {
  const b64 = pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0)).buffer;
}

async function accessToken(acct, sa) {
  const cached = await acct.ctx.storage.get("fcm_oauth");
  if (cached && cached.exp > Date.now() + 60000) return cached.token;
  const key = await crypto.subtle.importKey("pkcs8", pemToDer(sa.private_key), { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const now = Math.floor(Date.now() / 1000);
  const jwt = b64uStr(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." +
    b64uStr(JSON.stringify({ iss: sa.client_email, scope: "https://www.googleapis.com/auth/firebase.messaging", aud: sa.token_uri || "https://oauth2.googleapis.com/token", iat: now, exp: now + 3600 }));
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, enc.encode(jwt));
  const r = await fetch(sa.token_uri || "https://oauth2.googleapis.com/token", {
    method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" },
    body: "grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion=" + jwt + "." + b64u(sig),
  });
  if (!r.ok) throw new Error("fcm oauth " + r.status);
  const j = await r.json();
  await acct.ctx.storage.put("fcm_oauth", { token: j.access_token, exp: Date.now() + (j.expires_in || 3600) * 1000 });
  return j.access_token;
}

// Best-effort nudge. Returns "sent" | "dead" (token unregistered -> caller deletes it) | "skip" | throws nothing.
export async function pushCmdNudge(acct, seq) {
  const raw = acct.env.FCM_SA_JSON;
  if (!raw) return "skip"; // secret not configured: WebSocket nudge path still applies
  const fcm = await acct.ctx.storage.get("fcm");
  if (!fcm || !fcm.token) return "skip";
  try {
    const sa = JSON.parse(raw);
    const tok = await accessToken(acct, sa);
    const r = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
      method: "POST", headers: { authorization: "Bearer " + tok, "content-type": "application/json" },
      body: JSON.stringify({ message: { token: fcm.token, data: { type: "cmd_nudge", seq: String(seq) }, android: { priority: "HIGH" } } }),
    });
    if (r.ok) { await acct.ctx.storage.put("fcm", { ...fcm, ts: Date.now() }); return "sent"; }
    const body = await r.text().catch(() => "");
    if (r.status === 404 || (r.status === 400 && body.includes("UNREGISTERED"))) {
      await acct.ctx.storage.delete("fcm"); // dead token: stop trying until the app re-registers
      console.log("fcm token dead, deleted");
      return "dead";
    }
    console.log("fcm send failed", r.status, body.slice(0, 200));
    return "fail";
  } catch (e) { console.log("fcm error", String(e).slice(0, 120)); return "fail"; }
}
