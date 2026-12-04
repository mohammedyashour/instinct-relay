package com.instinct.relay;

import android.content.Context;
import java.io.File;

/** Offline image understanding (SmolVLM through llama.cpp mtmd). A vision model is two downloaded files: the model and its mmproj. All on the phone. */
public class VisionAi {
    static final String[][] TIERS = {
        // id, label, description (Arabic), total MB, minimum advice
        {"v256", "SmolVLM 256M (سريع)", "أصغر نموذج رؤية. بيشتغل على أغلب الأجهزة، دقته محدودة بالتفاصيل الصغيرة والعربي. رخصة Apache-2.0.", "280"},
        {"v500", "SmolVLM 500M (متوسط)", "أدق من 256M وأبطأ شوي. بيحتاج ذاكرة أكثر. رخصة Apache-2.0.", "546"},
        {"v22", "SmolVLM2 2.2B (الأقوى)", "أفضل جودة لكن كبير (حوالي 1.7 جيجا) وبطيء، لأجهزة قوية بذاكرة كبيرة. رخصة Apache-2.0.", "1705"},
    };

    static boolean isVision(String id) { for (String[] t : TIERS) if (t[0].equals(id)) return true; return false; }
    static boolean isPart(String id) { return id != null && id.length() > 1 && id.endsWith("p") && isVision(id.substring(0, id.length() - 1)); }
    static File model(Context c, String id) { return OfflineAi.fileOf(c, OfflineAi.byId(id)); }
    static File proj(Context c, String id) { return OfflineAi.fileOf(c, OfflineAi.byId(id + "p")); }
    static boolean installed(Context c, String id) { return OfflineAi.installed(c, OfflineAi.byId(id)) && OfflineAi.installed(c, OfflineAi.byId(id + "p")); }
    static String chosen(Context c) {
        String s = OfflineAi.prefs(c).getString("vis_model", "");
        if (isVision(s) && installed(c, s)) return s;
        for (String[] t : TIERS) if (installed(c, t[0])) return t[0];
        return "";
    }
    static void select(Context c, String id) { OfflineAi.prefs(c).edit().putString("vis_model", id).apply(); }
    static void download(Context c, String id) {
        if (!OfflineAi.installed(c, OfflineAi.byId(id))) OfflineAi.download(c, id);
        if (!OfflineAi.installed(c, OfflineAi.byId(id + "p"))) OfflineAi.download(c, id + "p");
    }
    static void delete(Context c, String id) { release(); OfflineAi.delete(c, id); OfflineAi.delete(c, id + "p"); }
    static void cancel(String id) { ModelDl.cancel("ai:" + id); ModelDl.cancel("ai:" + id + "p"); }

    private static final Object LOCK = new Object();
    private static long h; private static String loaded = "";
    static void release() { synchronized (LOCK) { try { if (h != 0) Native.visionFree(h); } catch (Throwable ignored) {} h = 0; loaded = ""; } }
    static void cancelRun() { try { Native.visionCancel(); } catch (Throwable ignored) {} }

    /** Describes an encoded image (JPEG/PNG bytes). Throws with an Arabic message the UI can show. */
    static String describe(Context c, String id, byte[] image, String prompt) throws Exception {
        if (id == null || id.isEmpty() || !installed(c, id)) throw new Exception("نموذج الرؤية غير منزّل (نزّله من الإعدادات > النماذج)");
        if (!OfflineAi.llmLibOk()) throw new Exception("المعالج ما بيدعم النماذج المحلية");
        synchronized (LOCK) {
            if (h == 0 || !id.equals(loaded)) {
                if (h != 0) { Native.visionFree(h); h = 0; }
                int th = Runtime.getRuntime().availableProcessors() >= 6 ? 4 : 3;
                try { h = Native.visionLoad(model(c, id).getPath(), proj(c, id).getPath(), 4096, th); }
                catch (UnsatisfiedLinkError e) { throw new Exception("مكتبة الرؤية غير موجودة بهذا الإصدار"); }
                if (h == 0) throw new Exception("تعذر تحميل نموذج الرؤية (ذاكرة الجهاز؟)");
                loaded = id;
            }
            byte[] r = Native.visionDescribe(h, image, prompt == null || prompt.trim().isEmpty() ? "Describe this image." : prompt, 256, 0.3f);
            String t = r == null ? "" : new String(r, "UTF-8").trim();
            if (t.isEmpty()) throw new Exception("ما قدر النموذج يوصف الصورة");
            return t;
        }
    }
}
