// Per-account profile backup for Instinct Relay. Auth: Firebase ID token (Bearer). One small JSON per uid in KV.
// Stores only what the profile page collects: name, country, birth date, religion. No tokens or secrets.
import { verifyIdToken } from "./firebase.js";
const json = (o, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { "content-type": "application/json", "cache-control": "no-store" } });
const clip = (v, n) => String(v == null ? "" : v).replace(/[\u0000-\u001f]/g, " ").trim().slice(0, n);

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (url.pathname === "/health") return json({ ok: true });
    if (url.pathname !== "/profile") return json({ error: "not_found" }, 404);
    const auth = req.headers.get("authorization") || "";
    const v = await verifyIdToken(auth.startsWith("Bearer ") ? auth.slice(7) : "", env.FIREBASE_PROJECT);
    if (!v || v === "email_not_verified") return json({ error: "unauthorized" }, 401);
    const key = "u:" + v.uid;
    if (req.method === "GET") {
      const raw = await env.KV.get(key);
      return json({ profile: raw ? JSON.parse(raw) : null });
    }
    if (req.method === "PUT") {
      const text = await req.text();
      if (text.length > 4096) return json({ error: "too_large" }, 400);
      let b; try { b = JSON.parse(text); } catch { return json({ error: "bad_json" }, 400); }
      const p = { name: clip(b.name, 80), country: clip(b.country, 60), birthDate: clip(b.birthDate, 12), religion: b.religion === "christian" ? "christian" : "muslim", updated: Date.now() };
      await env.KV.put(key, JSON.stringify(p));
      return json({ ok: true });
    }
    if (req.method === "DELETE") { await env.KV.delete(key); return json({ ok: true }); }
    return json({ error: "method" }, 405);
  },
};
