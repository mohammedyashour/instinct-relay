import { DurableObject } from "cloudflare:workers";
import { Box } from "./box.js";
import { json, E404, E401, E400, rand, sha256, ctEq, readJson, b64u, PHONE_ID } from "./util.js";

const TOKEN_TTL = 30 * 24 * 3600 * 1000;
const MAX_DEVICES = 10;
const MAX_FRAME = 64 * 1024;
const ALLOWED_SECTIONS = ["relay", "chat", "health", "memory"];
const DEFAULT_SECTIONS = ["relay"]; // health/memory OFF until the phone opts in per device

// One DO per phone (id = hash of its ECDSA P-256 key). Holds linked devices and relays ciphertext.
// The server sees only: device id, section tag, size. Payload is opaque ciphertext.
export class PhoneAccount extends DurableObject {
  constructor(ctx, env) { super(ctx, env); this.box = new Box(this); }
  async alarm() { await this.box.gc(); }
  async fetch(req) {
    const u = new URL(req.url); const p = u.pathname.split("/").filter(Boolean);
    if (p[0] === "internal" && p[1] === "add") return this.add(req);
    if (p[0] === "devices") return this.devices(req, p);
    if (p[0] === "account" || p[0] === "box") return this.box.handle(req, p, u, req.headers.has("x-phone-id"));
    if (p[0] === "site") return this.siteDevices(req, p, u);
    if (p[0] === "relay") return this.relay(req, p, u);
    return E404();
  }
  async list() { return (await this.ctx.storage.get("devs")) || []; }
  async add(req) {
    if (req.headers.get("x-internal") !== "1") return E404();
    const { phone_pub, name, token_hash, sections } = await req.json();
    const devs = (await this.list()).filter((d) => !d.revoked && d.exp > Date.now());
    if (devs.length >= MAX_DEVICES) return json({ error: "limit" }, 409);
    const d = { id: rand(9), name, token_hash, created: Date.now(), exp: Date.now() + TOKEN_TTL, revoked: false, sections: sections || [...DEFAULT_SECTIONS], last_seen: null };
    await this.ctx.storage.put("devs", [...devs, d]);
    await this.ctx.storage.put("pub", phone_pub);
    return json({ id: d.id });
  }
  pub(d) { return { id: d.id, name: d.name, sections: d.sections, created_at: new Date(d.created).toISOString(), expires_at: new Date(d.exp).toISOString(), last_seen: d.last_seen ? new Date(d.last_seen).toISOString() : null }; }
  async devices(req, p) {
    const devs = await this.list();
    if (req.method === "DELETE" && p.length === 1) { // revoke ALL (lost phone / panic)
      for (const d of devs) { d.revoked = true; d.token_hash = ""; }
      await this.ctx.storage.put("devs", devs);
      for (const ws of this.ctx.getWebSockets()) { if (this.ctx.getTags(ws)[0] !== "phone") { try { ws.close(4001, "revoked"); } catch {} } }
      return new Response(null, { status: 204 });
    }
    if (req.method === "GET" && p.length === 1) return json({ devices: devs.filter((d) => !d.revoked && d.exp > Date.now()).map((d) => this.pub(d)) });
    const d = devs.find((x) => x.id === p[1]);
    if (!d || d.revoked) return E404();
    if (req.method === "DELETE" && p.length === 2) {
      d.revoked = true; d.token_hash = ""; await this.ctx.storage.put("devs", devs);
      for (const ws of this.ctx.getWebSockets("site:" + d.id)) { try { ws.close(4001, "revoked"); } catch {} } // kick live socket now
      return new Response(null, { status: 204 });
    }
    if (req.method === "PUT" && p[2] === "sections") {
      let b; try { b = JSON.parse(await req.text()); } catch { return E400(); }
      if (!Array.isArray(b.sections) || b.sections.some((s) => !ALLOWED_SECTIONS.includes(s))) return E400();
      d.sections = [...new Set(["relay", ...b.sections])]; // relay is the base channel; chat/health/memory only when listed
      await this.ctx.storage.put("devs", devs);
      return json({ ok: true, sections: d.sections });
    }
    return E404();
  }
  async siteAuth(req, u) {
    const h = req.headers.get("authorization") || "";
    let tok = h.startsWith("Bearer ") ? h.slice(7) : "";
    if (!tok) { // browsers: Sec-WebSocket-Protocol "instinct.v1, bearer.<token>" (never in the URL, so never in access logs)
      const pr = (req.headers.get("sec-websocket-protocol") || "").split(",").map((x) => x.trim()).find((x) => x.startsWith("bearer."));
      tok = pr ? pr.slice(7) : "";
    }
    if (!tok) return null;
    const th = await sha256(tok);
    const devs = await this.list();
    let found = null; // constant-time-ish scan, no early exit
    for (const d of devs) if (d.token_hash && ctEq(d.token_hash, th) && !d.revoked && d.exp > Date.now()) found = d;
    return found;
  }
  async siteDevices(req, p, u) {
    const me = await this.siteAuth(req, u); if (!me) return E401();
    const devs = await this.list();
    if (req.method === "GET" && p.length === 2) return json({ self: me.id, devices: devs.filter((d) => !d.revoked && d.exp > Date.now()).map((d) => this.pub(d)) });
    if (req.method === "DELETE" && p.length === 3 && p[2] === me.id) { // sign out this browser only
      me.revoked = true; me.token_hash = ""; await this.ctx.storage.put("devs", devs);
      for (const ws of this.ctx.getWebSockets("site:" + me.id)) { try { ws.close(4001, "revoked"); } catch {} }
      return new Response(null, { status: 204 });
    }
    return E404();
  }
  async touch(id) { const devs = await this.list(); const d = devs.find((x) => x.id === id); if (d && Date.now() - (d.last_seen || 0) > 60000) { d.last_seen = Date.now(); await this.ctx.storage.put("devs", devs); } }
  async relay(req, p, u) {
    if (req.headers.get("upgrade") !== "websocket") return E404();
    const pair = new WebSocketPair(); const [client, server] = Object.values(pair);
    if (p[1] === "phone") {
      // A mailbox must exist (a linked device or an issued assistant token): unknown / wiped phones cannot open sockets.
      const has = (await this.ctx.storage.get("atok")) || (await this.list()).some((d) => !d.revoked && d.exp > Date.now());
      if (!has) return E404();
      this.ctx.acceptWebSocket(server, ["phone"]);
    } else {
      const d = await this.siteAuth(req, u); if (!d) return E401();
      this.ctx.acceptWebSocket(server, ["site:" + d.id]); await this.touch(d.id);
    }
    const hd = {}; if (req.headers.get("sec-websocket-protocol")) hd["sec-websocket-protocol"] = "instinct.v1";
    return new Response(null, { status: 101, webSocket: client, headers: hd });
  }
  // Frame format (text): "<deviceId>:<section>:<ciphertext>". Site->phone: server rewrites the
  // deviceId to the authenticated socket's device (site cannot impersonate another device).
  async webSocketMessage(ws, msg) {
    if (typeof msg !== "string" || msg.length > MAX_FRAME) { ws.close(1009, "frame"); return; }
    const tags = this.ctx.getTags(ws);
    const devs = await this.list();
    const i1 = msg.indexOf(":"), i2 = msg.indexOf(":", i1 + 1);
    if (i1 < 0 || i2 < 0) return;
    const section = msg.slice(i1 + 1, i2), body = msg.slice(i2 + 1);
    if (tags[0].startsWith("site:")) {
      const id = tags[0].slice(5); const d = devs.find((x) => x.id === id);
      if (!d || d.revoked || d.exp < Date.now()) { ws.close(4001, "revoked"); return; }
      if (!d.sections.includes(section)) return; // dropped silently: section not enabled
      await this.touch(id);
      for (const ph of this.ctx.getWebSockets("phone")) ph.send(`${id}:${section}:${body}`);
    } else {
      const id = msg.slice(0, i1); const d = devs.find((x) => x.id === id);
      if (!d || d.revoked || d.exp < Date.now() || !d.sections.includes(section)) return;
      for (const s of this.ctx.getWebSockets("site:" + id)) s.send(`${section}:${body}`);
    }
  }
  async webSocketClose(ws, code) { try { ws.close(code); } catch {} }
}
