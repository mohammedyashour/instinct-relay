package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioTrack;
import android.net.ConnectivityManager;
import android.net.NetworkCapabilities;

import com.k2fsa.sherpa.onnx.GeneratedAudio;
import com.k2fsa.sherpa.onnx.GenerationConfig;
import com.k2fsa.sherpa.onnx.OfflineTtsSupertonicModelConfig;
import com.k2fsa.sherpa.onnx.OfflineTts;
import com.k2fsa.sherpa.onnx.OfflineTtsConfig;
import com.k2fsa.sherpa.onnx.OfflineTtsKokoroModelConfig;
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig;
import com.k2fsa.sherpa.onnx.OfflineTtsVitsModelConfig;

import org.apache.commons.compress.archivers.tar.TarArchiveEntry;
import org.apache.commons.compress.archivers.tar.TarArchiveInputStream;
import org.apache.commons.compress.compressors.bzip2.BZip2CompressorInputStream;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.DigestInputStream;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.concurrent.LinkedBlockingQueue;

// Offline (no internet) Arabic voices, run on the phone with sherpa-onnx. The model files are downloaded once from the
// sherpa-onnx GitHub releases (public files, nothing about the user is sent), checked against a pinned SHA-256, and kept in the app's private storage.
// Nothing here ever sees names, numbers or messages except the text that is being spoken, and that text never leaves the phone.
public class OfflineVoice {
    static final class M {
        final String id, label, desc, dir, file, kind, url, sha; final int mb;
        M(String id, String label, String desc, String dir, String file, String kind, String archive, String sha, int mb) {
            this.id = id; this.label = label; this.desc = desc; this.dir = dir; this.file = file; this.kind = kind; this.sha = sha; this.mb = mb;
            this.url = "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/" + archive;
        }
    }

    static final M[] MODELS = {
        new M("nabra", "نابرا (موصى به، فصحى)", "نموذج Kokoro مدرّب على العربية الفصحى. رخصة Apache-2.0. الأكبر والأبطأ.",
            "nabra-82m-arabic-int8", "model.int8.onnx", "kokoro", "nabra-82m-arabic-int8.tar.bz2",
            "a8608a504b1db4dd538b821409fe50b2d5cf37650c0a8753fa215bd6445e9964", 83),
        new M("kareem", "كريم (أردني، صوت رجالي)", "نموذج Piper متوسط. صغير وسريع. رخصة بيانات الصوت غير واضحة، للاستخدام الشخصي.",
            "vits-piper-ar_JO-kareem-medium-int8", "ar_JO-kareem-medium.onnx", "vits", "vits-piper-ar_JO-kareem-medium-int8.tar.bz2",
            "215910431bbe8236b77242b19d869a4eda6073e9cd424bec45b6d4a59a790d82", 21),
        new M("miro", "ميرو (صوت رجالي)", "نموذج Piper عالي الجودة. رخصة CC BY-NC-ND 4.0، للاستخدام الشخصي غير التجاري فقط. صوته هادئ.",
            "vits-piper-ar_JO-SA_miro_V2-high-int8", "ar_JO-SA_miro_V2-high.onnx", "vits", "vits-piper-ar_JO-SA_miro_V2-high-int8.tar.bz2",
            "20f4db99d450986716ea9149a4df068158f69c91bde3859ab28d537ddfc57ce6", 22),
        new M("dii", "دي (صوت رجالي، جودة عالية)", "نموذج Piper عالي الجودة بصوت رجالي أردني. صغير وسريع. رخصة بيانات الصوت غير واضحة، للاستخدام الشخصي.",
            "vits-piper-ar_JO-SA_dii-high-int8", "ar_JO-SA_dii-high.onnx", "vits", "vits-piper-ar_JO-SA_dii-high-int8.tar.bz2",
            "02f6f990b31323b7f36c8c68c3a5dc7f7c9f3db555c632310693cf7d82b9540e", 22),
        new M("supertonic3", "سوبرتونيك 3 (10 أصوات، عربي)", "نموذج Supertonic 3 بدقة int8، 31 لغة منها العربية، 10 أصوات تختار منها. رخصة MIT. الأكبر (129 ميغا) وأبطأ على الجوالات الضعيفة. صوته 44 كيلوهرتز.",
            "sherpa-onnx-supertonic-3-tts-int8-2026-05-11", "vector_estimator.int8.onnx", "supertonic", "sherpa-onnx-supertonic-3-tts-int8-2026-05-11.tar.bz2",
            "82fa96f91c4ef8abaae3a14a3f4153facf88bed821d1f7331cec2700f432c427", 129)
    };

    static int supertonicVoice(Context c) { return prefs(c).getInt("off_st_sid", 0); }
    static void setSupertonicVoice(Context c, int v) { prefs(c).edit().putInt("off_st_sid", ((v % 10) + 10) % 10).apply(); }

    static M byId(String id) { for (M m : MODELS) if (m.id.equals(id)) return m; return null; }

    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE); }
    static File root(Context c) { return new File(c.getApplicationContext().getFilesDir(), "tts"); }
    static File dirOf(Context c, M m) { return new File(root(c), m.dir); }
    static boolean installed(Context c, M m) { return new File(dirOf(c, m), ".ok").exists() && new File(dirOf(c, m), m.file).exists(); }
    static String selected(Context c) { return prefs(c).getString("off_voice", ""); }
    static void select(Context c, String id) { prefs(c).edit().putString("off_voice", id).apply(); }

    /** True when a chosen, installed offline voice exists. */
    static boolean ready(Context c) {
        M m = byId(selected(c));
        return m != null && installed(c, m) && libOk();
    }

    private static Boolean lib;
    static synchronized boolean libOk() {
        if (lib == null) {
            try { System.loadLibrary("onnxruntime"); System.loadLibrary("sherpa-onnx-jni"); lib = true; } catch (Throwable t) { lib = false; }
        }
        return lib;
    }

    static boolean online(Context c) {
        try {
            ConnectivityManager cm = (ConnectivityManager) c.getApplicationContext().getSystemService(Context.CONNECTIVITY_SERVICE);
            android.net.Network n = cm.getActiveNetwork();
            if (n == null) return false;
            NetworkCapabilities nc = cm.getNetworkCapabilities(n);
            return nc != null && nc.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) && nc.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED);
        } catch (Throwable t) { return true; } // unknown: let the online voice try, it falls back by itself
    }

    // ---------- download ----------
    static volatile boolean stopReq = false;
    static volatile String busyId = "";
    static volatile int progress = 0;      // percent
    static volatile String note = "";      // last message for the settings page

    static void download(final Context ctx0, final String id) {
        final Context ctx = ctx0.getApplicationContext();
        final M m = byId(id);
        if (m == null || busyId.length() > 0) return;
        busyId = id; progress = 0; stopReq = false; note = "عم ينزل...";
        new Thread(new Runnable() {
            @Override public void run() {
                File part = new File(root(ctx), m.dir + ".part");
                try {
                    root(ctx).mkdirs();
                    deleteAll(part);
                    HttpURLConnection c = (HttpURLConnection) new URL(m.url).openConnection();
                    c.setConnectTimeout(20000); c.setReadTimeout(40000); c.setInstanceFollowRedirects(true);
                    if (c.getResponseCode() != 200) throw new Exception("HTTP " + c.getResponseCode());
                    final long total = c.getContentLengthLong() > 0 ? c.getContentLengthLong() : m.mb * 1000000L;
                    MessageDigest md = MessageDigest.getInstance("SHA-256");
                    final long[] got = new long[1];
                    InputStream raw = c.getInputStream();
                    InputStream counted = new java.io.FilterInputStream(new DigestInputStream(raw, md)) {
                        @Override public int read() throws java.io.IOException { if (stopReq) throw new java.io.IOException("STOP"); int b = super.read(); if (b >= 0) got[0]++; return b; }
                        @Override public int read(byte[] b, int o, int l) throws java.io.IOException {
                            if (stopReq) throw new java.io.IOException("STOP");
                            int n = super.read(b, o, l); if (n > 0) { got[0] += n; progress = (int) Math.min(99, got[0] * 100 / total); } return n; }
                    };
                    TarArchiveInputStream tar = new TarArchiveInputStream(new BZip2CompressorInputStream(new java.io.BufferedInputStream(counted, 1 << 16)));
                    TarArchiveEntry e;
                    byte[] buf = new byte[1 << 16];
                    while ((e = tar.getNextTarEntry()) != null) {
                        String name = e.getName();
                        int slash = name.indexOf('/');
                        if (slash < 0) continue;
                        String rel = name.substring(slash + 1);
                        if (rel.length() == 0) continue;
                        File out = new File(part, rel);
                        if (!out.getCanonicalPath().startsWith(part.getCanonicalPath() + File.separator)) continue; // never write outside our folder
                        if (e.isDirectory()) { out.mkdirs(); continue; }
                        if (!e.isFile()) continue;
                        out.getParentFile().mkdirs();
                        FileOutputStream fo = new FileOutputStream(out);
                        int n; while ((n = tar.read(buf)) > 0) fo.write(buf, 0, n);
                        fo.close();
                    }
                    while (counted.read(buf) > 0) { /* drain so the hash covers the whole file */ }
                    tar.close();
                    StringBuilder hex = new StringBuilder();
                    for (byte b : md.digest()) hex.append(String.format("%02x", b));
                    if (!hex.toString().equals(m.sha)) throw new Exception("الملف ما طابق التحقق، انحذف");
                    if (!new File(part, m.file).exists()) throw new Exception("ملف النموذج ناقص");
                    new File(part, ".ok").createNewFile();
                    File dst = dirOf(ctx, m);
                    deleteAll(dst);
                    if (!part.renameTo(dst)) throw new Exception("تعذر حفظ النموذج");
                    if (selected(ctx).length() == 0 || "nabra".equals(m.id)) select(ctx, m.id);
                    note = "تم التنزيل";
                    PollService.speechStatus(ctx, "نُزّل الصوت المحلي: " + m.id);
                } catch (Throwable t) {
                    deleteAll(part);
                    note = stopReq && "STOP".equals(String.valueOf(t.getMessage())) ? "انلغى التنزيل (بيبدأ من الأول)" : "فشل التنزيل: " + String.valueOf(t.getMessage());
                } finally { busyId = ""; progress = 0; }
            }
        }).start();
    }

    static void delete(Context c, String id) {
        M m = byId(id); if (m == null) return;
        release();
        deleteAll(dirOf(c, m));
        if (id.equals(selected(c))) select(c, "");
    }

    static void deleteAll(File f) {
        if (f == null || !f.exists()) return;
        File[] k = f.listFiles();
        if (k != null) for (File x : k) deleteAll(x);
        f.delete();
    }

    // ---------- synthesis ----------
    private static OfflineTts tts; private static String ttsId = ""; private static long lastUse;
    private static final Object LOCK = new Object();

    static void release() {
        synchronized (LOCK) { try { if (tts != null) tts.release(); } catch (Throwable ignored) {} tts = null; ttsId = ""; }
    }

    private static OfflineTts load(Context ctx, M m) {
        synchronized (LOCK) {
            if (tts != null && m.id.equals(ttsId)) return tts;
            release();
            File d = dirOf(ctx, m);
            OfflineTtsModelConfig mc = new OfflineTtsModelConfig();
            if ("supertonic".equals(m.kind)) {
                OfflineTtsSupertonicModelConfig st = new OfflineTtsSupertonicModelConfig();
                st.setDurationPredictor(new File(d, "duration_predictor.int8.onnx").getPath());
                st.setTextEncoder(new File(d, "text_encoder.int8.onnx").getPath());
                st.setVectorEstimator(new File(d, "vector_estimator.int8.onnx").getPath());
                st.setVocoder(new File(d, "vocoder.int8.onnx").getPath());
                st.setTtsJson(new File(d, "tts.json").getPath());
                st.setUnicodeIndexer(new File(d, "unicode_indexer.bin").getPath());
                st.setVoiceStyle(new File(d, "voice.bin").getPath());
                mc.setSupertonic(st);
            } else if ("kokoro".equals(m.kind)) {
                OfflineTtsKokoroModelConfig k = new OfflineTtsKokoroModelConfig();
                k.setModel(new File(d, m.file).getPath()); k.setVoices(new File(d, "voices.bin").getPath());
                k.setTokens(new File(d, "tokens.txt").getPath()); k.setDataDir(new File(d, "espeak-ng-data").getPath()); k.setLang("ar");
                mc.setKokoro(k);
            } else {
                OfflineTtsVitsModelConfig v = new OfflineTtsVitsModelConfig();
                v.setModel(new File(d, m.file).getPath()); v.setTokens(new File(d, "tokens.txt").getPath());
                v.setDataDir(new File(d, "espeak-ng-data").getPath());
                mc.setVits(v);
            }
            mc.setNumThreads(Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 2);
            OfflineTtsConfig cfg = new OfflineTtsConfig();
            cfg.setModel(mc);
            tts = new OfflineTts(null, cfg); ttsId = m.id;
            return tts;
        }
    }

    static ArrayList<String> sentences(String t) {
        ArrayList<String> out = new ArrayList<String>();
        StringBuilder cur = new StringBuilder();
        for (int i = 0; i < t.length(); i++) {
            char c = t.charAt(i); cur.append(c);
            boolean end = c == '.' || c == '!' || c == '?' || c == '؟' || c == '\n' || c == '؛' || c == ':';
            if ((end && cur.length() > 12) || cur.length() > 180) { String s = cur.toString().trim(); if (s.length() > 1) out.add(s); cur.setLength(0); }
        }
        String s = cur.toString().trim(); if (s.length() > 1) out.add(s);
        return out;
    }

    /** Speaks with the chosen offline voice. ok runs after playback (may be null); fail runs if it could not be played. Own thread. */
    static void speak(Context ctx, String text, Runnable ok, Runnable fail) { speakWith(ctx, selected(ctx), text, ok, fail); }

    static void speakWith(final Context ctx0, final String id, final String text, final Runnable ok, final Runnable fail) {
        final Context ctx = ctx0.getApplicationContext();
        new Thread(new Runnable() {
            @Override public void run() {
                AudioTrack track = null;
                try {
                    M m = byId(id);
                    if (m == null || !installed(ctx, m)) throw new Exception("ما في صوت محلي منزّل");
                    if (!libOk()) throw new Exception("مكتبة الصوت المحلي ما اشتغلت على هالجهاز");
                    Orus.halted = false;
                    final OfflineTts t = load(ctx, m);
                    lastUse = System.currentTimeMillis();
                    final int rate = t.sampleRate();
                    final ArrayList<String> sents = sentences(text);
                    final LinkedBlockingQueue<short[]> q = new LinkedBlockingQueue<short[]>(3);
                    final short[] END = new short[0];
                    final Throwable[] err = new Throwable[1];
                    Thread prod = new Thread(new Runnable() { @Override public void run() {
                        try {
                            for (String s : sents) {
                                if (Orus.halted) break;
                                GeneratedAudio a;
                                if ("supertonic".equals(m.kind)) {
                                    GenerationConfig gc = new GenerationConfig();
                                    gc.setSid(supertonicVoice(ctx)); gc.setNumSteps(5); gc.setSpeed(1.0f);
                                    java.util.HashMap<String, String> ex = new java.util.HashMap<String, String>(); ex.put("lang", "ar");
                                    gc.setExtra(ex);
                                    a = t.generateWithConfig(s, gc);
                                } else a = t.generate(s, 0, 1.0f);
                                float[] f = clarity(ctx, m, a.getSamples(), rate);
                                float peak = 0.001f; for (float x : f) { float ax = Math.abs(x); if (ax > peak) peak = ax; }
                                float gain = Math.max(1f, Math.min(6f, 0.9f / peak));
                                short[] p = new short[f.length];
                                for (int i = 0; i < f.length; i++) { float v = f[i] * gain; p[i] = (short) Math.max(-32768, Math.min(32767, (int) (v * 32767))); }
                                q.put(p);
                            }
                        } catch (Throwable e) { err[0] = e; }
                        try { q.put(END); } catch (InterruptedException ignored) {}
                    } });
                    prod.start();
                    int minBuf = AudioTrack.getMinBufferSize(rate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT);
                    track = new AudioTrack.Builder()
                        .setAudioAttributes(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
                        .setAudioFormat(new AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(rate).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
                        .setBufferSizeInBytes(Math.max(minBuf, rate)).setTransferMode(AudioTrack.MODE_STREAM).build();
                    Orus.curTrack = track;
                    track.play();
                    long written = 0; boolean any = false;
                    while (!Orus.halted) {
                        short[] p = q.poll(20, java.util.concurrent.TimeUnit.SECONDS);
                        if (p == null || p == END) break;
                        int off = 0;
                        while (off < p.length && !Orus.halted) { int n = track.write(p, off, Math.min(4096, p.length - off)); if (n <= 0) break; off += n; }
                        written += p.length; any = true;
                    }
                    if (!any && err[0] != null) throw err[0];
                    long end = System.currentTimeMillis() + 4000;
                    while (!Orus.halted && track.getPlaybackHeadPosition() < written - 200 && System.currentTimeMillis() < end + written * 1000L / rate) Thread.sleep(60);
                    Thread.sleep(120);
                    lastUse = System.currentTimeMillis();
                    PollService.speechStatus(ctx, "نُطق بالصوت المحلي (" + m.id + ")");
                    note = "اشتغل الصوت";
                    if (ok != null) ok.run();
                } catch (Throwable e) {
                    note = "تعذر الصوت المحلي: " + String.valueOf(e.getMessage());
                    PollService.speechStatus(ctx, "تعذر الصوت المحلي، استخدمت صوت النظام");
                    if (fail != null) fail.run();
                } finally {
                    Orus.curTrack = null;
                    if (track != null) { try { track.stop(); } catch (Exception ignored) {} track.release(); }
                    scheduleRelease();
                }
            }
        }).start();
    }

    /** Clarity boost. The small Arabic voices have almost no energy above 2 kHz (about 2% of the sound, normal speech has several times that), which is what sounds muffled.
     *  A high-shelf filter lifts 2 kHz and up. Levels: 0 off, 1 normal (default), 2 strong. Kokoro (Nabra) already has some hiss up high, so it gets less. */
    static int clarityLevel(Context c) { return prefs(c).getInt("off_clarity", 1); }
    static void setClarityLevel(Context c, int v) { prefs(c).edit().putInt("off_clarity", v).apply(); }
    static float[] clarity(Context c, M m, float[] x, int rate) {
        int lv = clarityLevel(c);
        if ("supertonic".equals(m.kind)) return x; // already full-band, no boost
        if (lv <= 0 || x.length < 64) return x;
        double gainDb = ("kokoro".equals(m.kind) ? 5.0 : 9.0) + (lv >= 2 ? 3.0 : 0.0);
        double A = Math.pow(10, gainDb / 40), w0 = 2 * Math.PI * 2000.0 / rate, cw = Math.cos(w0), sw = Math.sin(w0);
        double al = sw / 2 * Math.sqrt(2.0), sq = 2 * Math.sqrt(A) * al; // slope S = 1
        double b0 = A * ((A + 1) + (A - 1) * cw + sq), b1 = -2 * A * ((A - 1) + (A + 1) * cw), b2 = A * ((A + 1) + (A - 1) * cw - sq);
        double a0 = (A + 1) - (A - 1) * cw + sq, a1 = 2 * ((A - 1) - (A + 1) * cw), a2 = (A + 1) - (A - 1) * cw - sq;
        b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0;
        float[] y = new float[x.length];
        double x1 = 0, x2 = 0, y1 = 0, y2 = 0;
        for (int i = 0; i < x.length; i++) {
            double v = b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
            x2 = x1; x1 = x[i]; y2 = y1; y1 = v; y[i] = (float) v;
        }
        return y;
    }

    private static void scheduleRelease() {
        new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(new Runnable() { @Override public void run() {
            if (System.currentTimeMillis() - lastUse >= 110000L) release(); else scheduleRelease();
        } }, 120000L);
    }
}
