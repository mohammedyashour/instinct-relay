package com.instinct.relay;

import android.app.ActivityManager;
import android.content.Context;
import android.content.Intent;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** Offline image models: catalogue, RAM check, downloads (through ModelDl) and the bridge to the :img generation process. Offline only: nothing here ever falls back to the cloud. */
final class ImageOffline {
    private ImageOffline() {}

    static final class F {
        final String group, dest, url, sha; final long size;
        F(String group, String dest, String url, long size, String sha) { this.group = group; this.dest = dest; this.url = url; this.size = size; this.sha = sha; }
    }
    static final class M {
        final String id, title, desc, license, licenseUrl, source; final String[] groups; final int minTotalMb, needAvailMb, defSize, defSteps; final int[] sizes, steps;
        M(String id, String title, String desc, String license, String licenseUrl, String source, String[] groups, int minTotalMb, int needAvailMb, int[] sizes, int defSize, int[] steps, int defSteps) {
            this.id = id; this.title = title; this.desc = desc; this.license = license; this.licenseUrl = licenseUrl; this.source = source; this.groups = groups;
            this.minTotalMb = minTotalMb; this.needAvailMb = needAvailMb; this.sizes = sizes; this.defSize = defSize; this.steps = steps; this.defSteps = defSteps;
        }
    }

    static final F[] FILES = {
        new F("lcm", "lcm/unet/model.onnx", "https://huggingface.co/TheyCallMeHex/LCM-Dreamshaper-V7-ONNX/resolve/4029a217f9cdc0437f395738d3ab686bb910ceea/unet/model.onnx", 1948508L, "f3e9a08a3e5b943046bf90a513c492cf4c6e31e26229062af8eb4ad2ddf172b5"),
        new F("lcm", "lcm/unet/model.onnx_data", "https://huggingface.co/TheyCallMeHex/LCM-Dreamshaper-V7-ONNX/resolve/4029a217f9cdc0437f395738d3ab686bb910ceea/unet/model.onnx_data", 3438411520L, "ef99ccc336de0e79f247fcb3d1398b3f3d1a02796916b88a351d7a83f570a31a"),
        new F("lcm", "lcm/text_encoder/model.onnx", "https://huggingface.co/TheyCallMeHex/LCM-Dreamshaper-V7-ONNX/resolve/4029a217f9cdc0437f395738d3ab686bb910ceea/text_encoder/model.onnx", 492588002L, "fefe95eab6542e5fb7642b3f592489176836cc3fd49196b924a63760602c8c4a"),
        new F("lcm", "lcm/vae_decoder/model.onnx", "https://huggingface.co/TheyCallMeHex/LCM-Dreamshaper-V7-ONNX/resolve/4029a217f9cdc0437f395738d3ab686bb910ceea/vae_decoder/model.onnx", 198078038L, "ec5298d7bfa592d492d36b42d17f794fcdb9175e2aac366956d40f3f38d13ca1"),
        new F("lcm", "lcm/tok/vocab.json", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/tokenizer/vocab.json", 862328L, "5047b556ce86ccaf6aa22b3ffccfc52d391ea4accdab9c2f2407da5b742d4363"),
        new F("lcm", "lcm/tok/merges.txt", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/tokenizer/merges.txt", 524619L, "9fd691f7c8039210e0fced15865466c65820d09b63988b0174bfe25de299051a"),
        new F("sdxl_common", "sdxl-common/text_encoder/model.onnx", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/text_encoder/model.onnx", 360437L, "21267b285b3e3ab33fc6d95610ce629a67e0bca01647c36e65e6cd04b6eaa6e7"),
        new F("sdxl_common", "sdxl-common/text_encoder/model.onnx_data", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/text_encoder/model.onnx_data", 246120960L, "4b61db0f4781c335e6bba50ab7471bbfe02aad41d050ff5935dcbb2d7724fda0"),
        new F("sdxl_common", "sdxl-common/text_encoder_2/model.onnx", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/text_encoder_2/model.onnx", 1047642L, "0cf6265108359805f27b16141209c83b9452d4ac66f7b626c6c6f046f648f484"),
        new F("sdxl_common", "sdxl-common/text_encoder_2/model.onnx_data", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/text_encoder_2/model.onnx_data", 1389319680L, "81330f8daecb663019d641658449d3d76205d90c2207356b9cccf1a427214c12"),
        new F("sdxl_common", "sdxl-common/vae_decoder/model.onnx", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/vae_decoder/model.onnx", 135522L, "d2dbbf47fba8ee8b1ec26c10b8a259d6e9870ec7d921df2b2d473fb97a2d0c03"),
        new F("sdxl_common", "sdxl-common/vae_decoder/model.onnx_data", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/vae_decoder/model.onnx_data", 98965248L, "fc3ff1700fd5f86a3e789aaadf647aa7742f2c739be6221ca692c5c92a21d39c"),
        new F("sdxl_common", "sdxl-common/tokenizer/vocab.json", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/tokenizer/vocab.json", 862328L, "5047b556ce86ccaf6aa22b3ffccfc52d391ea4accdab9c2f2407da5b742d4363"),
        new F("sdxl_common", "sdxl-common/tokenizer/merges.txt", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/tokenizer/merges.txt", 524619L, "9fd691f7c8039210e0fced15865466c65820d09b63988b0174bfe25de299051a"),
        new F("sdxl_common", "sdxl-common/tokenizer_2/vocab.json", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/tokenizer_2/vocab.json", 862328L, "5047b556ce86ccaf6aa22b3ffccfc52d391ea4accdab9c2f2407da5b742d4363"),
        new F("sdxl_common", "sdxl-common/tokenizer_2/merges.txt", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/tokenizer_2/merges.txt", 524619L, "9fd691f7c8039210e0fced15865466c65820d09b63988b0174bfe25de299051a"),
        new F("sdxl_int8", "sdxl-int8/unet/model_int8.onnx", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/unet/model_int8.onnx", 6547812L, "bbe5d37f958016dd180576264b5c667958665a27117c8013c5baff55f7bd195a"),
        new F("sdxl_int8", "sdxl-int8/unet/model_int8.onnx_data", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/unet/model_int8.onnx_data", 2000000000L, "d78123a5c6c45524f2f5930018da87bbd1ed26df4238b7a588f346c2c231a205"),
        new F("sdxl_int8", "sdxl-int8/unet/model_int8.onnx_data_1", "https://huggingface.co/Cyronius/sdxl-lightning-4step-onnx-web-int8/resolve/16aee6ccb10aee640bb37c7072763ad4d090e4ca/unet/model_int8.onnx_data_1", 1571911680L, "da823220949e682698e6999aa2e16b10f8e40e0a564f92160cb7a1fd001b3e82"),
        new F("realvis", "realvis/unet/model_io32.onnx", "https://huggingface.co/d0gr/realvisxl-v5-lightning-unet-onnx/resolve/963e32e4f743f494bf4babf976342815977ad7c9/unet/model_io32.onnx", 3680343L, "c267cb941df83482b08feda6a749d958e2d84ac3581f348e569335319a75d246"),
        new F("realvis", "realvis/unet/model.onnx_data", "https://huggingface.co/d0gr/realvisxl-v5-lightning-unet-onnx/resolve/963e32e4f743f494bf4babf976342815977ad7c9/unet/model.onnx_data", 1884519680L, "0fd25b5651e94b408635e1bc18b15b9e93cb90769a96cdc9b4a5ac642479ba2b"),
        new F("realvis", "realvis/unet/model.onnx_data_1", "https://huggingface.co/d0gr/realvisxl-v5-lightning-unet-onnx/resolve/963e32e4f743f494bf4babf976342815977ad7c9/unet/model.onnx_data_1", 1895367680L, "69454436dae4f29dd0df2ace899bb16975654fc909f502fdddf3bea4acd61f27"),
        new F("realvis", "realvis/unet/model.onnx_data_2", "https://huggingface.co/d0gr/realvisxl-v5-lightning-unet-onnx/resolve/963e32e4f743f494bf4babf976342815977ad7c9/unet/model.onnx_data_2", 1355015680L, "281b26ba4f23f4c845c258d420be00de389d9fa1740927ba2d8e3797a01f211e"),
        new F("hyper_tok", "hyper-tok/vocab.json", "https://huggingface.co/Heliosoph/realistic-vision-hyper-onnx/resolve/0bf80db521bcb87135592884d0debc87e3df51cd/tokenizer/vocab.json", 1109372L, "fd67774a869730a6b27bf53d3e434e72054f2a825873c7af3bece183bb1f791e"),
        new F("hyper_tok", "hyper-tok/merges.txt", "https://huggingface.co/Heliosoph/realistic-vision-hyper-onnx/resolve/0bf80db521bcb87135592884d0debc87e3df51cd/tokenizer/merges.txt", 573514L, "0bc7695944744789d6fd6d0ab754bcbbb9e36f1c182df0a006d619ce70a1e052"),
        new F("rv15", "realvis15/text_encoder/model.onnx", "https://huggingface.co/Heliosoph/realistic-vision-hyper-onnx/resolve/0bf80db521bcb87135592884d0debc87e3df51cd/text_encoder/model.onnx", 492588311L, "430791d3b31e319ab59d04a6b770ad4bae5513fb7569effdc82707bc3c2cc650"),
        new F("rv15", "realvis15/unet/model.onnx", "https://huggingface.co/Heliosoph/realistic-vision-hyper-onnx/resolve/0bf80db521bcb87135592884d0debc87e3df51cd/unet/model.onnx", 1206821L, "21d87eb51da5c6de1779e4f6a1d2928a87cce34b15d5fab915570bf2d193c1c3"),
        new F("rv15", "realvis15/unet/model.onnx_data", "https://huggingface.co/Heliosoph/realistic-vision-hyper-onnx/resolve/0bf80db521bcb87135592884d0debc87e3df51cd/unet/model.onnx_data", 3438083840L, "fdaa9ed3eb0b6b889118c74260def9192b02b82c482e69cb737b1aece3404709"),
        new F("rv15", "realvis15/vae_decoder/model.onnx", "https://huggingface.co/Heliosoph/realistic-vision-hyper-onnx/resolve/0bf80db521bcb87135592884d0debc87e3df51cd/vae_decoder/model.onnx", 198078175L, "20bf85ad399aafeac9ce47409f6a72f0d5ddb1becc2488ef4460a594fae2b752"),
        new F("ds15", "dreamshaper15/text_encoder/model.onnx", "https://huggingface.co/Heliosoph/dreamshaper-hyper-onnx/resolve/2c2046ee5e49ff3ce1f787ee51be2a6154b8bad1/text_encoder/model.onnx", 492588311L, "a6c016b68593974924b8ffb7d173eab2aa06c39fd0068f8fbd8371a99966930b"),
        new F("ds15", "dreamshaper15/unet/model.onnx", "https://huggingface.co/Heliosoph/dreamshaper-hyper-onnx/resolve/2c2046ee5e49ff3ce1f787ee51be2a6154b8bad1/unet/model.onnx", 1206821L, "9f76862b375d97afeeb969bc3eaf4c85da66738402c93829777e57ba47a006a0"),
        new F("ds15", "dreamshaper15/unet/model.onnx_data", "https://huggingface.co/Heliosoph/dreamshaper-hyper-onnx/resolve/2c2046ee5e49ff3ce1f787ee51be2a6154b8bad1/unet/model.onnx_data", 3438083840L, "b7b0caf5f84d493a3aa8650548253a9c2632ea2670db991c3bf70bc29baf92ca"),
        new F("ds15", "dreamshaper15/vae_decoder/model.onnx", "https://huggingface.co/Heliosoph/dreamshaper-hyper-onnx/resolve/2c2046ee5e49ff3ce1f787ee51be2a6154b8bad1/vae_decoder/model.onnx", 198078175L, "5efd9a8d5aefd3441eb1dd10c9426c19a4331274b166226ce554578241838601"),
    };

    static final M[] MODELS = {
        new M("sdxl_int8", "SDXL Lightning (جودة عالية)",
            "أعلى جودة بين النماذج الصغيرة. بطيء (دقيقة إلى أربع دقائق). يحتاج جوال 12 جيجا رام.",
            "CreativeML Open RAIL++-M: مسموح للاستخدام الشخصي والتجاري، مع قيود استخدام (لا محتوى مؤذٍ أو منتحل أو مضلل). القيود تنتقل لأي مستخدم.",
            "https://huggingface.co/ByteDance/SDXL-Lightning/blob/main/LICENSE.md",
            "ByteDance/SDXL-Lightning + stabilityai/stable-diffusion-xl-base-1.0 (ONNX int8: Cyronius)",
            new String[]{"sdxl_common", "sdxl_int8"}, 10000, 6500, new int[]{512, 768, 1024}, 768, new int[]{4}, 4),
        new M("realvis", "RealVisXL Lightning (صور واقعية)",
            "صور واقعية كأنها تصوير. الأبطأ والأكبر حجماً. يحتاج جوال 12 جيجا رام.",
            "CreativeML Open RAIL++-M: مسموح للاستخدام الشخصي والتجاري، مع قيود استخدام. القيود تنتقل لأي مستخدم.",
            "https://huggingface.co/SG161222/RealVisXL_V5.0_Lightning",
            "SG161222/RealVisXL_V5.0_Lightning (ONNX: d0gr)",
            new String[]{"sdxl_common", "realvis"}, 10000, 7000, new int[]{512, 768, 1024}, 768, new int[]{4, 5, 6}, 5),
        new M("realvis15", "Realistic Vision Hyper (واقعية)",
            "صور واقعية بجودة عالية من 1-8 خطوات فقط. أسرع من SDXL وأخف على الرام. حجمه حوالي 4 جيجا.",
            "CreativeML OpenRAIL-M: مسموح للاستخدام الشخصي والتجاري، مع قيود استخدام (لا محتوى مؤذٍ أو منتحل أو مضلل). القيود تنتقل لأي مستخدم.",
            "https://huggingface.co/Heliosoph/realistic-vision-hyper-onnx",
            "Realistic Vision (SD 1.5) + ByteDance Hyper-SD (ONNX: Heliosoph)",
            new String[]{"hyper_tok", "rv15"}, 7000, 4500, new int[]{384, 448, 512, 576, 640}, 512, new int[]{1, 2, 4, 8}, 4),
        new M("dreamshaper15", "DreamShaper Hyper (فنّي)",
            "نمط فني متنوع من 1-8 خطوات فقط، نفس سرعة وحجم Realistic Vision Hyper. حجمه حوالي 4 جيجا.",
            "CreativeML OpenRAIL-M: مسموح للاستخدام الشخصي والتجاري، مع قيود استخدام (لا محتوى مؤذٍ أو منتحل أو مضلل). القيود تنتقل لأي مستخدم.",
            "https://huggingface.co/Heliosoph/dreamshaper-hyper-onnx",
            "DreamShaper (SD 1.5) + ByteDance Hyper-SD (ONNX: Heliosoph)",
            new String[]{"hyper_tok", "ds15"}, 7000, 4500, new int[]{384, 448, 512, 576, 640}, 512, new int[]{1, 2, 4, 8}, 4),
        new M("lcm", "LCM DreamShaper (أسرع)",
            "نموذج أسرع وأخف (حوالي نصف دقيقة). جودته أقل. يعمل على جوالات 8 جيجا وما فوق.",
            "MIT حسب بطاقة التحويل، والأوزان مشتقة من Stable Diffusion 1.5 وDreamShaper تحت CreativeML OpenRAIL-M مع قيود استخدام.",
            "https://huggingface.co/TheyCallMeHex/LCM-Dreamshaper-V7-ONNX",
            "SimianLuo/LCM_Dreamshaper_v7 (ONNX: TheyCallMeHex)",
            new String[]{"lcm"}, 7000, 4500, new int[]{384, 448, 512}, 512, new int[]{4, 6, 8}, 6),
    };

    static File root(Context c) { File d = new File(c.getFilesDir(), "imggen"); d.mkdirs(); return d; }
    static M find(String id) { for (M m : MODELS) if (m.id.equals(id)) return m; return null; }
    static boolean inGroups(F f, String[] g) { for (String x : g) if (x.equals(f.group)) return true; return false; }
    static File fileOf(Context c, F f) { return new File(root(c), f.dest); }
    static boolean complete(Context c, F f) { File x = fileOf(c, f); return x.isFile() && x.length() == f.size; }

    static boolean installed(Context c, M m) {
        for (F f : FILES) if (inGroups(f, m.groups) && !complete(c, f)) return false;
        return true;
    }
    static long totalBytes(M m) { long t = 0; for (F f : FILES) if (inGroups(f, m.groups)) t += f.size; return t; }

    static ActivityManager.MemoryInfo mem(Context c) {
        ActivityManager.MemoryInfo mi = new ActivityManager.MemoryInfo();
        ((ActivityManager) c.getSystemService(Context.ACTIVITY_SERVICE)).getMemoryInfo(mi);
        return mi;
    }

    /** Items for the models list on the image page. */
    static List<Map<String, Object>> list(Context c) {
        List<Map<String, Object>> out = new ArrayList<Map<String, Object>>();
        ActivityManager.MemoryInfo mi = mem(c);
        long totalMb = mi.totalMem / 1048576L;
        for (M m : MODELS) {
            Map<String, Object> o = new HashMap<String, Object>();
            long total = totalBytes(m), have = 0; boolean active = false; String note = "";
            for (F f : FILES) {
                if (!inGroups(f, m.groups)) continue;
                if (complete(c, f)) { have += f.size; continue; }
                ModelDl.S s = ModelDl.state("img:" + f.dest);
                if (s != null) { active = true; have += s.got; if (s.note != null && s.note.length() > 0) note = s.note; }
                else {
                    File part = new File(fileOf(c, f).getPath() + ".part");
                    if (part.isFile()) have += part.length();
                    String ln = ModelDl.lastNotes.get("img:" + f.dest);
                    if (ln != null && ln.length() > 0 && !"تم التنزيل".equals(ln)) note = ln;
                }
            }
            boolean inst = installed(c, m);
            o.put("id", m.id); o.put("title", m.title); o.put("desc", m.desc);
            o.put("license", m.license); o.put("licenseUrl", m.licenseUrl); o.put("source", m.source);
            o.put("sizeMb", (int) (total / 1000000L)); o.put("installed", inst); o.put("downloading", active);
            o.put("progress", inst ? 100 : (int) (total > 0 ? Math.min(99, have * 100 / total) : 0));
            o.put("note", inst ? "" : note);
            o.put("minRamMb", m.minTotalMb); o.put("deviceRamMb", (int) totalMb); o.put("availRamMb", (int) (mi.availMem / 1048576L));
            o.put("ramOk", totalMb >= (m.minTotalMb * 9L) / 10L); // the 12 GB phones report about 11.2 GB
            o.put("sizes", intList(m.sizes)); o.put("defSize", m.defSize); o.put("steps", intList(m.steps)); o.put("defSteps", m.defSteps);
            out.add(o);
        }
        return out;
    }
    private static List<Integer> intList(int[] a) { List<Integer> l = new ArrayList<Integer>(); for (int v : a) l.add(v); return l; }

    /** Starts (or resumes) every missing file of a model. The caller must have shown the licence and passed accepted=true. */
    static Map<String, Object> download(final Context c, String id, boolean accepted) {
        Map<String, Object> r = new HashMap<String, Object>();
        M m = find(id);
        if (m == null) { r.put("ok", false); r.put("error", "نموذج غير معروف"); return r; }
        if (!accepted) { r.put("ok", false); r.put("error", "لازم توافق على الترخيص أولاً"); return r; }
        ActivityManager.MemoryInfo mi = mem(c);
        if (mi.totalMem / 1048576L < (m.minTotalMb * 9L) / 10L) {
            r.put("ok", false); r.put("error", "هذا النموذج يحتاج جوال رامه " + (m.minTotalMb / 1000) + " جيجا أو أكثر. جوالك: " + (mi.totalMem / 1000000000L) + " جيجا تقريباً."); return r;
        }
        for (final F f : FILES) {
            if (!inGroups(f, m.groups) || complete(c, f)) continue;
            final File dest = fileOf(c, f);
            final File part = new File(dest.getPath() + ".part");
            ModelDl.start(c, "img:" + f.dest, f.url, f.sha, (int) ((f.size + 999999L) / 1000000L), part, new ModelDl.Finisher() { @Override public void finish(File arch) throws Exception {
                dest.getParentFile().mkdirs();
                if (dest.exists()) dest.delete();
                if (!arch.renameTo(dest)) throw new Exception("move_failed");
            } }, m.title, 1.1);
        }
        r.put("ok", true);
        return r;
    }

    static void pause(Context c, String id) {
        M m = find(id); if (m == null) return;
        for (F f : FILES) if (inGroups(f, m.groups)) ModelDl.pause("img:" + f.dest);
    }

    static void delete(Context c, String id) {
        M m = find(id); if (m == null) return;
        for (F f : FILES) {
            if (!inGroups(f, m.groups)) continue;
            ModelDl.cancel("img:" + f.dest);
            boolean sharedUsed = false;
            for (M o : MODELS) if (o != m && inGroups(f, o.groups) && installed(c, o)) sharedUsed = true;
            if (sharedUsed) continue;
            fileOf(c, f).delete(); new File(fileOf(c, f).getPath() + ".part").delete();
        }
    }

    // ---------------- generation (the :img process does the work, files are the channel) ----------------
    static File statusFile(Context c) { return new File(root(c), "status.json"); }
    static File reqFile(Context c) { return new File(root(c), "request.json"); }

    static Map<String, Object> start(Context c, String id, String prompt, int size, int steps, long seed) {
        Map<String, Object> r = new HashMap<String, Object>();
        M m = find(id);
        if (m == null) { r.put("ok", false); r.put("error", "نموذج غير معروف"); return r; }
        if (!installed(c, m)) { r.put("ok", false); r.put("error", "النموذج مو منزّل"); return r; }
        if (prompt == null || prompt.trim().length() == 0) { r.put("ok", false); r.put("error", "اكتب وصف الصورة"); return r; }
        ActivityManager.MemoryInfo mi = mem(c);
        if (mi.totalMem / 1048576L < (m.minTotalMb * 9L) / 10L) { r.put("ok", false); r.put("error", "رام الجوال ما يكفي لهذا النموذج"); return r; }
        if (mi.availMem / 1048576L < m.needAvailMb) {
            r.put("ok", false); r.put("error", "الرام الفاضي الآن " + (mi.availMem / 1048576L) + " ميجا والنموذج يحتاج " + m.needAvailMb + ". سكّر التطبيقات المفتوحة وجرب."); return r;
        }
        boolean okSize = false; for (int s : m.sizes) if (s == size) okSize = true;
        if (!okSize) size = m.defSize;
        boolean okSteps = false; for (int s : m.steps) if (s == steps) okSteps = true;
        if (!okSteps) steps = m.defSteps;
        JSONObject cur = readStatus(c);
        if (cur != null && ("running".equals(cur.optString("state")) || "loading".equals(cur.optString("state"))) && System.currentTimeMillis() - cur.optLong("ts") < 20000) {
            r.put("ok", false); r.put("error", "في صورة قيد التوليد"); return r;
        }
        try {
            JSONObject q = new JSONObject().put("model", id).put("prompt", prompt.trim()).put("size", size).put("steps", steps).put("seed", seed == 0 ? System.nanoTime() & 0x7fffffffL : seed);
            File out = new File(c.getCacheDir(), "gen/offline-" + System.currentTimeMillis() + ".png");
            q.put("out", out.getAbsolutePath());
            writeAtomic(reqFile(c), q.toString());
            writeAtomic(statusFile(c), new JSONObject().put("state", "loading").put("phase", "load").put("ts", System.currentTimeMillis()).put("model", id).toString());
            Intent i = new Intent(c, ImageGenService.class);
            c.startForegroundService(i);
            r.put("ok", true);
        } catch (Throwable t) { r.put("ok", false); r.put("error", "تعذّر البدء: " + t.getMessage()); }
        return r;
    }

    static void cancel(Context c) {
        try { c.startService(new Intent(c, ImageGenService.class).setAction("cancel")); } catch (Throwable ignored) { }
    }

    static JSONObject readReq(Context c) {
        try {
            File f = reqFile(c);
            if (!f.isFile()) return null;
            byte[] b = new byte[(int) f.length()];
            FileInputStream in = new FileInputStream(f);
            try { int o = 0, n; while (o < b.length && (n = in.read(b, o, b.length - o)) > 0) o += n; } finally { in.close(); }
            return new JSONObject(new String(b, "UTF-8"));
        } catch (Throwable t) { return null; }
    }

    static JSONObject readStatus(Context c) {
        try {
            File f = statusFile(c);
            if (!f.isFile()) return null;
            byte[] b = new byte[(int) f.length()];
            FileInputStream in = new FileInputStream(f);
            try { int o = 0, n; while (o < b.length && (n = in.read(b, o, b.length - o)) > 0) o += n; } finally { in.close(); }
            return new JSONObject(new String(b, "UTF-8"));
        } catch (Throwable t) { return null; }
    }

    static Map<String, Object> status(Context c) {
        Map<String, Object> r = new HashMap<String, Object>();
        ActivityManager.MemoryInfo mi = mem(c);
        r.put("availRamMb", (int) (mi.availMem / 1048576L)); // live read so the UI can warn before starting
        JSONObject j = readStatus(c);
        if (j == null) { r.put("state", "idle"); return r; }
        String st = j.optString("state", "idle");
        boolean busy = "running".equals(st) || "loading".equals(st);
        if (busy && System.currentTimeMillis() - j.optLong("ts") > 45000) {
            st = "error"; r.put("error", "العملية توقفت فجأة، غالباً الرام ما كفت. جرّب حجم أصغر أو سكّر التطبيقات.");
        } else if (j.has("error")) r.put("error", j.optString("error"));
        r.put("state", st); r.put("phase", j.optString("phase")); r.put("step", j.optInt("step")); r.put("steps", j.optInt("steps"));
        r.put("path", j.optString("path")); r.put("elapsedMs", j.optLong("elapsedMs")); r.put("msPerStep", j.optLong("msPerStep"));
        r.put("rssMb", j.optInt("rssMb")); r.put("peakRssMb", j.optInt("peakRssMb")); r.put("model", j.optString("model")); r.put("log", j.optString("log"));
        return r;
    }

    static void writeAtomic(File f, String s) throws Exception {
        File t = new File(f.getPath() + ".tmp");
        FileOutputStream o = new FileOutputStream(t);
        try { o.write(s.getBytes("UTF-8")); o.getFD().sync(); } finally { o.close(); }
        if (!t.renameTo(f)) { f.delete(); t.renameTo(f); }
    }
}
