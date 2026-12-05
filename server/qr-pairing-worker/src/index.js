import { PairSession } from "./pair.js"; // legacy browser pairing: no routes remain; class stays exported for the DO binding
import { PhoneAccount } from "./account.js";
import { RateLimiter, CodeIndex } from "./limit.js"; // CodeIndex likewise unused by routes
import { UidIndex } from "./uid.js";
import { json, E404, E429, authPhone, E401, E400, readText, PHONE_ID } from "./util.js";
export { PairSession, PhoneAccount, RateLimiter, CodeIndex, UidIndex };
// IPv6 -> first 4 groups (/64), with "::" expanded first (2001:db8::1 -> 2001:0db8:0000:0000).
export function v6prefix(ip) {
  try {
    ip = ip.split("%")[0].toLowerCase();
    const [h, t] = ip.includes("::") ? ip.split("::") : [ip, null];
    const hg = h ? h.split(":") : [], tg = t ? t.split(":") : [];
    const g = t === null ? hg : [...hg, ...Array(Math.max(0, 8 - hg.length - tg.length)).fill("0"), ...tg];
    return g.slice(0, 4).map((x) => x.padStart(4, "0")).join(":") + "::/64";
  } catch { return ip; }
}
async function limited(env, key, max, windowS) {
  const stub = env.LIMIT.get(env.LIMIT.idFromName(key));
  const r = await stub.fetch(`https://l/hit?max=${max}&w=${windowS}`);
  return r.status === 429;
}

const cors = (req, env, res) => {
  const o = req.headers.get("origin"); const allow = (env.ALLOWED_ORIGIN || "").split(",").filter(Boolean);
  const h = new Headers(res.headers);
  if (o && allow.includes(o)) { h.set("access-control-allow-origin", o); h.set("vary", "origin"); h.set("access-control-allow-headers", "authorization,content-type,x-wait-secret"); h.set("access-control-allow-methods", "GET,POST,DELETE,OPTIONS"); }
  return res.status === 101 ? res : new Response(res.body, { status: res.status, headers: h, webSocket: res.webSocket });
};
const handle = {
  async fetch(req, env) {
    const url = new URL(req.url);
    let ip = req.headers.get("cf-connecting-ip") || "local";
    if (ip.includes(":")) ip = v6prefix(ip);
    const p = url.pathname.split("/").filter(Boolean);
    if (req.headers.has("x-phone-id")) return E400(); // internal header: never trusted from clients
    try {
      // Accounts build: browser pairing is gone. /, /pairing.html, /pair/*, /site/*, /relay/site/* all 404.
      // Unlisted APK download: /dl/<random token>/instinct-relay.apk (token is the access control; noindex)
      if ((req.method === "GET" || req.method === "HEAD") && p[0] === "dl" && p.length === 3 && /^[A-Za-z0-9_-]{16,32}$/.test(p[1]) && p[2] === "instinct-relay.apk") {
        const a = await env.ASSETS.fetch(req);
        if (!a.ok && a.status !== 206) return E404();
        const h = new Headers(a.headers);
        h.set("content-type", "application/vnd.android.package-archive"); h.set("content-disposition", 'attachment; filename="instinct-relay.apk"');
        h.set("x-robots-tag", "noindex, nofollow"); h.set("cache-control", "private, no-store"); h.set("x-content-type-options", "nosniff");
        return new Response(a.body, { status: a.status, headers: h });
      }
      if (req.method === "GET" && p[0] === "health") return json({ ok: true });

      // Phone-signed account routes: /account/*, /box/me/*, /relay/phone
      if (p[0] === "account" || (p[0] === "box" && p[1] === "me") || (p[0] === "relay" && p[1] === "phone")) {
        if (p[0] === "account" && p[1] === "assistant-token" && p[2] !== "confirm" && req.method === "POST" && (await limited(env, "tok:" + ip, 30, 3600))) return E429();
        if (p[0] === "account" && (p[1] === "bind" || p[1] === "recover") && (await limited(env, "bind:" + ip, 20, 60))) return E429();
        if (await limited(env, "acct:" + ip, 300, 60)) return E429();
        const isWs = req.headers.get("upgrade") === "websocket";
        const body = isWs || req.method === "GET" || req.method === "DELETE" ? "" : await readText(req, p[0] === "box" ? 1100000 : 12288);
        const who = await authPhone(req, body, url);
        if (!who) return E401();
        const stub = env.ACCOUNT.get(env.ACCOUNT.idFromName(who.phoneId));
        const h = new Headers(req.headers); h.set("x-phone-id", who.phoneId);
        if (isWs) return stub.fetch(new Request(req, { headers: h })); // keep the upgrade request intact so close frames propagate
        return stub.fetch(new Request(req.url, { method: req.method, headers: h, body: body || undefined }));
      }
      // Assistant side of the mailbox (Bearer assistant token, scoped to this phone only)
      if (p[0] === "box" && PHONE_ID.test(p[1] || "") && ["cmd", "reply", "mem", "cmdstate", "tokenaudit"].includes(p[2])) {
        if (await limited(env, "box:" + ip, 300, 60)) return E429();
        return env.ACCOUNT.get(env.ACCOUNT.idFromName(p[1])).fetch(req);
      }
    } catch { return E400(); }
    return E404();
  },
};
export default {
  async fetch(req, env) {
    if (req.method === "OPTIONS") return cors(req, env, new Response(null, { status: 204 }));
    return cors(req, env, await handle.fetch(req, env));
  },
};
