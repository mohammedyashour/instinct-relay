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
