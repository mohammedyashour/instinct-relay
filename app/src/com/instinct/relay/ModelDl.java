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

    static void start(final Context ctx0, final String key, final String url, final String sha, final int mb, final File part, final Finisher fin, final String label) {
        final Context ctx = ctx0.getApplicationContext();
        final S st = new S();
        if (states.putIfAbsent(key, st) != null) return;
        try { Intent i = new Intent(ctx, DownloadService.class); ctx.startForegroundService(i); } catch (Throwable ignored) { }
        new Thread(new Runnable() { @Override public void run() {
            boolean keep = false;
            try {
                part.getParentFile().mkdirs();
                MessageDigest md = MessageDigest.getInstance("SHA-256");
                boolean resume = part.isFile() && part.length() > 0;
                long off = 0;
                HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
                c.setConnectTimeout(20000); c.setReadTimeout(40000); c.setInstanceFollowRedirects(true);
                if (resume) { off = part.length(); c.setRequestProperty("Range", "bytes=" + off + "-"); }
                int code = c.getResponseCode();
                if (resume && code == 416) { c.disconnect(); part.delete(); resume = false; off = 0; c = (HttpURLConnection) new URL(url).openConnection(); c.setConnectTimeout(20000); c.setReadTimeout(40000); c.setInstanceFollowRedirects(true); code = c.getResponseCode(); }
                if (resume && code == 200) { resume = false; off = 0; part.delete(); }
                else if (resume && code != 206) throw new Exception("HTTP " + code);
                else if (!resume && code != 200) throw new Exception("HTTP " + code);
                if (resume) {
                    st.note = "عم يفحص الجزء المنزّل قبل ما يكمل...";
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
                st.phase = "fin"; st.note = "عم يجهّز النموذج...";
                fin.finish(part);
                part.delete();
                st.note = "تم التنزيل";
            } catch (Throwable t) {
                boolean stopped = st.stop && "STOP".equals(String.valueOf(t.getMessage()));
                boolean net = t instanceof java.io.IOException && !stopped;
                if (stopped && !st.discard) { keep = true; st.note = "متوقف مؤقتاً"; }
                else if (stopped) st.note = "انلغى التنزيل";
                else if (net && part.isFile() && part.length() > 0) { keep = true; st.note = "انقطع التنزيل، بتقدر تكمل"; }
                else st.note = "فشل التنزيل: " + String.valueOf(t.getMessage());
                if (!keep) part.delete();
            } finally {
                final String done = st.note;
                states.remove(key);
                lastNotes.put(key, done);
                if (states.isEmpty()) { try { ctx.stopService(new Intent(ctx, DownloadService.class)); } catch (Throwable ignored) { } }
                else DownloadService.update(ctx);
            }
        } }).start();
    }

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
