package com.instinct.relay;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.List;

/** Free daily Gemini credits (20 a day) through our own worker. ONLINE only, opt-in, never used in offline mode and never a fallback from offline. Blocking: worker threads only. */
final class Credits {
    private Credits() {}
    static boolean optedIn(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE).getBoolean("creditsOptIn", false); }

    private static JSONObject call(String method, String path, byte[] body) throws Exception {
        String host = new URL(ImageGen.ORIGIN).getHost();
        String ts = String.valueOf(System.currentTimeMillis());
        byte[] b = body == null ? new byte[0] : body;
        String msg = method + "\n" + host + "\n" + path + "\n" + ts + "\n" + PairCrypto.b64u(PairCrypto.sha256(b));
        HttpURLConnection h = (HttpURLConnection) new URL(ImageGen.ORIGIN + path).openConnection();
        h.setRequestMethod(method);
        h.setConnectTimeout(10000); h.setReadTimeout(45000);
        h.setInstanceFollowRedirects(false);
        h.setRequestProperty("x-phone-pub", PairCrypto.b64u(PairCrypto.phonePub()));
        h.setRequestProperty("x-ts", ts);
        h.setRequestProperty("x-sig", PairCrypto.sign(msg));
        if (body != null) { h.setRequestProperty("content-type", "application/json"); h.setDoOutput(true); try (OutputStream o = h.getOutputStream()) { o.write(b); } }
        int code = h.getResponseCode();
        InputStream in = code >= 400 ? h.getErrorStream() : h.getInputStream();
        ByteArrayOutputStream bo = new ByteArrayOutputStream();
        if (in != null) { byte[] buf = new byte[8192]; int n; while ((n = in.read(buf)) > 0) { bo.write(buf, 0, n); if (bo.size() > 200000) break; } }
        JSONObject j = new JSONObject(bo.toString("UTF-8"));
        j.put("_code", code);
        return j;
    }

    /** One answer = one credit. Throws an Exception with an Arabic message. */
    static String chat(Context c, String system, List<String[]> history, String userText) throws Exception {
        JSONArray msgs = new JSONArray();
        for (String[] h : history) msgs.put(new JSONObject().put("role", "assistant".equals(h[0]) ? "assistant" : "user").put("content", h[1]));
        msgs.put(new JSONObject().put("role", "user").put("content", userText));
        byte[] body = new JSONObject().put("system", system).put("messages", msgs).toString().getBytes(StandardCharsets.UTF_8);
        JSONObject j;
        try { j = call("POST", "/chat", body); }
        catch (java.net.UnknownHostException | java.net.SocketTimeoutException | java.net.ConnectException e) { throw new Exception("ما في اتصال بالإنترنت"); }
        if (j.optBoolean("ok")) {
            c.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().putInt("creditsLeft", j.optInt("left_today", -1)).putString("creditsDay", day()).apply();
            return j.optString("text", "").trim();
        }
        String e = j.optString("error", "http_" + j.optInt("_code"));
        if (e.equals("no_credits")) throw new Exception("خلص رصيدك المجاني لليوم (50). جرب بكرة أو ادخل مفتاح Gemini خاص فيك");
        if (e.equals("daily_cap")) throw new Exception("الرصيد المجاني للخدمة خلص لليوم. جرب بكرة");
        throw new Exception("تعذّر الرد من الرصيد المجاني (" + e + ")");
    }

    static String day() { return new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(new java.util.Date()); }

    /** Credits left today as the phone last knew it (20 when it has not used any today). */
    static int leftLocal(Context c) {
        android.content.SharedPreferences p = c.getSharedPreferences("settings", Context.MODE_PRIVATE);
        return day().equals(p.getString("creditsDay", "")) ? Math.max(0, p.getInt("creditsLeft", 50)) : 50;
    }
}
