package com.instinct.relay;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.List;

/** HTTP client for the pairing server (contract v1.1). Talks ONLY to ORIGIN, over HTTPS. */
final class PairApi {
    private PairApi() {}

    /**
     * The one pairing server this build trusts. Empty = linking is switched off.
     * Set to the deployed Worker origin ("https://host", no trailing slash) only after QA passes and the server is deployed.
     */
    static final String ORIGIN = "https://instinct-pairing.mashour-relay.workers.dev";

    static boolean enabled() { return ORIGIN.startsWith("https://"); }

    static final class Result {
        final int code; final JSONObject json;
        Result(int c, JSONObject j) { code = c; json = j; }
    }

    private static String host() throws Exception { URL u = new URL(ORIGIN); return u.getPort() == -1 ? u.getHost() : u.getHost() + ":" + u.getPort(); }

    private static Result call(String method, String path, String body, boolean signed) throws Exception { return call(method, path, body, signed, null); }

    private static Result call(String method, String path, String body, boolean signed, String[] extraHeader) throws Exception {
        if (!enabled()) throw new IllegalStateException("pairing disabled");
        HttpURLConnection c = (HttpURLConnection) new URL(ORIGIN + path).openConnection();
        c.setRequestMethod(method);
        c.setConnectTimeout(10000); c.setReadTimeout(15000);
        c.setInstanceFollowRedirects(false);
        byte[] bytes = body == null ? new byte[0] : body.getBytes(StandardCharsets.UTF_8);
        if (signed) {
            String ts = String.valueOf(System.currentTimeMillis());
            String pathOnly = path.contains("?") ? path.substring(0, path.indexOf('?')) : path; // the query string is not signed
            String msg = method + "\n" + host() + "\n" + pathOnly + "\n" + ts + "\n" + PairCrypto.b64u(PairCrypto.sha256(bytes));
            c.setRequestProperty("x-phone-pub", PairCrypto.b64u(PairCrypto.phonePub()));
            c.setRequestProperty("x-ts", ts);
            c.setRequestProperty("x-sig", PairCrypto.sign(msg));
        }
        if (extraHeader != null) c.setRequestProperty(extraHeader[0], extraHeader[1]);
        if (body != null) {
            c.setDoOutput(true);
            c.setRequestProperty("content-type", "application/json");
            try (OutputStream o = c.getOutputStream()) { o.write(bytes); }
        }
        int code = c.getResponseCode();
        InputStream in = code >= 400 ? c.getErrorStream() : c.getInputStream();
        String text = "";
        if (in != null) {
            ByteArrayOutputStream bo = new ByteArrayOutputStream(); byte[] buf = new byte[4096]; int n; int total = 0;
            while ((n = in.read(buf)) > 0 && total < 262144) { bo.write(buf, 0, n); total += n; }
            text = bo.toString("UTF-8");
        }
        JSONObject j = null;
        try { if (!text.isEmpty()) j = new JSONObject(text); } catch (Exception ignored) {}
        return new Result(code, j);
    }



    /** "relay" first, then the rest, joined with commas, exactly as the server verifies. */
    static String join(List<String> sections) {
        StringBuilder sb = new StringBuilder("relay");
        for (String s : sections) if (!"relay".equals(s)) sb.append(',').append(s);
        return sb.toString();
    }

    // ---- per-phone mailbox (contract M2) ----
    /** Signed headers for a body-less request (used by the WebSocket upgrade): {x-phone-pub, x-ts, x-sig}. */
    static String[] signedHeaders(String method, String path) throws Exception {
        String ts = String.valueOf(System.currentTimeMillis());
        String msg = method + "\n" + host() + "\n" + path + "\n" + ts + "\n" + PairCrypto.b64u(PairCrypto.sha256(new byte[0]));
        return new String[]{PairCrypto.b64u(PairCrypto.phonePub()), ts, PairCrypto.sign(msg)};
    }
    static String wsUrl() { return ORIGIN.replaceFirst("^https", "wss") + "/relay/phone"; }

    static Result boxCmd(long after, int wait) throws Exception { return call("GET", "/box/me/cmd?after=" + after + "&wait=" + wait, null, true); }
    static Result pushPut(String token) throws Exception { return call("PUT", "/box/me/push", new JSONObject().put("push_token", token).toString(), true); }
    static Result pushDelete() throws Exception { return call("DELETE", "/box/me/push", null, true); }
    /** Bind this phone to the signed-in Firebase account. 200 ok; 401 bad token; 403 email_not_verified; 409 device_limit. */
    static Result bind(String idToken) throws Exception { return call("POST", "/account/bind", new JSONObject().put("id_token", idToken).toString(), true); }
    /** Move the account to this phone (old phone is disconnected). Same answers as bind. */
    static Result recover(String idToken) throws Exception { return call("POST", "/account/recover", new JSONObject().put("id_token", idToken).toString(), true); }
    /** Points wallet sync: server max-merges total and lifetime per account. 200 {ok,total,lifetime,updatedAt}; 403 account_required; 404 on an older server. */
    static Result wallet(long total, long lifetime, long updatedAt) throws Exception { return wallet(total, lifetime, updatedAt, -1, -1); }
    static Result wallet(long total, long lifetime, long updatedAt, long coinsEarned, long coinsSpent) throws Exception { return wallet(total, lifetime, updatedAt, coinsEarned, coinsSpent, null); }
    /** w1 = wardrobe block as a JSON string (owned/skins union, worn/skin/discount last-write-wins), or null. */
    static Result wallet(long total, long lifetime, long updatedAt, long coinsEarned, long coinsSpent, String w1) throws Exception {
        JSONObject b = new JSONObject().put("total", total).put("lifetime", lifetime).put("updatedAt", updatedAt);
        if (coinsEarned >= 0 && coinsSpent >= 0) b.put("coins", new JSONObject().put("earned", coinsEarned).put("spent", coinsSpent));
        if (w1 != null && w1.length() > 0 && w1.length() < 12000) b.put("w1", new JSONObject(w1));
        return call("POST", "/account/wallet", b.toString(), true);
    }
    static Result boxAck(long upto) throws Exception { return call("POST", "/box/me/ack", new JSONObject().put("upto", upto).toString(), true); }
    static Result boxReply(String frame) throws Exception { return call("POST", "/box/me/reply", new JSONObject().put("frame", frame).toString(), true); }
    static Result issueAssistantToken() throws Exception { return call("POST", "/account/assistant-token", "", true); }
    static Result issueBootToken() throws Exception { return call("POST", "/account/assistant-token/boot", "", true); }
    static Result confirmBootToken() throws Exception { return call("POST", "/account/assistant-token/confirm", "", true); }
    static Result revokeAssistantToken() throws Exception { return call("DELETE", "/account/assistant-token", null, true); }
    static Result deleteAccount() throws Exception { return call("DELETE", "/account", null, true); }

}
