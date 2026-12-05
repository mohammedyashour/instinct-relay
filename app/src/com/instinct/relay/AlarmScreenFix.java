package com.instinct.relay;

import android.app.Activity;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;

import java.util.HashMap;
import java.util.Map;

/**
 * Alarm-over-lockscreen reliability, mainly for MIUI (Xiaomi/Redmi/POCO).
 * MIUI hides two switches the alarm screen needs: "Show on Lock screen" and
 * "Display pop-up windows while running in the background". They cannot be
 * queried, only opened, so state() reports what Android itself exposes and
 * openFix() takes the user to the right screen. No new permissions.
 */
public class AlarmScreenFix {

    public static boolean isXiaomi() {
        String m = Build.MANUFACTURER == null ? "" : Build.MANUFACTURER.toLowerCase(java.util.Locale.US);
        String b = Build.BRAND == null ? "" : Build.BRAND.toLowerCase(java.util.Locale.US);
        return m.contains("xiaomi") || b.contains("xiaomi") || b.contains("redmi") || b.contains("poco");
    }

    public static Map<String, Object> state(Context c) {
        Map<String, Object> o = new HashMap<>();
        boolean fsi = true; // granted at install below Android 14
        if (Build.VERSION.SDK_INT >= 34) {
            try { fsi = ((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).canUseFullScreenIntent(); } catch (Throwable ignored) {}
        }
        boolean overlays = true;
        try { overlays = Settings.canDrawOverlays(c); } catch (Throwable ignored) {}
        o.put("fullScreenIntent", fsi);
        o.put("overlays", overlays);
        o.put("xiaomi", isXiaomi());
        o.put("ok", fsi && overlays);
        return o;
    }

    /**
     * Opens the settings screen that fixes the alarm screen.
     * Android 14+ first: full-screen intent has its own per-app switch.
     * Then the MIUI permission editor (lock screen + background pop-ups).
     * Fallback: the plain app-details page.
     */
    public static Map<String, Object> openFix(Activity a) {
        Map<String, Object> o = new HashMap<>();
        String opened = "";
        if (Build.VERSION.SDK_INT >= 34) {
            try {
                NotificationManager nm = (NotificationManager) a.getSystemService(Context.NOTIFICATION_SERVICE);
                if (nm != null && !nm.canUseFullScreenIntent()) {
                    Intent i = new Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:" + a.getPackageName()));
                    a.startActivity(i);
                    opened = "full_screen_intent";
                }
            } catch (Throwable ignored) {}
        }
        if (opened.isEmpty() && isXiaomi()) {
            try {
                Intent i = new Intent("miui.intent.action.APP_PERMISSION_EDITOR");
                i.setClassName("com.miui.securitycenter", "com.miui.permcenter.permissions.PermissionsEditorActivity");
                i.putExtra("extra_pkgname", a.getPackageName());
                a.startActivity(i);
                opened = "miui_permissions";
            } catch (Throwable ignored) {}
        }
        if (opened.isEmpty()) {
            try {
                Intent i = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + a.getPackageName()));
                a.startActivity(i);
                opened = "app_details";
            } catch (Throwable ignored) {}
        }
        o.put("ok", !opened.isEmpty());
        o.put("opened", opened);
        return o;
    }
}
