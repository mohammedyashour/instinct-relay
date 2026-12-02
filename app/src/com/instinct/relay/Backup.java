package com.instinct.relay;

import android.content.Context;
import org.json.JSONArray;
import org.json.JSONObject;
import javax.crypto.Cipher;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.PBEKeySpec;
import javax.crypto.spec.SecretKeySpec;
import java.io.ByteArrayOutputStream;
import java.security.SecureRandom;

// File: "IRB1" | salt(16) | iv(12) | AES-256-GCM(ciphertext+tag). Key = PBKDF2-HMAC-SHA256(passphrase, salt, 210000).
public class Backup {
    static final int ITER = 210000;

    static byte[] key(char[] pass, byte[] salt) throws Exception {
        SecretKeyFactory f = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256");
        return f.generateSecret(new PBEKeySpec(pass, salt, ITER, 256)).getEncoded();
    }

    static byte[] export(Context c, char[] pass) throws Exception {
        JSONObject o = new JSONObject();
        o.put("v", 1); o.put("at", System.currentTimeMillis());
        o.put("rem", Store.get(c, "rem"));
        o.put("streaks", Streaks.load(c));
        o.put("pts", Points.load(c));
        String mem = Store.sp(c).getString("mem", "");
        if (mem.length() > 0) o.put("mem", mem);
        byte[] plain = o.toString().getBytes("UTF-8");
        SecureRandom r = new SecureRandom();
        byte[] salt = new byte[16], iv = new byte[12];
        r.nextBytes(salt); r.nextBytes(iv);
        Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
        ci.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(key(pass, salt), "AES"), new GCMParameterSpec(128, iv));
        byte[] enc = ci.doFinal(plain);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        out.write("IRB1".getBytes("US-ASCII")); out.write(salt); out.write(iv); out.write(enc);
        return out.toByteArray();
    }

    // returns counts text, or throws on wrong passphrase / bad file
    static String restore(Context c, char[] pass, byte[] file) throws Exception {
        if (file.length < 50 || file[0] != 'I' || file[1] != 'R' || file[2] != 'B' || file[3] != '1') throw new Exception("bad file");
        byte[] salt = java.util.Arrays.copyOfRange(file, 4, 20), iv = java.util.Arrays.copyOfRange(file, 20, 32);
        byte[] enc = java.util.Arrays.copyOfRange(file, 32, file.length);
        Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
        ci.init(Cipher.DECRYPT_MODE, new SecretKeySpec(key(pass, salt), "AES"), new GCMParameterSpec(128, iv));
        JSONObject o = new JSONObject(new String(ci.doFinal(enc), "UTF-8"));
        JSONArray rem = o.optJSONArray("rem");
        if (rem != null) Store.put(c, "rem", rem);
        JSONObject st = o.optJSONObject("streaks");
        if (st != null) Store.sp(c).edit().putString("streaks", st.toString()).apply();
        JSONObject pt = o.optJSONObject("pts");
        if (pt != null) Store.sp(c).edit().putString("pts", pt.toString()).apply();
        String mem = o.optString("mem", "");
        if (mem.length() > 0) Store.sp(c).edit().putString("mem", mem).apply();
        return (rem == null ? 0 : rem.length()) + "";
    }
}
