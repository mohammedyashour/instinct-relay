package com.instinct.relay;

import android.content.Context;
import com.google.firebase.messaging.FirebaseMessaging;

/**
 * Push nudges (public build, linked, user-provided Firebase project). The config (project values from google-services.json, not secret)
 * is read from assets/fcm.json; without it, push is simply off. The push is a data-only wake-up ("cmd_nudge"); the encrypted frame is
 * always fetched from the mailbox, so a forged push can only cause one extra poll.
 */
final class Push {

    private static boolean init(Context c) {
        return Account.isPublic() && Account.cloudAllowed(c) && FirebaseBoot.init(c);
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
            try { if (FirebaseBoot.init(c)) FirebaseMessaging.getInstance().deleteToken(); } catch (Throwable ignored) { }
        }, "push-forget").start();
    }
}
