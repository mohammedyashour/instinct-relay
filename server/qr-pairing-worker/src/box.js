import { json, E404, E401, E400, E429, rand, sha256, ctEq, readText } from "./util.js";
import { pushCmdNudge } from "./push.js";

// Per-phone mailbox, mixed into PhoneAccount (one DO per phone_id). SQLite tables are created lazily.
// Server holds only opaque ciphertext frames. Limits are per phone.
const BOOT_TOKEN_MS = 6 * 60 * 1000; // 5 min code + slack
export const LIM = { FRAME_CHARS: 87400, PENDING: 200, TTL_MS: 7 * 24 * 3600 * 1000, MEM_CHARS: 1_000_000, TOTAL_CHARS: 8_000_000, POLL_MS: 20000, ASSIST_PER_MIN: 60 };
const B64U = /^[A-Za-z0-9_-]+$/;

export class Box {
  // Lazy SQL init (M1): a DO touched by an unknown id must not persist anything - no tables,
  // no storage rows - until an authenticated action writes. one()/rows() init on first use.
  constructor(acct) { this.a = acct; this.sql = acct.ctx.storage.sql; this.waiters = { cmd: [], reply: [] }; this.rl = []; this._init = false; }
  init() {
    if (this._init) return; this._init = true;
    this.sql.exec("CREATE TABLE IF NOT EXISTS msgs (seq INTEGER PRIMARY KEY AUTOINCREMENT, dir TEXT NOT NULL, frame TEXT NOT NULL, ts INTEGER NOT NULL, exp INTEGER NOT NULL)");
    this.sql.exec("CREATE TABLE IF NOT EXISTS mem (id INTEGER PRIMARY KEY CHECK (id = 1), v INTEGER NOT NULL, data TEXT NOT NULL, ts INTEGER NOT NULL)");
  }
  one(q, ...a) { this.init(); return [...this.sql.exec(q, ...a)][0]; }
  rows(q, ...a) { this.init(); return [...this.sql.exec(q, ...a)]; }
  used() { return this.one("SELECT COALESCE(SUM(LENGTH(frame)),0) AS n FROM msgs").n + ((this.one("SELECT LENGTH(data) AS n FROM mem") || { n: 0 }).n); }
  async scheduleGc() { const r = this.one("SELECT MIN(exp) AS e FROM msgs"); if (r && r.e) await this.a.ctx.storage.setAlarm(Math.max(Date.now() + 1000, r.e)); }
  async gc() { this.sql.exec("DELETE FROM msgs WHERE exp < ?", Date.now()); await this.scheduleGc(); }
  wake(dir) { const w = this.waiters[dir]; this.waiters[dir] = []; for (const f of w) f(); }
  async longPoll(dir, after, waitMs) {
    const q = () => this.rows("SELECT seq, frame, ts FROM msgs WHERE dir = ? AND seq > ? AND exp > ? ORDER BY seq LIMIT 50", dir, after, Date.now());
    let m = q();
    if (!m.length && waitMs > 0) {
      await new Promise((res) => {
        const cb = () => { clearTimeout(t); res(); };
        const t = setTimeout(() => { const w = this.waiters[dir]; const i = w.indexOf(cb); if (i >= 0) w.splice(i, 1); res(); }, waitMs); // drop the stale callback on timeout
        this.waiters[dir].push(cb);
      });
      m = q();
    }
    return json({ messages: m.map((x) => ({ seq: x.seq, frame: x.frame, ts: x.ts })), next: m.length ? m[m.length - 1].seq : after });
  }
  async put(dir, frame) {
    if (typeof frame !== "string" || !frame.length || frame.length > LIM.FRAME_CHARS || !B64U.test(frame)) return E400();
    const cnt = this.one("SELECT COUNT(*) AS n FROM msgs WHERE dir = ? AND exp > ?", dir, Date.now()).n;
    if (cnt >= LIM.PENDING || this.used() + frame.length > LIM.TOTAL_CHARS) return json({ error: "mailbox_full" }, 429);
    const now = Date.now();
    this.sql.exec("INSERT INTO msgs (dir, frame, ts, exp) VALUES (?, ?, ?, ?)", dir, frame, now, now + LIM.TTL_MS);
    const seq = this.one("SELECT last_insert_rowid() AS s").s;
    await this.scheduleGc();
    this.wake(dir);
    if (dir === "cmd") {
      for (const ws of this.a.ctx.getWebSockets("phone")) { try { ws.send("!cmd:" + seq); } catch {} } // hibernation-friendly nudge
      this.a.ctx.waitUntil(pushCmdNudge(this.a, seq)); // closed-app path: FCM data-only nudge, phone fetches the frame itself
    }
    return json({ ok: true, seq });
  }
  // ---- assistant token (stored as hash only; shown once)
  async audit(kind, extra) { // last 5 token events, no secrets: time + kind (+ small note)
    try { const a = (await this.a.ctx.storage.get("taudit")) || []; a.push({ t: Date.now(), k: kind, n: extra || "" }); await this.a.ctx.storage.put("taudit", a.slice(-5)); } catch {}
  }
  async issueToken(boot) {
    const tok = rand(32);
    const now = Date.now();
    // boot=true: a QR-link token. Strictly one-time: it dies at exp unless the phone confirms the rekey (confirmToken) first.
    await this.a.ctx.storage.put("atok", boot ? { hash: await sha256(tok), created: now, boot: true, exp: now + BOOT_TOKEN_MS } : { hash: await sha256(tok), created: now });
    { const hs = (await this.a.ctx.storage.get("tokhist")) || []; hs.push(await sha256(tok)); await this.a.ctx.storage.put("tokhist", hs.slice(-5)); } await this.audit(boot ? "issue_boot" : "issue");
    return json({ assistant_token: tok, note: "shown once; re-issuing kills the old one" });
  }
  async confirmToken() { // phone says: the one rekey happened, the link is real. Clears the expiry; the QR key is already dead phone-side.
    const rec = await this.a.ctx.storage.get("atok");
    if (!rec) return json({ error: "no_token" }, 404);
    if (rec.boot) { delete rec.boot; delete rec.exp; rec.confirmed = Date.now(); await this.a.ctx.storage.put("atok", rec); await this.audit("confirm"); } else await this.audit("confirm_noop");
    return json({ ok: true });
  }
  async revokeToken() { await this.audit("revoke"); await this.a.ctx.storage.delete("atok"); return new Response(null, { status: 204 }); }
  async assistantOk(req) {
    const h = req.headers.get("authorization") || ""; const tok = h.startsWith("Bearer ") ? h.slice(7) : "";
    const rec = await this.a.ctx.storage.get("atok");
    const th = await sha256(tok || "x");
    const ok = !!rec && !!tok && ctEq(rec.hash, th);
    if (!ok) return false;
    if (rec.boot && Date.now() > rec.exp) { await this.audit("boot_expired"); await this.a.ctx.storage.delete("atok"); return false; } // unconfirmed QR token past its single window: burned
    const now = Date.now(); this.rl = this.rl.filter((t) => now - t < 60000);
    if (this.rl.length >= LIM.ASSIST_PER_MIN) return "rate"; this.rl.push(now);
    return true;
  }
  // ---- routes. p = path segments, phone=true when the worker verified the phone signature
  async handle(req, p, u, phone) {
    this.phoneId = req.headers.get("x-phone-id");
    // M1: unknown phone ids must not materialize a DO. Only reads happen for bare keys; the two
    // creation paths are a Firebase-verified bind/recover (account.js) and a gated token issue.
    const open = (p[0] === "account" && ((p.length === 1 && req.method === "GET") || (p[1] === "assistant-token" && req.method === "POST")));
    if (!open && phone && !(await this.a.hasAccount())) return E404(); // phone-side only: assistant routes are read-gated by their token check
    const waitMs = Math.min(LIM.POLL_MS, Math.max(0, Number(u.searchParams.get("wait") || 0) * 1000 || 0));
    const after = Math.max(0, parseInt(u.searchParams.get("after") || "0", 10) || 0);
    if (p[0] === "account") {
      if (!phone) return E401();
      if (p[1] === "assistant-token" && p.length === 2 && req.method === "POST") { // exactly /account/assistant-token (the /boot and /confirm sub-routes below were being shadowed by this branch)
        if (!(await this.a.canIssueToken())) return json({ error: "account_required" }, 403); // accounts build: new phones bind first
        return this.issueToken();
      }
      if (p[1] === "assistant-token" && p[2] === "boot" && req.method === "POST") {
        if (!(await this.a.canIssueToken())) return json({ error: "account_required" }, 403);
        return this.issueToken(true);
      }
      if (p[1] === "assistant-token" && p[2] === "confirm" && req.method === "POST") return this.confirmToken();
      if (p[1] === "assistant-token" && p.length === 2 && req.method === "DELETE") return this.revokeToken();
      if (p.length === 1 && req.method === "DELETE") return this.wipe(); // delete-my-data
      return E404();
    }
    if (p[0] === "box" && p[1] === "me") { // phone side
      if (!phone) return E401();
      if (p[2] === "cmd" && req.method === "GET") return this.longPoll("cmd", after, waitMs);
      if (p[2] === "ack" && req.method === "POST") { const b = JSON.parse((await readText(req, 200)) || "{}"); const n = Math.floor(Number(b.upto)); if (!Number.isFinite(n) || n < 0) return E400(); this.sql.exec("DELETE FROM msgs WHERE dir = 'cmd' AND seq <= ?", n); return json({ ok: true }); }
      if (p[2] === "reply" && req.method === "POST") { let b; try { b = JSON.parse(await readText(req, LIM.FRAME_CHARS + 200)); } catch { return E400(); } return this.put("reply", b.frame); }
      if (p[2] === "mem" && req.method === "PUT") return this.putMem(req);
      if (p[2] === "mem" && req.method === "GET") return this.getMem();
      if (p[2] === "push" && req.method === "PUT") { // register/rotate the FCM registration token
        let b; try { b = JSON.parse(await readText(req, 1024)); } catch { return E400(); }
        if (typeof b.push_token !== "string" || b.push_token.length < 10 || b.push_token.length > 512 || !/^[A-Za-z0-9_:\.-]+$/.test(b.push_token)) return E400();
        await this.a.ctx.storage.put("fcm", { token: b.push_token, ts: Date.now() });
        return json({ ok: true });
      }
      if (p[2] === "push" && req.method === "DELETE") { await this.a.ctx.storage.delete("fcm"); return new Response(null, { status: 204 }); }
      return E404();
    }
    if (p[0] === "box") { // assistant side, token-scoped
      if (p[2] === "tokenaudit" && req.method === "GET") { // readable with any of the last 5 tokens ever issued, even a dead one: shows why it died. Events only, no secrets.
        const h = req.headers.get("authorization") || ""; const tok = h.startsWith("Bearer ") ? h.slice(7) : "";
        const hist = (await this.a.ctx.storage.get("tokhist")) || []; const th = await sha256(tok || "x");
        if (!tok || !hist.some((x) => ctEq(x, th))) return E401(); // any of the last 5 tokens ever issued proves its holder
        const live = await this.a.ctx.storage.get("atok");
        return json({ events: (await this.a.ctx.storage.get("taudit")) || [], token_live: !!live, now: Date.now() });
      }
      const ok = await this.assistantOk(req);
      if (ok === "rate") return E429();
      if (!ok) return E401();
      if (p[2] === "cmd" && req.method === "POST") { let b; try { b = JSON.parse(await readText(req, LIM.FRAME_CHARS + 200)); } catch { return E400(); } return this.put("cmd", b.frame); }
      if (p[2] === "reply" && req.method === "GET") return this.longPoll("reply", after, waitMs);
      if (p[2] === "reply" && p[3] === "ack" && req.method === "POST") { const b = JSON.parse((await readText(req, 200)) || "{}"); const n = Math.floor(Number(b.upto)); if (!Number.isFinite(n) || n < 0) return E400(); this.sql.exec("DELETE FROM msgs WHERE dir = 'reply' AND seq <= ?", n); return json({ ok: true }); }
      if (p[2] === "cmdstate" && req.method === "GET") { // which commands the phone has NOT fetched yet (the phone deletes a command on the server when it fetches it). No frames returned.
        const rows = this.rows("SELECT seq, ts FROM msgs WHERE dir = 'cmd' AND exp > ? ORDER BY seq LIMIT 50", Date.now());
        return json({ pending: rows.map((x) => ({ seq: x.seq, ts: x.ts })), count: rows.length });
      }
      if (p[2] === "mem" && req.method === "GET") return this.getMem();
      return E404();
    }
    return E404();
  }
  async putMem(req) {
    const v = Number(req.headers.get("x-version")); if (!Number.isSafeInteger(v) || v < 1) return E400();
    let b; try { b = JSON.parse(await readText(req, LIM.MEM_CHARS + 200)); } catch { return E400(); }
    if (typeof b.data !== "string" || !B64U.test(b.data) || b.data.length > LIM.MEM_CHARS) return E400();
    const cur = this.one("SELECT v FROM mem WHERE id = 1");
    if (cur && v <= cur.v) return json({ error: "stale_version", current: cur.v }, 409);
    if (this.used() - ((this.one("SELECT LENGTH(data) AS n FROM mem") || { n: 0 }).n) + b.data.length > LIM.TOTAL_CHARS) return json({ error: "mailbox_full" }, 429);
    this.sql.exec("INSERT OR REPLACE INTO mem (id, v, data, ts) VALUES (1, ?, ?, ?)", v, b.data, Date.now());
    return json({ ok: true, version: v });
  }
  getMem() { const m = this.one("SELECT v, data, ts FROM mem WHERE id = 1"); if (!m) return E404(); return json({ version: m.v, data: m.data, updated: m.ts }); }
  async wipe() { // delete-my-data: everything for this phone, including devices, mailbox, memory, tokens, binding
    const bind = await this.a.bindRec();
    if (bind) { try { await this.a.uidStub(bind.uid).fetch("https://u/?phone_id=" + this.phoneId, { method: "DELETE", headers: { "x-internal": "1" } }); } catch {} } // unbind from the uid index
    const socks = this.a.ctx.getWebSockets();
    this.init(); this.sql.exec("DROP TABLE IF EXISTS msgs"); this.sql.exec("DROP TABLE IF EXISTS mem"); this._init = false;
    await this.a.ctx.storage.deleteAll();
    await this.a.ctx.storage.deleteAlarm(); // deleteAll does not clear a pending alarm
    for (const ws of socks) { try { ws.close(4002, "deleted"); } catch {} } // close after the wipe so the close frame is not lost with the storage reset
    return new Response(null, { status: 204 });
  }
}
