package com.instinct.relay;

import android.content.Context;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import org.json.JSONObject;
import java.io.InputStream;

/** One place that starts Firebase from assets/fcm.json (project values, not secrets). Without the file, accounts and push are simply off. */
final class FirebaseBoot {
    private static boolean inited;
    private static String webClientId = "";

    private static JSONObject cfg(Context c) {
        try (InputStream in = c.getAssets().open("fcm.json")) {
            byte[] b = new byte[in.available()]; int n = 0;
            while (n < b.length) { int r = in.read(b, n, b.length - n); if (r < 0) break; n += r; }
            return new JSONObject(new String(b, "UTF-8"));
        } catch (Throwable e) { return null; }
    }

    static boolean configured(Context c) { return cfg(c) != null; }

    /** The OAuth web client id for Google Sign-In (from google-services.json, client_type 3). Empty until the Google provider is enabled. */
    static String webClientId(Context c) { init(c); return webClientId; }

    static synchronized boolean init(Context c0) {
        Context c = c0.getApplicationContext();
        try {
            if (inited) return true;
            JSONObject j = cfg(c);
            if (j == null || !Account.isPublic()) return false;
            webClientId = j.optString("web_client_id", "");
            if (FirebaseApp.getApps(c).isEmpty()) {
                FirebaseApp.initializeApp(c, new FirebaseOptions.Builder().setApplicationId(j.getString("app_id")).setApiKey(j.getString("api_key"))
                        .setProjectId(j.getString("project_id")).setGcmSenderId(j.getString("sender_id")).build());
            }
            inited = true; return true;
        } catch (Throwable e) { return false; }
    }
}
