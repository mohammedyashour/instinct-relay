package com.instinct.relay;
import android.content.*; import java.util.*; import java.nio.file.*;
public class FrameHarness {
  static class Prefs implements SharedPreferences { Map<String,Object> m = new HashMap<>();
    public Editor edit() { return new Editor() {
      public Editor putString(String k,String v){m.put(k,v);return this;} public Editor putLong(String k,long v){m.put(k,v);return this;}
      public Editor putStringSet(String k,Set<String> v){m.put(k,v);return this;} public Editor remove(String k){m.remove(k);return this;}
      public Editor clear(){m.clear();return this;} public void apply(){} public boolean commit(){return true;} }; }
    public String getString(String k,String d){Object o=m.get(k);return o==null?d:(String)o;} public boolean getBoolean(String k,boolean d){return d;}
    @SuppressWarnings("unchecked") public Set<String> getStringSet(String k,Set<String> d){Object o=m.get(k);return o==null?d:(Set<String>)o;}
    public long getLong(String k,long d){Object o=m.get(k);return o==null?d:(Long)o;} public Map<String,?> getAll(){return m;} }
  public static void main(String[] a) throws Exception {
    String[] in = new String(Files.readAllBytes(Paths.get(a[0])), "UTF-8").split("\n");
    PairCrypto.KEY = PairCrypto.unb64u(in[0]);
    final Prefs p = new Prefs();
    Context c = new Context() { public SharedPreferences getSharedPreferences(String n,int m){ return p; } };
    PairChannel.setSections(c, "mailbox", Arrays.asList("cmd","reply","mem"));
    StringBuilder out = new StringBuilder();
    // lines 1..: "label<TAB>section<TAB>frame" opened as a2p
    for (int i = 1; i < in.length; i++) { if (in[i].isEmpty()) continue; String[] f = in[i].split("\t");
      byte[] pt = PairChannel.open(c, "mailbox", f[1], "a2p", f[2]);
      out.append(f[0]).append('\t').append(pt == null ? "DROP" : new String(pt, "UTF-8")).append('\n'); }
    // Java seals 3 replies
    for (int i = 0; i < 3; i++) out.append("SEAL\t").append(PairChannel.seal(c, "mailbox", "reply", "p2a", ("{\"ok\":true,\"n\":" + i + ",\"t\":\"\u0645\u0631\u062d\u0628\u0627\"}").getBytes("UTF-8"))).append('\n');
    // section not allowed: remove "cmd" and try
    PairChannel.setSections(c, "mailbox", Arrays.asList("reply"));
    out.append("NOT_ALLOWED\t").append(PairChannel.open(c, "mailbox", "cmd", "a2p", in[1].split("\t")[2]) == null ? "DROP" : "OPENED").append('\n');
    Files.write(Paths.get(a[1]), out.toString().getBytes("UTF-8"));
  }
}
