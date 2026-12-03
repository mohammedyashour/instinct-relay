package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;

import java.math.BigInteger;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.PrivateKey;
import java.security.SecureRandom;
import java.security.Signature;
import java.security.interfaces.ECPublicKey;
import java.security.spec.ECGenParameterSpec;
import java.security.spec.ECParameterSpec;
import java.security.spec.ECPoint;
import java.security.spec.ECPublicKeySpec;
import java.util.Arrays;

import javax.crypto.Cipher;
import javax.crypto.KeyAgreement;
import javax.crypto.Mac;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;

/**
 * Crypto for QR pairing (contract v1/v1.1, see server/CONTRACT-v1.md).
 * The phone identity is an ECDSA P-256 key that never leaves the Android Keystore.
 * Data keys (one per linked browser) are stored only encrypted by a second, non-exportable Keystore key.
 */
final class PairCrypto {
    private PairCrypto() {}
    private static final String EC_ALIAS = "relay_pair_ec";
    private static final String AES_ALIAS = "relay_pair_aes";
    private static final SecureRandom RNG = new SecureRandom();

    // ---- encoding ----
    static String b64u(byte[] b) { return Base64.encodeToString(b, Base64.NO_WRAP | Base64.NO_PADDING | Base64.URL_SAFE); }
    static byte[] unb64u(String s) { return Base64.decode(s, Base64.NO_WRAP | Base64.NO_PADDING | Base64.URL_SAFE); }
    static byte[] sha256(byte[] in) throws Exception { return MessageDigest.getInstance("SHA-256").digest(in); }
    static byte[] rand(int n) { byte[] b = new byte[n]; RNG.nextBytes(b); return b; }

    // ---- phone identity key (Keystore, non-exportable) ----
    private static KeyStore ks() throws Exception { KeyStore k = KeyStore.getInstance("AndroidKeyStore"); k.load(null); return k; }

    static void ensureKey() throws Exception {
        if (ks().containsAlias(EC_ALIAS)) return;
        KeyPairGenerator g = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore");
        g.initialize(new KeyGenParameterSpec.Builder(EC_ALIAS, KeyProperties.PURPOSE_SIGN | KeyProperties.PURPOSE_VERIFY)
                .setAlgorithmParameterSpec(new ECGenParameterSpec("secp256r1"))
                .setDigests(KeyProperties.DIGEST_SHA256).build());
        g.generateKeyPair();
    }

    /** 65-byte uncompressed point 0x04||X||Y. */
    static byte[] phonePub() throws Exception {
        ensureKey();
        ECPublicKey pk = (ECPublicKey) ks().getCertificate(EC_ALIAS).getPublicKey();
        return point65(pk.getW());
    }

    static String phoneId() throws Exception { return b64u(sha256(phonePub())).substring(0, 22); }

    /** SHA256withECDSA, returned as raw 64-byte r||s (P1363) base64url. */
    static String sign(String message) throws Exception {
        ensureKey();
        Signature s = Signature.getInstance("SHA256withECDSA");
        s.initSign((PrivateKey) ks().getKey(EC_ALIAS, null));
        s.update(message.getBytes(StandardCharsets.UTF_8));
        return b64u(derToRaw(s.sign()));
    }

    static byte[] derToRaw(byte[] der) {
        int i = 2; if ((der[1] & 0x80) != 0) i += (der[1] & 0x7f);
        int rl = der[i + 1] & 0xff; byte[] r = Arrays.copyOfRange(der, i + 2, i + 2 + rl); i += 2 + rl;
        int sl = der[i + 1] & 0xff; byte[] s = Arrays.copyOfRange(der, i + 2, i + 2 + sl);
        byte[] out = new byte[64];
        copyFixed(r, out, 0); copyFixed(s, out, 32);
        return out;
    }
    private static void copyFixed(byte[] v, byte[] out, int off) {
        int start = 0; while (start < v.length - 1 && v[start] == 0) start++;
        int len = v.length - start;
        System.arraycopy(v, start, out, off + 32 - len, len);
    }
    private static byte[] fixed32(BigInteger n) {
        byte[] b = n.toByteArray(); byte[] o = new byte[32];
        int start = Math.max(0, b.length - 32), len = b.length - start;
        System.arraycopy(b, start, o, 32 - len, len); return o;
    }
    static byte[] point65(ECPoint w) {
        byte[] o = new byte[65]; o[0] = 4;
        System.arraycopy(fixed32(w.getAffineX()), 0, o, 1, 32);
        System.arraycopy(fixed32(w.getAffineY()), 0, o, 33, 32);
        return o;
    }

    // ---- ECIES wrap of a data key to the browser's ECDH key (contract: wrapped_key) ----
    /** eph_pub(65) || iv(12) || AES-256-GCM(key, iv, dataKey, aad=sid) incl. tag, base64url. */
    static String wrap(byte[] browserPub65, String sid, byte[] dataKey) throws Exception {
        if (browserPub65.length != 65 || browserPub65[0] != 4) throw new IllegalArgumentException("bad browser key");
        KeyPairGenerator g = KeyPairGenerator.getInstance("EC");
        g.initialize(new ECGenParameterSpec("secp256r1"));
        KeyPair eph = g.generateKeyPair();
        ECParameterSpec params = ((ECPublicKey) eph.getPublic()).getParams();
        ECPoint w = new ECPoint(new BigInteger(1, Arrays.copyOfRange(browserPub65, 1, 33)), new BigInteger(1, Arrays.copyOfRange(browserPub65, 33, 65)));
        java.security.PublicKey bp = KeyFactory.getInstance("EC").generatePublic(new ECPublicKeySpec(w, params)); // throws if the point is not on the curve
        KeyAgreement ka = KeyAgreement.getInstance("ECDH");
        ka.init(eph.getPrivate()); ka.doPhase(bp, true);
        byte[] key = hkdf(ka.generateSecret(), sid.getBytes(StandardCharsets.UTF_8), "instinct-pair-v1".getBytes(StandardCharsets.UTF_8), 32);
        byte[] iv = rand(12);
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(key, "AES"), new GCMParameterSpec(128, iv));
        c.updateAAD(sid.getBytes(StandardCharsets.UTF_8));
        byte[] ct = c.doFinal(dataKey);
        ByteBuffer bb = ByteBuffer.allocate(65 + 12 + ct.length);
        bb.put(point65(((ECPublicKey) eph.getPublic()).getW())).put(iv).put(ct);
        Arrays.fill(key, (byte) 0);
        return b64u(bb.array());
    }

    static byte[] hkdf(byte[] ikm, byte[] salt, byte[] info, int len) throws Exception {
        Mac m = Mac.getInstance("HmacSHA256");
        m.init(new SecretKeySpec(salt.length == 0 ? new byte[32] : salt, "HmacSHA256"));
        byte[] prk = m.doFinal(ikm);
        m.init(new SecretKeySpec(prk, "HmacSHA256"));
        byte[] out = new byte[len], t = new byte[0]; int pos = 0; byte ctr = 1;
        while (pos < len) {
            m.update(t); m.update(info); m.update(ctr++);
            t = m.doFinal();
            int n = Math.min(t.length, len - pos);
            System.arraycopy(t, 0, out, pos, n); pos += n;
        }
        return out;
    }

    /** 8 digits shown on both the phone and the site: uint32_be(SHA-256(browser_pub || phone_pub)[0..4]) mod 1e8. */
    static String verifyCode(byte[] browserPub65, byte[] phonePub65) throws Exception {
        MessageDigest d = MessageDigest.getInstance("SHA-256");
        d.update(browserPub65); d.update(phonePub65);
        byte[] h = d.digest();
        long v = ((h[0] & 0xffL) << 24) | ((h[1] & 0xffL) << 16) | ((h[2] & 0xffL) << 8) | (h[3] & 0xffL);
        return String.format(java.util.Locale.US, "%08d", v % 100000000L);
    }

    // ---- data keys at rest: AES-GCM under a non-exportable Keystore key ----
    private static SecretKey aes() throws Exception {
        KeyStore k = ks();
        if (!k.containsAlias(AES_ALIAS)) {
            javax.crypto.KeyGenerator g = javax.crypto.KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
            g.init(new KeyGenParameterSpec.Builder(AES_ALIAS, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256).build());
            return g.generateKey();
        }
        return (SecretKey) k.getKey(AES_ALIAS, null);
    }
    private static SharedPreferences store(Context c) { return c.getSharedPreferences("pair_keys", Context.MODE_PRIVATE); }

    static void saveDataKey(Context c, String deviceId, byte[] dataKey) throws Exception {
        Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
        ci.init(Cipher.ENCRYPT_MODE, aes());
        byte[] ct = ci.doFinal(dataKey);
        store(c).edit().putString("dk_" + deviceId, b64u(ci.getIV()) + "." + b64u(ct)).apply();
    }
    static byte[] loadDataKey(Context c, String deviceId) throws Exception {
        String v = store(c).getString("dk_" + deviceId, null);
        if (v == null) return null;
        String[] p = v.split("\\.");
        Cipher ci = Cipher.getInstance("AES/GCM/NoPadding");
        ci.init(Cipher.DECRYPT_MODE, aes(), new GCMParameterSpec(128, unb64u(p[0])));
        return ci.doFinal(unb64u(p[1]));
    }
    static void dropDataKey(Context c, String deviceId) { store(c).edit().remove("dk_" + deviceId).apply(); }
    static void dropAllDataKeys(Context c) { store(c).edit().clear().apply(); }
}
