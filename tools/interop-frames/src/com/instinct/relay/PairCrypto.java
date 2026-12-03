package com.instinct.relay;
// TEST STUB: only what PairChannel needs. The data key is fixed by the harness; real PairCrypto uses the Keystore (not testable on a JVM).
import android.content.Context;
final class PairCrypto {
  static byte[] KEY;
  static String b64u(byte[] b) { return java.util.Base64.getUrlEncoder().withoutPadding().encodeToString(b); }
  static byte[] unb64u(String s) { return java.util.Base64.getUrlDecoder().decode(s); }
  static byte[] rand(int n) { byte[] b = new byte[n]; new java.security.SecureRandom().nextBytes(b); return b; }
  static byte[] loadDataKey(Context c, String id) { return KEY == null ? null : KEY.clone(); }
}
