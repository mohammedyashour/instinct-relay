package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;

import org.json.JSONArray;
import org.json.JSONObject;

import java.nio.charset.StandardCharsets;

/**
 * Phone side of the per-phone mailbox (contract M2). The assistant posts encrypted commands; the phone polls, decrypts, checks freshness
 * and runs them through the same executor the old relay used. The server never sees plaintext. Key = the assistant data key made on this
 * phone at link time (Keystore-protected), frame = counter||iv||AES-GCM with AAD "instinct-frame-v1|mailbox|cmd|a2p|counter" (replies: reply|p2a).
 * Replies go the other way ("p2a"). Off unless Account.linked().
 */
final class Mailbox {
    private Mailbox() {}
    static final String ASSISTANT = "mailbox"; // the literal in the AAD device slot, agreed with the Instinct-side client
    private static SharedPreferences sp(Context c) { return c.getSharedPreferences("mailbox", Context.MODE_PRIVATE); }

    /** One fetch. waitSec 0 = immediate (background), up to 20 only while the user is actively chatting. Returns null on success or a short code. */
    static synchronized String pollOnce(final Context c, int waitSec) {
        String res = pollOnce0(c, waitSec);
        try { sp(c).edit().putString("diag_last", res == null ? "ok" : res).putLong("diag_ts", System.currentTimeMillis()).putInt("diag_polls", sp(c).getInt("diag_polls", 0) + 1).apply(); } catch (Throwable ignored) {}
        return res;
    }

    private static void bump(Context c, String k) { try { sp(c).edit().putInt(k, sp(c).getInt(k, 0) + 1).apply(); } catch (Throwable ignored) {} }

    /** Plain-text status for the Link status box (no secrets: no keys, tokens or ids). */
    static org.json.JSONObject diag(Context c) {
        org.json.JSONObject o = new org.json.JSONObject();
        try {
            SharedPreferences st = c.getSharedPreferences("settings", Context.MODE_PRIVATE);
            o.put("linked", Account.linked(c)).put("lastResult", sp(c).getString("diag_last", "never")).put("lastPollAt", sp(c).getLong("diag_ts", 0))
             .put("lastOkAt", sp(c).getLong("last_ok", 0)).put("polls", sp(c).getInt("diag_polls", 0)).put("cursor", sp(c).getLong("after", 0))
             .put("framesOk", sp(c).getInt("diag_ok", 0)).put("droppedAuth", sp(c).getInt("diag_drop_auth", 0)).put("droppedTime", sp(c).getInt("diag_drop_ts", 0))
             .put("rekey", sp(c).getString("rekey_diag", "")).put("pushRegistered", !st.getString("push_token_sent", "").isEmpty())
             .put("serviceRunning", PollService.running).put("lastCmd", c.getSharedPreferences("relay", Context.MODE_PRIVATE).getString("last_cmd", ""))
             .put("batteryUnrestricted", ((android.os.PowerManager) c.getSystemService(Context.POWER_SERVICE)).isIgnoringBatteryOptimizations(c.getPackageName()));
        } catch (Throwable ignored) {}
        return o;
    }

    private static String pollOnce0(final Context c, int waitSec) {
        if (!PairApi.enabled() || !Account.linked(c)) return "off";
        if (expireBootstrap(c)) return "bootstrap_expired";
        try {
            long after = sp(c).getLong("after", 0);
            PairApi.Result r = PairApi.boxCmd(after, Math.max(0, Math.min(20, waitSec)));
            if (r.code == 410) { // the account moved to another phone (recover): drop the local link and tell the user once
                forgetLocal(c);
                c.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().putBoolean("acct_moved_notice", true).apply();
                return "moved";
            }
            if (r.code == 401) return "clock_or_auth";
            if (r.code != 200 || r.json == null) return "http_" + r.code;
            JSONArray msgs = r.json.optJSONArray("messages");
            long max = after;
            if (msgs != null) for (int i = 0; i < msgs.length(); i++) {
                JSONObject m = msgs.optJSONObject(i);
                if (m == null) continue;
                long seq = m.optLong("seq", 0);
                if (seq <= after) continue;
                max = Math.max(max, seq);
                handleFrame(c, m.optString("frame", ""));
            }
            if (max > after) {
                sp(c).edit().putLong("after", max).commit();
                PairApi.boxAck(max); // best effort: the server also expires messages after 7 days
            }
            sp(c).edit().putLong("last_ok", System.currentTimeMillis()).apply();
            return null;
        } catch (Throwable e) { return "network"; }
    }

    private static void handleFrame(final Context c, String frame) {
        byte[] pt = PairChannel.open(c, ASSISTANT, "cmd", "a2p", frame); // linked, counter fresh, tag valid; else null and dropped
        if (pt == null) { bump(c, "diag_drop_auth"); return; }
        try {
            final JSONObject cmd = new JSONObject(new String(pt, StandardCharsets.UTF_8));
            String ty = cmd.optString("type");
            if ("rekey".equals(ty)) { handleRekey(c, cmd); return; }
            long ts = cmd.optLong("ts", 0), now = System.currentTimeMillis() / 1000L;
            long win = ("message".equals(ty) || "remind".equals(ty) || "memory".equals(ty)) ? 86400L : 600L; // same windows as the old relay
            if (ts <= 0 || now - ts > win || ts - now > 300L) { bump(c, "diag_drop_ts"); return; }
            bump(c, "diag_ok");
            if ("get_settings".equals(ty)) { setMirror(c, mirrorOn(c)); return; } // the assistant asks for the current opt-in state: answer with it
            if ("chat_mirror".equals(ty)) { // opt-in only: dropped unless the user switched mirroring on, on THIS phone
                if (!mirrorOn(c)) return;
                String t = cmd.optString("text", "");
                if (t.isEmpty() || t.length() > 4000) return;
                Store.chat(c, !"user".equals(cmd.optString("role")), t); // role "user" = something he wrote on WhatsApp
                return;
            }
            if ("memory".equals(ty)) { // an encrypted memory snapshot from the assistant: same validation as the Drive path
                JSONObject snap = cmd.optJSONObject("snap");
                if (snap != null) Memory.apply(c, snap.toString());
                return;
            }
            final String cid = cmd.has("id") ? String.valueOf(cmd.opt("id")) : "";
            final String cty = ty.length() > 32 ? ty.substring(0, 32) : ty;
            Receipt.record(c, cid, cty, "delivered", "");
            new Handler(Looper.getMainLooper()).post(new Runnable() { @Override public void run() {
                String st = "executed", rs = "";
                try {
                    PollService.execute(c, cmd);
                    String w = PollService.why;
                    if (w != null && !w.isEmpty()) { rs = w; if (!w.startsWith("partial_")) st = "failed"; }
                } catch (Throwable e) { st = "failed"; rs = "error_" + e.getClass().getSimpleName(); }
                Receipt.record(c, cid, cty, st, rs);
            } });
        } catch (Throwable ignored) {}
    }

    // ---- WhatsApp mirror in the app chat: default OFF, phone-held, tells the assistant its state ----
    static boolean mirrorOn(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE).getBoolean("mirror_on", false); }
    static void setMirror(final Context c, boolean on) {
        c.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().putBoolean("mirror_on", on).commit();
        final boolean v = on;
        new Thread(new Runnable() { @Override public void run() {
            try { sendReply(c, new JSONObject().put("type", "settings").put("mirror", v).put("ts", System.currentTimeMillis() / 1000L)); } catch (Throwable ignored) {}
        } }).start();
    }

    // ---- bootstrap QR: valid 10 minutes, exactly one rekey, then the QR key is dead ----
    static final long BOOT_TTL_MS = 330 * 1000L; // a 5 min code (the app replaces it at 5:00) plus a little slack
    static void startBootstrap(Context c) { sp(c).edit().putLong("boot_exp", System.currentTimeMillis() + BOOT_TTL_MS).commit(); }
    static boolean bootstrapPending(Context c) { return sp(c).getLong("boot_exp", 0) > 0; }

    /** If the bootstrap QR was never used in time: revoke its token, drop its key, unlink. Returns true if it did. */
    static boolean expireBootstrap(final Context c) {
        long exp = sp(c).getLong("boot_exp", 0);
        if (exp <= 0 || System.currentTimeMillis() <= exp) return false;
        revokeAndForget(c);
        return true;
    }
    static void revokeAndForget(final Context c) {
        sp(c).edit().remove("boot_exp").commit();
        new Thread(new Runnable() { @Override public void run() {
            try { PairApi.revokeAssistantToken(); } catch (Throwable ignored) {}
            forgetLocal(c);
        } }).start();
    }

    private static void handleRekey(Context c, JSONObject cmd) {
        try {
            long exp = sp(c).getLong("boot_exp", 0);
            if (exp <= 0 || System.currentTimeMillis() > exp) return; // only while a fresh QR is pending
            byte[][] d = PairCrypto.rekeyDerive(PairCrypto.unb64u(cmd.optString("pub")));
            JSONObject rep = new JSONObject().put("type", "rekey_ok").put("pub", PairCrypto.b64u(d[0])).put("ts", System.currentTimeMillis() / 1000L);
            String f = PairChannel.seal(c, ASSISTANT, "reply", "p2a", rep.toString().getBytes(StandardCharsets.UTF_8)); // still under the QR key
            if (f == null || PairApi.boxReply(f).code != 200) return; // leave pending: the assistant can retry within the window
            try {
                PairChannel.forget(c, ASSISTANT); // counters restart under the new key
                PairCrypto.saveDataKey(c, ASSISTANT, d[1]);
                PairChannel.setSections(c, ASSISTANT, java.util.Arrays.asList("cmd", "reply", "mem"));
                byte[] chk = PairCrypto.loadDataKey(c, ASSISTANT); // read it back: the swap must really have happened
                if (chk == null || !java.util.Arrays.equals(chk, d[1])) throw new IllegalStateException("swap");
                java.util.Arrays.fill(d[1], (byte) 0);
                sp(c).edit().remove("boot_exp").putString("rekey_diag", "ok").commit();
                try { PairApi.confirmBootToken(); } catch (Throwable ignored) {} // server: the one-time token window is closed (confirmed)
                // proof for the assistant, sealed under the NEW key (counter 1): it only stores the link after it can open this
                sendReply(c, new JSONObject().put("type", "link_ok").put("ts", System.currentTimeMillis() / 1000L));
                try { PollService.notifyMsg(c, 14, "إنستينكت", "تم ربط التطبيق بإنستينكت بنجاح", true); Store.chat(c, true, "تم ربط التطبيق بإنستينكت بنجاح"); PollService.kick(c); } catch (Throwable ignored) {}
            } catch (Throwable e) {
                sp(c).edit().putString("rekey_diag", "swap_failed").commit();
                revokeAndForget(c); // never leave the phone half-linked
            }
        } catch (Throwable ignored) {}
    }

    /** Seals a reply for the assistant and posts it. Returns true if the server accepted it. */
    static boolean sendReply(Context c, JSONObject reply) {
        try {
            if (!Account.linked(c)) return false;
            String f = PairChannel.seal(c, ASSISTANT, "reply", "p2a", reply.toString().getBytes(StandardCharsets.UTF_8));
            if (f == null) return false;
            return PairApi.boxReply(f).code == 200;
        } catch (Throwable e) { return false; }
    }

    /** Unlink from the account on this phone: stop trusting the assistant key. (Server side: revoke token / delete account.) */
    static void forgetLocal(Context c) {
        PhoneSocket.stop();
        Push.forget(c);
        BgPollWorker.cancel(c);
        PairCrypto.dropDataKey(c, ASSISTANT); PairChannel.forget(c, ASSISTANT);
        sp(c).edit().clear().apply();
        c.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().putBoolean("acct_linked", false).apply();
    }
}
