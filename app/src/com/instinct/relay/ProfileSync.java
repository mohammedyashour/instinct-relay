package com.instinct.relay;

import com.google.android.gms.tasks.Tasks;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.TimeUnit;

/** Backs the profile (name, country, birth date, religion) up in Firebase Firestore, document users/{uid}, and restores it after a reinstall or on a new phone.
 *  Uses the Firestore REST API with the signed-in user's own ID token, so the security rules (each uid reads and writes only its own document) apply. Blocking calls: worker threads only. */
final class ProfileSync {
    static final String PROJECT = "instinct-relay-8161a";
    private ProfileSync() {}

    private static String docUrl(String uid) { return "https://firestore.googleapis.com/v1/projects/" + PROJECT + "/databases/(default)/documents/users/" + uid; }

    private static JSONObject call(String method, String query, String body) throws Exception {
        FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
        if (u == null) return null;
        String tok = Tasks.await(u.getIdToken(false), 15, TimeUnit.SECONDS).getToken();
        HttpURLConnection h = (HttpURLConnection) new URL(docUrl(u.getUid()) + query).openConnection();
        h.setRequestMethod("POST".equals(method) ? "POST" : method);
        h.setConnectTimeout(8000); h.setReadTimeout(12000);
        h.setInstanceFollowRedirects(false);
        h.setRequestProperty("authorization", "Bearer " + tok);
        if (body != null) {
            h.setDoOutput(true);
            h.setRequestProperty("content-type", "application/json");
            try (OutputStream o = h.getOutputStream()) { o.write(body.getBytes(StandardCharsets.UTF_8)); }
        }
        int code = h.getResponseCode();
        if (code == 404) return new JSONObject().put("_missing", true);
        if (code != 200) return null;
        ByteArrayOutputStream bo = new ByteArrayOutputStream();
        try (InputStream in = h.getInputStream()) { byte[] b = new byte[2048]; int n; while ((n = in.read(b)) > 0 && bo.size() < 16384) bo.write(b, 0, n); }
        return new JSONObject(bo.toString("UTF-8"));
    }

    private static JSONObject sv(String s) throws Exception { return new JSONObject().put("stringValue", s == null ? "" : s); }

    /** Best effort upload (create or update). Never throws. */
    static void push(String name, String country, String birth, String religion) {
        try {
            JSONObject f = new JSONObject().put("name", sv(name)).put("country", sv(country)).put("birthDate", sv(birth))
                .put("religion", sv("christian".equals(religion) ? "christian" : "muslim")).put("updated", sv(String.valueOf(System.currentTimeMillis())));
            call("PATCH", "?updateMask.fieldPaths=name&updateMask.fieldPaths=country&updateMask.fieldPaths=birthDate&updateMask.fieldPaths=religion&updateMask.fieldPaths=updated", new JSONObject().put("fields", f).toString());
        } catch (Throwable ignored) {}
    }

    /** Returns the saved profile of the signed-in account as {name,country,birthDate,religion}, or null (none saved, offline, or error). */
    static JSONObject pull() {
        try {
            JSONObject r = call("GET", "", null);
            if (r == null || r.optBoolean("_missing")) return null;
            JSONObject f = r.optJSONObject("fields");
            if (f == null) return null;
            JSONObject out = new JSONObject();
            for (String k : new String[]{"name", "country", "birthDate", "religion"}) {
                JSONObject v = f.optJSONObject(k);
                out.put(k, v == null ? "" : v.optString("stringValue", ""));
            }
            return out;
        } catch (Throwable t) { return null; }
    }

    /** Best effort upload of the interest ids (list of short strings). Never throws. */
    static void pushInterests(java.util.List<String> ids) {
        try {
            org.json.JSONArray vals = new org.json.JSONArray();
            for (String i : ids) vals.put(new JSONObject().put("stringValue", i));
            JSONObject f = new JSONObject().put("interests", new JSONObject().put("arrayValue", new JSONObject().put("values", vals)))
                .put("updated", sv(String.valueOf(System.currentTimeMillis())));
            call("PATCH", "?updateMask.fieldPaths=interests&updateMask.fieldPaths=updated", new JSONObject().put("fields", f).toString());
        } catch (Throwable ignored) {}
    }

    /** The saved interest ids of the signed-in account, or null (none saved, offline, or error). */
    static java.util.List<String> pullInterests() {
        try {
            JSONObject r = call("GET", "", null);
            if (r == null || r.optBoolean("_missing")) return null;
            JSONObject f = r.optJSONObject("fields");
            JSONObject a = f == null ? null : f.optJSONObject("interests");
            org.json.JSONArray v = a == null ? null : a.optJSONObject("arrayValue") == null ? null : a.optJSONObject("arrayValue").optJSONArray("values");
            if (v == null) return null;
            java.util.ArrayList<String> out = new java.util.ArrayList<>();
            for (int i = 0; i < v.length() && out.size() < 20; i++) { String x = v.getJSONObject(i).optString("stringValue", ""); if (!x.isEmpty()) out.add(x); }
            return out;
        } catch (Throwable t) { return null; }
    }
}
