package com.instinct.relay;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.media.AudioAttributes;
import android.media.AudioManager;
import android.os.Bundle;
import android.view.View;
import android.media.Ringtone;
import android.media.RingtoneManager;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.IBinder;
import android.os.Looper;
import android.os.PowerManager;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.speech.tts.TextToSpeech;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.Calendar;
import java.util.Locale;

public class PollService extends Service {
    public static final String RELAY_URL = "https://drive.google.com/uc?export=download&id=YOUR_RELAY_FILE_ID";
    public static final String TOKEN = "YOUR_RELAY_TOKEN";
    public static volatile boolean running = false;

    private static volatile PollService inst;
    /** Right after linking (or any time cloud turns on): poll now and open the socket, no app restart needed. */
    static void kick(Context c) { kick(c, true); }
    /** fast=false (push wake): only make sure the service is up; no 20 s polling window. */
    static void kick(Context c, boolean fast) {
        try {
            if (fast) c.getSharedPreferences("settings", MODE_PRIVATE).edit().putLong("fast_until", System.currentTimeMillis() + 120000L).apply();
            PollService p = inst;
            if (p != null && p.worker != null) { if (fast) { p.worker.removeCallbacks(p.pollLoop); p.worker.post(p.pollLoop); } }
            else { Intent i = new Intent(c, PollService.class); if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i); else c.startService(i); }
        } catch (Throwable ignored) {}
    }

    private HandlerThread thread;
    private Handler worker;
    private Handler main;
    private static Ringtone ringtone;
    private static Vibrator vibrator;
    private static TextToSpeech tts;

    static SharedPreferences settings(Context ctx) {
        return ctx.getSharedPreferences("settings", MODE_PRIVATE);
    }

    private final Runnable pollLoop = new Runnable() {
        @Override public void run() {
            try { doPoll(); } catch (Throwable e) { CrashLog.record(PollService.this, "poll loop", e); }
            SharedPreferences ss = settings(PollService.this);
            long gap = System.currentTimeMillis() < ss.getLong("fast_until", 0) ? 5000L : ss.getLong("poll_ms", 30000L);
            if (Account.isPublic()) gap = Math.max(gap, System.currentTimeMillis() < ss.getLong("fast_until", 0) ? 20000L : 300000L); // free-plan budget: 5 min background, 20 s while chatting
            if (worker != null) worker.postDelayed(this, gap);
        }
    };

    private final Runnable tickLoop = new Runnable() {
        @Override public void run() {
            try { tick(); } catch (Throwable e) { CrashLog.record(PollService.this, "tick loop", e); }
            if (worker != null) worker.postDelayed(this, 10000L);
        }
    };

    private long lastGoalCheck;
    /** Step-goal notifications: "reached" once a day, and one evening reminder (20:00 to 22:00) with the steps left. Off when the user switched it off. */
    private void goalCheck() {
        long nowMs = System.currentTimeMillis();
        if (nowMs - lastGoalCheck < 60000L) return;
        lastGoalCheck = nowMs;
        try {
            SharedPreferences st = settings(this);
            if (!st.getBoolean("stepsGoalNotify", true) || !StepTracker.permitted(this)) return;
            int goal = Math.max(1000, Math.min(50000, st.getInt("stepsGoal", 5000)));
            long steps = StepTracker.todaySteps(this);
            Calendar c = Calendar.getInstance();
            String day = c.get(Calendar.YEAR) + "-" + c.get(Calendar.DAY_OF_YEAR);
            if (muted(this)) return;
            if (steps >= goal) {
                if (!day.equals(st.getString("goal_reached_day", ""))) {
                    st.edit().putString("goal_reached_day", day).apply();
                    notifyMsg(this, 16, "ما شاء الله، حققت هدف اليوم", steps + " خطوة من " + goal);
                }
            } else {
                int h = c.get(Calendar.HOUR_OF_DAY);
                if (h >= 20 && h < 22 && !day.equals(st.getString("goal_remind_day", ""))) {
                    st.edit().putString("goal_remind_day", day).apply();
                    notifyMsg(this, 17, "هدف الخطوات", "باقي " + (goal - steps) + " خطوة لتوصل هدفك (" + goal + ")");
                }
            }
        } catch (Throwable ignored) {}
    }

    private void tick() {
        StepTracker.sample(this, false);
        goalCheck();
        long now = System.currentTimeMillis();
        org.json.JSONArray rem = Store.get(this, "rem");
        boolean changed = false;
        for (int i = 0; i < rem.length(); i++) {
            final JSONObject r = rem.optJSONObject(i);
            if (r == null || r.optBoolean("done")) continue;
            if (r.optLong("due") * 1000L <= now) {
                try { r.put("done", true); } catch (Exception ignored) {}
                changed = true;
                main.post(new Runnable() { @Override public void run() { fireReminder(PollService.this, r); } });
            }
        }
        if (changed) Store.put(this, "rem", rem);
        SharedPreferences st = settings(this);
        boolean fa = focusActive(this);
        if (st.getBoolean("focus_was", false) && !fa) {
            int held = st.getInt("focus_held", 0);
            st.edit().putInt("focus_held", 0).apply();
            if (held > 0) notifyMsg(this, 14, "انتهى وقت التركيز", "اجتك " + held + " إشعارات بصمت خلال الدوام. افتح المحادثة للتفاصيل.", true);
        }
        if (st.getBoolean("focus_was", false) != fa) st.edit().putBoolean("focus_was", fa).apply();
        Calendar hc = Calendar.getInstance();
        String today = Streaks.day(0);
        if (st.getBoolean("habit_notify", true) && hc.get(Calendar.HOUR_OF_DAY) == 21 && !today.equals(st.getString("habit_notified", ""))) {
            st.edit().putString("habit_notified", today).apply();
            org.json.JSONObject all = Streaks.load(this);
            if (hc.get(Calendar.DAY_OF_WEEK) == Calendar.FRIDAY) notifyMsg(this, 15, "ملخص أسبوعك", Streaks.weekSummary(all));
            else {
                int pend = Streaks.pendingToday(all);
                int best = 0; for (String k : Streaks.KEYS) best = Math.max(best, Streaks.streak(all, k));
                if (pend > 0) notifyMsg(this, 15, "عاداتك اليوم", "باقي " + pend + " من 4." + (best > 0 ? " سلسلتك " + best + " أيام بتستاهل تكمّلها." : " ابدأ بوحدة صغيرة."));
            }
        }
        if (st.getBoolean("prayer_on", false) && "muslim".equals(st.getString("religion", "muslim"))) {
            int city = Math.min(Math.max(st.getInt("city", 0), 0), Prayer.CITY.length - 1);
            Calendar day = Calendar.getInstance();
            double[] t = Prayer.times(this, Prayer.CITY[city][0], Prayer.CITY[city][1], day);
            int[] idx = {0, 2, 3, 4, 5};
            for (int k = 0; k < idx.length; k++) {
                long at = Prayer.toMillis(day, t[idx[k]]);
                String key = day.get(Calendar.YEAR) + "-" + day.get(Calendar.DAY_OF_YEAR) + "-" + idx[k];
                boolean speakOn = st.getBoolean("prayer_speak", false);
                int before = st.getInt("prayer_before", 0);
                if (speakOn && before > 0) {
                    long pre = at - before * 60000L;
                    String pkey = key + "-pre";
                    if (now >= pre && now < pre + 90000L && now < at && !pkey.equals(st.getString("prayer_pre_fired", ""))) {
                        st.edit().putString("prayer_pre_fired", pkey).apply();
                        String say = "باقي " + before + " دقيقة على أذان " + Prayer.NAMES[idx[k]];
                        notifyMsg(this, 3, say, Prayer.fmt(t[idx[k]]) + " - " + Prayer.CITY_NAMES[city]);
                        if (!muted(this)) executeSay(this, say);
                    }
                }
                if (now >= at && now < at + 90000L && !key.equals(st.getString("prayer_fired", ""))) {
                    st.edit().putString("prayer_fired", key).apply();
                    notifyMsg(this, 3, "حان وقت صلاة " + Prayer.NAMES[idx[k]], Prayer.fmt(t[idx[k]]) + " - " + Prayer.CITY_NAMES[city]);
                    Store.log(this, "prayer", Prayer.NAMES[idx[k]]);
                    // spoken even in focus hours (user opted in); only "respect silent mode" mutes it
                    if (speakOn && !muted(this)) executeSay(this, "حان الآن موعد أذان " + Prayer.NAMES[idx[k]] + ". حيّ على الصلاة.");
                }
            }
        }
    }

    static void notifyMsg(Context ctx, int id, String title, String text) { notifyMsg(ctx, id, title, text, false); }

    static boolean focusActive(Context ctx) {
        SharedPreferences s = settings(ctx);
        if (!s.getBoolean("focus_on", false)) return false;
        int a = s.getInt("focus_start", 15 * 60), b = s.getInt("focus_end", 23 * 60 + 30);
        Calendar c = Calendar.getInstance();
        int m = c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE);
        if (a == b) return false;
        return a < b ? (m >= a && m < b) : (m >= a || m < b);
    }

    static void notifyMsg(Context ctx, int id, String title, String text, boolean urgent) {
        NotificationManager nm = (NotificationManager) ctx.getSystemService(NOTIFICATION_SERVICE);
        boolean quiet = !urgent && focusActive(ctx);
        String ch = quiet ? "quiet" : "msg";
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(quiet ? new NotificationChannel("quiet", "Focus (silent)", NotificationManager.IMPORTANCE_LOW)
                    : new NotificationChannel("msg", "Instinct Messages", NotificationManager.IMPORTANCE_HIGH));
        }
        PendingIntent pi = PendingIntent.getActivity(ctx, 0, new Intent(ctx, MainActivity.class), PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, ch) : new Notification.Builder(ctx);
        b.setContentTitle(title).setContentText(text).setStyle(new Notification.BigTextStyle().bigText(text))
         .setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F).setContentIntent(pi).setAutoCancel(true);
        if (settings(ctx).getInt("lock_mode", 0) > 0) {
            Notification.Builder pb = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, ch) : new Notification.Builder(ctx);
            pb.setContentTitle("Instinct").setContentText("إشعار جديد").setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F);
            b.setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(pb.build());
        }
        if (quiet) {
            SharedPreferences st = settings(ctx);
            st.edit().putInt("focus_held", st.getInt("focus_held", 0) + 1).apply();
        }
        nm.notify(id == 3 ? 3 : (int) (System.currentTimeMillis() % 100000) + 10, b.build());
        if (!noAutoSpeak) autoSpeak(ctx, id, title, text, urgent);
    }

    // set while a caller speaks the text itself, so it isn't said twice
    static boolean noAutoSpeak = false;

    // "Speak everything" setting: categories by notification id (11 reminders, 13 Instinct messages, 15 habits)
    static void autoSpeak(Context ctx, int id, String title, String text, boolean urgent) {
        SharedPreferences s = settings(ctx);
        if (!s.getBoolean("speak_all", false)) return;
        String key = id == 11 ? "speak_rem" : id == 13 ? "speak_msg" : id == 15 ? "speak_habit" : null;
        if (key == null || !s.getBoolean(key, true)) return;
        if (muted(ctx)) { { why = "partial_speak_skipped_dnd"; speechStatus(ctx, "ما نطق: وضع عدم الإزعاج"); } return; }
        if (!urgent && focusActive(ctx)) { { why = "partial_speak_skipped_focus"; speechStatus(ctx, "ما نطق: وضع التركيز"); } return; }
        String say = id == 13 ? text : title + ". " + text;
        if (say.length() > 300) say = say.substring(0, 300);
        executeSay(ctx, say);
    }

    static boolean muted(Context ctx) {
        if (!settings(ctx).getBoolean("respect_dnd", false)) return false;
        NotificationManager nm = (NotificationManager) ctx.getSystemService(NOTIFICATION_SERVICE);
        return Build.VERSION.SDK_INT >= 23 && nm.getCurrentInterruptionFilter() != NotificationManager.INTERRUPTION_FILTER_ALL;
    }

    static void fireReminder(Context ctx, JSONObject r) {
        String text = r.optString("text", "");
        String mode = r.optString("mode", "notify");
        noAutoSpeak = "say".equals(mode) || "alarm".equals(mode);
        try { notifyMsg(ctx, 11, "تذكير", text, "alarm".equals(mode)); } finally { noAutoSpeak = false; }
        Store.log(ctx, "remind", text);
        if (muted(ctx)) return;
        if (!"alarm".equals(mode) && focusActive(ctx)) return;
        if ("alarm".equals(mode)) executeAlarm(ctx);
        else if ("say".equals(mode)) executeSay(ctx, text);
    }

    @Override public void onCreate() {
        super.onCreate();
        inst = this;
        if (!alarmActive) restoreAlarmVol(this); // a process killed during an alarm left the alarm volume raised
        main = new Handler(Looper.getMainLooper());
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel ch = new NotificationChannel("relay", "Instinct Relay", NotificationManager.IMPORTANCE_LOW);
            nm.createNotificationChannel(ch);
        }
        Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(this, "relay") : new Notification.Builder(this);
        PendingIntent pi = PendingIntent.getActivity(this, 0, new Intent(this, MainActivity.class), PendingIntent.FLAG_IMMUTABLE);
        b.setContentTitle("Instinct Relay")
         .setContentText("بستنى أوامر إنستينكت")
         .setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F)
         .setContentIntent(pi)
         .setOngoing(true);
        try { startForeground(1, b.build()); } catch (Throwable e) { CrashLog.record(this, "start foreground", e); }
        thread = new HandlerThread("poll");
        thread.start();
        worker = new Handler(thread.getLooper());
        worker.post(pollLoop);
        worker.postDelayed(tickLoop, 5000L);
        running = true;
        settings(this).edit().putBoolean("service_enabled", true).apply();
        BootReceiver.scheduleWatchdog(this);
    }

    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        return START_STICKY;
    }

    @Override public IBinder onBind(Intent intent) { return null; }

    @Override public void onTaskRemoved(Intent rootIntent) {
        // swiped from recents: ask Android to bring the service back shortly
        try {
            android.app.AlarmManager am = (android.app.AlarmManager) getSystemService(ALARM_SERVICE);
            PendingIntent pi = PendingIntent.getForegroundService(this, 9, new Intent(this, PollService.class), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            am.set(android.app.AlarmManager.RTC, System.currentTimeMillis() + 3000L, pi);
        } catch (Exception ignored) {}
        super.onTaskRemoved(rootIntent);
    }

    @Override public void onDestroy() {
        running = false;
        if (inst == this) inst = null;
        PhoneSocket.stop();
        if (worker != null) { worker.removeCallbacks(pollLoop); worker.removeCallbacks(tickLoop); }
        if (thread != null) thread.quitSafely();
        try { if (ringtone != null) ringtone.stop(); } catch (Exception ignored) {}
        try { if (vibrator != null) vibrator.cancel(); } catch (Exception ignored) {}
        super.onDestroy();
    }

    private long phTry;
    private void doPoll() {
        try { // keep Hey Phoenix alive: restart it (best allowed route) if it died, at most every 2 minutes
            if (PhoenixService.wanted(this) && !PhoenixService.running && System.currentTimeMillis() - phTry > 120000L) { phTry = System.currentTimeMillis(); PhoenixService.startBest(this); }
        } catch (Throwable ignored) {}
        if (!Account.cloudAllowed(this)) return; // public build, not linked yet: no network call to any relay
        PowerManager pm = (PowerManager) getSystemService(POWER_SERVICE);
        PowerManager.WakeLock wl = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "instinct:poll");
        wl.acquire(20000L);
        if (Account.isPublic()) { // linked public build: per-phone mailbox instead of the shared Drive file
            try { PhoneSocket.start(this); BgPollWorker.ensure(this); Push.ensure(this); } catch (Throwable ignored) {}
            try { synchronized (Mailbox.class) { Mailbox.pollOnce(this, 0); } } finally { try { wl.release(); } catch (Throwable ignored) {} }
            return;
        }
        try {
            HttpURLConnection c = (HttpURLConnection) new URL(RELAY_URL).openConnection();
            c.setInstanceFollowRedirects(true);
            c.setConnectTimeout(15000);
            c.setReadTimeout(15000);
            c.setRequestProperty("User-Agent", "InstinctRelay/1.2");
            InputStream in = c.getInputStream();
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            byte[] buf = new byte[4096];
            int n;
            while ((n = in.read(buf)) != -1) bos.write(buf, 0, n);
            in.close();
            c.disconnect();
            JSONObject root = new JSONObject(new String(bos.toByteArray(), "UTF-8"));
            if (!TOKEN.equals(root.optString("token"))) return;
            JSONArray arr = root.optJSONArray("commands");
            if (arr == null) return;
            final SharedPreferences p = getSharedPreferences("relay", MODE_PRIVATE);
            int last = p.getInt("last_id", 0);
            int max = last;
            for (int i = 0; i < arr.length(); i++) {
                final JSONObject cmd = arr.getJSONObject(i);
                int id = cmd.optInt("id", 0);
                if (id > last) {
                    max = Math.max(max, id);
                    long ts = cmd.optLong("ts", 0);
                    long now = System.currentTimeMillis() / 1000L;
                    String ty = cmd.optString("type");
                    long win = ("message".equals(ty) || "remind".equals(ty)) ? 86400L : 600L;
                    if (ts > 0 && now - ts <= win) {
                        main.post(new Runnable() { @Override public void run() { execute(PollService.this, cmd); } });
                    } else if (last > 0 && ts > 0 && now - ts < 3600L && !"ping".equals(ty) && !"config".equals(ty) && !"stop".equals(ty)) {
                        main.post(new Runnable() { @Override public void run() { cmdStatus(PollService.this, "وصل أمر بعد ما خلصت صلاحيته (خارج الصلاحية) فتجاهلته"); } });
                    }
                }
            }
            if (max > last) p.edit().putInt("last_id", max).apply();
            p.edit().putLong("last_ok", System.currentTimeMillis()).apply();
            if (Memory.syncEnabled(this) && System.currentTimeMillis() - Store.sp(this).getLong("mem_try", 0) > 600000L) {
                Store.sp(this).edit().putLong("mem_try", System.currentTimeMillis()).apply();
                Memory.fetch(this);
            }
        } catch (Exception e) {
            getSharedPreferences("relay", MODE_PRIVATE).edit().putString("last_error", String.valueOf(e)).apply();
        } finally {
            if (wl.isHeld()) wl.release();
        }
    }

    /** Why the last command did not (fully) run. "" = ran fine. "partial_*" = ran, but a part was skipped. Read right after execute() on the same thread. */
    static volatile String why = "";

    static void execute(final Context ctx, JSONObject cmd) {
        final String type = cmd.optString("type");
        why = "";
        final SharedPreferences p = ctx.getSharedPreferences("relay", MODE_PRIVATE);
        p.edit().putString("last_cmd", type).putLong("last_cmd_ts", System.currentTimeMillis()).apply();
        if ("alarm".equals(type)) {
            Store.log(ctx, type, "");
            if (muted(ctx)) { why = "muted_dnd"; notifyMsg(ctx, 12, "منبه مكتوم", "وضع عدم الإزعاج شغال", true); return; }
            executeAlarm(ctx, "إنستينكت يدور على جوالك");
        } else if ("say".equals(type)) {
            String t = cmd.optString("text", "");
            if (t.length() > 500) t = t.substring(0, 500);
            Store.log(ctx, type, t);
            boolean urg = cmd.optBoolean("urgent");
            if (muted(ctx)) { why = "muted_dnd"; notifyMsg(ctx, 12, "رسالة صوتية مكتومة", t); return; }
            if (!urg && focusActive(ctx)) { why = "focus_mode"; notifyMsg(ctx, 12, "رسالة صوتية (وضع التركيز)", t); return; }
            executeSay(ctx, t);
        } else if ("stop".equals(type)) {
            Store.log(ctx, type, "");
            stopAll();
        } else if ("ping".equals(type)) {
            Store.log(ctx, type, "");
            notifyMsg(ctx, 2, "Instinct Relay", "Ping وصل", true);
        } else if ("message".equals(type)) {
            String t = cmd.optString("text", "");
            if (t.length() > 1000) t = t.substring(0, 1000);
            if (t.length() == 0) { why = "empty_text"; return; }
            Store.chat(ctx, true, t);
            Store.log(ctx, type, t);
            boolean urg = cmd.optBoolean("urgent");
            noAutoSpeak = cmd.optBoolean("speak");
            try { notifyMsg(ctx, 13, "إنستينكت", t, urg); } finally { noAutoSpeak = false; }
            if (cmd.optBoolean("speak")) {
                if (muted(ctx)) { why = "partial_speak_skipped_dnd"; speechStatus(ctx, "ما نطق: وضع عدم الإزعاج"); }
                else if (!urg && focusActive(ctx)) { why = "partial_speak_skipped_focus"; speechStatus(ctx, "ما نطق: وضع التركيز"); }
                else executeSay(ctx, t);
            } else speechStatus(ctx, "وصلت رسالة بدون أمر نطق");
        } else if ("audio".equals(type)) {
            String t = cmd.optString("text", "");
            if (t.length() > 1000) t = t.substring(0, 1000);
            Store.chat(ctx, true, t.length() > 0 ? t : "(مقطع صوتي)");
            Store.log(ctx, type, t);
            boolean urg = cmd.optBoolean("urgent");
            noAutoSpeak = true;
            try { notifyMsg(ctx, 13, "إنستينكت", t.length() > 0 ? t : "مقطع صوتي", urg); } finally { noAutoSpeak = false; }
            if (muted(ctx)) { why = "partial_speak_skipped_dnd"; speechStatus(ctx, "ما نطق: وضع عدم الإزعاج"); }
            else if (!urg && focusActive(ctx)) { why = "partial_speak_skipped_focus"; speechStatus(ctx, "ما نطق: وضع التركيز"); }
            else playAudio(ctx, cmd);
        } else if ("set_alarm".equals(type)) {
            setPhoneAlarm(ctx, cmd.optString("time", ""), cmd.optString("label", ""));
        } else if ("call".equals(type)) {
            if (Build.VERSION.SDK_INT >= 23 && ctx.checkSelfPermission("android.permission.CALL_PHONE") != android.content.pm.PackageManager.PERMISSION_GRANTED) why = "partial_call_needs_tap";
            if (cmd.optString("name", "").length() > 0) callByName(ctx, cmd.optString("name", ""));
            else placeCall(ctx, cmd.optString("number", ""), cmd.optString("label", ""));
        } else if ("send_contacts".equals(type)) {
            sendContacts(ctx);
        } else if ("config".equals(type)) {
            Uplink.saveConfig(ctx, cmd.optString("form_url"), cmd.optString("entry"));
            Store.log(ctx, type, "chat channel configured");
        } else if ("remind".equals(type)) {
            String t = cmd.optString("text", "");
            if (t.length() > 300) t = t.substring(0, 300);
            long due = cmd.optLong("due", 0);
            if (t.length() == 0 || due <= 0) { why = "invalid_reminder"; return; }
            String mode = cmd.optString("mode", "notify");
            if (!"alarm".equals(mode) && !"say".equals(mode)) mode = "notify";
            try {
                JSONObject r = new JSONObject();
                r.put("id", cmd.optInt("id")); r.put("text", t); r.put("due", due); r.put("mode", mode); r.put("done", false);
                Store.add(ctx, "rem", r, 50);
                Store.log(ctx, type, t);
            } catch (Exception ignored) {}
        } else if (!"rekey".equals(type) && !"get_settings".equals(type)) {
            why = "unsupported_type";
        }
    }

    static volatile boolean alarmActive = false;
    static String alarmReason = "منبه من إنستينكت";
    private static Context alarmCtx;
    /** The alarm stream volume before an alarm raised it. Persisted so a killed process can still put it back. */
    static void saveAlarmVol(Context ctx, AudioManager am) {
        SharedPreferences s = settings(ctx);
        if (s.getInt("alarm_vol_saved", -1) >= 0) return; // already saved by an alarm still ringing
        s.edit().putInt("alarm_vol_saved", am.getStreamVolume(AudioManager.STREAM_ALARM)).apply();
    }
    static void restoreAlarmVol(Context ctx) {
        try {
            SharedPreferences s = settings(ctx);
            int v = s.getInt("alarm_vol_saved", -1);
            if (v < 0) return;
            AudioManager am = (AudioManager) ctx.getSystemService(AUDIO_SERVICE);
            am.setStreamVolume(AudioManager.STREAM_ALARM, v, 0);
            s.edit().remove("alarm_vol_saved").apply();
        } catch (Throwable ignored) {}
    }

    static void executeAlarm(Context ctx) { executeAlarm(ctx, "منبه من إنستينكت"); }

    // full-screen alarm page over the lock screen (needs the full-screen intent permission on Android 14+)
    static void showAlarmScreen(Context ctx) {
        alarmCtx = ctx.getApplicationContext();
        Intent ai = new Intent(ctx, AlarmActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        try {
            NotificationManager nm = (NotificationManager) ctx.getSystemService(NOTIFICATION_SERVICE);
            if (Build.VERSION.SDK_INT >= 26) {
                NotificationChannel c = new NotificationChannel("alarm", "Alarm screen", NotificationManager.IMPORTANCE_HIGH);
                c.setSound(null, null);
                c.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC); // must be readable on the lock screen
                nm.createNotificationChannel(c);
            }
            PendingIntent pi = PendingIntent.getActivity(ctx, 99, ai, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, "alarm") : new Notification.Builder(ctx);
            b.setContentTitle(alarmReason).setContentText("اضغط لفتح شاشة الإيقاف").setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F)
             .setCategory(Notification.CATEGORY_ALARM).setOngoing(true).setContentIntent(pi).setFullScreenIntent(pi, true)
             .setVisibility(Notification.VISIBILITY_PUBLIC);
            nm.notify(99, b.build());
        } catch (Exception ignored) {}
        try { ctx.startActivity(ai); } catch (Exception ignored) {}
    }

    static void executeAlarm(Context ctx, String reason) {
        stopAll();
        alarmActive = true;
        alarmReason = reason;
        SharedPreferences s = settings(ctx);
        long durMs = s.getLong("alarm_ms", 60000L);
        int vol = s.getInt("alarm_vol", 0);
        try {
            AudioManager am = (AudioManager) ctx.getSystemService(AUDIO_SERVICE);
            int max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM);
            int level = vol == 1 ? (int) (max * 0.6) : vol == 2 ? (int) (max * 0.3) : max;
            saveAlarmVol(ctx, am);
            am.setStreamVolume(AudioManager.STREAM_ALARM, level, 0);
            Uri uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM);
            if (uri == null) uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE);
            ringtone = RingtoneManager.getRingtone(ctx, uri);
            ringtone.setAudioAttributes(new AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build());
            if (Build.VERSION.SDK_INT >= 28) ringtone.setLooping(true);
            ringtone.play();
        } catch (Exception ignored) {}
        try {
            vibrator = (Vibrator) ctx.getSystemService(VIBRATOR_SERVICE);
            if (Build.VERSION.SDK_INT >= 26) {
                vibrator.vibrate(VibrationEffect.createWaveform(new long[]{0, 600, 400, 600, 400, 600, 400, 600}, 0));
            } else {
                vibrator.vibrate(new long[]{0, 600, 400, 600, 400, 600, 400, 600}, 0);
            }
        } catch (Exception ignored) {}
        new Handler(Looper.getMainLooper()).postDelayed(new Runnable() { @Override public void run() { stopAll(); } }, durMs);
        showAlarmScreen(ctx);
    }

    private static boolean ttsReady = false, ttsIniting = false;
    private static final java.util.ArrayList<String> ttsQueue = new java.util.ArrayList<String>();

    private static final String[] FAIL_WORDS = {"فشل", "تعذر", "ما في", "ما لقيت", "غير ", "تجاهلت", "منع", "قصير", "ما نطق", "تحذير", "خارج الصلاحية"};

    // plain-Arabic notification whenever a command fails or is ignored (statuses carry no names or numbers)
    static void failNote(Context ctx, String st) {
        boolean fail = false;
        for (String w : FAIL_WORDS) if (st.contains(w)) { fail = true; break; }
        if (!fail) return;
        try {
            NotificationManager nm = (NotificationManager) ctx.getSystemService(NOTIFICATION_SERVICE);
            if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(new NotificationChannel("fail", "Command problems", NotificationManager.IMPORTANCE_HIGH));
            PendingIntent pi = PendingIntent.getActivity(ctx, 98, new Intent(ctx, MainActivity.class), PendingIntent.FLAG_IMMUTABLE);
            Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, "fail") : new Notification.Builder(ctx);
            b.setContentTitle("أمر ما تنفّذ").setContentText(st).setStyle(new Notification.BigTextStyle().bigText(st))
             .setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F).setContentIntent(pi).setAutoCancel(true);
            nm.notify(98, b.build());
        } catch (Exception ignored) {}
    }

    static void speechStatus(Context ctx, String st) {
        failNote(ctx.getApplicationContext(), st);
        try {
            java.text.SimpleDateFormat f = new java.text.SimpleDateFormat("HH:mm:ss", java.util.Locale.US);
            ctx.getApplicationContext().getSharedPreferences("settings", MODE_PRIVATE).edit()
                .putString("speech_status", f.format(new java.util.Date()) + "  " + st).apply();
        } catch (Exception ignored) {}
    }

    // Every spoken output tries the Orus voice first (when a Gemini key is set in the Phoenix page); the system voice is the last resort.
    static void executeSay(final Context ctx0, final String text) {
        if (text == null || text.length() == 0) return;
        if (OfflineAi.useOffline(ctx0)) { // offline mode: only the downloaded on-device voice, never Orus cloud or the system TTS
            if (OfflineVoice.ready(ctx0)) OfflineVoice.speak(ctx0, text.length() > 1500 ? text.substring(0, 1500) : text, new Runnable() { @Override public void run() {} }, new Runnable() { @Override public void run() {} });
            else cmdStatus(ctx0, "نطق: الوضع أوفلاين وما في صوت منزّل (ما استخدمت صوت النظام)");
            return;
        }
        if (Orus.enabled(ctx0) || OfflineVoice.ready(ctx0)) {
            Speech.say(ctx0, text.length() > 1500 ? text.substring(0, 1500) : text, null, new Runnable() { @Override public void run() { executeSaySystem(ctx0, text); } });
            return;
        }
        executeSaySystem(ctx0, text);
    }

    static void executeSaySystem(final Context ctx0, final String text) {
        if (text == null || text.length() == 0) return;
        final Context ctx = ctx0.getApplicationContext();
        synchronized (ttsQueue) {
            if (tts != null && ttsReady) { speak(ctx, text); return; }
            ttsQueue.add(text);
            if (ttsIniting) return;
            ttsIniting = true;
        }
        speechStatus(ctx, "بدء محرك الصوت");
        try {
            String eng = settings(ctx).getString("tts_engine", "");
            TextToSpeech.OnInitListener initL = new TextToSpeech.OnInitListener() {
                @Override public void onInit(int status) {
                    java.util.ArrayList<String> pending;
                    synchronized (ttsQueue) {
                        ttsIniting = false;
                        pending = new java.util.ArrayList<String>(ttsQueue);
                        ttsQueue.clear();
                        ttsReady = status == TextToSpeech.SUCCESS;
                    }
                    if (!ttsReady) {
                        speechStatus(ctx, "فشل: محرك الصوت ما اشتغل (كود " + status + "). تأكد من وجود Google Text-to-speech");
                        try { if (tts != null) tts.shutdown(); } catch (Exception ignored) {}
                        tts = null;
                        return;
                    }
                    try {
                        tts.setOnUtteranceProgressListener(new android.speech.tts.UtteranceProgressListener() {
                            @Override public void onStart(String id) { speechStatus(ctx, "يتكلم الآن"); }
                            @Override public void onDone(String id) { speechStatus(ctx, "تم الكلام بنجاح"); }
                            @Override public void onError(String id) { speechStatus(ctx, "فشل أثناء الكلام"); }
                            @Override public void onError(String id, int code) { speechStatus(ctx, "فشل أثناء الكلام (كود " + code + ")"); }
                        });
                    } catch (Exception ignored) {}
                    for (String t : pending) speak(ctx, t);
                }
            };
            tts = eng.length() > 0 ? new TextToSpeech(ctx, initL, eng) : new TextToSpeech(ctx, initL);
        } catch (Exception e) {
            synchronized (ttsQueue) { ttsIniting = false; ttsQueue.clear(); }
            tts = null;
            speechStatus(ctx, "فشل: " + e);
        }
    }

    private static void speak(Context ctx, String text) {
        try {
            SharedPreferences s = settings(ctx);
            String lang = s.getString("tts_lang", "ar");
            float rate = s.getFloat("tts_rate", 0.95f);
            int res = tts.setLanguage(new Locale(lang));
            String note = "";
            if (res == TextToSpeech.LANG_MISSING_DATA || res == TextToSpeech.LANG_NOT_SUPPORTED) {
                note = " (ما في صوت " + ("ar".equals(lang) ? "عربي" : "إنجليزي") + "، استخدمت الصوت الافتراضي)";
                tts.setLanguage(Locale.getDefault());
            }
            tts.setSpeechRate(rate);
            tts.setPitch(s.getFloat("tts_pitch", 1.0f));
            String vn = s.getString("tts_voice", "");
            if (vn.length() > 0) {
                try {
                    for (android.speech.tts.Voice v : tts.getVoices()) {
                        if (vn.equals(v.getName())) { tts.setVoice(v); note = ""; break; }
                    }
                } catch (Exception ignored) {}
            }
            try {
                tts.setAudioAttributes(new AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build());
            } catch (Exception ignored) {}
            AudioManager am = (AudioManager) ctx.getSystemService(AUDIO_SERVICE);
            int vol = am.getStreamVolume(AudioManager.STREAM_MUSIC);
            Bundle params = new Bundle();
            params.putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_MUSIC);
            params.putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, 1.0f);
            int r = tts.speak(text, TextToSpeech.QUEUE_FLUSH, params, "cmd" + System.currentTimeMillis());
            speechStatus(ctx, (r == TextToSpeech.SUCCESS ? "أُرسل للنطق" : "فشل: رفض المحرك النص") + note
                + (vol == 0 ? " | تحذير: صوت الوسائط صفر" : ""));
        } catch (Exception e) {
            speechStatus(ctx, "فشل: " + e);
        }
    }

    static void cmdStatus(Context ctx, String st) {
        failNote(ctx.getApplicationContext(), st);
        try {
            java.text.SimpleDateFormat f = new java.text.SimpleDateFormat("HH:mm:ss", java.util.Locale.US);
            ctx.getApplicationContext().getSharedPreferences("settings", MODE_PRIVATE).edit()
                .putString("cmd_status", f.format(new java.util.Date()) + "  " + st).apply();
        } catch (Exception ignored) {}
    }

    // Tap-to-act notification used when Android blocks starting the screen from the background
    private static void actionNote(Context ctx, String title, String text, Intent action) {
        try {
            NotificationManager nm = (NotificationManager) ctx.getSystemService(NOTIFICATION_SERVICE);
            if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(new NotificationChannel("msg", "Instinct Messages", NotificationManager.IMPORTANCE_HIGH));
            action.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            PendingIntent pi = PendingIntent.getActivity(ctx, (int) (System.currentTimeMillis() % 100000), action, PendingIntent.FLAG_IMMUTABLE);
            Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, "msg") : new Notification.Builder(ctx);
            b.setContentTitle(title).setContentText(text).setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F).setContentIntent(pi).setAutoCancel(true);
            nm.notify((int) (System.currentTimeMillis() % 100000) + 10, b.build());
        } catch (Exception ignored) {}
    }

    // relay command "set_alarm": {"type":"set_alarm","time":"HH:MM","label":"..."}
    static void setPhoneAlarm(Context ctx, String time, String label) {
        java.util.regex.Matcher m = java.util.regex.Pattern.compile("^\\s*(\\d{1,2}):(\\d{2})\\s*$").matcher(time);
        if (!m.matches()) { cmdStatus(ctx, "منبه: وقت غير صالح"); return; }
        int h = Integer.parseInt(m.group(1)), mi = Integer.parseInt(m.group(2));
        if (h > 23 || mi > 59) { cmdStatus(ctx, "منبه: وقت غير صالح"); return; }
        if (label.length() > 60) label = label.substring(0, 60);
        Store.log(ctx, "set_alarm", time + " " + label);
        String hhmm = String.format(Locale.US, "%02d:%02d", h, mi);
        Intent i = new Intent(android.provider.AlarmClock.ACTION_SET_ALARM)
            .putExtra(android.provider.AlarmClock.EXTRA_HOUR, h)
            .putExtra(android.provider.AlarmClock.EXTRA_MINUTES, mi)
            .putExtra(android.provider.AlarmClock.EXTRA_MESSAGE, label)
            .putExtra(android.provider.AlarmClock.EXTRA_SKIP_UI, true)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try {
            ctx.startActivity(i);
            cmdStatus(ctx, "طلب ضبط منبه " + hhmm + " أُرسل لتطبيق الساعة (تأكد من ظهوره في الساعة)");
        } catch (Exception e) {
            cmdStatus(ctx, "تعذر ضبط المنبه مباشرة، أرسلت إشعار للضغط");
            Intent ui = new Intent(android.provider.AlarmClock.ACTION_SET_ALARM)
                .putExtra(android.provider.AlarmClock.EXTRA_HOUR, h)
                .putExtra(android.provider.AlarmClock.EXTRA_MINUTES, mi)
                .putExtra(android.provider.AlarmClock.EXTRA_MESSAGE, label);
            actionNote(ctx, "اضغط لضبط المنبه " + hhmm, label, ui);
        }
    }

    // Arabic-tolerant normalisation for local name matching
    static String normAr(String x) {
        if (x == null) return "";
        StringBuilder b = new StringBuilder();
        for (char c : x.toLowerCase(Locale.ROOT).toCharArray()) {
            if (c >= 0x064B && c <= 0x065F || c == 0x0640 || c == 0x0670) continue; // harakat, tatweel
            if (c == 'أ' || c == 'إ' || c == 'آ' || c == 'ٱ') c = 'ا';
            else if (c == 'ى') c = 'ي';
            else if (c == 'ة') c = 'ه';
            else if (c == 'ؤ') c = 'و';
            else if (c == 'ئ') c = 'ي';
            b.append(Character.isLetterOrDigit(c) ? c : ' ');
        }
        return b.toString().trim().replaceAll("\\s+", " ");
    }

    // Phonetic skeleton for matching Arabic and Latin spellings of the same name ("ابو العز" ~ "abo elezz" ~ "Abu Alez").
    // Letters only; vowels and ain dropped; look-alike consonants merged; doubles collapsed. Runs only on the phone.
    static String skel(String w) {
        String x = normAr(w).replace("sh", "s").replace("kh", "k").replace("th", "t").replace("gh", "g").replace("dh", "d").replace("ph", "f").replace("ch", "k");
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < x.length(); i++) {
            char c = x.charAt(i);
            String m;
            switch (c) {
                case 'ب': case 'p': m = "b"; break;
                case 'ت': case 'ط': case 'ث': m = "t"; break;
                case 'ج': case 'j': m = "j"; break;
                case 'ح': case 'ه': case 'h': m = "h"; break;
                case 'خ': case 'ك': case 'ق': case 'c': case 'q': m = "k"; break;
                case 'د': case 'ذ': case 'ض': m = "d"; break;
                case 'ر': m = "r"; break;
                case 'ز': case 'ظ': case 'ص': case 'س': case 'x': m = c == 'ز' || c == 'ظ' ? "z" : "s"; break;
                case 'غ': m = "g"; break;
                case 'ف': case 'v': m = "f"; break;
                case 'ل': m = "l"; break;
                case 'م': m = "m"; break;
                case 'ن': m = "n"; break;
                default:
                    if (c >= 'a' && c <= 'z' && "aeiouyw".indexOf(c) < 0) m = String.valueOf(c);
                    else if (Character.isDigit(c)) m = String.valueOf(c);
                    else m = "";
            }
            if (m.length() > 0 && (b.length() == 0 || b.charAt(b.length() - 1) != m.charAt(0))) b.append(m);
        }
        return b.toString();
    }

    private static String noArticle(String t) { return t.length() > 1 && t.charAt(0) == 'l' ? t.substring(1) : t; }

    private static boolean hasArticle(String raw) { String t = normAr(raw); return t.length() > 3 && (t.startsWith("ال") || t.startsWith("al") || t.startsWith("el") || t.startsWith("ul")); }

    private static boolean isGeneric(String t) {
        String k = skel(t);
        return k.length() > 0 && (k.equals(skel("ابو")) || k.equals(skel("abo")) || k.equals(skel("abu")) || k.equals(skel("ابا")) || k.equals(skel("ابي"))
            || k.equals(skel("ام")) || k.equals(skel("um")) || k.equals(skel("umm")) || k.equals(skel("om")) || k.equals(skel("ابن")) || k.equals(skel("bin")) || k.equals(skel("ibn"))
            || k.equals(skel("عبد")) || k.equals(skel("abd")) || k.equals(skel("abed")) || k.equals(skel("abdel")) || k.equals(skel("abdul")) || k.equals(skel("abdal"))
            || k.equals(skel("ست")) || k.equals(skel("sitt")) || k.equals(skel("الحاج")) || k.equals(skel("hajj")) || k.equals(skel("haj")) || k.equals(skel("dr")) || k.equals(skel("د")));
    }

    /** 0 = no match, 30 = sound-alike with the same article pattern (ال / al / el), 20 = sound-alike but article differs. */
    static int skelTier(String[] qt, String contactName) {
        String[] raw = normAr(contactName).replaceAll("(^| )(al|el|ul|ال) ", "$1$2").split(" "); // "El Ezz" -> "Elezz"
        java.util.ArrayList<String> cs = new java.util.ArrayList<String>();
        java.util.ArrayList<Boolean> ca = new java.util.ArrayList<Boolean>();
        java.util.ArrayList<Boolean> cg = new java.util.ArrayList<Boolean>();
        for (String t : raw) { String k = skel(t); if (k.length() > 0) { cs.add(k); ca.add(hasArticle(t)); cg.add(isGeneric(t)); } }
        boolean anyQ = false;
        int qlen = 0;
        for (String q : qt) { qlen += skel(q).length(); if (skel(q).length() >= 1) anyQ = true; }
        if (!anyQ) return 0; // empty or one-letter skeleton must never match everything
        boolean[] used = new boolean[cs.size()];
        boolean mismatch = false;
        boolean anyDistinct = false;
        for (String q : qt) if (skel(q).length() > 0 && !isGeneric(q)) anyDistinct = true;
        for (String q : qt) {
            String qs = skel(q);
            if (qs.length() == 0) continue;
            boolean generic = anyDistinct && isGeneric(q); // "ابو/abo/abu" alone never makes a match; the distinctive word must
            boolean hit = false;
            for (int i = 0; i < cs.size() && !hit; i++) {
                if (used[i]) continue;
                if (anyDistinct && cg.get(i) != generic) continue; // generic words (ابو، ام، عبد...) only pair with generic words
                String c = cs.get(i), qn = noArticle(qs), cn = noArticle(c);
                boolean ok = c.equals(qs) || cn.equals(qn) || (qn.length() >= 3 && cn.length() >= 3 && Math.abs(cn.length() - qn.length()) <= 1 && (cn.startsWith(qn) || qn.startsWith(cn))); // all consonants must match, no loose subset
                if (ok) { used[i] = true; hit = true; if (hasArticle(q) != ca.get(i)) mismatch = true; }
            }
            if (!hit) { if (generic) { mismatch = true; continue; } return 0; }
        }
        boolean full = true;
        for (boolean u : used) if (!u) full = false;     // every word of the contact name matched: full-skeleton equality
        if (qlen < 2 && !full) return 0; // a one-letter skeleton only matches a name whose whole skeleton is the same
        return full ? (mismatch ? 25 : 40) : (mismatch ? 20 : 30);
    }

    static int lev(String a, String b) {
        int[] prev = new int[b.length() + 1], cur = new int[b.length() + 1];
        for (int j = 0; j <= b.length(); j++) prev[j] = j;
        for (int i = 1; i <= a.length(); i++) {
            cur[0] = i;
            for (int j = 1; j <= b.length(); j++)
                cur[j] = Math.min(Math.min(cur[j - 1], prev[j]) + 1, prev[j - 1] + (a.charAt(i - 1) == b.charAt(j - 1) ? 0 : 1));
            int[] t = prev; prev = cur; cur = t;
        }
        return prev[b.length()];
    }

    /** Local contact lookup with the same ranking as call-by-name. Returns {displayName, number} of the best match, or null. Nothing leaves the phone. */
    static String[] bestContact(Context ctx, String name) {
        if (Build.VERSION.SDK_INT >= 23 && ctx.checkSelfPermission("android.permission.READ_CONTACTS") != android.content.pm.PackageManager.PERMISSION_GRANTED) return null;
        String q = normAr(name);
        if (q.length() < 2) { cmdStatus(ctx, "اتصال بالاسم: الاسم قصير"); return null; }
        String[] toks = q.split(" ");
        final java.util.ArrayList<Object[]> cands = new java.util.ArrayList<Object[]>(); // {name, number, score, lev}
        java.util.HashSet<String> seen = new java.util.HashSet<String>();
        android.database.Cursor cur = null;
        try {
            cur = ctx.getContentResolver().query(android.provider.ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                new String[]{android.provider.ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME, android.provider.ContactsContract.CommonDataKinds.Phone.NUMBER},
                null, null, null);
            while (cur != null && cur.moveToNext()) {
                String dn = cur.getString(0), num = cur.getString(1);
                if (dn == null || num == null) continue;
                String key = num.replaceAll("[^0-9+]", "");
                if (key.length() < 3) continue;
                String digits = key.replaceAll("[^0-9]", "");
                String nkey = digits.length() > 9 ? digits.substring(digits.length() - 9) : digits; // same number written +972/00972/05..
                String nn = normAr(dn);
                String nd = " " + nn + " ";
                int score = 0;
                if (nn.equals(q)) score = 100;                       // same spelling
                else {
                    boolean starts = true;
                    for (String t : toks) if (!nd.contains(" " + t)) { starts = false; break; }
                    if (starts) score = 60;                           // every word starts a word of the name
                    else score = skelTier(toks, dn);                  // 30 sound-alike, 20 sound-alike with different article
                }
                if (score == 0) continue;
                if (!seen.add(nn + "|" + nkey)) continue;
                cands.add(new Object[]{dn, key, Integer.valueOf(score), Integer.valueOf(lev(nn, q))});
            }
        } catch (Exception e) {
            cmdStatus(ctx, "اتصال بالاسم: تعذرت قراءة جهات الاتصال");
            return null;
        } finally { try { if (cur != null) cur.close(); } catch (Exception ignored) {} }
        if (cands.isEmpty()) { cmdStatus(ctx, "اتصال بالاسم: ما لقيت جهة اتصال بهالاسم"); return null; }
        java.util.Collections.sort(cands, new java.util.Comparator<Object[]>() {
            @Override public int compare(Object[] x, Object[] y) {
                int sx = (Integer) x[2], sy = (Integer) y[2];
                if (sx != sy) return sy - sx;
                return (Integer) x[3] - (Integer) y[3];
            }
        });
        Object[] top = cands.get(0);
        return new String[]{(String) top[0], (String) top[1]};
    }

    // relay command "call" with "name": looked up on the phone only (contacts never leave the device, nothing is logged).
    // Only an EXACT (same-spelling) single match dials directly. Every looser match needs a tap on a notification showing the name.
    static void callByName(Context ctx, String name) {
        if (Build.VERSION.SDK_INT >= 23 && ctx.checkSelfPermission("android.permission.READ_CONTACTS") != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            cmdStatus(ctx, "اتصال بالاسم: ما في إذن جهات الاتصال (افتح التطبيق واضغط السماح)");
            return;
        }
        String q = normAr(name);
        if (q.length() < 2) { cmdStatus(ctx, "اتصال بالاسم: الاسم قصير"); return; }
        String[] toks = q.split(" ");
        final java.util.ArrayList<Object[]> cands = new java.util.ArrayList<Object[]>(); // {name, number, score, lev}
        java.util.HashSet<String> seen = new java.util.HashSet<String>();
        android.database.Cursor cur = null;
        try {
            cur = ctx.getContentResolver().query(android.provider.ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                new String[]{android.provider.ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME, android.provider.ContactsContract.CommonDataKinds.Phone.NUMBER},
                null, null, null);
            while (cur != null && cur.moveToNext()) {
                String dn = cur.getString(0), num = cur.getString(1);
                if (dn == null || num == null) continue;
                String key = num.replaceAll("[^0-9+]", "");
                if (key.length() < 3) continue;
                String digits = key.replaceAll("[^0-9]", "");
                String nkey = digits.length() > 9 ? digits.substring(digits.length() - 9) : digits; // same number written +972/00972/05..
                String nn = normAr(dn);
                String nd = " " + nn + " ";
                int score = 0;
                if (nn.equals(q)) score = 100;                       // same spelling
                else {
                    boolean starts = true;
                    for (String t : toks) if (!nd.contains(" " + t)) { starts = false; break; }
                    if (starts) score = 60;                           // every word starts a word of the name
                    else score = skelTier(toks, dn);                  // 30 sound-alike, 20 sound-alike with different article
                }
                if (score == 0) continue;
                if (!seen.add(nn + "|" + nkey)) continue;
                cands.add(new Object[]{dn, key, Integer.valueOf(score), Integer.valueOf(lev(nn, q))});
            }
        } catch (Exception e) {
            cmdStatus(ctx, "اتصال بالاسم: تعذرت قراءة جهات الاتصال");
            return;
        } finally { try { if (cur != null) cur.close(); } catch (Exception ignored) {} }
        if (cands.isEmpty()) { cmdStatus(ctx, "اتصال بالاسم: ما لقيت جهة اتصال بهالاسم"); return; }
        java.util.Collections.sort(cands, new java.util.Comparator<Object[]>() {
            @Override public int compare(Object[] x, Object[] y) {
                int sx = (Integer) x[2], sy = (Integer) y[2];
                if (sx != sy) return sy - sx;
                return (Integer) x[3] - (Integer) y[3];
            }
        });
        Store.log(ctx, "call", "name lookup");
        boolean granted = Build.VERSION.SDK_INT < 23 || ctx.checkSelfPermission("android.permission.CALL_PHONE") == android.content.pm.PackageManager.PERMISSION_GRANTED;
        Object[] top = cands.get(0);
        int topTier = (Integer) top[2];
        String topName = normAr((String) top[0]);
        boolean ambiguous = false; // another contact, or another number of the same contact, is as good
        int secondTier = 0, secondLev = 0;
        for (int i = 1; i < cands.size(); i++) {
            Object[] c = cands.get(i);
            if (normAr((String) c[0]).equals(topName) && (Integer) c[2] == topTier) { ambiguous = true; break; } // same name, other number
            if ((Integer) c[2] == topTier) { ambiguous = true; break; } // any other contact in the same tier: ask, never guess
            if (secondTier == 0) { secondTier = (Integer) c[2]; secondLev = (Integer) c[3]; }
        }
        boolean weakDirect = settings(ctx).getBoolean("call_weak_direct", false); // default: only an exact name dials without a tap
        boolean clear = !ambiguous && (topTier == 100 || (weakDirect && topTier >= 30)); // ties and same-name contacts always ask // direct dial only when confident; weaker matches ask via a tap-to-confirm notification
        if (clear) {
            SharedPreferences p = settings(ctx);
            long now = System.currentTimeMillis();
            if (now - p.getLong("last_call_ts", 0) < 60000L) { cmdStatus(ctx, "اتصال: تجاهلت أمر ثاني خلال دقيقة"); return; }
            cmdStatus(ctx, "عم أتصل بـ " + top[0]);
            launchCall(ctx, (String) top[1], (String) top[0]);
            p.edit().putLong("last_call_ts", now).apply();
            return;
        }
        cmdStatus(ctx, cands.size() == 1 ? "اتصال بالاسم: لقيت تطابق ضعيف واحد، أكّد من الإشعار قبل الاتصال" : "اتصال بالاسم: النتائج متقاربة، اختر من الإشعارات (الأقرب أولاً)");
        java.util.ArrayList<Object[]> shown = new java.util.ArrayList<Object[]>();
        for (Object[] c : cands) if ((Integer) c[2] == topTier) shown.add(c); // only the tied top-tier candidates, never weaker ones
        java.util.HashSet<String> seenNum = new java.util.HashSet<String>();
        java.util.ArrayList<Object[]> uniq = new java.util.ArrayList<Object[]>();
        for (Object[] c : shown) { String d = ((String) c[1]).replaceAll("[^0-9]", ""); if (seenNum.add(d.length() > 9 ? d.substring(d.length() - 9) : d)) uniq.add(c); }
        cands.clear(); cands.addAll(uniq);
        int n = Math.min(5, cands.size());
        for (int i = n - 1; i >= 0; i--) { // post the best last so it shows on top
            Object[] c = cands.get(i);
            String why = (Integer) c[2] == 100 ? "تطابق تام" : (Integer) c[2] == 60 ? "تطابق قريب" : (Integer) c[2] >= 30 ? "تشابه بالنطق" : "تشابه ضعيف";
            actionNote(ctx, (cands.size() == 1 ? "هل تقصد " : "اتصل بـ ") + c[0] + (cands.size() == 1 ? "؟" : ""), why + ". اضغط للاتصال (ما رح أتصل قبل ما تأكد)", new Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + Uri.encode((String) c[1]))));
        }
    }

    // relay command "call": {"type":"call","number":"+9705...","label":"..."}
    // True when the number belongs to a saved contact (looked up on the phone only). Without the contacts permission nothing is known.
    static boolean isKnownNumber(Context ctx, String num) {
        if (Build.VERSION.SDK_INT >= 23 && ctx.checkSelfPermission("android.permission.READ_CONTACTS") != android.content.pm.PackageManager.PERMISSION_GRANTED) return false;
        android.database.Cursor cur = null;
        try {
            cur = ctx.getContentResolver().query(Uri.withAppendedPath(android.provider.ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(num)), new String[]{"_id"}, null, null, null);
            return cur != null && cur.moveToFirst();
        } catch (Throwable t) { return false; } finally { try { if (cur != null) cur.close(); } catch (Throwable ignored) {} }
    }

    static void placeCall(Context ctx, String number, String label) {
        String n = number.replaceAll("[\\s\\-()]", "");
        if (!n.matches("^\\+?[0-9]{3,20}$")) { cmdStatus(ctx, "اتصال: رقم غير صالح"); return; }
        SharedPreferences p = settings(ctx);
        long now = System.currentTimeMillis();
        if (now - p.getLong("last_call_ts", 0) < 60000L) { cmdStatus(ctx, "اتصال: تجاهلت أمر ثاني خلال دقيقة"); return; }
        if (!p.getBoolean("call_unknown_direct", false) && !isKnownNumber(ctx, n)) {
            cmdStatus(ctx, "اتصال: رقم مش بجهات الاتصال، أكّد من الإشعار");
            actionNote(ctx, "اتصال برقم جديد؟ " + n, "الرقم مش محفوظ عندك (الاسم المرسل مش موثوق: " + (label.length() > 20 ? label.substring(0, 20) : label) + "). اضغط للاتصال (ما رح أتصل قبل ما تأكد)", new Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + Uri.encode(n))));
            return;
        }
        Store.log(ctx, "call", n + " " + label);
        launchCall(ctx, n, label);
        p.edit().putLong("last_call_ts", now).apply();
    }

    // Starts a call without a tap. Routes (all legitimate): overlay permission (a 1 px window lets the app start screens from
    // the background), a full-screen-intent notification that opens a trampoline activity (works when the screen is off or locked),
    // and the app's foreground service. If Android still blocks it we say so plainly and post a tap-to-call notification.
    static void launchCall(final Context ctx0, final String number, final String label) {
        final Context ctx = ctx0.getApplicationContext();
        final SharedPreferences p = settings(ctx);
        p.edit().putLong("call_try_ts", System.currentTimeMillis()).apply();
        final Intent ci = new Intent(ctx, CallActivity.class).setData(Uri.parse("tel:" + Uri.encode(number)))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_NO_ANIMATION | Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS);
        // route 1: full-screen intent (covers locked or dark screen)
        try {
            NotificationManager nm = (NotificationManager) ctx.getSystemService(NOTIFICATION_SERVICE);
            if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(new NotificationChannel("alarm", "Alarm screen", NotificationManager.IMPORTANCE_HIGH));
            PendingIntent pi = PendingIntent.getActivity(ctx, 97, ci, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, "alarm") : new Notification.Builder(ctx);
            b.setContentTitle("جاري الاتصال").setContentText("إنستينكت بيتصل").setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F)
             .setCategory(Notification.CATEGORY_CALL).setContentIntent(pi).setFullScreenIntent(pi, true).setAutoCancel(true);
            nm.notify(97, b.build());
        } catch (Exception ignored) {}
        // route 2: direct start, with a 1 px overlay window when the overlay permission is granted
        final android.view.WindowManager wm = (android.view.WindowManager) ctx.getSystemService(WINDOW_SERVICE);
        final View[] hold = new View[1];
        try {
            if (ScreenModeService.canOverlay(ctx)) {
                View v = new View(ctx);
                android.view.WindowManager.LayoutParams lp = new android.view.WindowManager.LayoutParams(1, 1,
                    Build.VERSION.SDK_INT >= 26 ? android.view.WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY : android.view.WindowManager.LayoutParams.TYPE_PHONE,
                    android.view.WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | android.view.WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
                    android.graphics.PixelFormat.TRANSLUCENT);
                wm.addView(v, lp);
                hold[0] = v;
            }
        } catch (Exception ignored) {}
        final Handler mh = new Handler(Looper.getMainLooper());
        mh.postDelayed(new Runnable() { @Override public void run() { try { ctx.startActivity(ci); } catch (Exception ignored) {} } }, hold[0] != null ? 200 : 0);
        mh.postDelayed(new Runnable() { @Override public void run() { try { if (hold[0] != null) wm.removeView(hold[0]); } catch (Exception ignored) {} } }, 3000);
        // verify: the trampoline records an acknowledgement when it really opened
        mh.postDelayed(new Runnable() { @Override public void run() {
            if (p.getLong("call_ack_ts", 0) >= p.getLong("call_try_ts", 0)) { cmdStatus(ctx, "اتصال: تم فتح الاتصال"); return; }
            boolean ov = ScreenModeService.canOverlay(ctx);
            cmdStatus(ctx, "اتصال: أندرويد منع بدء الاتصال من الخلفية، اضغط الإشعار" + (ov ? "" : " (فعّل ظهور فوق التطبيقات وشاشة المنبه الكاملة لتفادي هذا)"));
            actionNote(ctx, "اضغط للاتصال" + (label.length() > 0 ? " بـ " + label : ""), "أندرويد منع الاتصال التلقائي", ci);
        } }, 4500);
    }

    // relay command "send_contacts": one-shot, only on an explicit command (valid for 10 minutes). Sends names and numbers
    // to the user's own Google Form. Not logged, never automatic or periodic.
    static void sendContacts(final Context ctx0) {
        final Context ctx = ctx0.getApplicationContext();
        SharedPreferences p = settings(ctx);
        if (Build.VERSION.SDK_INT >= 23 && ctx.checkSelfPermission("android.permission.READ_CONTACTS") != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            cmdStatus(ctx, "إرسال جهات الاتصال: ما في إذن جهات الاتصال"); return;
        }
        if (!Uplink.configured(ctx)) { cmdStatus(ctx, "إرسال جهات الاتصال: قناة الرفع غير مفعّلة"); return; }
        long now = System.currentTimeMillis();
        if (now - p.getLong("last_contacts_ts", 0) < 120000L) { cmdStatus(ctx, "إرسال جهات الاتصال: تجاهلت أمر مكرر"); return; }
        p.edit().putLong("last_contacts_ts", now).apply();
        Store.log(ctx, "send_contacts", "");
        cmdStatus(ctx, "إرسال جهات الاتصال: جاري القراءة والإرسال");
        new Thread(new Runnable() { @Override public void run() {
            try {
                java.util.LinkedHashMap<String, String> m = new java.util.LinkedHashMap<String, String>();
                android.database.Cursor cur = ctx.getContentResolver().query(android.provider.ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                    new String[]{android.provider.ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME, android.provider.ContactsContract.CommonDataKinds.Phone.NUMBER}, null, null, null);
                while (cur != null && cur.moveToNext()) {
                    String dn = cur.getString(0), num = cur.getString(1);
                    if (dn == null || num == null) continue;
                    String key = num.replaceAll("[^0-9+]", "");
                    if (key.length() >= 3 && !m.containsKey(dn + "|" + key)) m.put(dn + "|" + key, dn.replace('\n', ' ').replace('\t', ' ') + "\t" + key);
                }
                if (cur != null) cur.close();
                java.util.ArrayList<String> parts = new java.util.ArrayList<String>();
                StringBuilder sb = new StringBuilder();
                for (String line : m.values()) {
                    if (sb.length() + line.length() > 6000) { parts.add(sb.toString()); sb.setLength(0); }
                    sb.append(line).append('\n');
                }
                if (sb.length() > 0) parts.add(sb.toString());
                if (parts.isEmpty()) { cmdStatus(ctx, "إرسال جهات الاتصال: ما في جهات اتصال"); return; }
                String id = "c" + System.currentTimeMillis();
                for (int i = 0; i < parts.size(); i++) {
                    JSONObject o = new JSONObject();
                    o.put("v", 1); o.put("id", id); o.put("src", "contacts"); o.put("part", i + 1); o.put("of", parts.size()); o.put("text", parts.get(i));
                    boolean ok = false;
                    for (int t = 0; t < 3 && !ok; t++) ok = Uplink.postRaw(ctx, o);
                    if (!ok) { cmdStatus(ctx, "إرسال جهات الاتصال: فشل عند الجزء " + (i + 1) + " من " + parts.size()); return; }
                }
                cmdStatus(ctx, "إرسال جهات الاتصال: تم إرسال " + m.size() + " رقم في " + parts.size() + " جزء");
            } catch (Exception e) { cmdStatus(ctx, "إرسال جهات الاتصال: تعذر"); }
        } }).start();
    }

    static void resetTts() {
        synchronized (ttsQueue) {
            try { if (tts != null) tts.shutdown(); } catch (Exception ignored) {}
            tts = null; ttsReady = false; ttsIniting = false; ttsQueue.clear();
        }
    }

    private static android.media.MediaPlayer player;

    // type "audio": play a ready-made clip (url = https link, or b64 = inline base64), fall back to system speech with "text"
    static void playAudio(final Context ctx0, final JSONObject cmd) {
        final Context ctx = ctx0.getApplicationContext();
        final String text = cmd.optString("text", "");
        final String url = cmd.optString("url", "");
        final String b64 = cmd.optString("b64", "");
        final String ext = cmd.optString("ext", "mp3").replaceAll("[^a-z0-9]", "");
        new Thread(new Runnable() { @Override public void run() {
            try {
                byte[] data;
                if (b64.length() > 0) {
                    if (b64.length() > 400000) throw new Exception("clip too big");
                    data = android.util.Base64.decode(b64, android.util.Base64.DEFAULT);
                } else if (url.startsWith("https://")) {
                    HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
                    c.setInstanceFollowRedirects(true);
                    c.setConnectTimeout(15000); c.setReadTimeout(20000);
                    InputStream in = c.getInputStream();
                    ByteArrayOutputStream bos = new ByteArrayOutputStream();
                    byte[] buf = new byte[8192]; int n;
                    while ((n = in.read(buf)) != -1) {
                        bos.write(buf, 0, n);
                        if (bos.size() > 3 * 1024 * 1024) throw new Exception("clip too big");
                    }
                    in.close(); c.disconnect();
                    data = bos.toByteArray();
                } else throw new Exception("no audio source");
                if (data.length < 200) throw new Exception("empty clip");
                final java.io.File f = new java.io.File(ctx.getCacheDir(), "clip." + (ext.length() > 0 ? ext : "mp3"));
                java.io.FileOutputStream fo = new java.io.FileOutputStream(f);
                fo.write(data); fo.close();
                new Handler(Looper.getMainLooper()).post(new Runnable() { @Override public void run() {
                    try {
                        stopAll();
                        player = new android.media.MediaPlayer();
                        player.setAudioAttributes(new AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build());
                        player.setDataSource(f.getAbsolutePath());
                        player.setOnCompletionListener(new android.media.MediaPlayer.OnCompletionListener() {
                            @Override public void onCompletion(android.media.MediaPlayer mp) { speechStatus(ctx, "تم تشغيل المقطع الصوتي"); try { mp.release(); } catch (Exception ignored) {} }
                        });
                        player.setOnErrorListener(new android.media.MediaPlayer.OnErrorListener() {
                            @Override public boolean onError(android.media.MediaPlayer mp, int w, int e) {
                                speechStatus(ctx, "فشل تشغيل المقطع، استخدمت صوت النظام"); executeSay(ctx, text); return true; }
                        });
                        player.prepare();
                        player.start();
                        speechStatus(ctx, "يشغل مقطع صوتي (" + (data.length / 1024) + " KB)");
                    } catch (Exception e) {
                        speechStatus(ctx, "فشل المقطع (" + e + ")، استخدمت صوت النظام");
                        executeSay(ctx, text);
                    }
                } });
            } catch (Exception e) {
                speechStatus(ctx, "فشل تحميل المقطع (" + e + ")، استخدمت صوت النظام");
                executeSay(ctx, text);
            }
        } }).start();
    }

    static void stopAll() {
        alarmActive = false;
        try { Adhan.stop(alarmCtx); } catch (Throwable ignored) {}
        if (alarmCtx != null) restoreAlarmVol(alarmCtx);
        try { if (alarmCtx != null) ((NotificationManager) alarmCtx.getSystemService(NOTIFICATION_SERVICE)).cancel(99); } catch (Exception ignored) {}
        try { if (ringtone != null && ringtone.isPlaying()) ringtone.stop(); } catch (Exception ignored) {}
        try { if (vibrator != null) vibrator.cancel(); } catch (Exception ignored) {}
        try { if (tts != null) tts.stop(); } catch (Exception ignored) {}
        try { if (player != null) { player.release(); player = null; } } catch (Exception ignored) {}
    }
}
