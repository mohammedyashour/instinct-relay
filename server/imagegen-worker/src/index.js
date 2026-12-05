// Image generation proxy for Instinct Relay. No secrets: Workers AI is a binding on this account.
// Phone-signed (ECDSA P-256, same scheme as the pairing worker). Caps keep it inside the free daily allowance.
const PER_PHONE_DAY = 15;
const GLOBAL_DAY = 80;
const MODEL = "@cf/black-forest-labs/flux-1-schnell";
const VMODEL = "@cf/moondream/moondream3.1-9B-A2B";
const V_PER_PHONE_DAY = 15;
const V_GLOBAL_DAY = 60;
const enc = new TextEncoder();
const b64uToBytes = (s) => { s = s.replace(/-/g, "+").replace(/_/g, "/"); while (s.length % 4) s += "="; return Uint8Array.from(atob(s), (c) => c.charCodeAt(0)); };
const bytesToB64u = (b) => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const json = (o, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "content-type": "application/json" } });

async function verify(req, bodyBytes, url) {
  const pub = req.headers.get("x-phone-pub") || "", ts = req.headers.get("x-ts") || "", sig = req.headers.get("x-sig") || "";
  if (pub.length !== 87 || !/^\d{12,14}$/.test(ts) || !sig) return null;
  if (Math.abs(Date.now() - Number(ts)) > 300000) return null;
  const hash = bytesToB64u(await crypto.subtle.digest("SHA-256", bodyBytes));
  const msg = `${req.method}\n${url.host}\n${url.pathname}\n${ts}\n${hash}`;
  try {
    const key = await crypto.subtle.importKey("raw", b64uToBytes(pub), { name: "ECDSA", namedCurve: "P-256" }, false, ["verify"]);
    const ok = await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, key, b64uToBytes(sig), enc.encode(msg));
    if (!ok) return null;
    return bytesToB64u(await crypto.subtle.digest("SHA-256", b64uToBytes(pub))).slice(0, 22);
  } catch { return null; }
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (url.pathname === "/health") return json({ ok: true, model: MODEL, vision: VMODEL });
    if (url.pathname === "/vision" && req.method === "POST") return vision(req, env, url);
    if (url.pathname !== "/gen" || req.method !== "POST") return json({ error: "not_found" }, 404);
    const raw = new Uint8Array(await req.arrayBuffer());
    if (raw.length > 4096) return json({ error: "too_large" }, 400);
    const phone = await verify(req, raw, url);
    if (!phone) return json({ error: "unauthorized" }, 401);
    let body; try { body = JSON.parse(new TextDecoder().decode(raw)); } catch { return json({ error: "bad_json" }, 400); }
    const prompt = String(body.prompt || "").trim().slice(0, 600);
    if (!prompt) return json({ error: "empty_prompt" }, 400);
    const day = new Date().toISOString().slice(0, 10);
    const gk = `g:${day}`, pk = `p:${day}:${phone}`;
    const g = Number(await env.KV.get(gk) || 0), p = Number(await env.KV.get(pk) || 0);
    if (p >= PER_PHONE_DAY) return json({ error: "phone_limit", limit: PER_PHONE_DAY }, 429);
    if (g >= GLOBAL_DAY) return json({ error: "daily_cap", limit: GLOBAL_DAY }, 429);
    await env.KV.put(gk, String(g + 1), { expirationTtl: 172800 });
    await env.KV.put(pk, String(p + 1), { expirationTtl: 172800 });
    try {
      const r = await env.AI.run(MODEL, { prompt, steps: 4 });
      if (!r || !r.image) return json({ error: "no_image" }, 502);
      return json({ ok: true, image: r.image, mime: "image/jpeg", model: MODEL, left_today: PER_PHONE_DAY - p - 1 });
    } catch (e) {
      return json({ error: "ai_failed", detail: String(e && e.message || e).slice(0, 200) }, 502);
    }
  },
};

async function vision(req, env, url) {
  const raw = new Uint8Array(await req.arrayBuffer());
  if (raw.length > 1500000) return json({ error: "too_large" }, 400);
  const phone = await verify(req, raw, url);
  if (!phone) return json({ error: "unauthorized" }, 401);
  let body; try { body = JSON.parse(new TextDecoder().decode(raw)); } catch { return json({ error: "bad_json" }, 400); }
  const img = String(body.image || "");
  if (!/^[A-Za-z0-9+/=]+$/.test(img) || img.length < 100) return json({ error: "bad_image" }, 400);
  const question = String(body.prompt || "Describe this image in detail.").trim().slice(0, 400);
  const day = new Date().toISOString().slice(0, 10);
  const gk = `vg:${day}`, pk = `vp:${day}:${phone}`;
  const g = Number(await env.KV.get(gk) || 0), p = Number(await env.KV.get(pk) || 0);
  if (p >= V_PER_PHONE_DAY) return json({ error: "phone_limit", limit: V_PER_PHONE_DAY }, 429);
  if (g >= V_GLOBAL_DAY) return json({ error: "daily_cap", limit: V_GLOBAL_DAY }, 429);
  await env.KV.put(gk, String(g + 1), { expirationTtl: 172800 });
  await env.KV.put(pk, String(p + 1), { expirationTtl: 172800 });
  try {
    const r = await env.AI.run(VMODEL, { task: "query", image: "data:image/jpeg;base64," + img, question, reasoning: false, max_tokens: 400, temperature: 0.2, stream: false });
    const rr = (r && r.result !== undefined) ? r.result : r;
    let text = (typeof rr === "string") ? rr : null;
    if (!text && rr) text = rr.answer || rr.response || rr.caption || rr.text || null;
    if (!text && r && typeof r.text === "function") { try { text = await r.text(); } catch {} }
    if (!text) text = r && (r.answer || r.response || r.caption || r.text);
    if (!text) return json({ error: "no_text", raw: (typeof r) + ":" + Object.prototype.toString.call(r) + ":" + (r ? Object.getOwnPropertyNames(r).join(",") : "") }, 502);
    return json({ ok: true, text: String(text).slice(0, 4000), model: VMODEL, left_today: V_PER_PHONE_DAY - p - 1, usage: (r && r.usage) || null });
  } catch (e) {
    return json({ error: "ai_failed", detail: String(e && e.message || e).slice(0, 300) }, 502);
  }
}
