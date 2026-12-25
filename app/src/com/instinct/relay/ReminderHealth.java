package com.instinct.relay;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Context;
import android.os.Build;
import android.os.PowerManager;
import java.util.HashMap;
import java.util.Map;

/** Current OS settings, not an explanation of whether a particular alert appeared. */
final class ReminderHealth {
    private ReminderHealth() {}

    static Map<String, Object> state(Context context) {
        Map<String, Object> result = new HashMap<>();
        NotificationManager notifications = context.getSystemService(NotificationManager.class);
        if (notifications != null) {
            result.put("notifications", notifications.areNotificationsEnabled());
            channel(result, notifications, "normalChannel", "msg");
            channel(result, notifications, "focusChannel", "quiet");
            channel(result, notifications, "wirdChannel", QuranWirdAlarm.CHANNEL);
        }
        result.put("exactApplicable", Build.VERSION.SDK_INT >= 31);
        if (Build.VERSION.SDK_INT >= 31) result.put("exact", Adhan.canExact(context));
        PowerManager power = context.getSystemService(PowerManager.class);
        if (power != null) result.put("batteryExempt", power.isIgnoringBatteryOptimizations(context.getPackageName()));
        result.putAll(QuranWirdAlarm.healthHistory(context));
        return result;
    }

    private static void channel(Map<String, Object> result, NotificationManager manager, String key, String channelId) {
        NotificationChannel channel = manager.getNotificationChannel(channelId);
        if (channel != null) result.put(key, channel.getImportance() != NotificationManager.IMPORTANCE_NONE);
    }
}
