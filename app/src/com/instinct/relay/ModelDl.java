package com.instinct.relay;

import android.content.Context;
import android.content.Intent;
import org.apache.commons.compress.archivers.tar.TarArchiveEntry;
import org.apache.commons.compress.archivers.tar.TarArchiveInputStream;
import org.apache.commons.compress.compressors.bzip2.BZip2CompressorInputStream;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

// One download manager for every model: several at once, pause/resume (HTTP Range, partial file kept), cancel, SHA-256 check on the whole file,
// then the model-specific finish step (move or unpack). While anything downloads, DownloadService keeps the process alive with a notification.
final class ModelDl {
    interface Finisher { void finish(File archive) throws Exception; }
    static final class S {
        volatile int progress; volatile String note = ""; volatile boolean stop, discard; volatile long got, total; volatile String phase = "dl";
    }
    static final Map<String, S> states = new ConcurrentHashMap<String, S>();

    static boolean active(String key) { return states.containsKey(key); }
    static int activeCount() { return states.size(); }
    static S state(String key) { return states.get(key); }
    static void pause(String key) { S s = states.get(key); if (s != null) s.stop = true; }
    static void cancel(String key) { S s = states.get(key); if (s != null) { s.discard = true; s.stop = true; } }

    static final class Transient extends java.io.IOException { Transient(String m) { super(m); } }
    private static void checkCode(int code, boolean ok) throws java.io.IOException {
        if (ok) return;
        if (code >= 500 || code == 429 || code == 408) throw new Transient("السيرفر مشغول (HTTP " + code + ")، جرّب بعدين");
        throw new java.io.IOException("HTTP " + code);
    }
    private static String sha256(File f, S st) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-256");
        InputStream pi = new java.io.BufferedInputStream(new FileInputStream(f), 1 << 16);
        byte[] hb = new byte[1 << 16]; int hn;
        while ((hn = pi.read(hb)) > 0) { md.update(hb, 0, hn); if (st.stop) { pi.close(); throw new java.io.IOException("STOP"); } }
        pi.close();
        StringBuilder hex = new StringBuilder();
        for (byte b : md.digest()) hex.append(String.format("%02x", b));
        return hex.toString();
    }

    /** factor: disk needed per byte of download (about 1.1 for a single file, 2.2 for an archive that gets unpacked). */
    static void start(final Context ctx0, final String key, final String url, final String sha, final int mb, final File part, final Finisher fin, final String label, final double factor) {
        final Context ctx = ctx0.getApplicationContext();
        if (states.containsKey(key)) return;
        // free space check: this download plus what the running ones still need
        long need = (long) (mb * 1000000L * factor) - (part.isFile() ? part.length() : 0);
        for (S o : states.values()) need += (long) (Math.max(0, o.total - o.got) * 1.2);
        long free = new android.os.StatFs(ctx.getFilesDir().getAbsolutePath()).getAvailableBytes();
        if (need > free) { lastNotes.put(key, "المساحة ما بتكفي: محتاج حوالي " + (need / 1000000) + " MB وفاضي " + (free / 1000000) + " MB"); return; }
        final S st = new S();
        if (states.putIfAbsent(key, st) != null) return;
        try { Intent i = new Intent(ctx, DownloadService.class); ctx.startForegroundService(i); } catch (Throwable ignored) { }
        new Thread(new Runnable() { @Override public void run() {
            boolean keep = false;
            try {
                part.getParentFile().mkdirs();
                boolean verified = false;
                boolean resume = part.isFile() && part.length() > 0;
                MessageDigest md = MessageDigest.getInstance("SHA-256");
                if (resume) {
                    // a fully downloaded file (e.g. unpacking failed last time) is checked first and not downloaded again
                    st.note = "عم يفحص الجزء المنزّل قبل ما يكمل...";
                    if (sha256(part, st).equals(sha)) verified = true;
                }
                if (!verified) {
                    long off = 0;
                    HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
                    c.setConnectTimeout(20000); c.setReadTimeout(40000); c.setInstanceFollowRedirects(true);
                    if (resume) { off = part.length(); c.setRequestProperty("Range", "bytes=" + off + "-"); }
                    int code = c.getResponseCode();
                    if (resume && code == 416) { c.disconnect(); part.delete(); resume = false; off = 0; c = (HttpURLConnection) new URL(url).openConnection(); c.setConnectTimeout(20000); c.setReadTimeout(40000); c.setInstanceFollowRedirects(true); code = c.getResponseCode(); }
                    if (resume && code == 200) { resume = false; off = 0; part.delete(); }
                    else if (resume) checkCode(code, code == 206);
                    else checkCode(code, code == 200);
                    if (resume) {
                        InputStream pi = new java.io.BufferedInputStream(new FileInputStream(part), 1 << 16);
                        byte[] hb = new byte[1 << 16]; int hn;
                        while ((hn = pi.read(hb)) > 0) { md.update(hb, 0, hn); if (st.stop) { pi.close(); throw new java.io.IOException("STOP"); } }
                        pi.close();
                    }
                    long len = c.getContentLengthLong();
                    st.total = len > 0 ? off + len : mb * 1000000L; st.got = off; st.note = "";
                    InputStream in = c.getInputStream();
                    FileOutputStream fo = new FileOutputStream(part, resume);
                    byte[] buf = new byte[1 << 16]; int n; long lastNote = 0;
                    try {
                        while ((n = in.read(buf)) > 0) {
                            if (st.stop) throw new java.io.IOException("STOP");
                            fo.write(buf, 0, n); md.update(buf, 0, n); st.got += n;
                            st.progress = (int) Math.min(99, st.got * 100 / st.total);
                            long now = System.currentTimeMillis();
                            if (now - lastNote > 1000) { lastNote = now; DownloadService.update(ctx); }
                        }
                    } finally { try { fo.close(); } catch (Throwable ignored) { } try { in.close(); } catch (Throwable ignored) { } }
                    StringBuilder hex = new StringBuilder();
                    for (byte b : md.digest()) hex.append(String.format("%02x", b));
                    if (!hex.toString().equals(sha)) throw new Exception("الملف ما طابق التحقق، انحذف");
                }
                verified = true; st.progress = 99;
                st.phase = "fin"; st.note = "عم يجهّز النموذج...";
                try { fin.finish(part); } catch (Throwable ft) {
                    keep = part.isFile(); // verified file stays, so retry does not download again
                    st.note = "فشل تجهيز النموذج: " + String.valueOf(ft.getMessage()) + (keep ? " (الملف المنزّل محفوظ، اضغط استكمال)" : "");
                    throw new Fin();
                }
                part.delete();
                st.note = "تم التنزيل";
            } catch (Fin f) {
                // note already set; keep decided above
            } catch (Throwable t) {
                boolean stopped = st.stop && "STOP".equals(String.valueOf(t.getMessage()));
                boolean net = t instanceof java.io.IOException && !stopped && !(t instanceof Transient) && !String.valueOf(t.getMessage()).startsWith("HTTP");
                if (stopped && !st.discard) { keep = true; st.note = "متوقف مؤقتاً"; }
                else if (stopped) st.note = "انلغى التنزيل";
                else if (t instanceof Transient) { keep = part.isFile() && part.length() > 0; st.note = String.valueOf(t.getMessage()); }
                else if (net && part.isFile() && part.length() > 0) { keep = true; st.note = "انقطع التنزيل، بتقدر تكمل"; }
                else st.note = "فشل التنزيل: " + String.valueOf(t.getMessage());
                if (!keep) part.delete();
            } finally {
                states.remove(key);
                lastNotes.put(key, st.note);
                DownloadService.update(ctx); // the service stops itself when nothing is left
            }
        } }).start();
    }
    private static final class Fin extends Exception { }

    // last finished message per model, shown on its card until the next start
    static final Map<String, String> lastNotes = new ConcurrentHashMap<String, String>();

    /** Unpack a .tar.bz2 into outDir, dropping the first path component and never writing outside outDir. */
    static void extractTar(File archive, File outDir) throws Exception {
        TarArchiveInputStream tar = new TarArchiveInputStream(new BZip2CompressorInputStream(new java.io.BufferedInputStream(new FileInputStream(archive), 1 << 16)));
        try {
            TarArchiveEntry e; byte[] buf = new byte[1 << 16];
            while ((e = tar.getNextTarEntry()) != null) {
                String name = e.getName(); int slash = name.indexOf('/');
                if (slash < 0) continue;
                String rel = name.substring(slash + 1);
                if (rel.length() == 0) continue;
                File out = new File(outDir, rel);
                if (!out.getCanonicalPath().startsWith(outDir.getCanonicalPath() + File.separator)) continue;
                if (e.isDirectory()) { out.mkdirs(); continue; }
                if (!e.isFile()) continue;
                out.getParentFile().mkdirs();
                FileOutputStream fo = new FileOutputStream(out);
                int n; while ((n = tar.read(buf)) > 0) fo.write(buf, 0, n);
                fo.close();
            }
        } finally { tar.close(); }
    }
}
