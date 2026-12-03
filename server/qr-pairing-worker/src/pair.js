import { DurableObject } from "cloudflare:workers";
import { json, E404, E401, E400, rand, sha256, readJson, verifyP256, phoneIdOf, b64u, ctEq, isTs, verifyCode } from "./util.js";

const TTL_MS = 120000;
const SECTIONS = ["relay", "chat", "health", "memory"];
const cleanSections = (x) => Array.isArray(x) && x.every((s) => SECTIONS.includes(s)) ? [...new Set(["relay", ...x])] : null;
const WAIT_MS = 25000; // long-poll; site re-issues until exp
// State machine: pending -> approved -> (consumed = deleted). Single use, burned on first approval.
export class PairSession extends DurableObject {
  waiters = [];
  async fetch(req) {
    const u = new URL(req.url); const path = u.pathname.slice(1);
    if (path === "new") return this.create(req, u.searchParams.get("sid"), u.searchParams.get("o"));
    const s = await this.ctx.storage.get("s");
    if (!s || Date.now() > s.exp) { await this.ctx.storage.deleteAll(); return E404(); }
    if (path === "info") return json({ sid: s.sid, browser_pub: s.browser_pub, requested_sections: s.requested });
    if (path === "wait") {
      const sec = req.headers.get("x-wait-secret") || ""; // secret never appears in the QR; only its hash is stored
      if (sec.length < 22 || sec.length > 64 || !ctEq(await sha256(sec), s.wait_hash)) return E404();
      return this.wait(s);
    }
    if (path === "approve") return this.approve(req, s);
    return E404();
  }
  async create(req, sid, origin) {
    let b; try { b = await readJson(req, 512); } catch { return E400(); }
    // Browser public key (any opaque b64url, e.g. 65-byte P-256 or 32-byte X25519) is bound to the session.
    if (typeof b.browser_pub !== "string" || !/^[A-Za-z0-9_-]{87}$/.test(b.browser_pub)) return E400(); // raw 65-byte P-256 point
    if (typeof b.wait_hash !== "string" || !/^[A-Za-z0-9_-]{43}$/.test(b.wait_hash)) return E400(); // b64u SHA-256 of a 16+ byte random secret
    const requested = b.sections === undefined ? ["relay"] : cleanSections(b.sections);
    if (!requested) return E400();
    const exp = Date.now() + TTL_MS;
    await this.ctx.storage.put("s", { sid, exp, st: "pending", browser_pub: b.browser_pub, wait_hash: b.wait_hash, requested });
    await this.ctx.storage.setAlarm(exp + 5000);
    const qr_payload = `instinctpair://v1?s=${encodeURIComponent(origin)}&sid=${sid}&k=${b.browser_pub}`;
    return json({ sid, code: sid, qr_payload, ttl_seconds: TTL_MS / 1000, expires_at: new Date(exp).toISOString(), exp, requested_sections: requested });
  }
  async wait(s) {
    if (s.st === "approved") return this.deliver(s);
    // park until approval, timeout, or expiry
    const left = Math.min(WAIT_MS, s.exp - Date.now());
    const res = await new Promise((resolve) => {
      const t = setTimeout(() => { this.waiters = this.waiters.filter((w) => w !== fn); resolve(null); }, left);
      const fn = (r) => { clearTimeout(t); resolve(r); };
      this.waiters.push(fn);
    });
    if (!res) { const s2 = await this.ctx.storage.get("s"); return json({ status: s2 && Date.now() < s2.exp ? "waiting" : "expired" }); }
    return this.deliver(res);
  }
  async deliver(s) {
    const cur = await this.ctx.storage.get("s");
    if (!cur || cur.st !== "approved") return json({ status: "expired" }); // already consumed by another waiter
    await this.ctx.storage.deleteAll(); // consume: one delivery, ever
    return json({ status: "approved", device: { id: cur.device_id, name: cur.device_name, sections: cur.sections }, device_token: cur.token, phone_id: cur.phone_id, phone_pub: cur.phone_pub, verify_code: await verifyCode(cur.browser_pub, cur.phone_pub), wrapped_key: cur.wrapped_key });
  }
  async approve(req, s) {
    if (s.st !== "pending" || this.approving) return E404();
    this.approving = true; // synchronous claim: concurrent approves cannot both pass the awaits below
    try { return await this.approve2(req, s); } finally { this.approving = false; }
  }
  async approve2(req, s) {
    let b; try { b = await readJson(req, 4096); } catch { return E400(); }
    const { phone_pub, wrapped_key, device_name, ts, sig } = b;
    const sections = b.sections === undefined ? ["relay"] : cleanSections(b.sections);
    if (!sections) return E400();
    if ([phone_pub, wrapped_key, device_name, ts, sig].some((x) => typeof x !== "string" && typeof x !== "number")) return E400();
    if (String(device_name).length > 64 || String(wrapped_key).length > 2048) return E400();
    if (typeof phone_pub !== "string" || !/^[A-Za-z0-9_-]{87}$/.test(phone_pub)) return E400();
    if (!isTs(ts) || Math.abs(Date.now() - Number(ts)) > 60000) return E401();
    // Signature covers the session id, the browser key it is bound to, the wrapped key and the name.
    const msg = `approve\n${s.sid}\n${s.browser_pub}\n${wrapped_key}\n${device_name}\n${sections.join(",")}\n${ts}`;
    if (!(await verifyP256(phone_pub, msg, sig))) return E401();
    // Burn first (atomic inside this DO: no await between check and write of st below except storage ops, input gates serialise them).
    s.st = "burning"; await this.ctx.storage.put("s", s);
    const phone_id = await phoneIdOf(phone_pub);
    const token = rand(32);
    const r = await this.env.ACCOUNT.get(this.env.ACCOUNT.idFromName(phone_id)).fetch(new Request("https://a/internal/add", {
      method: "POST", headers: { "x-internal": "1" },
      body: JSON.stringify({ phone_pub, name: String(device_name), sections, token_hash: await sha256(token) }),
    }));
    if (!r.ok) { await this.ctx.storage.deleteAll(); return E404(); } // burned either way
    const dev = await r.json();
    Object.assign(s, { st: "approved", phone_pub, token, device_id: dev.id, phone_id, wrapped_key, device_name: String(device_name), sections });
    await this.ctx.storage.put("s", s);
    const ws = this.waiters; this.waiters = []; // first waiter wins the delivery
    if (ws.length) ws[0](s);
    return json({ ok: true, device_id: dev.id });
  }
  async alarm() { await this.ctx.storage.deleteAll(); }
}
