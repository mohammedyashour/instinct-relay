package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;

import java.io.PrintWriter;
import java.io.StringWriter;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

// Keeps the last error on the phone so a crash can be read inside the app (Settings > سجل الأخطاء).
public class CrashLog {
    static SharedPreferences sp(Context c) { return c.getSharedPreferences("crash", Context.MODE_PRIVATE); }

    static String trace(Throwable t) {
        StringWriter w = new StringWriter();
        t.printStackTrace(new PrintWriter(w));
        String s = w.toString();
        return s.length() > 3500 ? s.substring(0, 3500) : s;
    }

    static void record(Context c, String where, Throwable t) {
        try {
            String when = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.ENGLISH).format(new Date());
            String entry = "[" + when + "] v2.4 " + where + "\nsteps: " + crumbs(c) + "\n" + trace(t);
            String old = sp(c).getString("log", "");
            String all = entry + (old.isEmpty() ? "" : "\n\n" + old);
            if (all.length() > 9000) all = all.substring(0, 9000);
            sp(c).edit().putString("log", all).putBoolean("unseen", true).commit();
        } catch (Exception ignored) {}
    }

    static void install(final Context app) {
        final Thread.UncaughtExceptionHandler prev = Thread.getDefaultUncaughtExceptionHandler();
        Thread.setDefaultUncaughtExceptionHandler(new Thread.UncaughtExceptionHandler() {
            @Override public void uncaughtException(Thread t, Throwable e) {
                record(app, "crash in thread " + t.getName(), e);
                if (prev != null) prev.uncaughtException(t, e);
            }
        });
    }

    // breadcrumbs: written synchronously so they survive a hard process death
    static void crumb(Context c, String what) {
        try {
            String old = sp(c).getString("crumbs", "");
            String all = (old.isEmpty() ? "" : old + " > ") + what;
            if (all.length() > 400) all = all.substring(all.length() - 400);
            sp(c).edit().putString("crumbs", all).commit();
        } catch (Exception ignored) {}
    }
    static void opening(Context c, String screen) {
        sp(c).edit().putString("opening", screen == null ? "" : screen).putString("crumbs", "").commit();
    }
    static String crumbs(Context c) { return sp(c).getString("crumbs", ""); }
    static String openingNow(Context c) { return sp(c).getString("opening", ""); }
    static boolean safe(Context c, String screen) { return sp(c).getBoolean("safe_" + screen, false); }
    static void setSafe(Context c, String screen, boolean v) { sp(c).edit().putBoolean("safe_" + screen, v).commit(); }

    static String last(Context c) { return sp(c).getString("log", ""); }
    static boolean unseen(Context c) { return sp(c).getBoolean("unseen", false); }
    static void seen(Context c) { sp(c).edit().putBoolean("unseen", false).apply(); }
    static void clear(Context c) { sp(c).edit().clear().apply(); }
}
