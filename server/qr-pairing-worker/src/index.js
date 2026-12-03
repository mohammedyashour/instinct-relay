import { PairSession } from "./pair.js";
import { PhoneAccount } from "./account.js";
import { RateLimiter } from "./limit.js";
import { json, E404, E429, authPhone, E401 } from "./util.js";
export { PairSession, PhoneAccount, RateLimiter };

async function limited(env, key, max, windowS) {
  const stub = env.LIMIT.get(env.LIMIT.idFromName(key));
  const r = await stub.fetch(`https://l/hit?max=${max}&w=${windowS}`);
  return r.status === 429;
}
const SID = /^[A-Za-z0-9_-]{22}$/;

const cors = (req, env, res) => {
  const o = req.headers.get("origin"); const allow = (env.ALLOWED_ORIGIN || "").split(",").filter(Boolean);
  const h = new Headers(res.headers);
  if (o && allow.includes(o)) { h.set("access-control-allow-origin", o); h.set("vary", "origin"); h.set("access-control-allow-headers", "authorization,content-type"); h.set("access-control-allow-methods", "GET,POST,DELETE,OPTIONS"); }
  return res.status === 101 ? res : new Response(res.body, { status: res.status, headers: h, webSocket: res.webSocket });
};
const handle = {
  async fetch(req, env) {
    const url = new URL(req.url);
    const ip = req.headers.get("cf-connecting-ip") || "local";
    const p = url.pathname.split("/").filter(Boolean);
    try {
      if (req.method === "GET" && p[0] === "health") return json({ ok: true });

      if (req.method === "POST" && p[0] === "pair" && p[1] === "new" && p.length === 2) {
        if (await limited(env, "new:" + ip, 10, 60)) return E429(); // 10 sessions/min/IP
        const sid = crypto.getRandomValues(new Uint8Array(16));
        const sidS = btoa(String.fromCharCode(...sid)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
        return env.PAIR.get(env.PAIR.idFromName(sidS)).fetch(new Request("https://p/new?sid=" + sidS + "&o=" + encodeURIComponent(url.origin), { method: "POST", body: await req.text() }));
      }
      if (p[0] === "pair" && SID.test(p[1] || "") && p.length === 3 && (p[2] === "wait" || p[2] === "approve")) {
        if (await limited(env, `${p[2]}:${ip}`, p[2] === "wait" ? 60 : 20, 60)) return E429();
        const body = req.method === "POST" ? await req.text() : "";
        return env.PAIR.get(env.PAIR.idFromName(p[1])).fetch(new Request(`https://p/${p[2]}?sid=${p[1]}`, { method: req.method, body: req.method === "POST" ? body : undefined, headers: req.headers }));
      }
      // Phone-signed account routes: /devices, /devices/{id}, /devices/{id}/sections, /relay/phone
      if (p[0] === "devices" || (p[0] === "relay" && p[1] === "phone")) {
        if (await limited(env, "acct:" + ip, 120, 60)) return E429();
        const isWs = req.headers.get("upgrade") === "websocket";
        const body = isWs || req.method === "GET" || req.method === "DELETE" ? "" : await req.text();
        const who = await authPhone(req, body, url);
        if (!who) return E401();
        const stub = env.ACCOUNT.get(env.ACCOUNT.idFromName(who.phoneId));
        const h = new Headers(req.headers); h.set("x-phone-id", who.phoneId);
        return stub.fetch(new Request(req.url, { method: req.method, headers: h, body: body || undefined }));
      }
      // Site (browser, Bearer device token): list linked devices, sign out itself. Revoking OTHER devices is phone-only.
      if (p[0] === "site" && p[1] === "devices" && p.length <= 3) {
        if (await limited(env, "sitedev:" + ip, 60, 60)) return E429();
        const tok = (req.headers.get("authorization") || "").replace(/^Bearer /, "");
        if (!tok) return E401();
        const pid = req.headers.get("x-phone-id-hint") || url.searchParams.get("phone");
        if (!pid) return E401();
        return env.ACCOUNT.get(env.ACCOUNT.idFromName(pid)).fetch(req);
      }
      // Site relay: /relay/site/{phoneId} with Authorization: Bearer <device token>  (or ?t= for browsers' WebSocket)
      if (p[0] === "relay" && p[1] === "site" && p[2] && p.length === 3) {
        if (await limited(env, "site:" + ip, 60, 60)) return E429();
        const stub = env.ACCOUNT.get(env.ACCOUNT.idFromName(p[2]));
        return stub.fetch(req);
      }
    } catch { return E404(); }
    return E404();
  },
};
export default {
  async fetch(req, env) {
    if (req.method === "OPTIONS") return cors(req, env, new Response(null, { status: 204 }));
    return cors(req, env, await handle.fetch(req, env));
  },
};
