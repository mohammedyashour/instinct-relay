package com.instinct.relay;

import ai.onnxruntime.OnnxTensor;
import ai.onnxruntime.OrtEnvironment;
import ai.onnxruntime.OrtSession;

import android.graphics.Bitmap;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.FloatBuffer;
import java.nio.IntBuffer;
import java.nio.LongBuffer;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.Set;

/** Offline text-to-image on the phone's CPU with ONNX Runtime. Runs inside the :img process only. Never calls the network. */
final class ImageEngine {
    interface Progress { void on(String phase, int step, int steps, String note); boolean cancelled(); }

    private ImageEngine() {}

    static final class Req {
        String model; String prompt; int size; int steps; long seed; int threads; File root; File out;
    }

    private static OrtSession open(OrtEnvironment env, File f, int threads, boolean heavy) throws Exception {
        OrtSession.SessionOptions so = new OrtSession.SessionOptions();
        so.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.BASIC_OPT);
        so.setIntraOpNumThreads(threads);
        so.setInterOpNumThreads(1);
        so.setMemoryPatternOptimization(false);
        so.setCPUArenaAllocator(false);
        return env.createSession(f.getAbsolutePath(), so);
    }

    private static OnnxTensor f32(OrtEnvironment env, float[] a, long... shape) throws Exception { return OnnxTensor.createTensor(env, FloatBuffer.wrap(a), shape); }

    private static float[] firstFloat(OrtSession.Result r, int i) throws Exception {
        OnnxTensor t = (OnnxTensor) r.get(i);
        FloatBuffer fb = t.getFloatBuffer();
        float[] a = new float[fb.remaining()];
        fb.get(a);
        return a;
    }

    /** The two highest-numbered "hidden_states.N" outputs are the last layer and the one before it; Stable Diffusion XL uses the one before. */
    private static String penultimate(OrtSession s) {
        int best = -1, second = -1;
        for (String n : s.getOutputNames()) {
            if (!n.startsWith("hidden_states.")) continue;
            int k;
            try { k = Integer.parseInt(n.substring("hidden_states.".length())); } catch (Exception e) { continue; }
            if (k > best) { second = best; best = k; } else if (k > second) second = k;
        }
        return second < 0 ? null : "hidden_states." + second;
    }

    private static float[] gaussian(long seed, int n) {
        Random r = new Random(seed);
        float[] a = new float[n];
        for (int i = 0; i < n; i++) a[i] = (float) r.nextGaussian();
        return a;
    }

    private static double[] alphasCumprod() {
        double[] ac = new double[1000];
        double s = Math.sqrt(0.00085), e = Math.sqrt(0.012), cum = 1;
        for (int i = 0; i < 1000; i++) { double b = s + (e - s) * i / 999.0; b = b * b; cum *= (1 - b); ac[i] = cum; }
        return ac;
    }

    private static void savePng(float[] chw, int w, int h, File out) throws Exception {
        int[] px = new int[w * h];
        int plane = w * h;
        for (int i = 0; i < plane; i++) {
            int r = clamp(chw[i]), g = clamp(chw[plane + i]), b = clamp(chw[2 * plane + i]);
            px[i] = 0xFF000000 | (r << 16) | (g << 8) | b;
        }
        Bitmap bm = Bitmap.createBitmap(px, w, h, Bitmap.Config.ARGB_8888);
        out.getParentFile().mkdirs();
        FileOutputStream fo = new FileOutputStream(out);
        try { bm.compress(Bitmap.CompressFormat.PNG, 100, fo); } finally { fo.close(); }
        bm.recycle();
    }

    private static int clamp(float v) { float x = (v + 1f) * 127.5f; return x < 0 ? 0 : x > 255 ? 255 : Math.round(x); }

    static void run(Req q, Progress p) throws Exception {
        OrtEnvironment env = OrtEnvironment.getEnvironment();
        if ("lcm".equals(q.model)) runLcm(env, q, p);
        else if ("realvis15".equals(q.model) || "dreamshaper15".equals(q.model)) runSd15(env, q, p);
        else runSdxl(env, q, p);
    }

    // ---------------- Hyper-SD 1.5 (Realistic Vision / DreamShaper, Heliosoph ONNX): CFG-distilled, 1-8 steps, no negative prompt ----------------
    private static void runSd15(OrtEnvironment env, Req q, Progress p) throws Exception {
        File root = new File(q.root, "realvis15".equals(q.model) ? "realvis15" : "dreamshaper15");
        int lat = q.size / 8, steps = q.steps;
        p.on("text", 0, steps, "");
        ClipTokenizer tok = new ClipTokenizer(new File(q.root, "hyper-tok/vocab.json"), new File(q.root, "hyper-tok/merges.txt"));
        int[] ids = tok.encode(q.prompt, ClipTokenizer.EOS);
        float[] hidden;
        OrtSession te = open(env, new File(root, "text_encoder/model.onnx"), q.threads, false);
        try {
            String in = te.getInputNames().iterator().next();
            Map<String, OnnxTensor> m = new LinkedHashMap<String, OnnxTensor>();
            OnnxTensor t = OnnxTensor.createTensor(env, LongBuffer.wrap(longs(ids)), new long[]{1, ClipTokenizer.LEN});
            m.put(in, t);
            OrtSession.Result r = te.run(m);
            try { hidden = firstFloat(r, 0); } finally { r.close(); t.close(); }
        } finally { te.close(); }
        if (p.cancelled()) return;
        double[] ac = alphasCumprod();
        int[] ts = new int[steps];
        for (int i = 0; i < steps; i++) ts[i] = (int) Math.round(1000.0 - i * (1000.0 / steps)) - 1; // trailing: 999, 749, 499, 249 at 4 steps
        float[] x = gaussian(q.seed, 4 * lat * lat);
        p.on("load", 0, steps, "");
        OrtSession un = open(env, new File(root, "unet/model.onnx"), q.threads, true);
        try {
            for (int s = 0; s < steps; s++) {
                if (p.cancelled()) return;
                p.on("unet", s, steps, "");
                Map<String, OnnxTensor> m = new LinkedHashMap<String, OnnxTensor>();
                OnnxTensor a = f32(env, x, 1, 4, lat, lat);
                OnnxTensor b = OnnxTensor.createTensor(env, FloatBuffer.wrap(new float[]{(float) ts[s]}), new long[0]); // this UNet takes a scalar timestep
                OnnxTensor c = f32(env, hidden, 1, ClipTokenizer.LEN, 768);
                m.put("sample", a); m.put("timestep", b); m.put("encoder_hidden_states", c);
                float[] eps;
                OrtSession.Result r = un.run(m);
                try { eps = firstFloat(r, 0); } finally { r.close(); a.close(); b.close(); c.close(); }
                double at = ac[ts[s]], ap = s == steps - 1 ? 1.0 : ac[ts[s + 1]]; // DDIM eta=0, matches the PC reference
                double sa = Math.sqrt(at), sb = Math.sqrt(1 - at), sp = Math.sqrt(ap), sq = Math.sqrt(1 - ap);
                for (int i = 0; i < x.length; i++) {
                    double x0 = (x[i] - sb * eps[i]) / sa;
                    x[i] = (float) (sp * x0 + sq * eps[i]);
                }
            }
        } finally { un.close(); }
        decode(env, new File(root, "vae_decoder/model.onnx"), x, lat, 0.18215, q, p);
    }

    // ---------------- LCM-DreamShaper v7 (Stable Diffusion 1.5 family, a few steps) ----------------
    private static void runLcm(OrtEnvironment env, Req q, Progress p) throws Exception {
        File root = new File(q.root, "lcm");
        int lat = q.size / 8, steps = q.steps;
        p.on("text", 0, steps, "");
        ClipTokenizer tok = new ClipTokenizer(new File(root, "tok/vocab.json"), new File(root, "tok/merges.txt"));
        int[] ids = tok.encode(q.prompt, ClipTokenizer.EOS);
        float[] hidden;
        OrtSession te = open(env, new File(root, "text_encoder/model.onnx"), q.threads, false);
        try {
            String in = te.getInputNames().iterator().next();
            Map<String, OnnxTensor> m = new LinkedHashMap<String, OnnxTensor>();
            OnnxTensor t = OnnxTensor.createTensor(env, IntBuffer.wrap(ids), new long[]{1, ClipTokenizer.LEN});
            m.put(in, t);
            Set<String> want = new LinkedHashSet<String>(); want.add("last_hidden_state");
            OrtSession.Result r = te.run(m, want);
            try { hidden = firstFloat(r, 0); } finally { r.close(); t.close(); }
        } finally { te.close(); }
        if (p.cancelled()) return;
        double[] ac = alphasCumprod();
        int[] origin = new int[50];
        for (int i = 0; i < 50; i++) origin[i] = (49 - i + 1) * 20 - 1; // 999, 979, ... 19
        int[] ts = new int[steps];
        for (int i = 0; i < steps; i++) ts[i] = origin[(int) Math.floor(i * 49.0 / steps)];
        float[] emb = new float[256];
        double w = 7.5 * 1000.0;
        for (int i = 0; i < 128; i++) { double f = Math.exp(i * -(Math.log(10000.0) / 127.0)); emb[i] = (float) Math.sin(w * f); emb[128 + i] = (float) Math.cos(w * f); }
        Random rnd = new Random(q.seed);
        float[] x = new float[4 * lat * lat];
        for (int i = 0; i < x.length; i++) x[i] = (float) rnd.nextGaussian();
        p.on("load", 0, steps, "");
        OrtSession un = open(env, new File(root, "unet/model.onnx"), q.threads, true);
        try {
            for (int s = 0; s < steps; s++) {
                if (p.cancelled()) return;
                p.on("unet", s, steps, "");
                int t = ts[s];
                Map<String, OnnxTensor> m = new LinkedHashMap<String, OnnxTensor>();
                OnnxTensor a = f32(env, x, 1, 4, lat, lat);
                OnnxTensor b = OnnxTensor.createTensor(env, LongBuffer.wrap(new long[]{t}), new long[]{1});
                OnnxTensor c = f32(env, hidden, 1, ClipTokenizer.LEN, 768);
                OnnxTensor d = f32(env, emb, 1, 256);
                m.put("sample", a); m.put("timestep", b); m.put("encoder_hidden_states", c); m.put("timestep_cond", d);
                float[] eps;
                OrtSession.Result r = un.run(m);
                try { eps = firstFloat(r, 0); } finally { r.close(); a.close(); b.close(); c.close(); d.close(); }
                double at = ac[t], sa = Math.sqrt(at), sb = Math.sqrt(1 - at);
                double st = t * 10.0, cs = 0.25 / (st * st + 0.25), co = st / Math.sqrt(st * st + 0.25);
                boolean last = s == steps - 1;
                double ap = last ? 1 : ac[ts[s + 1]];
                for (int i = 0; i < x.length; i++) {
                    double x0 = (x[i] - sb * eps[i]) / sa;
                    double den = co * x0 + cs * x[i];
                    x[i] = last ? (float) den : (float) (Math.sqrt(ap) * den + Math.sqrt(1 - ap) * rnd.nextGaussian());
                }
            }
        } finally { un.close(); }
        decode(env, new File(root, "vae_decoder/model.onnx"), x, lat, 0.18215, q, p);
    }

    // ---------------- SDXL-Lightning (int8) and RealVisXL Lightning: same pipeline, different UNet file ----------------
    private static void runSdxl(OrtEnvironment env, Req q, Progress p) throws Exception {
        File common = new File(q.root, "sdxl-common");
        File unetFile = "realvis".equals(q.model) ? new File(q.root, "realvis/unet/model_io32.onnx") : new File(q.root, "sdxl-int8/unet/model_int8.onnx");
        int lat = q.size / 8, steps = q.steps;
        p.on("text", 0, steps, "");
        ClipTokenizer t1 = new ClipTokenizer(new File(common, "tokenizer/vocab.json"), new File(common, "tokenizer/merges.txt"));
        ClipTokenizer t2 = new ClipTokenizer(new File(common, "tokenizer_2/vocab.json"), new File(common, "tokenizer_2/merges.txt"));
        int[] ids1 = t1.encode(q.prompt, ClipTokenizer.EOS);
        int[] ids2 = t2.encode(q.prompt, 0);
        float[] h1, h2, pooled;
        OrtSession e1 = open(env, new File(common, "text_encoder/model.onnx"), q.threads, false);
        try {
            String pen = penultimate(e1);
            if (pen == null) throw new Exception("text_encoder_outputs");
            OnnxTensor t = OnnxTensor.createTensor(env, IntBuffer.wrap(ids1), new long[]{1, ClipTokenizer.LEN});
            Map<String, OnnxTensor> m = new LinkedHashMap<String, OnnxTensor>(); m.put(e1.getInputNames().iterator().next(), t);
            Set<String> want = new LinkedHashSet<String>(); want.add(pen);
            OrtSession.Result r = e1.run(m, want);
            try { h1 = firstFloat(r, 0); } finally { r.close(); t.close(); }
        } finally { e1.close(); }
        OrtSession e2 = open(env, new File(common, "text_encoder_2/model.onnx"), q.threads, false);
        try {
            String pen = penultimate(e2);
            if (pen == null) throw new Exception("text_encoder_2_outputs");
            OnnxTensor t = OnnxTensor.createTensor(env, LongBuffer.wrap(longs(ids2)), new long[]{1, ClipTokenizer.LEN});
            Map<String, OnnxTensor> m = new LinkedHashMap<String, OnnxTensor>(); m.put(e2.getInputNames().iterator().next(), t);
            Set<String> want = new LinkedHashSet<String>(); want.add(pen); want.add("text_embeds");
            OrtSession.Result r = e2.run(m, want);
            try { h2 = firstFloat(r, 0); pooled = firstFloat(r, 1); } finally { r.close(); t.close(); }
        } finally { e2.close(); }
        if (p.cancelled()) return;
        float[] enc = new float[ClipTokenizer.LEN * 2048];
        for (int i = 0; i < ClipTokenizer.LEN; i++) {
            System.arraycopy(h1, i * 768, enc, i * 2048, 768);
            System.arraycopy(h2, i * 1280, enc, i * 2048 + 768, 1280);
        }
        float[] timeIds = new float[]{q.size, q.size, 0, 0, q.size, q.size};
        double[] ac = alphasCumprod();
        int[] ts = new int[steps];
        for (int i = 0; i < steps; i++) ts[i] = (int) Math.round(1000.0 - i * (1000.0 / steps)) - 1; // "trailing" spacing
        double[] sig = new double[steps + 1];
        for (int i = 0; i < steps; i++) sig[i] = Math.sqrt((1 - ac[ts[i]]) / ac[ts[i]]);
        sig[steps] = 0;
        float[] x = gaussian(q.seed, 4 * lat * lat);
        for (int i = 0; i < x.length; i++) x[i] = (float) (x[i] * sig[0]);
        p.on("load", 0, steps, "");
        OrtSession un = open(env, unetFile, q.threads, true);
        try {
            float[] xin = new float[x.length];
            for (int s = 0; s < steps; s++) {
                if (p.cancelled()) return;
                p.on("unet", s, steps, "");
                double sc = 1.0 / Math.sqrt(sig[s] * sig[s] + 1);
                for (int i = 0; i < x.length; i++) xin[i] = (float) (x[i] * sc);
                Map<String, OnnxTensor> m = new LinkedHashMap<String, OnnxTensor>();
                OnnxTensor a = f32(env, xin, 1, 4, lat, lat);
                OnnxTensor b = OnnxTensor.createTensor(env, LongBuffer.wrap(new long[]{ts[s]}), new long[]{1});
                OnnxTensor c = f32(env, enc, 1, ClipTokenizer.LEN, 2048);
                OnnxTensor d = f32(env, pooled, 1, 1280);
                OnnxTensor e = f32(env, timeIds, 1, 6);
                m.put("sample", a); m.put("timestep", b); m.put("encoder_hidden_states", c); m.put("text_embeds", d); m.put("time_ids", e);
                float[] eps;
                OrtSession.Result r = un.run(m);
                try { eps = firstFloat(r, 0); } finally { r.close(); a.close(); b.close(); c.close(); d.close(); e.close(); }
                double dt = sig[s + 1] - sig[s];
                for (int i = 0; i < x.length; i++) x[i] = (float) (x[i] + eps[i] * dt);
            }
        } finally { un.close(); }
        decode(env, new File(common, "vae_decoder/model.onnx"), x, lat, 0.13025, q, p);
    }

    private static long[] longs(int[] a) { long[] o = new long[a.length]; for (int i = 0; i < a.length; i++) o[i] = a[i]; return o; }

    private static void decode(OrtEnvironment env, File vae, float[] x, int lat, double scale, Req q, ImageEngine.Progress p) throws Exception {
        if (p.cancelled()) return;
        p.on("vae", q.steps, q.steps, "");
        for (int i = 0; i < x.length; i++) x[i] = (float) (x[i] / scale);
        OrtSession v = open(env, vae, q.threads, false);
        try {
            String in = v.getInputNames().iterator().next();
            Map<String, OnnxTensor> m = new LinkedHashMap<String, OnnxTensor>();
            OnnxTensor t = f32(env, x, 1, 4, lat, lat); m.put(in, t);
            OrtSession.Result r = v.run(m);
            float[] img;
            try { img = firstFloat(r, 0); } finally { r.close(); t.close(); }
            savePng(img, lat * 8, lat * 8, q.out);
        } finally { v.close(); }
    }
}
