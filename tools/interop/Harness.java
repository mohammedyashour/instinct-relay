package com.instinct.relay;
import java.security.*; import java.security.spec.*; import java.security.interfaces.ECPublicKey; import java.nio.file.*;
public class Harness {
  public static void main(String[] a) throws Exception {
    String bpubS = new String(Files.readAllBytes(Paths.get(a[0]))).trim();
    String sid = "AbCdEfGhIjKlMnOpQrStUv";
    byte[] bpub = PairCrypto.unb64u(bpubS);
    KeyPairGenerator g = KeyPairGenerator.getInstance("EC"); g.initialize(new ECGenParameterSpec("secp256r1")); KeyPair kp = g.generateKeyPair();
    byte[] ppub = PairCrypto.point65(((ECPublicKey) kp.getPublic()).getW());
    byte[] dk = PairCrypto.rand(32);
    String wrapped = PairCrypto.wrap(bpub, sid, dk);
    String name = "Chrome \u0645\u062a\u0635\u0641\u062d", secs = "relay,chat", ts = String.valueOf(System.currentTimeMillis());
    String m1 = "approve\n" + sid + "\n" + bpubS + "\n" + wrapped + "\n" + name + "\n" + secs + "\n" + ts;
    String m2 = "GET\nexample.workers.dev\n/devices\n" + ts + "\n" + PairCrypto.b64u(PairCrypto.sha256(new byte[0]));
    // many signatures so DER-to-raw padding edge cases (short r/s, leading zeros) get exercised
    StringBuilder sigs = new StringBuilder();
    for (int i = 0; i < 300; i++) {
      String m = m2 + "#" + i;
      Signature s = Signature.getInstance("SHA256withECDSA"); s.initSign(kp.getPrivate()); s.update(m.getBytes("UTF-8"));
      sigs.append(i == 0 ? "" : ",").append("[\"").append(m.replace("\n", "\\n")).append("\",\"").append(PairCrypto.b64u(PairCrypto.derToRaw(s.sign()))).append("\"]");
    }
    Signature s = Signature.getInstance("SHA256withECDSA"); s.initSign(kp.getPrivate()); s.update(m1.getBytes("UTF-8"));
    String sig1 = PairCrypto.b64u(PairCrypto.derToRaw(s.sign()));
    String out = "{\"sid\":\"" + sid + "\",\"phone_pub\":\"" + PairCrypto.b64u(ppub) + "\",\"data_key\":\"" + PairCrypto.b64u(dk) + "\",\"wrapped\":\"" + wrapped + "\","
      + "\"approve\":{\"name\":\"" + name + "\",\"secs\":\"" + secs + "\",\"ts\":\"" + ts + "\",\"sig\":\"" + sig1 + "\"},"
      + "\"code\":\"" + PairCrypto.verifyCode(bpub, ppub) + "\",\"sigs\":[" + sigs + "]}";
    Files.write(Paths.get(a[1]), out.getBytes("UTF-8"));
    System.out.println("java ok, wrapped bytes=" + PairCrypto.unb64u(wrapped).length);
  }
}
