package com.instinct.relay;

import android.content.Context;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;
import org.json.JSONObject;
import java.io.File;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.concurrent.TimeUnit;

/** Full account deletion. Blocking: worker thread only. Order: Firestore, server, Firebase user, this phone. Each stage is safe to retry.
 *  stage in: reauth, firestore, server, auth, local. Returns {ok, stage, error}. */
final class AccountDelete {
    private AccountDelete() {}
    static final long MAX_AUTH_AGE_S = 240; // Firebase wants a "recent" sign-in for deleting a user

    static String doc(String uid) { return "https://firestore.googleapis.com/v1/projects/" + ProfileSync.PROJECT + "/databases/(default)/documents/users/" + uid; }

    /** {needed: bool, provider: "google"|"password"|"", ageSeconds: long}. Offline or signed out: needed true. */
    static JSONObject reauthState() {
        JSONObject o = new JSONObject();
        try {
            FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
            if (u == null) return o.put("needed", true).put("provider", "").put("ageSeconds", -1);
            String prov = "";
            for (com.google.firebase.auth.UserInfo ui : u.getProviderData()) { if ("google.com".equals(ui.getProviderId())) prov = "google"; else if ("password".equals(ui.getProviderId()) && prov.isEmpty()) prov = "password"; }
            long ts = Tasks.await(u.getIdToken(false), 15, TimeUnit.SECONDS).getAuthTimestamp();
            long age = System.currentTimeMillis() / 1000 - ts;
            return o.put("needed", age > MAX_AUTH_AGE_S).put("provider", prov).put("ageSeconds", age);
        } catch (Throwable e) { try { return o.put("needed", true).put("provider", "").put("ageSeconds", -1); } catch (Throwable x) { return o; } }
    }

    private static int http(String method, String url, String tok, StringBuilder body) throws Exception {
        HttpURLConnection h = (HttpURLConnection) new URL(url).openConnection();
        h.setRequestMethod(method); h.setConnectTimeout(8000); h.setReadTimeout(12000); h.setInstanceFollowRedirects(false);
        h.setRequestProperty("authorization", "Bearer " + tok);
        int code = h.getResponseCode();
        if (body != null && code == 200) try (InputStream in = h.getInputStream()) { byte[] b = new byte[4096]; int n; while ((n = in.read(b)) > 0 && body.length() < 400000) body.append(new String(b, 0, n, "UTF-8")); }
        return code;
    }

    private static JSONObject res(boolean ok, String stage, String err) {
        try { return new JSONObject().put("ok", ok).put("stage", stage).put("error", err == null ? "" : err); } catch (Throwable e) { return new JSONObject(); }
    }

    static JSONObject run(Context ctx, boolean keepModels) {
        Context c = ctx.getApplicationContext();
        FirebaseUser u = null;
        try { if (FirebaseBoot.init(c)) u = FirebaseAuth.getInstance().getCurrentUser(); } catch (Throwable ignored) {}
        boolean signedIn = u != null;
        if (signedIn && reauthState().optBoolean("needed", true)) return res(false, "reauth", "سجّل دخول من جديد قبل الحذف");
        String stage = "firestore";
        try {
            if (signedIn) {
                String uid = u.getUid(); String tok = Tasks.await(u.getIdToken(false), 15, TimeUnit.SECONDS).getToken();
                for (int round = 0; round < 20; round++) { // steps are a subcollection: delete them one by one, 60 per page
                    StringBuilder sb = new StringBuilder();
                    int code = http("GET", doc(uid) + "/steps?pageSize=60", tok, sb);
                    if (code == 404) break;
                    if (code != 200) return res(false, stage, "تعذّر حذف بيانات السحابة (" + code + ")");
                    org.json.JSONArray docs = new JSONObject(sb.toString()).optJSONArray("documents");
                    if (docs == null || docs.length() == 0) break;
                    for (int i = 0; i < docs.length(); i++) {
                        String nm = docs.getJSONObject(i).optString("name", ""); String day = nm.substring(nm.lastIndexOf('/') + 1);
                        if (!day.matches("\\d{4}-\\d{2}-\\d{2}")) continue;
                        int dc = http("DELETE", doc(uid) + "/steps/" + day, tok, null);
                        if (dc != 200 && dc != 404) return res(false, stage, "تعذّر حذف بيانات السحابة (" + dc + ")");
                    }
                }
                int pc = http("DELETE", doc(uid), tok, null);
                if (pc != 200 && pc != 404) return res(false, stage, "تعذّر حذف الملف الشخصي (" + pc + ")");
            }
            stage = "server";
            if (Account.linked(c) || c.getSharedPreferences("settings", Context.MODE_PRIVATE).getBoolean("acct_bound", false) || signedIn) {
                PairApi.Result r = PairApi.deleteAccount();
                if (!(r.code == 200 || r.code == 204 || r.code == 404 || r.code == 410)) return res(false, stage, "تعذّر الحذف من الخادم (" + r.code + "). ما انحذف شي، جرّب مرة ثانية");
            }
            stage = "auth";
            if (signedIn) {
                try { Tasks.await(u.delete(), 20, TimeUnit.SECONDS); }
                catch (Throwable e) {
                    if (FirebaseAuth.getInstance().getCurrentUser() != null) return res(false, stage, "انحذفت بيانات الخادم بس تعذّر حذف حساب الدخول. جرّب مرة ثانية");
                }
            }
            stage = "local";
            try { Push.class.getName(); } catch (Throwable ignored) {}
            try { PollService.stopAll(); } catch (Throwable ignored) {}
            try { Adhan.stop(c); } catch (Throwable ignored) {}
            try { Mailbox.forgetLocal(c); PairCrypto.dropAllDataKeys(c); PairChannel.forgetAll(c); } catch (Throwable ignored) {}
            try { FirebaseAuth.getInstance().signOut(); } catch (Throwable ignored) {}
            wipeLocal(c, keepModels);
            return res(true, "local", "");
        } catch (Throwable e) {
            return res(false, stage, "تعذّر إكمال الحذف. جرّب مرة ثانية");
        }
    }

    /** Deletes the app's data directories (except the downloaded models when asked); prefs are cleared in place and the files removed. */
    static void wipeLocal(Context c, boolean keepModels) {
        try {
            for (String n : c.getApplicationContext().getSharedPreferences("settings", 0) != null ? new String[]{"settings", "data"} : new String[0])
                c.getSharedPreferences(n, Context.MODE_PRIVATE).edit().clear().commit();
        } catch (Throwable ignored) {}
        File base = c.getFilesDir().getParentFile();
        File[] top = base == null ? null : base.listFiles();
        if (top != null) for (File f : top) {
            String n = f.getName();
            if (n.equals("lib") || n.equals("code_cache")) continue;
            if (n.equals("files") && keepModels) { File[] fs = f.listFiles(); if (fs != null) for (File x : fs) if (!x.getName().equals("ai")) rm(x); continue; }
            rm(f);
        }
        try { java.security.KeyStore ks = java.security.KeyStore.getInstance("AndroidKeyStore"); ks.load(null); java.util.Enumeration<String> en = ks.aliases(); while (en.hasMoreElements()) ks.deleteEntry(en.nextElement()); } catch (Throwable ignored) {}
    }

    private static void rm(File f) {
        File[] k = f.listFiles(); if (k != null) for (File x : k) rm(x);
        try { f.delete(); } catch (Throwable ignored) {}
    }
}
