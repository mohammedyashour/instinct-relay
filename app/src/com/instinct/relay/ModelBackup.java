package com.instinct.relay;

import android.content.ContentResolver;
import android.content.Context;
import android.net.Uri;

import java.io.File;
import java.io.InputStream;
import java.io.OutputStream;
import java.security.MessageDigest;
import java.util.HashMap;
import java.util.Map;

/** Backup / import / share of downloaded offline models (single-file GGUF models only). Everything stays on the phone or goes where the user sends it. Blocking: worker threads only. */
final class ModelBackup {
    private ModelBackup() {}

    static boolean isFileModel(OfflineAi.M m) { return m != null && (m.kind.equals("gguf") || m.kind.equals("vgguf")); }

    /** Model catalog entry for a bridge key like "ai:llm05", or null. */
    static OfflineAi.M fromKey(String key) {
        if (key == null || !key.startsWith("ai:")) return null;
        OfflineAi.M m = OfflineAi.byId(key.substring(3));
        return isFileModel(m) ? m : null;
    }

    static String suggestedName(OfflineAi.M m) { return m.id + ".gguf"; }

    /** Copies the installed model file to a user-chosen document. {ok,error?,bytes?} */
    static Map<String, Object> exportTo(Context c, OfflineAi.M m, Uri dest) {
        Map<String, Object> r = new HashMap<>();
        try {
            File f = OfflineAi.fileOf(c, m);
            if (!OfflineAi.installed(c, m)) { r.put("ok", false); r.put("error", "النموذج مو منزّل"); return r; }
            ContentResolver cr = c.getContentResolver();
            long total = 0;
            try (InputStream in = new java.io.FileInputStream(f); OutputStream out = cr.openOutputStream(dest, "w")) {
                if (out == null) throw new java.io.IOException("no output");
                byte[] buf = new byte[1 << 16]; int n;
                while ((n = in.read(buf)) > 0) { out.write(buf, 0, n); total += n; }
                out.flush();
            }
            r.put("ok", true); r.put("bytes", total);
        } catch (Throwable e) {
            r.put("ok", false); r.put("error", "تعذّر حفظ النسخة (مساحة أو صلاحية الموقع)");
        }
        return r;
    }

    /** Copies a chosen file into app storage, checks its SHA-256 against the known models, and installs it only if it matches one. {ok,id?,label?,error?} */
    static Map<String, Object> importFrom(Context c, Uri src) {
        Map<String, Object> r = new HashMap<>();
        File tmp = new File(OfflineAi.root(c), "import.tmp");
        try {
            tmp.getParentFile().mkdirs();
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            long total = 0;
            try (InputStream in = c.getContentResolver().openInputStream(src); java.io.FileOutputStream out = new java.io.FileOutputStream(tmp)) {
                if (in == null) throw new java.io.IOException("no input");
                byte[] buf = new byte[1 << 16]; int n;
                while ((n = in.read(buf)) > 0) { md.update(buf, 0, n); out.write(buf, 0, n); total += n; if (total > 3L * 1024 * 1024 * 1024) throw new java.io.IOException("big"); }
            }
            StringBuilder sb = new StringBuilder();
            for (byte b : md.digest()) sb.append(String.format("%02x", b));
            String hex = sb.toString();
            OfflineAi.M hit = null;
            for (OfflineAi.M m : OfflineAi.MODELS) if (isFileModel(m) && m.sha.equalsIgnoreCase(hex)) { hit = m; break; }
            if (hit == null) { tmp.delete(); r.put("ok", false); r.put("error", "الملف ما يطابق أي نموذج معروف (فحص البصمة فشل)، ما تم تثبيته."); return r; }
            File dst = OfflineAi.fileOf(c, hit);
            if (OfflineAi.installed(c, hit)) { tmp.delete(); r.put("ok", true); r.put("id", hit.id); r.put("label", hit.label); r.put("already", true); return r; }
            dst.getParentFile().mkdirs();
            if (!tmp.renameTo(dst)) throw new java.io.IOException("rename");
            r.put("ok", true); r.put("id", hit.id); r.put("label", hit.label); r.put("already", false);
        } catch (Throwable e) {
            tmp.delete();
            r.put("ok", false); r.put("error", "تعذّر الاستيراد (مساحة أو ملف تالف)");
        }
        return r;
    }
}
