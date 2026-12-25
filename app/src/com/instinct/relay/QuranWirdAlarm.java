package com.instinct.relay;

import android.Manifest;
import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.os.Build;
import java.time.ZonedDateTime;
import java.util.HashMap;
import java.util.Map;

/** Optional local reminder. Wall time follows the phone's current time zone. */
public final class QuranWirdAlarm extends BroadcastReceiver {
    static final String CHANNEL = "quran_daily_wird";
    private static final int ID = 6732;
    private static final int TEST_ID = 6733;
    private static final String ALARM = "com.instinct.relay.QURAN_WIRD";
    private static final String TEST = "com.instinct.relay.QURAN_WIRD_TEST";
    private static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences("quran_wird_reminder", Context.MODE_PRIVATE);
    }
    private static PendingIntent alarm(Context c) {
        return PendingIntent.getBroadcast(c, ID, new Intent(c, QuranWirdAlarm.class).setAction(ALARM),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }
    private static NotificationManager notifications(Context c) {
        return c.getSystemService(NotificationManager.class);
    }
    private static boolean allowed(Context c) {
        NotificationManager nm = notifications(c);
        NotificationChannel channel = nm.getNotificationChannel(CHANNEL);
        return nm.areNotificationsEnabled()
                && (Build.VERSION.SDK_INT < 33 || c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)
                && (channel == null || channel.getImportance() != NotificationManager.IMPORTANCE_NONE);
    }
    static Map<String, Object> state(Context c) {
        SharedPreferences p = prefs(c);
        Map<String, Object> out = new HashMap<>();
        out.put("enabled", p.getBoolean("enabled", false));
        out.put("minutes", p.getInt("minutes", -1));
        out.put("canNotify", allowed(c));
        return out;
    }
    static Map<String, Object> healthHistory(Context c) {
        SharedPreferences p = prefs(c);
        Map<String, Object> out = new HashMap<>();
        for (String key : new String[]{"next_wird_at", "last_wird_post_at", "last_test_at", "last_test_post_at"}) {
            long value = p.getLong(key, 0);
            if (value > 0) out.put(key, value);
        }
        return out;
    }
    static boolean scheduleTest(Context c) {
        if (!allowed(c)) return false;
        AlarmManager manager = c.getSystemService(AlarmManager.class);
        if (manager == null) return false;
        PendingIntent test = PendingIntent.getBroadcast(c, TEST_ID,
                new Intent(c, QuranWirdAlarm.class).setAction(TEST),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        long at = System.currentTimeMillis() + 60_000L;
        // Do not consume the app's allow-while-idle quota for a one-off smoke test.
        manager.set(AlarmManager.RTC_WAKEUP, at, test);
        prefs(c).edit().putLong("last_test_at", at).apply();
        return true;
    }
    private static void post(Context c, boolean test) {
        NotificationManager nm = notifications(c);
        nm.createNotificationChannel(new NotificationChannel(CHANNEL, "تذكير الورد اليومي", NotificationManager.IMPORTANCE_DEFAULT));
        nm.notify(test ? TEST_ID : ID, new Notification.Builder(c, CHANNEL)
                .setSmallIcon(R.drawable.ic_quran_media)
                .setContentTitle(test ? "تجربة إشعار الورد" : "حان وقت الورد اليومي")
                .setContentText(test ? "هذا اختبار فقط. اضغط لفتح صفحة الورد." : "افتح المصحف وكمّل وردك.")
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setContentIntent(Route.pending(c, "quran_wird"))
                .setAutoCancel(true).build());
    }
    static void set(Context c, boolean enabled, int minutes) {
        if (enabled && (minutes < 0 || minutes >= 1440)) throw new IllegalArgumentException("Invalid wall time");
        if (!prefs(c).edit().putBoolean("enabled", enabled).putInt("minutes", minutes).commit())
            throw new IllegalStateException("Reminder settings not saved");
        schedule(c);
        if (!enabled) notifications(c).cancel(ID);
    }
    static void schedule(Context c) {
        AlarmManager manager = c.getSystemService(AlarmManager.class);
        PendingIntent pending = alarm(c);
        manager.cancel(pending);
        SharedPreferences p = prefs(c);
        int minutes = p.getInt("minutes", -1);
        if (!p.getBoolean("enabled", false) || minutes < 0 || minutes >= 1440) {
            p.edit().remove("next_wird_at").apply();
            return;
        }
        ZonedDateTime now = ZonedDateTime.now();
        ZonedDateTime next = QuranWirdClock.next(now, minutes, p.getString("delivered_day", ""));
        long at = next.toInstant().toEpochMilli();
        p.edit().putString("scheduled_day", next.toLocalDate().toString()).commit();
        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending);
        p.edit().putLong("next_wird_at", at).apply();
    }
    @Override public void onReceive(Context c, Intent intent) {
        if (TEST.equals(intent.getAction())) {
            if (allowed(c)) {
                post(c, true);
                prefs(c).edit().putLong("last_test_post_at", System.currentTimeMillis()).apply();
            }
            return;
        }
        if (!ALARM.equals(intent.getAction())) return;
        SharedPreferences p = prefs(c);
        if (!p.getBoolean("enabled", false)) return;
        ZonedDateTime now = ZonedDateTime.now();
        String today = now.toLocalDate().toString();
        int localMinutes = now.getHour() * 60 + now.getMinute();
        try {
            if (localMinutes >= p.getInt("minutes", 1440)
                    && today.equals(p.getString("scheduled_day", ""))
                    && !today.equals(p.getString("delivered_day", "")) && allowed(c)) {
                post(c, false);
                p.edit().putString("delivered_day", today)
                        .putLong("last_wird_post_at", now.toInstant().toEpochMilli()).commit();
            }
        } finally { schedule(c); }
    }
}
