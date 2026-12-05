package com.instinct.relay;

import android.content.ContentValues;
import android.content.Context;
import android.net.Uri;
import android.os.Build;
import android.provider.MediaStore;
import android.util.Base64;

import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

/** ONLINE image generation through our own Cloudflare Worker (Workers AI, FLUX.1 schnell). Needs internet; never used by offline mode. */
final class ImageGen {
    static final String ORIGIN = "https://relay-imagegen.mashour-relay.workers.dev";
    private ImageGen() {}

    /** Returns {ok, path} or {ok:false, error}. Blocking: call from a worker thread. */
    static JSONObject generate(Context c, String prompt) {
        JSONObject out = new JSONObject();
        try {
            String body = new JSONObject().put("prompt", prompt).toString();
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            String host = new URL(ORIGIN).getHost();
            String ts = String.valueOf(System.currentTimeMillis());
            String msg = "POST\n" + host + "\n/gen\n" + ts + "\n" + PairCrypto.b64u(PairCrypto.sha256(bytes));
            HttpURLConnection h = (HttpURLConnection) new URL(ORIGIN + "/gen").openConnection();
            h.setRequestMethod("POST");
            h.setConnectTimeout(10000); h.setReadTimeout(60000);
            h.setInstanceFollowRedirects(false);
            h.setRequestProperty("x-phone-pub", PairCrypto.b64u(PairCrypto.phonePub()));
            h.setRequestProperty("x-ts", ts);
            h.setRequestProperty("x-sig", PairCrypto.sign(msg));
            h.setRequestProperty("content-type", "application/json");
            h.setDoOutput(true);
            try (OutputStream o = h.getOutputStream()) { o.write(bytes); }
            int code = h.getResponseCode();
            InputStream in = code >= 400 ? h.getErrorStream() : h.getInputStream();
            ByteArrayOutputStream bo = new ByteArrayOutputStream();
            if (in != null) { byte[] buf = new byte[8192]; int n; while ((n = in.read(buf)) > 0) { bo.write(buf, 0, n); if (bo.size() > 8_000_000) break; } }
            JSONObject j = new JSONObject(bo.toString("UTF-8"));
            if (code != 200 || !j.optBoolean("ok")) {
                String e = j.optString("error", "http_" + code);
                String msgAr;
                if (e.equals("phone_limit")) msgAr = "وصلت حدك اليومي (3 صور). جرب بكرة.";
                else if (e.equals("daily_cap")) msgAr = "الحد اليومي المجاني للخدمة خلص. جرب بكرة.";
                else if (e.equals("unauthorized")) msgAr = "رُفض الطلب (توقيع أو وقت الجهاز غير صحيح).";
                else msgAr = "فشل التوليد (" + e + ")";
                return out.put("ok", false).put("error", msgAr);
            }
            byte[] img = Base64.decode(j.getString("image"), Base64.DEFAULT);
            File dir = new File(c.getCacheDir(), "gen"); dir.mkdirs();
            File f = new File(dir, "gen_" + System.currentTimeMillis() + ".jpg");
            try (FileOutputStream fo = new FileOutputStream(f)) { fo.write(img); }
            int left = j.optInt("left_today", -1);
            c.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().putInt("imgLeft", left).putString("imgLeftDay", new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(new java.util.Date())).apply();
            return out.put("ok", true).put("path", f.getAbsolutePath()).put("left", left);
        } catch (java.net.UnknownHostException | java.net.SocketTimeoutException | java.net.ConnectException e) {
            try { return out.put("ok", false).put("error", "ما في اتصال بالإنترنت، والتوليد يحتاج إنترنت."); } catch (Exception x) { return out; }
        } catch (Throwable e) {
            try { return out.put("ok", false).put("error", "فشل التوليد: " + e.getClass().getSimpleName()); } catch (Exception x) { return out; }
        }
    }

    /** ONLINE image description (Moondream 3.1 on Workers AI). Blocking. Throws an Exception with an Arabic message on failure. */
    static String describeOnline(byte[] jpeg, String prompt) throws Exception {
        String body = new JSONObject().put("image", Base64.encodeToString(jpeg, Base64.NO_WRAP)).put("prompt", prompt == null || prompt.isEmpty() ? "Describe this image in detail." : prompt).toString();
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        String host = new URL(ORIGIN).getHost();
        String ts = String.valueOf(System.currentTimeMillis());
        String msg = "POST\n" + host + "\n/vision\n" + ts + "\n" + PairCrypto.b64u(PairCrypto.sha256(bytes));
        HttpURLConnection h = (HttpURLConnection) new URL(ORIGIN + "/vision").openConnection();
        h.setRequestMethod("POST");
        h.setConnectTimeout(10000); h.setReadTimeout(60000);
        h.setInstanceFollowRedirects(false);
        h.setRequestProperty("x-phone-pub", PairCrypto.b64u(PairCrypto.phonePub()));
        h.setRequestProperty("x-ts", ts);
        h.setRequestProperty("x-sig", PairCrypto.sign(msg));
        h.setRequestProperty("content-type", "application/json");
        h.setDoOutput(true);
        try {
            try (OutputStream o = h.getOutputStream()) { o.write(bytes); }
            int code = h.getResponseCode();
            InputStream in = code >= 400 ? h.getErrorStream() : h.getInputStream();
            ByteArrayOutputStream bo = new ByteArrayOutputStream();
            if (in != null) { byte[] buf = new byte[8192]; int n; while ((n = in.read(buf)) > 0) { bo.write(buf, 0, n); if (bo.size() > 200000) break; } }
            JSONObject j = new JSONObject(bo.toString("UTF-8"));
            if (code != 200 || !j.optBoolean("ok")) {
                String e = j.optString("error", "http_" + code);
                if (e.equals("phone_limit")) throw new Exception("وصلت حدك اليومي للوصف أونلاين (15). جرب بكرة أو استخدم الوضع المحلي.");
                if (e.equals("daily_cap")) throw new Exception("الحد اليومي المجاني للخدمة خلص. جرب بكرة أو استخدم الوضع المحلي.");
                if (e.equals("unauthorized")) throw new Exception("رُفض الطلب (توقيع أو وقت الجهاز غير صحيح).");
                throw new Exception("فشل الوصف أونلاين (" + e + ")");
            }
            return j.getString("text");
        } catch (java.net.UnknownHostException | java.net.SocketTimeoutException | java.net.ConnectException e) {
            throw new Exception("ما في اتصال بالإنترنت. الوضع أونلاين يحتاج إنترنت، وما رح يرجع للمحلي تلقائياً.");
        }
    }

    /** Copies a generated picture into Pictures/Instinct Relay (MediaStore, no permission on Android 10+). */
    static boolean saveToGallery(Context c, String path) {
        try {
            File f = new File(path);
            if (!f.getCanonicalPath().startsWith(new File(c.getCacheDir(), "gen").getCanonicalPath())) return false;
            if (Build.VERSION.SDK_INT < 29) return false;
            ContentValues v = new ContentValues();
            v.put(MediaStore.Images.Media.DISPLAY_NAME, f.getName());
            v.put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg");
            v.put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Instinct Relay");
            Uri u = c.getContentResolver().insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, v);
            if (u == null) return false;
            try (OutputStream o = c.getContentResolver().openOutputStream(u); java.io.FileInputStream i = new java.io.FileInputStream(f)) {
                byte[] buf = new byte[8192]; int n; while ((n = i.read(buf)) > 0) o.write(buf, 0, n);
            }
            return true;
        } catch (Throwable e) { return false; }
    }
}
