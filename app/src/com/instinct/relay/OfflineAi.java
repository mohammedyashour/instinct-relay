package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;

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
import java.util.List;

// Offline conversation for Phoenix: speech recognition (Moonshine Arabic) and a small chat model (Qwen2.5), both on the phone.
// Models are public files downloaded once (nothing about the user is sent), checked against a pinned SHA-256, kept in private storage.
// In offline mode nothing is sent to the internet. The chat model only produces text: it can never start a call, SMS, alarm or app.
public class OfflineAi {
    static final class M {
        final String id, label, desc, url, sha, kind; final int mb;
        M(String id, String label, String desc, String url, String sha, String kind, int mb) {
            this.id = id; this.label = label; this.desc = desc; this.url = url; this.sha = sha; this.kind = kind; this.mb = mb;
        }
    }
    static final M[] MODELS = {
        new M("asr", "فهم الكلام (موونشاين عربي)", "تحويل صوتك لنص بدون إنترنت. رخصة Moonshine Community: للاستخدام غير التجاري فقط. دقته باللهجة غير مجرّبة، وبيعطي تشكيل بنشيله.",
            "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-moonshine-base-ar-quantized-2026-02-27.tar.bz2",
            "4d3f16fe354d8536d3323d3eaf4c12fafb1976b5dc0a12862ab25934da94285b", "tar", 119),
        new M("llm05", "نموذج المحادثة الصغير (Qwen2.5 0.5B)", "رخصة Apache-2.0. صغير وسريع، لكن عربيته ضعيفة وبيغلط كثير. للأسئلة البسيطة.",
            "https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF/resolve/main/qwen2.5-0.5b-instruct-q4_0.gguf",
            "7671c0c304e6ce5a7fc577bcb12aba01e2c155cc2efd29b2213c95b18edaf6ed", "gguf", 429),
        new M("llm15", "نموذج المحادثة الأقوى (Qwen2.5 1.5B)", "اختياري. أفضل بالعربية لكن أبطأ وبياخذ ذاكرة أكثر. بيحتاج جهاز قوي.",
            "https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_0.gguf",
            "dcd819ff094852c38faba6873d8ff0c9d51eadb2844539e52042ae5d647bbfdb", "gguf", 1066),
        new M("gemma270", "Gemma 3 270M", "رخصة Gemma (شروط جوجل للاستخدام). صغير جداً، عربيته ضعيفة.",
            "https://huggingface.co/unsloth/gemma-3-270m-it-GGUF/resolve/main/gemma-3-270m-it-Q4_0.gguf",
            "e479ea2962bdcdc7e6321b91148b9ac2f516f649e0921412561d4936aadef158", "gguf", 242),
        new M("smol360", "SmolLM2 360M", "رخصة Apache-2.0. إنجليزي أساساً، عربيته ضعيفة جداً. سريع.",
            "https://huggingface.co/bartowski/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q4_0.gguf",
            "c3608933eb6e5763b87f769bda40c204dc158333668c7af214644fe39da58627", "gguf", 230),
        new M("gemma1b", "Gemma 3 1B", "رخصة Gemma (شروط جوجل للاستخدام). أفضل من 270M بالعربية، بياخذ ذاكرة أكثر.",
            "https://huggingface.co/ggml-org/gemma-3-1b-it-GGUF/resolve/main/gemma-3-1b-it-Q4_K_M.gguf",
            "8ccc5cd1f1b3602548715ae25a66ed73fd5dc68a210412eea643eb20eb75a135", "gguf", 806),
        // Vision (image understanding): each model is two files, the language model and its mmproj. Apache-2.0, ggml-org.
        new M("v256", "SmolVLM 256M (نموذج)", "", "https://huggingface.co/ggml-org/SmolVLM-256M-Instruct-GGUF/resolve/main/SmolVLM-256M-Instruct-Q8_0.gguf",
            "2a31195d3769c0b0fd0a4906201666108834848db768af11de1d2cef7cd35e65", "vgguf", 176),
        new M("v256p", "SmolVLM 256M (مُسقِط الصورة)", "", "https://huggingface.co/ggml-org/SmolVLM-256M-Instruct-GGUF/resolve/main/mmproj-SmolVLM-256M-Instruct-Q8_0.gguf",
            "7e943f7c53f0382a6fc41b6ee0c2def63ba4fded9ab8ed039cc9e2ab905e0edd", "vgguf", 104),
        new M("v500", "SmolVLM 500M (نموذج)", "", "https://huggingface.co/ggml-org/SmolVLM-500M-Instruct-GGUF/resolve/main/SmolVLM-500M-Instruct-Q8_0.gguf",
            "9d4612de6a42214499e301494a3ecc2be0abdd9de44e663bda63f1152fad1bf4", "vgguf", 437),
        new M("v500p", "SmolVLM 500M (مُسقِط الصورة)", "", "https://huggingface.co/ggml-org/SmolVLM-500M-Instruct-GGUF/resolve/main/mmproj-SmolVLM-500M-Instruct-Q8_0.gguf",
            "d1eb8b6b23979205fdf63703ed10f788131a3f812c7b1f72e0119d5d81295150", "vgguf", 109),
        new M("v22", "SmolVLM2 2.2B (نموذج)", "", "https://huggingface.co/ggml-org/SmolVLM2-2.2B-Instruct-GGUF/resolve/main/SmolVLM2-2.2B-Instruct-Q4_K_M.gguf",
            "0cf76814555b8665149075b74ab6b5c1d428ea1d3d01c1918c12012e8d7c9f58", "vgguf", 1113),
        new M("v22p", "SmolVLM2 2.2B (مُسقِط الصورة)", "", "https://huggingface.co/ggml-org/SmolVLM2-2.2B-Instruct-GGUF/resolve/main/mmproj-SmolVLM2-2.2B-Instruct-Q8_0.gguf",
            "ae07ea1facd07dd3230c4483b63e8cda96c6944ad2481f33d531f79e892dd024", "vgguf", 593)
    };
    static M byId(String id) { for (M m : MODELS) if (m.id.equals(id)) return m; return null; }

    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE); }
    static File root(Context c) { return new File(c.getApplicationContext().getFilesDir(), "ai"); }
    static File fileOf(Context c, M m) { return new File(root(c), m.kind.equals("tar") ? "moonshine-ar" : m.id + ".gguf"); }
    static boolean installed(Context c, M m) {
        File f = fileOf(c, m);
        return m.kind.equals("tar") ? new File(f, ".ok").exists() && new File(f, "tokens.txt").exists() : f.exists() && f.length() > 1000000;
    }

    /** "online" (default, Gemini, only when he chose it) or "offline" (nothing leaves the phone). One explicit choice, never a silent fallback. */
    static boolean offlineMode(Context c) { return "offline".equals(prefs(c).getString("ph_mode", "online")); }
    /** What Phoenix really uses for this turn: offline when he chose offline, or when online was chosen but there is no internet and the offline models are ready (his explicit choice, the "auto offline" switch). Never goes to the cloud from here. */
    static boolean useOffline(Context c) {
        if (offlineMode(c)) return true;
        return prefs(c).getBoolean("ph_autooff", true) && !OfflineVoice.online(c) && ready(c);
    }
    static boolean bargeInOn(Context c) { return prefs(c).getBoolean("ph_bargein", true); }
    static void setMode(Context c, String m) { prefs(c).edit().putString("ph_mode", m).apply(); }
    static String chosenLlm(Context c) {
        String s = prefs(c).getString("off_llm", "llm05");
        if (byId(s) != null && installed(c, byId(s))) return s;
        for (M m : MODELS) if (m.kind.equals("gguf") && installed(c, m)) return m.id; // chosen one was deleted: use another one he has
        return byId(s) == null ? "llm05" : s;
    }
    static boolean llmReady(Context c) { M m = byId(chosenLlm(c)); return installed(c, m) && cpuOk(); }
    static boolean asrReady(Context c) { return installed(c, byId("asr")) && asrLibOk(); }
    static boolean ready(Context c) { return llmReady(c) && asrReady(c); }

    static boolean cpuOk() {
        try {
            if (android.os.Build.SUPPORTED_64_BIT_ABIS.length == 0) return false;
            java.io.BufferedReader r = new java.io.BufferedReader(new java.io.FileReader("/proc/cpuinfo"));
            String l; while ((l = r.readLine()) != null) if (l.startsWith("Features") && l.contains("asimddp")) { r.close(); return true; }
            r.close();
        } catch (Throwable ignored) {}
        return false;
    }
    private static Boolean asrLib, llmLib;
    static synchronized boolean asrLibOk() {
        if (asrLib == null) { try { System.loadLibrary("onnxruntime"); System.loadLibrary("sherpa-onnx-c-api"); System.loadLibrary("phx_asr"); asrLib = true; } catch (Throwable t) { asrLib = false; } }
        return asrLib;
    }
    static synchronized boolean llmLibOk() {
        if (llmLib == null) { try { System.loadLibrary("phx_llm"); llmLib = cpuOk(); } catch (Throwable t) { llmLib = false; } }
        return llmLib;
    }

    // ---------- download (ModelDl does the work: parallel, pause/resume, hash check) ----------
    static volatile String note = "";
    static File partOf(Context c, M m) { return new File(root(c), m.id + ".dl"); }
    static String busyId() { for (M m : MODELS) if (ModelDl.active("ai:" + m.id)) return m.id; return ""; }
    static int progress() { ModelDl.S s = ModelDl.state("ai:" + busyId()); return s == null ? 0 : s.progress; }

    static void download(final Context ctx0, final String id) {
        final Context ctx = ctx0.getApplicationContext();
        final M m = byId(id);
        if (m == null) return;
        ModelDl.start(ctx, "ai:" + id, m.url, m.sha, m.mb, partOf(ctx, m), new ModelDl.Finisher() { @Override public void finish(File arch) throws Exception {
            File dst = fileOf(ctx, m);
            if (m.kind.equals("tar")) {
                File dir = new File(root(ctx), dst.getName() + ".part");
                OfflineVoice.deleteAll(dir);
                try {
                    ModelDl.extractTar(arch, dir);
                    if (!new File(dir, "tokens.txt").exists() || !new File(dir, "encoder_model.ort").exists() || !new File(dir, "decoder_model_merged.ort").exists()) throw new Exception("ملفات النموذج ناقصة");
                    new File(dir, ".ok").createNewFile();
                    OfflineVoice.deleteAll(dst);
                    if (!dir.renameTo(dst)) throw new Exception("تعذر حفظ النموذج");
                } catch (Exception e) { OfflineVoice.deleteAll(dir); throw e; }
            } else {
                OfflineVoice.deleteAll(dst);
                if (!arch.renameTo(dst)) throw new Exception("تعذر حفظ النموذج");
                if (m.kind.equals("gguf") && !prefs(ctx).contains("off_llm")) prefs(ctx).edit().putString("off_llm", m.id).apply();
            }
        } }, m.label, m.kind.equals("tar") ? 2.2 : 1.1);
    }

    static void delete(Context c, String id) {
        M m = byId(id); if (m == null) return;
        release();
        OfflineVoice.deleteAll(fileOf(c, m));
        OfflineVoice.deleteAll(partOf(c, m));
    }

    // ---------- models in memory ----------
    private static final Object LOCK = new Object();
    private static long llm, asr; private static String llmId = "";
    static void release() {
        synchronized (LOCK) {
            try { if (llm != 0) Native.llmFree(llm); } catch (Throwable ignored) {}
            try { if (asr != 0) Native.asrFree(asr); } catch (Throwable ignored) {}
            llm = 0; asr = 0; llmId = "";
        }
    }

    // ---------- listening ----------
    private static volatile boolean stopRec;
    static void stopRecording() { stopRec = true; }

    /** Records one utterance (16 kHz) until he stops talking. Returns null when nothing was said. Blocking. */
    static float[] record(Context ctx, float[] level) {
        stopRec = false;
        final int sr = 16000;
        int min = AudioRecord.getMinBufferSize(sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
        AudioRecord ar = null;
        try {
            ar = new AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, Math.max(min, sr));
            if (ar.getState() != AudioRecord.STATE_INITIALIZED) return null;
            ar.startRecording();
            short[] buf = new short[sr / 10]; // 100 ms
            java.io.ByteArrayOutputStream pcm = new java.io.ByteArrayOutputStream();
            double noise = 0; int calib = 0; boolean started = false; int silentChunks = 0, chunks = 0;
            long t0 = System.currentTimeMillis();
            while (!stopRec && System.currentTimeMillis() - t0 < 16000) {
                int n = ar.read(buf, 0, buf.length);
                if (n <= 0) break;
                double e = 0; for (int i = 0; i < n; i++) e += (double) buf[i] * buf[i];
                double rms = Math.sqrt(e / n);
                float lvl = (float) Math.max(0, Math.min(1, rms / 4000.0)); if (level != null) level[0] = lvl; PhoenixScreen.level = lvl;
                chunks++;
                if (calib < 3) { noise = Math.max(noise, rms); calib++; }
                double thr = Math.max(500, noise * 3);
                boolean loud = calib >= 3 && rms > thr;
                if (!started) {
                    if (loud) started = true;
                    else if (System.currentTimeMillis() - t0 > 7000) return null; // nobody spoke
                    if (!started) { // keep a little lead-in
                        if (pcm.size() > 16000) { byte[] all = pcm.toByteArray(); pcm.reset(); pcm.write(all, all.length - 8000, 8000); }
                    }
                }
                for (int i = 0; i < n; i++) { pcm.write(buf[i] & 0xff); pcm.write((buf[i] >> 8) & 0xff); }
                if (started) { if (loud) silentChunks = 0; else if (++silentChunks >= 12) break; } // 1.2 s of quiet ends the turn
            }
            if (!started) return null;
            byte[] b = pcm.toByteArray();
            float[] f = new float[b.length / 2];
            for (int i = 0; i < f.length; i++) f[i] = (short) ((b[2 * i] & 0xff) | (b[2 * i + 1] << 8)) / 32768f;
            return f.length < 4000 ? null : f;
        } catch (Throwable t) { return null; }
        finally { try { if (ar != null) { ar.stop(); ar.release(); } } catch (Throwable ignored) {} }
    }

    /** Offline speech to text. Blocking, slow on first call (loads the model). Returns "" when nothing was recognised. */
    static String transcribe(Context ctx, float[] pcm) throws Exception {
        if (!asrReady(ctx)) throw new Exception("نموذج فهم الكلام غير جاهز");
        synchronized (LOCK) {
            if (asr == 0) {
                File d = fileOf(ctx, byId("asr"));
                asr = Native.asrCreate(new File(d, "encoder_model.ort").getPath(), new File(d, "decoder_model_merged.ort").getPath(), new File(d, "tokens.txt").getPath(), Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 2);
                if (asr == 0) throw new Exception("تعذر تشغيل نموذج الكلام");
            }
            byte[] r = Native.asrDecode(asr, pcm, 16000);
            String t = r == null ? "" : new String(r, "UTF-8");
            return t.replaceAll("[\\u064B-\\u065F\\u0670\\u0640]", "").trim(); // drop the diacritics, the chat and the command matcher do not need them
        }
    }

    // ---------- barge-in ----------
    /** Watches the mic while Phoenix talks. Calls onVoice once when he clearly starts speaking. Stop it with stop.set(true). */
    static void watchVoice(final Context ctx, final java.util.concurrent.atomic.AtomicBoolean stop, final Runnable onVoice) {
        new Thread(new Runnable() { @Override public void run() {
            AudioRecord ar = null; android.media.audiofx.AcousticEchoCanceler aec = null; android.media.audiofx.NoiseSuppressor ns = null;
            try {
                int sr = 16000;
                int min = AudioRecord.getMinBufferSize(sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
                ar = new AudioRecord(MediaRecorder.AudioSource.VOICE_COMMUNICATION, sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, Math.max(min, sr));
                if (ar.getState() != AudioRecord.STATE_INITIALIZED) return;
                try { if (android.media.audiofx.AcousticEchoCanceler.isAvailable()) { aec = android.media.audiofx.AcousticEchoCanceler.create(ar.getAudioSessionId()); if (aec != null) aec.setEnabled(true); } } catch (Throwable ignored) {}
                try { if (android.media.audiofx.NoiseSuppressor.isAvailable()) { ns = android.media.audiofx.NoiseSuppressor.create(ar.getAudioSessionId()); if (ns != null) ns.setEnabled(true); } } catch (Throwable ignored) {}
                ar.startRecording();
                short[] buf = new short[sr / 10];
                long t0 = System.currentTimeMillis(); int loud = 0;
                while (!stop.get()) {
                    int n = ar.read(buf, 0, buf.length);
                    if (n <= 0) break;
                    if (System.currentTimeMillis() - t0 < 800) continue; // ignore the first moment: its own voice starting
                    double e = 0; for (int i = 0; i < n; i++) e += (double) buf[i] * buf[i];
                    double rms = Math.sqrt(e / n);
                    loud = rms > (aec != null ? 2500 : 4500) ? loud + 1 : 0; // without echo cancelling the bar is higher, so its own voice triggers less often
                    if (loud >= 3) { onVoice.run(); break; }
                }
            } catch (Throwable ignored) {
            } finally {
                try { if (aec != null) aec.release(); } catch (Throwable ignored) {}
                try { if (ns != null) ns.release(); } catch (Throwable ignored) {}
                try { if (ar != null) { ar.stop(); ar.release(); } } catch (Throwable ignored) {}
            }
        } }).start();
    }

    // ---------- chat ----------
    interface Sink { void sentence(String s); }

    /** Like chat(), but hands every finished sentence to sink while the model is still writing. Returns the full text. */
    static String chatStream(Context ctx, List<String[]> history, String userText, final Sink sink) throws Exception {
        if (!llmReady(ctx)) throw new Exception("نموذج المحادثة غير جاهز (نزّله من الإعدادات)");
        if (!llmLibOk()) throw new Exception("المعالج ما بيدعم النموذج المحلي");
        synchronized (LOCK) {
            String want = chosenLlm(ctx);
            if (llm == 0 || !want.equals(llmId)) {
                if (llm != 0) { Native.llmFree(llm); llm = 0; }
                llm = Native.llmLoad(fileOf(ctx, byId(want)).getPath(), 2048, Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 3);
                if (llm == 0) throw new Exception("تعذر تحميل النموذج (ذاكرة الجهاز؟)");
                llmId = want;
            }
            int n = history.size() + 2;
            String[] roles = new String[n], cs = new String[n];
            roles[0] = "system"; cs[0] = SYSTEM + LocalMemory.promptBlock(ctx);
            for (int i = 0; i < history.size(); i++) { roles[i + 1] = history.get(i)[0]; cs[i + 1] = history.get(i)[1]; }
            roles[n - 1] = "user"; cs[n - 1] = userText;
            final StringBuilder cur = new StringBuilder(); final StringBuilder all = new StringBuilder();
            byte[] r = Native.llmChatStream(llm, roles, cs, 200, 0.6f, new Native.Cb() { @Override public void piece(byte[] b) {
                try {
                    String t = new String(b, "UTF-8").replaceAll("[*#`_>{}\\[\\]]+", "");
                    cur.append(t); all.append(t);
                    int cut = -1;
                    for (int i = 0; i < cur.length(); i++) {
                        char c = cur.charAt(i);
                        boolean end = c == '.' || c == '!' || c == '?' || c == '؟' || c == '\n' || c == '؛';
                        if (end && i >= 8) cut = i + 1;
                    }
                    if (cut < 0 && cur.length() > 160) { int sp = cur.lastIndexOf(" "); cut = sp > 40 ? sp : cur.length(); }
                    if (cut > 0) { String s = cur.substring(0, cut).trim(); cur.delete(0, cut); if (s.length() > 1) sink.sentence(s); }
                } catch (Throwable ignored) {}
            } });
            String rest = cur.toString().trim();
            if (rest.length() > 1) sink.sentence(rest);
            String t = all.toString().trim();
            if (t.length() == 0 && r == null) throw new Exception("جواب فاضي");
            return t;
        }
    }
    static final String SYSTEM = "أنت فينكس، مساعد صوتي بيحكي بالعربية البسيطة. جاوب بجملة أو جملتين قصيرتين، بدون قوائم ولا رموز. إذا ما بتعرف قول ما بعرف. ما بتقدر تنفذ أي شي على الجوال، بس بتجاوب.";

    /** Blocking. Text only. Throws with a short readable reason. */
    static String chat(Context ctx, List<String[]> history, String userText) throws Exception { return chat(ctx, history, userText, chosenLlm(ctx)); }

    static String chat(Context ctx, List<String[]> history, String userText, String want) throws Exception {
        if (!installed(ctx, byId(want))) throw new Exception("نموذج المحادثة غير جاهز (نزّله من الإعدادات)");
        if (!llmLibOk()) throw new Exception("المعالج ما بيدعم النموذج المحلي");
        synchronized (LOCK) {
            if (llm == 0 || !want.equals(llmId)) {
                if (llm != 0) { Native.llmFree(llm); llm = 0; }
                llm = Native.llmLoad(fileOf(ctx, byId(want)).getPath(), 2048, Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 3);
                if (llm == 0) throw new Exception("تعذر تحميل النموذج (ذاكرة الجهاز؟)");
                llmId = want;
            }
            int n = history.size() + 2;
            String[] roles = new String[n], cs = new String[n];
            roles[0] = "system"; cs[0] = SYSTEM + LocalMemory.promptBlock(ctx);
            for (int i = 0; i < history.size(); i++) { roles[i + 1] = history.get(i)[0]; cs[i + 1] = history.get(i)[1]; }
            roles[n - 1] = "user"; cs[n - 1] = userText;
            byte[] r = Native.llmChat(llm, roles, cs, 200, 0.6f);
            String t = r == null ? "" : new String(r, "UTF-8").replaceAll("[*#`_>{}\\[\\]]+", "").trim();
            if (t.length() == 0) throw new Exception("جواب فاضي");
            return t;
        }
    }
}
