import { DurableObject } from "cloudflare:workers";
import { json, E404, E400 } from "./util.js";
import { mergeCoins, okCoinInt } from "./coins.js";
import { mergeWardrobe, okWardrobe } from "./wardrobe.js";

// One DO per Firebase uid: which phone_ids are bound to this account. Max 5 devices per uid.
// Internal only: every call must carry x-internal: 1 from the worker.
export const MAX_DEVICES_PER_UID = 5;

export class UidIndex extends DurableObject {
  async fetch(req) {
    if (req.headers.get("x-internal") !== "1") return E404();
    const u = new URL(req.url);
    if (u.pathname === "/wallet" && req.method === "POST") { // points wallet: lifetime (earned) and spent both only grow; each max-merges
      let b; try { b = await req.json(); } catch { return E400(); }
      const okInt = (n) => Number.isInteger(n) && n >= 0 && n <= 1e9;
      if (!okInt(b.total) || !okInt(b.lifetime)) return E400();
      const cur = (await this.ctx.storage.get("w2")) || { lifetime: 0, spent: 0, updatedAt: 0 };
      const spent = Math.max(0, b.lifetime - b.total); // what this phone has spent so far
      const next = { lifetime: Math.max(cur.lifetime, b.lifetime), spent: Math.max(cur.spent, spent), updatedAt: Math.max(cur.updatedAt, Number(b.updatedAt) || 0) };
      next.spent = Math.min(next.spent, next.lifetime);
      if (next.lifetime !== cur.lifetime || next.spent !== cur.spent || next.updatedAt !== cur.updatedAt) await this.ctx.storage.put("w2", next);
      let coins; // coins ledger is additive: old clients omit "coins" and just read it back
      const curC = (await this.ctx.storage.get("c1")) || { earned: 0, spent: 0 };
      if (b.coins && okCoinInt(b.coins.earned) && okCoinInt(b.coins.spent)) {
        const m = mergeCoins(curC, b.coins, Number(this.env?.COIN_SYNC_CAP) > 0 ? Number(this.env.COIN_SYNC_CAP) : undefined);
        coins = { earned: m.earned, spent: m.spent, total: m.total, clamped: m.clamped };
        if (m.earned !== curC.earned || m.spent !== curC.spent) await this.ctx.storage.put("c1", { earned: m.earned, spent: m.spent });
      } else coins = { earned: curC.earned, spent: curC.spent, total: curC.earned - curC.spent, clamped: false };
      let w1 = (await this.ctx.storage.get("w1")) || null; // wardrobe block: additive, old clients omit it
      if (b.w1 !== undefined && okWardrobe(b.w1)) {
        const m = mergeWardrobe(w1, b.w1);
        if (JSON.stringify(m) !== JSON.stringify(w1)) await this.ctx.storage.put("w1", m);
        w1 = m;
      }
      return json({ ok: true, total: next.lifetime - next.spent, lifetime: next.lifetime, updatedAt: next.updatedAt, coins, ...(w1 ? { w1 } : {}) });
    }
    let rec = (await this.ctx.storage.get("r")) || { email: "", phones: [] };
    if (req.method === "GET") return json(rec);
    let b; try { b = await req.json(); } catch { return E400(); }
    if (req.method === "PUT") { // bind phone_id to this uid (idempotent)
      if (typeof b.phone_id !== "string" || b.phone_id.length !== 22) return E400();
      if (typeof b.email === "string") rec.email = b.email.slice(0, 320);
      if (rec.phones.includes(b.phone_id)) return json({ ok: true, phones: rec.phones });
      if (rec.phones.length >= MAX_DEVICES_PER_UID) return json({ error: "device_limit", max: MAX_DEVICES_PER_UID }, 409);
      rec.phones.push(b.phone_id);
      await this.ctx.storage.put("r", rec);
      return json({ ok: true, phones: rec.phones });
    }
    if (req.method === "POST") { // recover: replace all phones with the new one, return the evicted list
      if (typeof b.phone_id !== "string" || b.phone_id.length !== 22) return E400();
      const evicted = rec.phones.filter((x) => x !== b.phone_id);
      rec.phones = [b.phone_id];
      if (typeof b.email === "string") rec.email = b.email.slice(0, 320);
      await this.ctx.storage.put("r", rec);
      return json({ ok: true, evicted });
    }
    if (req.method === "DELETE") { // unbind one phone (device sign-out)
      const pid = u.searchParams.get("phone_id");
      rec.phones = rec.phones.filter((x) => x !== pid);
      await this.ctx.storage.put("r", rec);
      return json({ ok: true });
    }
    return E404();
  }
}
