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

/** Backs the profile (name, country, birth date, religion) up per Firebase account on our own worker, and restores it after a reinstall or on a new phone. Blocking calls: worker threads only. */
final class ProfileSync {
    static final String ORIGIN = "https://relay-profile.mashour-relay.workers.dev";
    private ProfileSync() {}

    private static String idToken() throws Exception {
        FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
        if (u == null) return null;
        return Tasks.await(u.getIdToken(false), 15, TimeUnit.SECONDS).getToken();
    }

    private static JSONObject call(String method, String body) throws Exception {
        String tok = idToken();
        if (tok == null) return null;
        HttpURLConnection h = (HttpURLConnection) new URL(ORIGIN + "/profile").openConnection();
        h.setRequestMethod(method);
        h.setConnectTimeout(8000); h.setReadTimeout(12000);
        h.setInstanceFollowRedirects(false);
        h.setRequestProperty("authorization", "Bearer " + tok);
        if (body != null) {
            h.setDoOutput(true);
            h.setRequestProperty("content-type", "application/json");
            try (OutputStream o = h.getOutputStream()) { o.write(body.getBytes(StandardCharsets.UTF_8)); }
        }
        int code = h.getResponseCode();
        if (code != 200) return null;
        ByteArrayOutputStream bo = new ByteArrayOutputStream();
        try (InputStream in = h.getInputStream()) { byte[] b = new byte[2048]; int n; while ((n = in.read(b)) > 0 && bo.size() < 16384) bo.write(b, 0, n); }
        return new JSONObject(bo.toString("UTF-8"));
    }

    /** Best effort upload. Never throws. */
    static void push(String name, String country, String birth, String religion) {
        try {
            call("PUT", new JSONObject().put("name", name).put("country", country).put("birthDate", birth).put("religion", religion).toString());
        } catch (Throwable ignored) {}
    }

    /** Returns the saved profile of the signed-in account, or null (none saved, offline, or error). */
    static JSONObject pull() {
        try {
            JSONObject r = call("GET", null);
            if (r == null) return null;
            JSONObject p = r.optJSONObject("profile");
            return p;
        } catch (Throwable t) { return null; }
    }
}
