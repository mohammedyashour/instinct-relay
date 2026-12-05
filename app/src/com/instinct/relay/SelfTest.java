package com.instinct.relay;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;

import java.util.HashMap;
import java.util.Map;

/**
 * One-tap self-test: fires the real alarm screen after a short delay so the
 * user can lock the phone and watch the alarm come up (or see what MIUI blocks).
 * In-process timer on purpose: it tests the app's own alarm path, and the app
 * process is kept alive by the sticky foreground service the test is about.
 */
public class SelfTest {
    private static final Handler H = new Handler(Looper.getMainLooper());
    private static Runnable pending;

    public static synchronized Map<String, Object> scheduleAlarmTest(Context c, int seconds) {
        Map<String, Object> o = new HashMap<>();
        cancelPending();
        final Context app = c.getApplicationContext();
        final int secs = seconds <= 0 ? 60 : Math.min(seconds, 600);
        pending = () -> {
            pending = null;
            PollService.executeAlarm(app, "اختبار ذاتي: المنبه يشتغل");
        };
        H.postDelayed(pending, secs * 1000L);
        o.put("ok", true);
        o.put("inSeconds", secs);
        return o;
    }

    public static synchronized void cancelPending() {
        if (pending != null) {
            H.removeCallbacks(pending);
            pending = null;
        }
    }
}
