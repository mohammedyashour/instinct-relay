package com.instinct.relay;

import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/** Encrypts small private strings (memory, profile) at rest with an AES-256-GCM key that lives in the Android Keystore and cannot be exported.
 *  Format "e1:iv:ciphertext". A label is bound in as associated data, so a blob cannot be swapped between fields. Never logs anything. */
final class SecureStore {
    private static final String ALIAS = "relay_local_v1";
    static boolean isEnc(String s) { return s != null && s.startsWith("e1:"); }

    private static SecretKey key() throws Exception {
        KeyStore ks = KeyStore.getInstance("AndroidKeyStore"); ks.load(null);
        if (!ks.containsAlias(ALIAS)) {
            KeyGenerator kg = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
            kg.init(new KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setKeySize(256).build());
            kg.generateKey();
        }
        return (SecretKey) ks.getKey(ALIAS, null);
    }

    static String enc(String label, String plain) throws Exception {
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.ENCRYPT_MODE, key());
        c.updateAAD(label.getBytes("UTF-8"));
        byte[] ct = c.doFinal(plain.getBytes("UTF-8"));
        return "e1:" + Base64.encodeToString(c.getIV(), Base64.NO_WRAP) + ":" + Base64.encodeToString(ct, Base64.NO_WRAP);
    }

    /** Decrypts; a legacy plain value (not starting with e1:) is returned as is so older data is read once and re-saved encrypted. */
    static String dec(String label, String s) throws Exception {
        if (!isEnc(s)) return s;
        String[] p = s.split(":");
        if (p.length != 3) throw new Exception("format");
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, Base64.decode(p[1], Base64.NO_WRAP)));
        c.updateAAD(label.getBytes("UTF-8"));
        return new String(c.doFinal(Base64.decode(p[2], Base64.NO_WRAP)), "UTF-8");
    }

    // ---- API keys kept in the "settings" prefs: encrypted at rest, plain values migrate on first read, never cleared by sign-out ----
    static String getKey(android.content.Context c, String name) {
        try {
            android.content.SharedPreferences sp = c.getSharedPreferences("settings", android.content.Context.MODE_PRIVATE);
            String v = sp.getString(name, "");
            if (v == null || v.isEmpty()) return "";
            String plain = dec("key:" + name, v).trim();
            if (!isEnc(v) && !plain.isEmpty()) { try { sp.edit().putString(name, enc("key:" + name, plain)).apply(); } catch (Throwable ignored) {} }
            return plain;
        } catch (Throwable e) { return ""; }
    }
    static android.content.SharedPreferences.Editor putKey(android.content.SharedPreferences.Editor e, String name, String v) {
        v = v == null ? "" : v.trim();
        if (v.isEmpty()) return e.putString(name, "");
        try { return e.putString(name, enc("key:" + name, v)); } catch (Throwable t) { return e.putString(name, v); } // never lose the key if the Keystore fails
    }
}
