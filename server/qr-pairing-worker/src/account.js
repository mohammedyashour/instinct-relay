import { DurableObject } from "cloudflare:workers";
import { Box } from "./box.js";
import { verifyIdToken } from "./firebase.js";
import { json, E404, E401, E400, E429, readText } from "./util.js";

const MAX_FRAME = 64 * 1024;

// One DO per phone (id = hash of its ECDSA P-256 key). Holds the mailbox, the assistant token,
// the FCM registration and (accounts build) the Firebase binding: {uid, email} only.
// Browser pairing (devices/site relay) was removed in the accounts build; "devs" is swept once.
export class PhoneAccount extends DurableObject {
  constructor(ctx, env) { super(ctx, env); this.box = new Box(this); this._wsRl = new Map(); }
  async alarm() { await this.box.gc(); }

  async created() { return (await this.ctx.storage.get("created")) || 0; }
  async stampCreated() { if (!(await this.ctx.storage.get("created"))) await this.ctx.storage.put("created", Date.now()); }
  async bindRec() { return (await this.ctx.storage.get("bind")) || null; }
  // Bind-gated assistant-token issuance. Grandfathered: phones that already hold a token, are
  // bound, or were created before BIND_CUTOVER keep issuing. A phone with no state at all is
  // judged by "now": after the cutover it must bind first. No writes on the refuse path (M1).
  async canIssueToken() {
    const cut = Number(this.env.BIND_CUTOVER || 0);
    if (await this.bindRec()) return true;
    if (await this.ctx.storage.get("atok")) return true; // existing phone with a live token
    return ((await this.created()) || Date.now()) < cut;
  }
  async hasAccount() { return !!((await this.ctx.storage.get("atok")) || (await this.bindRec()) || (await this.created())); }
  uidStub(uid) { return this.env.UIDS.get(this.env.UIDS.idFromName(uid)); }

  async fetch(req) {
    const u = new URL(req.url); const p = u.pathname.split("/").filter(Boolean);
    if (p[0] === "internal") {
      if (req.headers.get("x-internal") !== "1") return E404();
      if (p[1] === "tombstone") return this.tombstone();
      return E404();
    }
    if (await this.ctx.storage.get("revoked")) return json({ error: "account_moved" }, 410); // app disconnects itself on 410
    await this.sweep();
    if (p[0] === "account" && p[1] === "bind" && req.method === "POST" && p.length === 2) return this.bind(req);
    if (p[0] === "account" && p[1] === "recover" && req.method === "POST" && p.length === 2) return this.recover(req);
    if (p[0] === "account" && p[1] === "wallet" && req.method === "POST" && p.length === 2) return this.wallet(req);
    if (p[0] === "account" && p.length === 1 && req.method === "GET") { const b = await this.bindRec(); return json({ bound: !!b, email: b ? b.email : null, created: (await this.created()) || null }); }
    if (p[0] === "account" || p[0] === "box") return this.box.handle(req, p, u, req.headers.has("x-phone-id"));
    if (p[0] === "relay") return this.relay(req, p, u);
    return E404();
  }

  // One-time: browser pairing is gone - drop the device list and kick any lingering site sockets.
  // Writes ONLY when a legacy device list exists, so touching an unknown phone id stays write-free (M1).
  async sweep() {
    if (!(await this.ctx.storage.get("devs"))) return;
    await this.ctx.storage.delete("devs");
    for (const ws of this.ctx.getWebSockets()) { if (this.ctx.getTags(ws)[0] !== "phone") { try { ws.close(4001, "revoked"); } catch {} } }
  }

  async bind(req) {
    let b; try { b = JSON.parse(await readText(req, 10240)); } catch { return E400(); }
    const v = await verifyIdToken(b.id_token, this.env.FIREBASE_PROJECT);
    if (v === "email_not_verified") return json({ error: "email_not_verified" }, 403);
    if (!v) return E401();
    const cur = await this.bindRec();
    if (cur && cur.uid !== v.uid) return json({ error: "bound_elsewhere" }, 409); // wipe or recover first
    if (cur && cur.uid === v.uid) return json({ ok: true, uid: v.uid, email: v.email }); // idempotent
    const r = await this.uidStub(v.uid).fetch("https://u/", { method: "PUT", headers: { "x-internal": "1" }, body: JSON.stringify({ phone_id: this.phoneId(req), email: v.email }) });
    if (!r.ok) return r; // 409 device_limit
    await this.ctx.storage.put("bind", { uid: v.uid, email: v.email, ts: Date.now() });
    await this.stampCreated();
    return json({ ok: true, uid: v.uid, email: v.email });
  }

  // Points wallet sync (Dec 6): one wallet per Firebase uid, kept in the uid's UidIndex DO so it follows
  // the account across its phones. Body {total, lifetime, updatedAt}; both counters max-merge.
  async wallet(req) {
    let b; try { b = JSON.parse(await readText(req, 16384)); } catch { return E400(); }
    const okInt = (n) => Number.isInteger(n) && n >= 0 && n <= 1e9;
    if (!b || !okInt(b.total) || !okInt(b.lifetime)) return E400();
    const at = Number.isFinite(b.updatedAt) && b.updatedAt >= 0 && b.updatedAt < 4e12 ? Math.floor(b.updatedAt) : Date.now();
    const bind = await this.bindRec();
    if (!bind) return json({ error: "account_required" }, 403); // no writes on the refuse path
    const r = await this.uidStub(bind.uid).fetch("https://u/wallet", { method: "POST", headers: { "x-internal": "1" }, body: JSON.stringify({ total: b.total, lifetime: b.lifetime, updatedAt: at, coins: b.coins, w1: b.w1 }) });
    return r;
  }

  async recover(req) {
    let b; try { b = JSON.parse(await readText(req, 10240)); } catch { return E400(); }
    const v = await verifyIdToken(b.id_token, this.env.FIREBASE_PROJECT);
    if (v === "email_not_verified") return json({ error: "email_not_verified" }, 403);
    if (!v) return E401();
    const me = this.phoneId(req);
    const r = await this.uidStub(v.uid).fetch("https://u/", { method: "POST", headers: { "x-internal": "1" }, body: JSON.stringify({ phone_id: me, email: v.email }) });
    if (!r.ok) return r;
    const { evicted } = await r.json();
    for (const pid of evicted || []) { // disconnect every old phone: wipe + tombstone, sockets closed
      await this.env.ACCOUNT.get(this.env.ACCOUNT.idFromName(pid)).fetch("https://a/internal/tombstone", { headers: { "x-internal": "1" } });
    }
    await this.ctx.storage.put("bind", { uid: v.uid, email: v.email, ts: Date.now() });
    await this.stampCreated();
    return json({ ok: true, uid: v.uid, email: v.email, moved_from: (evicted || []).length });
  }

  async tombstone() { // internal: this phone is replaced - wipe everything, then stay dead (401)
    const socks = this.ctx.getWebSockets();
    await this.ctx.storage.deleteAll();
    await this.ctx.storage.deleteAlarm();
    for (const ws of socks) { try { ws.close(4002, "moved"); } catch {} }
    await this.ctx.storage.put("revoked", Date.now());
    return new Response(null, { status: 204 });
  }

  phoneId(req) { return req.headers.get("x-phone-id"); }

  async relay(req, p) {
    if (req.headers.get("upgrade") !== "websocket" || p[1] !== "phone") return E404();
    // A mailbox must exist: bound phone, issued token, or any pre-accounts phone with history.
    const has = (await this.ctx.storage.get("atok")) || (await this.bindRec()) || (await this.created());
    if (!has) return E404();
    const pair = new WebSocketPair(); const [client, server] = Object.values(pair);
    this.ctx.acceptWebSocket(server, ["phone"]);
    const hd = {}; if (req.headers.get("sec-websocket-protocol")) hd["sec-websocket-protocol"] = "instinct.v1";
    return new Response(null, { status: 101, webSocket: client, headers: hd });
  }

  // Phone socket carries no client frames in the accounts build; it exists for server nudges.
  // M2: per-socket rate limit - 30 messages per 10 s, then close 1008. In-memory; hibernation resets are benign.
  wsRl(ws) {
    const now = Date.now(); let a = this._wsRl.get(ws) || []; a = a.filter((t) => now - t < 10000);
    if (a.length >= 30) return false;
    a.push(now); this._wsRl.set(ws, a); return true;
  }
  async webSocketMessage(ws, msg) {
    if (!this._wsRl) this._wsRl = new Map();
    if (!this.wsRl(ws)) { try { ws.close(1008, "rate"); } catch {} return; }
    if (typeof msg !== "string" || msg.length > MAX_FRAME) { try { ws.close(1009, "frame"); } catch {} }
  }
  async webSocketClose(ws, code) { try { ws.close(code); } catch {} }
}
