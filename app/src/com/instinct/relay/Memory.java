package com.instinct.relay;

import android.content.Context;
import android.util.Base64;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONObject;
import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

public class Memory {
    static final String URL_ = "https://drive.google.com/uc?export=download&id=YOUR_MEMORY_FILE_ID";
    static final String KEYHEX = "YOUR_64_HEX_CHARS_AES256_KEY";

    static byte[] hex(String s) {
        byte[] b = new byte[s.length() / 2];
        for (int i = 0; i < b.length; i++) b[i] = (byte) Integer.parseInt(s.substring(2 * i, 2 * i + 2), 16);
        return b;
    }

    static boolean syncEnabled(Context c) { return Account.cloudAllowed(c) && Store.sp(c).getBoolean("mem_sync", false); }
    static void setSync(Context c, boolean on) {
        Store.sp(c).edit().putBoolean("mem_sync", on).apply();
        if (!on) { Store.sp(c).edit().remove("mem").remove("mem_status").remove("sync_at").apply(); LocalMemory.dropSynced(c); }
    }
    static String statusText(Context c) {
        if (!syncEnabled(c)) return "المزامنة مطفية";
        String st = Store.sp(c).getString("mem_status", "");
        long at = Store.sp(c).getLong("mem_status_at", 0);
        if (st.length() == 0) return "ما تمت مزامنة لسا";
        java.text.SimpleDateFormat f = new java.text.SimpleDateFormat("d/M HH:mm", java.util.Locale.ENGLISH);
        String when = at > 0 ? " (" + f.format(new java.util.Date(at)) + ")" : "";
        switch (st) {
            case "ok": return "آخر مزامنة ناجحة" + when + ": " + Store.sp(c).getInt("mem_count", 0) + " عنصر";
            case "offline": return "بانتظار الاتصال: الأوفلاين أو ما في إنترنت، ما في أي طلب انبعت";
            case "network": return "فشل الاتصال" + when;
            case "empty": return "اللقطة فاضية فتجاهلتها (ما بنمسح شي)" + when;
            case "stale": return "اللقطة أقدم من اللي انقبلت قبل، تجاهلتها" + when;
            case "unreadable": return "الذاكرة المحلية غير مقروءة، ما انكتب فوقها شي" + when;
            case "decrypt": return "الملف ما انفك (مفتاح أو ملف غلط)" + when;
            default: return "فشلت المزامنة" + when;
        }
    }
    private static String done(Context c, String st, int count) {
        SharedPreferences.Editor e = Store.sp(c).edit().putString("mem_status", st).putLong("mem_status_at", System.currentTimeMillis());
        if ("ok".equals(st)) e.putInt("mem_count", count);
        e.apply();
        return "ok".equals(st) ? null : st;
    }

    /** Pull only: downloads the encrypted file (nothing from the phone is uploaded), decrypts it here, and merges it into the local memory.
     *  Does nothing unless the user turned sync on, and never in offline mode or without internet. Returns null on success or a short code (never any content). */
    static String fetch(Context c) {
        if (!syncEnabled(c)) return "off";
        LocalMemory.purgeExpired(c);
        if (OfflineAi.offlineMode(c) || !OfflineVoice.online(c)) return done(c, "offline", 0);
        byte[] raw;
        try {
            HttpURLConnection h = (HttpURLConnection) new URL(URL_).openConnection();
            h.setConnectTimeout(15000); h.setReadTimeout(15000);
            InputStream in = h.getInputStream();
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            byte[] buf = new byte[4096]; int n;
            while ((n = in.read(buf)) != -1) { bos.write(buf, 0, n); if (bos.size() > 512 * 1024) throw new Exception("big"); }
            in.close(); h.disconnect();
            raw = bos.toByteArray();
        } catch (Throwable e) { return done(c, "network", 0); }
        String pt;
        try {
            JSONObject o = new JSONObject(new String(raw, "UTF-8"));
            byte[] iv = Base64.decode(o.getString("iv"), Base64.DEFAULT);
            byte[] ct = Base64.decode(o.getString("ct"), Base64.DEFAULT);
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
            ci.init(Cipher.DECRYPT_MODE, new SecretKeySpec(hex(KEYHEX), "AES"), new GCMParameterSpec(128, iv));
            pt = new String(ci.doFinal(ct), "UTF-8");
        } catch (Throwable e) { return done(c, "decrypt", 0); } // a bad or tampered file is rejected, nothing is stored
        return apply(c, pt);
    }

    /** Validates and merges a decrypted snapshot (from the Drive file, or from an authenticated mailbox frame). Same rules either way. */
    static String apply(Context c, String pt) {
        if (!syncEnabled(c)) return "off";
        try {
            JSONObject snap = new JSONObject(pt);
            JSONArray items = snap.optJSONArray("items");
            long at = snap.optLong("at"), exp = snap.optLong("exp");
            if (items == null || exp <= 0 || at <= 0) return done(c, "format", 0); // no expiry or time: rejected, expiry is the privacy limit
            if (items.length() == 0) return done(c, "empty", 0); // an empty list is never trusted (it would wipe everything); remove items with "del"
            if (at < Store.sp(c).getLong("sync_at", 0)) return done(c, "stale", 0); // older than what was already accepted
            if (LocalMemory.unreadable(c)) return done(c, "unreadable", 0);
            snap.put("fetched", System.currentTimeMillis());
            Store.sp(c).edit().putString("mem", SecureStore.enc("mem", snap.toString())).apply();
            int k = LocalMemory.mergeRemote(c, items, at, exp);
            if (k < 0) return done(c, LocalMemory.lastFail.equals("unreadable") ? "unreadable" : "format", 0);
            Store.sp(c).edit().putLong("sync_at", at).apply();
            return done(c, "ok", k);
        } catch (Throwable e) { return done(c, "format", 0); }
    }

    /** Current snapshot, or null if none or expired (expired data is wiped). */
    static JSONObject current(Context c) {
        try {
            String s = Store.sp(c).getString("mem", "");
            if (s.length() == 0) return null;
            JSONObject o = new JSONObject(SecureStore.dec("mem", s));
            if (o.optLong("exp") * 1000L < System.currentTimeMillis()) {
                Store.sp(c).edit().remove("mem").apply();
                return null;
            }
            return o;
        } catch (Throwable e) { return null; }
    }

    /** For the passphrase-protected backup: the readable snapshot (the backup file itself is encrypted), or "". */
    static String rawSnapshot(Context c) { JSONObject o = current(c); return o == null ? "" : o.toString(); }
    static void restoreSnapshot(Context c, String plain) { try { if (plain.length() > 0) Store.sp(c).edit().putString("mem", SecureStore.enc("mem", plain)).apply(); } catch (Throwable ignored) {} }
}
