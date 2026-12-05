package com.instinct.relay;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.plugin.common.MethodChannel;

/** Mobile Code phase 2, native half: runs the downloaded offline chat model and streams raw chunks to Flutter.
 *  Contract with lib/services/native_code_chat.dart (the only Dart handler on the app channel):
 *  Dart sends codeAiStart {id, system, roles, texts, maxTokens, temp} and codeAiCancel {id};
 *  native answers with codeAiEvent {id, kind: text|done|error, delta|full|message}. Every start ends with exactly one done or error.
 *  Offline only: this never touches the network. */
final class CodeAi {
    private CodeAi() {}

    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    /** Starts a background generation. Returns false right away when no offline model is ready. */
    static boolean start(final Context ctx, final String id, final String model, final String system, final List<String> roles, final List<String> texts,
                         final int maxTokens, final float temp, final MethodChannel channel) {
        if (id == null || id.length() == 0 || channel == null) return false;
        final Context app = ctx.getApplicationContext();
        if (model != null && model.length() > 0 ? !OfflineAi.llmReadyFor(app, model) : !OfflineAi.llmReady(app)) return false; // an unknown or not-installed model is rejected, never swapped for another
        final String[] rs = roles == null ? new String[0] : roles.toArray(new String[0]);
        final String[] cs = texts == null ? new String[0] : texts.toArray(new String[0]);
        if (rs.length != cs.length) return false;
        new Thread(new Runnable() { @Override public void run() {
            try {
                final String full = OfflineAi.chatStreamRaw(app, model, system == null ? "" : system, rs, cs,
                        maxTokens <= 0 ? 1024 : maxTokens, temp <= 0 ? 0.2f : temp, new OfflineAi.RawSink() { @Override public void piece(final String s) {
                            event(channel, id, "text", s, null);
                        } });
                event(channel, id, "done", null, full);
            } catch (final Throwable t) {
                event(channel, id, "error", null, messageOf(t));
            }
        } }, "code-ai").start();
        return true;
    }

    static void cancel() {
        try { Native.llmCancel(); } catch (Throwable ignored) {}
    }

    private static String messageOf(Throwable t) {
        String m = t == null ? null : t.getMessage();
        if ("no_model".equals(m)) return "ما في موديل منزَّل جاهز";
        if ("no_cpu".equals(m)) return "المعالج ما بيدعم النموذج المحلي";
        if ("load_failed".equals(m)) return "تعذّر تحميل النموذج (ذاكرة الجهاز؟)";
        if ("empty_reply".equals(m)) return "جواب فاضي";
        return m == null || m.length() == 0 ? "خطأ غير معروف" : m;
    }

    private static void event(final MethodChannel channel, final String id, final String kind, final String delta, final String full) {
        final Map<String, Object> m = new HashMap<>();
        m.put("id", id); m.put("kind", kind);
        if ("text".equals(kind)) m.put("delta", delta == null ? "" : delta);
        if ("done".equals(kind)) m.put("full", full == null ? "" : full);
        if ("error".equals(kind)) m.put("message", full == null ? "" : full);
        MAIN.post(new Runnable() { @Override public void run() {
            try { channel.invokeMethod("codeAiEvent", m); } catch (Throwable ignored) {}
        } });
    }
}
