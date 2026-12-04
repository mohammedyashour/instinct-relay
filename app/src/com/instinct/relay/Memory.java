package com.instinct.relay;

import android.content.Context;
import android.util.Base64;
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

    /** Returns null on success or an error string. Stores decrypted snapshot privately on the phone. */
    static String fetch(Context c) {
        try {
            HttpURLConnection h = (HttpURLConnection) new URL(URL_).openConnection();
            h.setConnectTimeout(15000); h.setReadTimeout(15000);
            InputStream in = h.getInputStream();
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            byte[] buf = new byte[4096]; int n;
            while ((n = in.read(buf)) != -1) bos.write(buf, 0, n);
            in.close(); h.disconnect();
            JSONObject o = new JSONObject(new String(bos.toByteArray(), "UTF-8"));
            byte[] iv = Base64.decode(o.getString("iv"), Base64.DEFAULT);
            byte[] ct = Base64.decode(o.getString("ct"), Base64.DEFAULT);
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
            ci.init(Cipher.DECRYPT_MODE, new SecretKeySpec(hex(KEYHEX), "AES"), new GCMParameterSpec(128, iv));
            String pt = new String(ci.doFinal(ct), "UTF-8");
            JSONObject snap = new JSONObject(pt);
            snap.put("fetched", System.currentTimeMillis());
            Store.sp(c).edit().putString("mem", snap.toString()).apply();
            return null;
        } catch (Exception e) {
            return String.valueOf(e);
        }
    }

    /** Current snapshot, or null if none or expired (expired data is wiped). */
    static JSONObject current(Context c) {
        try {
            String s = Store.sp(c).getString("mem", "");
            if (s.length() == 0) return null;
            JSONObject o = new JSONObject(s);
            if (o.optLong("exp") * 1000L < System.currentTimeMillis()) {
                Store.sp(c).edit().remove("mem").apply();
                return null;
            }
            return o;
        } catch (Exception e) { return null; }
    }
}
