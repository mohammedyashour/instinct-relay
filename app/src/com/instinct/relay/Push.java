package com.instinct.relay;

import android.content.Context;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.FirebaseMessaging;
import org.json.JSONObject;
import java.io.InputStream;

/**
 * Push nudges (public build, linked, user-provided Firebase project). The config (project values from google-services.json, not secret)
 * is read from assets/fcm.json; without it, push is simply off. The push is a data-only wake-up ("cmd_nudge"); the encrypted frame is
 * always fetched from the mailbox, so a forged push can only cause one extra poll.
 */
final class Push {
    private static boolean inited;

    static boolean configured(Context c) {
        try (InputStream in = c.getAssets().open("fcm.json")) { return in.available() > 2; } catch (Throwable e) { return false; }
    }

    private static synchronized boolean init(Context c) {
        try {
            if (inited) return true;
            if (!Account.isPublic() || !Account.cloudAllowed(c) || !configured(c)) return false;
            if (FirebaseApp.getApps(c).isEmpty()) {
                byte[] b; try (InputStream in = c.getAssets().open("fcm.json")) { b = new byte[in.available()]; int n = 0; while (n < b.length) { int r = in.read(b, n, b.length - n); if (r < 0) break; n += r; } }
                JSONObject j = new JSONObject(new String(b, "UTF-8"));
                FirebaseApp.initializeApp(c, new FirebaseOptions.Builder().setApplicationId(j.getString("app_id")).setApiKey(j.getString("api_key"))
                        .setProjectId(j.getString("project_id")).setGcmSenderId(j.getString("sender_id")).build());
            }
            inited = true; return true;
        } catch (Throwable e) { return false; }
    }

    /** Get the token and register it with the mailbox (phone-signed). Safe to call often; re-PUTs only when the token changed. */
    static void ensure(final Context c0) {
        final Context c = c0.getApplicationContext();
        try {
            if (!init(c)) return;
            FirebaseMessaging.getInstance().getToken().addOnSuccessListener(tok -> register(c, tok));
        } catch (Throwable ignored) { }
    }

    static void register(final Context c, final String token) {
        if (token == null || token.isEmpty()) return;
        new Thread(() -> {
            try {
                android.content.SharedPreferences sp = c.getSharedPreferences("settings", Context.MODE_PRIVATE);
                if (token.equals(sp.getString("push_token_sent", ""))) return;
                PairApi.Result r = PairApi.pushPut(token);
                if (r.code == 200 || r.code == 204) sp.edit().putString("push_token_sent", token).apply();
            } catch (Throwable ignored) { }
        }, "push-reg").start();
    }

    static void forget(final Context c0) {
        final Context c = c0.getApplicationContext();
        c.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().remove("push_token_sent").apply();
        new Thread(() -> {
            try { PairApi.pushDelete(); } catch (Throwable ignored) { }
            try { if (inited) FirebaseMessaging.getInstance().deleteToken(); } catch (Throwable ignored) { }
        }, "push-forget").start();
    }
}
