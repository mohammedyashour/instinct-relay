import { DurableObject } from "cloudflare:workers";
import { json } from "./util.js";
// Fixed-window counter per key. State is wiped by alarm so idle keys cost nothing.
export class RateLimiter extends DurableObject {
  async fetch(req) {
    const u = new URL(req.url); const max = +u.searchParams.get("max"), w = +u.searchParams.get("w");
    let c = (await this.ctx.storage.get("c")) || 0;
    if (c === 0) await this.ctx.storage.setAlarm(Date.now() + w * 1000);
    c++; await this.ctx.storage.put("c", c);
    return json({ ok: c <= max }, c <= max ? 200 : 429);
  }
  async alarm() { await this.ctx.storage.deleteAll(); }
}

// Short manual code -> sid (120 s). Alphabet avoids 0/O/1/I; 8 chars = 40 bits; lookups are IP rate-limited.
export class CodeIndex extends DurableObject {
  async fetch(req) {
    const u = new URL(req.url);
    if (req.method === "PUT") { await this.ctx.storage.put("sid", u.searchParams.get("sid")); await this.ctx.storage.setAlarm(Date.now() + 125000); return json({ ok: true }); }
    const sid = await this.ctx.storage.get("sid");
    return sid ? json({ sid }) : json({ error: "invalid" }, 404);
  }
  async alarm() { await this.ctx.storage.deleteAll(); }
}
