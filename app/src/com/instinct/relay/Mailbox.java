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
        if (!PairApi.enabled() || !Account.linked(c)) return "off";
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
        if (pt == null) return;
        try {
            final JSONObject cmd = new JSONObject(new String(pt, StandardCharsets.UTF_8));
            String ty = cmd.optString("type");
            long ts = cmd.optLong("ts", 0), now = System.currentTimeMillis() / 1000L;
            long win = ("message".equals(ty) || "remind".equals(ty) || "memory".equals(ty)) ? 86400L : 600L; // same windows as the old relay
            if (ts <= 0 || now - ts > win || ts - now > 300L) return;
            if ("memory".equals(ty)) { // an encrypted memory snapshot from the assistant: same validation as the Drive path
                JSONObject snap = cmd.optJSONObject("snap");
                if (snap != null) Memory.apply(c, snap.toString());
                return;
            }
            new Handler(Looper.getMainLooper()).post(new Runnable() { @Override public void run() { PollService.execute(c, cmd); } });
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
