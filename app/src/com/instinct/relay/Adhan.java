package com.instinct.relay;

import android.app.AlarmManager;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.res.AssetFileDescriptor;
import android.media.AudioAttributes;
import android.media.AudioManager;
import android.media.MediaPlayer;
import android.media.RingtoneManager;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.VibrationEffect;
import android.os.Vibrator;
import java.io.File;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

/**
 * Adhan at prayer times and a real Fajr wake-up alarm.
 * Fajr alarm uses AlarmManager.setAlarmClock (exempt from the exact-alarm permission, shows the alarm icon, survives doze).
 * Adhan alerts use exact alarms when the permission is granted, otherwise an inexact fallback (the app says so).
 * Built-in sound: assets/adhan/beautiful_adhan.ogg, CC0 1.0 (Wikimedia Commons, author Adam-synagda). No other adhan is bundled.
 */
final class Adhan {
    private Adhan() {}
    static final String ACT_FIRE = "com.instinct.relay.ADHAN_FIRE";
    static final String ACT_STOP = "com.instinct.relay.ADHAN_STOP";
    static final int NOTE_ID = 77;
    private static MediaPlayer mp;
    private static Vibrator vib;
    private static final Handler H = new Handler(Looper.getMainLooper());
    private static Runnable autoStop;

    // state read by AlarmActivity / AdhanActivity
    static volatile boolean fajrActive = false;
    static volatile long fajrStartedAt = 0;
    static volatile String challenge = "none", level = "easy";
    static volatile boolean adhanActive = false;
    static volatile String adhanName = "";
    static volatile int adhanIdx = -1;

    static SharedPreferences s(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE); }

    static boolean canExact(Context c) {
        if (Build.VERSION.SDK_INT < 31) return true;
        try { return ((AlarmManager) c.getSystemService(Context.ALARM_SERVICE)).canScheduleExactAlarms(); } catch (Throwable e) { return false; }
    }

    static boolean muslim(Context c) { return "muslim".equals(s(c).getString("religion", "muslim")); }

    private static boolean prayerSelected(Context c, int idx) {
        String csv = s(c).getString("adhanPrayers", "0,2,3,4,5");
        for (String p : csv.split(",")) if (p.trim().equals(String.valueOf(idx))) return true;
        return false;
    }

    /** One planned event: label, time, kind (adhan or fajr), prayer index. */
    static final class Ev { String label; long at; String kind; int idx; }

    static List<Ev> plan(Context c) {
        List<Ev> out = new ArrayList<Ev>();
        SharedPreferences st = s(c);
        boolean adhanOn = st.getBoolean("adhanOn", false) && muslim(c);
        boolean fajrOn = st.getBoolean("fajrAlarmOn", false);
        boolean rhythmOn = st.getBoolean("adhanRhythmOn", false) && muslim(c);
        if (!adhanOn && !fajrOn && !rhythmOn) return out;
        int city = Math.min(Math.max(st.getInt("city", 0), 0), Prayer.CITY.length - 1);
        long now = System.currentTimeMillis();
        for (int d = 0; d < 2; d++) {
            Calendar day = Calendar.getInstance();
            day.add(Calendar.DAY_OF_YEAR, d);
            double[] t = Prayer.times(c, Prayer.CITY[city][0], Prayer.CITY[city][1], day);
            if (fajrOn) {
                int off = Math.min(Math.max(st.getInt("fajrOffsetMin", 0), 0), 120);
                long at = Prayer.toMillis(day, t[0]) - off * 60000L;
                if (at > now + 1000) { Ev e = new Ev(); e.kind = "fajr"; e.idx = 0; e.at = at; e.label = "منبه الفجر"; out.add(e); }
            }
            if (adhanOn) {
                int[] idxs = {0, 2, 3, 4, 5};
                for (int i : idxs) {
                    if (i == 0 && fajrOn) continue; // the Fajr alarm plays the chosen voice itself
                    if (!prayerSelected(c, i)) continue;
                    long at = Prayer.toMillis(day, t[i]);
                    if (at > now + 1000) { Ev e = new Ev(); e.kind = "adhan"; e.idx = i; e.at = at; e.label = "أذان " + Prayer.NAMES[i]; out.add(e); }
                }
            }
            if (rhythmOn) {
                int pre = Math.min(Math.max(st.getInt("adhanRhythmPre", 10), 0), 60);
                if (pre > 0) {
                    int[] pidx = {0, 2, 3, 4, 5};
                    for (int i : pidx) {
                        if (!prayerSelected(c, i)) continue;
                        long at = Prayer.toMillis(day, t[i]) - pre * 60000L;
                        if (at > now + 1000) { Ev e = new Ev(); e.kind = "pre"; e.idx = i; e.at = at; e.label = "قبل " + Prayer.NAMES[i]; out.add(e); }
                    }
                }
                for (String part : st.getString("adhanRhythmAfter", "4:20").split(",")) {
                    String[] kv = part.trim().split(":");
                    if (kv.length != 2) continue;
                    try {
                        int i = Integer.parseInt(kv[0].trim()), m = Math.min(Math.max(Integer.parseInt(kv[1].trim()), 1), 180);
                        if (i < 0 || i > 5) continue;
                        long at = Prayer.toMillis(day, t[i]) + m * 60000L;
                        if (at > now + 1000) { Ev e = new Ev(); e.kind = "after"; e.idx = i; e.at = at; e.label = "بعد " + Prayer.NAMES[i]; out.add(e); }
                    } catch (NumberFormatException ignored) {}
                }
            }
        }
        java.util.Collections.sort(out, (a, b) -> Long.compare(a.at, b.at));
        return out;
    }

    private static PendingIntent pi(Context c, int code, Ev e, int flags) {
        Intent i = new Intent(c, AdhanReceiver.class).setAction(ACT_FIRE);
        if (e != null) i.putExtra("kind", e.kind).putExtra("idx", e.idx).putExtra("at", e.at);
        return PendingIntent.getBroadcast(c, code, i, flags | PendingIntent.FLAG_IMMUTABLE);
    }

    /** Cancel every earlier alarm of ours and schedule the next two days again. Safe to call any time. */
    static synchronized void scheduleAll(Context c0) {
        Context c = c0.getApplicationContext();
        try {
            AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
            for (int code = 6000; code < 6100; code++) {
                PendingIntent old = pi(c, code, null, PendingIntent.FLAG_NO_CREATE);
                if (old != null) { am.cancel(old); old.cancel(); }
            }
            List<Ev> evs = plan(c);
            boolean exact = canExact(c);
            int n = 0;
            for (Ev e : evs) {
                int code = 6000 + n++;
                if (n >= 90) break;
                PendingIntent p = pi(c, code, e, PendingIntent.FLAG_UPDATE_CURRENT);
                try {
                    if ("fajr".equals(e.kind)) {
                        Intent open = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
                        PendingIntent show = PendingIntent.getActivity(c, 6900, open != null ? open : new Intent(), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
                        am.setAlarmClock(new AlarmManager.AlarmClockInfo(e.at, show), p);
                    } else if (exact) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.at, p);
                    else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.at, p);
                } catch (SecurityException se) { am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.at, p); }
            }
            s(c).edit().putInt("adhan_planned", evs.size()).apply();
        } catch (Throwable ignored) {}
    }

    // ---- sound ----
    private static MediaPlayer open(Context c, String voice, boolean loop, int usage) throws Exception {
        MediaPlayer m = new MediaPlayer();
        m.setAudioAttributes(new AudioAttributes.Builder().setUsage(usage).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build());
        if ("custom".equals(voice) && customFile(c).exists()) m.setDataSource(customFile(c).getAbsolutePath());
        else if ("alert".equals(voice)) {
            Uri u = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION);
            m.setDataSource(c, u);
        } else {
            String asset = "cairo".equals(voice) ? "adhan/adhan_cairo.ogg" : "marrakech".equals(voice) ? "adhan/adhan_marrakech.ogg" : "mecca".equals(voice) ? "adhan/adhan_mecca.ogg" : "madinah".equals(voice) ? "adhan/adhan_madinah.ogg" : "adhan/beautiful_adhan.ogg";
            AssetFileDescriptor afd = c.getAssets().openFd(asset);
            m.setDataSource(afd.getFileDescriptor(), afd.getStartOffset(), afd.getLength());
            afd.close();
        }
        m.setLooping(loop);
        m.prepare();
        return m;
    }

    static File customFile(Context c) { return new File(c.getFilesDir(), "adhan_custom.audio"); }

    static String voice(Context c) { return s(c).getString("adhanVoice", "cc0"); }

    private static void release() {
        try { if (mp != null) { try { mp.stop(); } catch (Throwable ignored) {} mp.release(); } } catch (Throwable ignored) {}
        mp = null;
    }

    // ---- flip face-down to silence the adhan (accelerometer, no permission) ----
    private static android.hardware.SensorManager flipSm;
    private static android.hardware.SensorEventListener flipL;

    static boolean flipEnabled(Context c) { return s(c).getBoolean("adhanFlipSilence", true); }

    private static void startFlip(final Context c) {
        stopFlip();
        if (!flipEnabled(c)) return;
        try {
            flipSm = (android.hardware.SensorManager) c.getSystemService(Context.SENSOR_SERVICE);
            android.hardware.Sensor acc = flipSm.getDefaultSensor(android.hardware.Sensor.TYPE_ACCELEROMETER);
            if (acc == null) { flipSm = null; return; }
            final long armedAt = System.currentTimeMillis() + 3000L; // ignore sensor noise for the first 3 s
            flipL = new android.hardware.SensorEventListener() {
                long downSince = 0;
                @Override public void onSensorChanged(android.hardware.SensorEvent e) {
                    if (System.currentTimeMillis() < armedAt) return;
                    boolean down = e.values[2] < -8.0f; // screen facing the ground
                    long now = System.currentTimeMillis();
                    if (!down) { downSince = 0; return; }
                    if (downSince == 0) downSince = now;
                    if (now - downSince >= 600L && adhanActive) { downSince = 0; stop(c); }
                }
                @Override public void onAccuracyChanged(android.hardware.Sensor sensor, int accuracy) {}
            };
            flipSm.registerListener(flipL, acc, android.hardware.SensorManager.SENSOR_DELAY_NORMAL);
        } catch (Throwable ignored) { flipSm = null; flipL = null; }
    }

    private static void stopFlip() {
        try { if (flipSm != null && flipL != null) flipSm.unregisterListener(flipL); } catch (Throwable ignored) {}
        flipSm = null; flipL = null;
    }

    static synchronized void stop(Context c) {
        stopFlip();
        release();
        try { if (vib != null) vib.cancel(); } catch (Throwable ignored) {}
        if (autoStop != null) { H.removeCallbacks(autoStop); autoStop = null; }
        fajrActive = false;
        adhanActive = false;
        if (c != null) { try { PollService.restoreAlarmVol(c); } catch (Throwable ignored) {} }
        adhanName = "";
        adhanIdx = -1;
        try { if (c != null) ((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).cancel(NOTE_ID); } catch (Throwable ignored) {}
    }

    static synchronized boolean preview(Context c, String voice) {
        release();
        try {
            mp = open(c, voice, false, AudioAttributes.USAGE_MEDIA);
            mp.start();
            final MediaPlayer mine = mp;
            H.postDelayed(() -> { if (mp == mine) release(); }, 25000L);
            return true;
        } catch (Throwable e) { release(); return false; }
    }

    /** Plays the chosen adhan on the ALARM stream for a few seconds (same path the real adhan uses). Returns false if it could not start. */
    static synchronized boolean previewAlarm(Context c, String voice) {
        release();
        liftAlarmVolume(c);
        try {
            mp = open(c, voice, false, AudioAttributes.USAGE_ALARM);
            mp.start();
            final MediaPlayer mine = mp;
            final Context app = c.getApplicationContext();
            H.postDelayed(() -> { if (mp == mine) { release(); try { PollService.restoreAlarmVol(app); } catch (Throwable ignored) {} } }, 8000L);
            return true;
        } catch (Throwable e) { release(); return false; }
    }

    private static void channel(Context c) {
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel ch = new NotificationChannel("adhan", "الأذان", NotificationManager.IMPORTANCE_HIGH);
            ch.setSound(null, null);
            ch.setLockscreenVisibility(android.app.Notification.VISIBILITY_PUBLIC); // the adhan alert must be readable on the lock screen
            ((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).createNotificationChannel(ch);
        }
    }

    private static void note(Context c, String title, String text, boolean fullScreen) {
        try {
            channel(c);
            Intent stopI = new Intent(c, AdhanReceiver.class).setAction(ACT_STOP);
            PendingIntent sp = PendingIntent.getBroadcast(c, 6950, stopI, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            Intent open = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
            PendingIntent op = PendingIntent.getActivity(c, 6951, open != null ? open : new Intent(), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            android.app.Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new android.app.Notification.Builder(c, "adhan") : new android.app.Notification.Builder(c);
            b.setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F).setContentTitle(title).setContentText(text).setContentIntent(op)
             .addAction(new android.app.Notification.Action.Builder(null, "إيقاف", sp).build()).setAutoCancel(true)
             .setVisibility(android.app.Notification.VISIBILITY_PUBLIC);
            if (fullScreen) {
                Intent fs = new Intent(c, AdhanActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                PendingIntent fp = PendingIntent.getActivity(c, 6952, fs, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
                b.setFullScreenIntent(fp, true);
            }
            ((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).notify(NOTE_ID, b.build());
        } catch (Throwable ignored) {}
    }

    /** Pre-adhan nudge and after-prayer reminder: a quiet local notification, tied to the prayer streak. Silent when Do Not Disturb respect says so. */
    static void rhythm(Context c0, String kind, int idx) {
        final Context c = c0.getApplicationContext();
        try {
            if (!s(c).getBoolean("adhanRhythmOn", false) || !muslim(c) || PollService.muted(c)) return;
            String title, text;
            org.json.JSONObject all = Streaks.load(c);
            if ("pre".equals(kind)) {
                int pre = Math.min(Math.max(s(c).getInt("adhanRhythmPre", 10), 0), 60);
                title = "اقترب أذان " + Prayer.NAMES[idx];
                text = "بعد " + pre + " دقائق تقريباً. جهّز نفسك للصلاة بوقتها.";
            } else {
                boolean done = Streaks.state(all, "p", Streaks.day(0)) > 0;
                int n = Streaks.streak(all, "p");
                title = "بعد " + Prayer.NAMES[idx];
                if (done) text = "سلسلة الصلاة بوقتها: " + n + " يوم. الله يتقبل.";
                else if (n > 0) text = "سلّم على سلسلتك: " + n + " يوم. سجّل صلاة اليوم عشان ما تنقطع.";
                else text = "سجّل صلاتك بوقتها وابدأ سلسلة جديدة.";
            }
            if (Build.VERSION.SDK_INT >= 26) {
                NotificationChannel ch = new NotificationChannel("rhythm", "إيقاع اليوم", NotificationManager.IMPORTANCE_DEFAULT);
                ((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).createNotificationChannel(ch);
            }
            Intent open = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
            PendingIntent op = PendingIntent.getActivity(c, 6953, open != null ? open : new Intent(), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            android.app.Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new android.app.Notification.Builder(c, "rhythm") : new android.app.Notification.Builder(c);
            b.setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F).setContentTitle(title).setContentText(text).setContentIntent(op).setAutoCancel(true);
            ((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).notify(78 + ("pre".equals(kind) ? 0 : 1), b.build());
        } catch (Throwable ignored) {}
    }

    /** Adhan at prayer time: notification with Stop, plus the chosen sound unless Do Not Disturb respect says to stay quiet. */
    static synchronized void playAdhan(Context c0, int idx) {
        final Context c = c0.getApplicationContext();
        if (!s(c).getBoolean("adhanOn", false) || !muslim(c)) return;
        int city = Math.min(Math.max(s(c).getInt("city", 0), 0), Prayer.CITY.length - 1);
        boolean muted = PollService.muted(c);
        if (!muted) { adhanActive = true; adhanName = Prayer.NAMES[idx]; adhanIdx = idx; }
        note(c, "حان الآن موعد أذان " + Prayer.NAMES[idx], Prayer.CITY_NAMES[city], !muted);
        try { PollService.kick(c, false); } catch (Throwable ignored) {}
        if (muted) return;
        release();
        liftAlarmVolume(c);
        try {
            mp = open(c, voice(c), false, AudioAttributes.USAGE_ALARM);
            mp.setOnCompletionListener(m -> stop(c));
            mp.start();
            s(c).edit().putString("adhan_last_err", "").apply();
            startFlip(c);
            autoStop = () -> stop(c);
            H.postDelayed(autoStop, 5 * 60000L);
        } catch (Throwable e) {
            release();
            s(c).edit().putString("adhan_last_err", String.valueOf(e)).apply();
            // chosen sound failed to open or start: try the phone's default alarm sound so the adhan is never silent
            try {
                mp = new MediaPlayer();
                mp.setAudioAttributes(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build());
                mp.setDataSource(c, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM));
                mp.prepare();
                mp.start();
                autoStop = () -> stop(c);
                H.postDelayed(autoStop, 60000L);
            } catch (Throwable e2) { release(); }
        }
    }

    /** The adhan plays on the alarm stream. If the user left that stream low or at zero it is inaudible, so raise it for the adhan and put it back on stop. */
    private static void liftAlarmVolume(Context c) {
        try {
            AudioManager am = (AudioManager) c.getSystemService(Context.AUDIO_SERVICE);
            int max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM);
            int want = Math.max(1, (int) Math.ceil(max * 0.7));
            if (am.getStreamVolume(AudioManager.STREAM_ALARM) < want) {
                PollService.saveAlarmVol(c, am);
                am.setStreamVolume(AudioManager.STREAM_ALARM, want, 0);
            }
        } catch (Throwable ignored) {}
    }

    /** Facts about why the adhan may be silent or the full screen missing, for the settings page. */
    static java.util.Map<String, Object> diagnose(Context c) {
        java.util.Map<String, Object> o = new java.util.HashMap<>();
        try {
            AudioManager am = (AudioManager) c.getSystemService(Context.AUDIO_SERVICE);
            o.put("alarmVol", am.getStreamVolume(AudioManager.STREAM_ALARM));
            o.put("alarmMax", am.getStreamMaxVolume(AudioManager.STREAM_ALARM));
            o.put("ringerMode", am.getRingerMode());
        } catch (Throwable ignored) {}
        try {
            NotificationManager nm = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
            o.put("dndFilter", nm.getCurrentInterruptionFilter());
            o.put("notificationsEnabled", nm.areNotificationsEnabled());
        } catch (Throwable ignored) {}
        o.put("respectDnd", PollService.settings(c).getBoolean("respect_dnd", false));
        o.put("voice", voice(c));
        o.put("lastError", s(c).getString("adhan_last_err", ""));
        try { open(c, voice(c), false, AudioAttributes.USAGE_MEDIA).release(); o.put("assetOk", true); } catch (Throwable e) { o.put("assetOk", false); o.put("assetErr", String.valueOf(e)); }
        o.putAll(AlarmScreenFix.state(c));
        return o;
    }

    /** The Fajr wake-up alarm: loud, vibrates, full-screen page, optional challenge to stop it. */
    static synchronized void fajrAlarm(Context c0) {
        final Context c = c0.getApplicationContext();
        PollService.stopAll();
        SharedPreferences st = s(c);
        challenge = st.getString("alarmChallenge", "none");
        level = st.getString("challengeLevel", "easy");
        fajrActive = true;
        fajrStartedAt = System.currentTimeMillis();
        PollService.alarmActive = true;
        PollService.alarmReason = "منبه الفجر";
        try {
            AudioManager am = (AudioManager) c.getSystemService(Context.AUDIO_SERVICE);
            int max = am.getStreamMaxVolume(AudioManager.STREAM_ALARM);
            PollService.saveAlarmVol(c, am);
            am.setStreamVolume(AudioManager.STREAM_ALARM, max, 0);
        } catch (Throwable ignored) {}
        release();
        try { mp = open(c, voice(c), true, AudioAttributes.USAGE_ALARM); mp.start(); } catch (Throwable e) { release(); }
        try {
            vib = (Vibrator) c.getSystemService(Context.VIBRATOR_SERVICE);
            long[] pat = {0, 600, 400, 600, 400, 600, 400, 600};
            if (Build.VERSION.SDK_INT >= 26) vib.vibrate(VibrationEffect.createWaveform(pat, 0)); else vib.vibrate(pat, 0);
        } catch (Throwable ignored) {}
        if (autoStop != null) H.removeCallbacks(autoStop);
        autoStop = () -> { PollService.stopAll(); };
        H.postDelayed(autoStop, 15 * 60000L); // never rings forever: 15 minutes
        try { PollService.kick(c, false); } catch (Throwable ignored) {}
        PollService.showAlarmScreen(c);
    }

    static boolean challengeOn() { return fajrActive && !"none".equals(challenge); }
    static boolean emergencyAvailable() { return System.currentTimeMillis() - fajrStartedAt > 10 * 60000L; }

    static String nextText(Context c) {
        List<Ev> evs = plan(c);
        return evs.isEmpty() ? "" : evs.get(0).label;
    }
}
