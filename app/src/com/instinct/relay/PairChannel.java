package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;

import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;

/**
 * Phone side of the end-to-end relay frames. The server only sees ciphertext.
 * Frame ciphertext = b64u( counter(8, big-endian) || iv(12) || AES-256-GCM(dataKey, iv, plaintext) incl. 16-byte tag ).
 * AAD = "instinct-frame-v1|" + deviceId + "|" + section + "|" + direction + "|" + counter  (direction: "s2p" site to phone, "p2s" phone to site).
 * The phone drops a frame unless: the device is still linked, the section is switched on HERE (phone-held list), the counter is strictly
 * greater than the last accepted one (persisted, so replays after a restart fail), and the GCM tag verifies.
 * Not connected to any socket yet: the phone relay socket is wired only after the server is deployed and QA passes.
 */
final class PairChannel {
    private PairChannel() {}
    static final int MAX_FRAME = 65536;
    private static SharedPreferences sp(Context c) { return c.getSharedPreferences("pair_state", Context.MODE_PRIVATE); }

    static void setSections(Context c, String deviceId, java.util.List<String> sections) {
        sp(c).edit().putStringSet("sec_" + deviceId, new HashSet<>(sections)).apply();
    }
    static void forget(Context c, String deviceId) {
        sp(c).edit().remove("sec_" + deviceId).remove("rx_" + deviceId).remove("tx_" + deviceId).apply();
    }
    static void forgetAll(Context c) { sp(c).edit().clear().apply(); }
    /** Device ids this phone still holds a key for (so a device can be removed locally when the server cannot be reached). */
    static java.util.List<String> localIds(Context c) {
        java.util.List<String> out = new java.util.ArrayList<>();
        for (String k : sp(c).getAll().keySet()) if (k.startsWith("sec_")) out.add(k.substring(4));
        return out;
    }

    /**
     * Commands a linked browser may send over the "relay" section. Whitelist only: anything not listed is dropped.
     * Calls and SMS are never accepted from browser frames; they would need a fresh on-phone confirmation, which does not exist yet.
     */
    private static final Set<String> RELAY_WHITELIST = new HashSet<>(Arrays.asList("ping", "status"));
    static boolean relayCommandAllowed(String cmd) {
        if (cmd == null) return false;
        String k = cmd.trim().toLowerCase(java.util.Locale.US);
        if (k.equals("call") || k.equals("sms") || k.startsWith("call_") || k.startsWith("sms_")) return false;
        return RELAY_WHITELIST.contains(k);
    }

    static boolean allowed(Context c, String deviceId, String section) {
        if ("relay".equals(section)) return sp(c).getStringSet("sec_" + deviceId, null) != null;
        Set<String> s = sp(c).getStringSet("sec_" + deviceId, null);
        return s != null && s.contains(section);
    }

    /** Returns the plaintext, or null when the frame must be dropped (never throws on bad input). */
    static byte[] open(Context c, String deviceId, String section, String frameB64u) { return open(c, deviceId, section, "s2p", frameB64u); }

    static synchronized byte[] open(Context c, String deviceId, String section, String dir, String frameB64u) {
        try {
            if (frameB64u == null || frameB64u.length() > MAX_FRAME * 2) return null;
            if (!allowed(c, deviceId, section)) return null;
            byte[] dk = PairCrypto.loadDataKey(c, deviceId);
            if (dk == null) return null;
            byte[] f = PairCrypto.unb64u(frameB64u);
            if (f.length < 8 + 12 + 16) return null;
            long counter = ByteBuffer.wrap(f, 0, 8).getLong();
            long last = sp(c).getLong("rx_" + deviceId, 0L);
            if (counter <= last) return null; // replay or reorder
            byte[] iv = Arrays.copyOfRange(f, 8, 20);
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
            ci.init(Cipher.DECRYPT_MODE, new SecretKeySpec(dk, "AES"), new GCMParameterSpec(128, iv));
            ci.updateAAD(aad(deviceId, section, dir, counter));
            byte[] pt = ci.doFinal(f, 20, f.length - 20);
            Arrays.fill(dk, (byte) 0);
            sp(c).edit().putLong("rx_" + deviceId, counter).commit(); // only advance after the tag verified
            return pt;
        } catch (Throwable e) { return null; }
    }

    /** Encrypts a phone-to-site frame body with the next outgoing counter. Returns null if the section is off. */
    static String seal(Context c, String deviceId, String section, byte[] plaintext) { return seal(c, deviceId, section, "p2s", plaintext); }

    static synchronized String seal(Context c, String deviceId, String section, String dir, byte[] plaintext) {
        try {
            if (!allowed(c, deviceId, section) || plaintext.length > MAX_FRAME - 64) return null;
            byte[] dk = PairCrypto.loadDataKey(c, deviceId);
            if (dk == null) return null;
            long counter = sp(c).getLong("tx_" + deviceId, 0L) + 1;
            sp(c).edit().putLong("tx_" + deviceId, counter).commit();
            byte[] iv = PairCrypto.rand(12);
            Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
            ci.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(dk, "AES"), new GCMParameterSpec(128, iv));
            ci.updateAAD(aad(deviceId, section, dir, counter));
            byte[] ct = ci.doFinal(plaintext);
            Arrays.fill(dk, (byte) 0);
            ByteBuffer bb = ByteBuffer.allocate(8 + 12 + ct.length);
            bb.putLong(counter).put(iv).put(ct);
            return PairCrypto.b64u(bb.array());
        } catch (Throwable e) { return null; }
    }

    private static byte[] aad(String deviceId, String section, String dir, long counter) {
        return ("instinct-frame-v1|" + deviceId + "|" + section + "|" + dir + "|" + counter).getBytes(StandardCharsets.UTF_8);
    }
}
