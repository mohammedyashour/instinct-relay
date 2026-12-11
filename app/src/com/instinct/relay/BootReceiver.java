package com.instinct.relay;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;

// Starts the relay after boot or app update, and acts as a 15 minute watchdog if Android killed it.
public class BootReceiver extends BroadcastReceiver {
    static final String WATCHDOG = "com.instinct.relay.WATCHDOG";

    static void scheduleWatchdog(Context ctx) {
        try {
            AlarmManager am = (AlarmManager) ctx.getSystemService(Context.ALARM_SERVICE);
            Intent i = new Intent(ctx, BootReceiver.class).setAction(WATCHDOG);
            PendingIntent pi = PendingIntent.getBroadcast(ctx, 8, i, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 15 * 60000L, pi);
        } catch (Exception ignored) {}
    }

    @Override public void onReceive(Context ctx, Intent intent) {
        String a = intent.getAction();
        if (a == null) return;
        if (Intent.ACTION_TIME_CHANGED.equals(a) || Intent.ACTION_TIMEZONE_CHANGED.equals(a)) {
            Adhan.scheduleAll(ctx);
            try { QuranWirdAlarm.schedule(ctx); } catch (RuntimeException ignored) {}
            return;
        }
        boolean boot = Intent.ACTION_BOOT_COMPLETED.equals(a) || "android.intent.action.QUICKBOOT_POWERON".equals(a)
                || Intent.ACTION_MY_PACKAGE_REPLACED.equals(a);
        if (!boot && !WATCHDOG.equals(a)) return;
        SharedPreferences s = ctx.getSharedPreferences("settings", Context.MODE_PRIVATE);
        if (boot) Adhan.scheduleAll(ctx); // alarms do not survive a reboot or an app update: plan them again
        if (boot) try { QuranWirdAlarm.schedule(ctx); } catch (RuntimeException ignored) {}
        if (!s.getBoolean("service_enabled", true)) return;
        try {
            if (!PollService.running) {
                Intent svc = new Intent(ctx, PollService.class);
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(svc); else ctx.startService(svc);
            }
            if (s.getBoolean("screen_mode", false) && !ScreenModeService.running && ScreenModeService.canOverlay(ctx)) ScreenModeService.start(ctx);
        } catch (Exception ignored) {
            // Android 12+ can refuse a background foreground-service start unless the app is exempt from battery optimization
        }
        // Android 14+ forbids starting a microphone foreground service from the background (boot/watchdog): Phoenix resumes when the app is opened.
        if (Build.VERSION.SDK_INT < 34) try { if (PhoenixService.wanted(ctx) && !PhoenixService.running) PhoenixService.startBest(ctx); } catch (Throwable ignored) {}
        scheduleWatchdog(ctx);
    }
}
