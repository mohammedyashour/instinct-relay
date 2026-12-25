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
    static final int MAX_FILE_BYTES = 16 * 1024 * 1024;

    static byte[] key(char[] pass, byte[] salt) throws Exception {
        SecretKeyFactory f = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256");
        return f.generateSecret(new PBEKeySpec(pass, salt, ITER, 256)).getEncoded();
    }

    static byte[] export(Context c, char[] pass) throws Exception {
        JSONObject o = new JSONObject();
        o.put("v", 2); o.put("at", System.currentTimeMillis());
        o.put("progress", ProgressBackup.snapshot(c));
        java.util.Map<String, Object> wird = QuranWirdAlarm.state(c);
        o.put("wirdReminder", new JSONObject()
                .put("enabled", wird.get("enabled")).put("minutes", wird.get("minutes")));
        o.put("rem", Store.get(c, "rem"));
        o.put("streaks", Streaks.load(c));
        o.put("pts", Points.load(c));
        String mem = Memory.rawSnapshot(c);
        if (mem.length() > 0) o.put("mem", mem);
        byte[] plain = o.toString().getBytes("UTF-8");
        if (plain.length > MAX_FILE_BYTES - 48) throw new IllegalArgumentException("Backup too large");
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
        if (file.length < 50 || file.length > MAX_FILE_BYTES || file[0] != 'I' || file[1] != 'R' || file[2] != 'B' || file[3] != '1') throw new Exception("bad file");
        byte[] salt = java.util.Arrays.copyOfRange(file, 4, 20), iv = java.util.Arrays.copyOfRange(file, 20, 32);
        byte[] enc = java.util.Arrays.copyOfRange(file, 32, file.length);
        Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
        ci.init(Cipher.DECRYPT_MODE, new SecretKeySpec(key(pass, salt), "AES"), new GCMParameterSpec(128, iv));
        JSONObject o = new JSONObject(new String(ci.doFinal(enc), "UTF-8"));
        Object payloadVersion = o.opt("v");
        if (!(payloadVersion instanceof Integer) || ((Integer) payloadVersion != 1 && (Integer) payloadVersion != 2)) {
            throw new IllegalArgumentException("Unsupported backup version");
        }
        int version = (Integer) payloadVersion;
        JSONObject progress = null;
        boolean enabled = false;
        int minutes = -1;
        if (version == 2) {
            progress = o.getJSONObject("progress");
            ProgressBackup.validate(progress);
            JSONObject will = o.getJSONObject("wirdReminder");
            if (!(will.opt("enabled") instanceof Boolean) || !(will.opt("minutes") instanceof Integer)) {
                throw new IllegalArgumentException("Invalid reminder settings");
            }
            enabled = will.getBoolean("enabled");
            minutes = will.getInt("minutes");
            if (minutes < (enabled ? 0 : -1) || minutes >= 1440) throw new IllegalArgumentException("Invalid reminder time");
        }
        JSONArray rem = o.has("rem") ? restoredReminders(o.getJSONArray("rem"), System.currentTimeMillis() / 1000L) : null;
        JSONObject st = o.has("streaks") ? o.getJSONObject("streaks") : null;
        JSONObject pt = o.has("pts") ? o.getJSONObject("pts") : null;
        String mem = o.has("mem") ? o.getString("mem") : "";
        if (progress != null) ProgressBackup.apply(c, progress);
        if (rem != null) Store.put(c, "rem", rem);
        if (st != null) Store.sp(c).edit().putString("streaks", st.toString()).apply();
        if (pt != null) Store.sp(c).edit().putString("pts", pt.toString()).apply();
        Memory.restoreSnapshot(c, mem);
        if (progress != null) QuranWirdAlarm.set(c, enabled, minutes);
        return (rem == null ? 0 : rem.length()) + "";
    }

    static JSONArray restoredReminders(JSONArray source, long nowSeconds) throws Exception {
        if (source.length() > 5000) throw new IllegalArgumentException("Too many reminders");
        JSONArray result = new JSONArray();
        java.util.Set<String> seen = new java.util.HashSet<>();
        for (int i = 0; i < source.length(); i++) {
            JSONObject row = source.getJSONObject(i);
            String text = row.getString("text");
            Object rawDue = row.opt("due");
            if (!(rawDue instanceof Integer || rawDue instanceof Long) || text.length() > 4096) {
                throw new IllegalArgumentException("Invalid reminder");
            }
            long due = ((Number) rawDue).longValue();
            if (due <= 0 || due > Long.MAX_VALUE / 1000L) throw new IllegalArgumentException("Invalid reminder timestamp");
            String mode = row.optString("mode", "notify");
            if (!mode.equals("notify") && !mode.equals("alarm") && !mode.equals("say")) {
                throw new IllegalArgumentException("Invalid reminder mode");
            }
            Object id = row.opt("id");
            String identity = id instanceof Number && ((Number) id).longValue() > 0L
                    ? "id:" + id : "rem:" + due + ":" + mode + ":" + text;
            if (!seen.add(identity)) continue;
            // A restored old alarm must not fire immediately on a new phone.
            if (due <= nowSeconds) row.put("done", true);
            result.put(row);
        }
        return result;
    }
}
