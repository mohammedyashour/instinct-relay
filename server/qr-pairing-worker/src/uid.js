import { DurableObject } from "cloudflare:workers";
import { json, E404, E400 } from "./util.js";

// One DO per Firebase uid: which phone_ids are bound to this account. Max 5 devices per uid.
// Internal only: every call must carry x-internal: 1 from the worker.
export const MAX_DEVICES_PER_UID = 5;

export class UidIndex extends DurableObject {
  async fetch(req) {
    if (req.headers.get("x-internal") !== "1") return E404();
    const u = new URL(req.url);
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
