package com.instinct.relay;

import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;

/**
 * Deep links from notifications into the Flutter app. A notification's tap opens
 * the app on the screen that matches it: the intent carries a route name, the
 * activity keeps it in {@link #pending}, and Dart takes it with "takeRoute"
 * (on start and every time the app comes back to the front).
 */
final class Route {
    static final String EXTRA = "relay_route";
    /** Set by the activity from the launching intent; read once by Dart. */
    static volatile String pending;

    private Route() {}

    /** Screens a notification may open (must exist in the Dart shell). */
    private static boolean known(String r) {
        switch (r == null ? "" : r) {
            case "quran_wird": case "home": case "reminders": case "chat": case "habits": case "settings":
            case "notifications": case "phoenix": case "steps": case "account": case "pet":
            case "levels": case "log": case "models": case "games": case "images": case "memory":
                return true;
            default: return false;
        }
    }

    static String clean(String r) { return known(r) ? r : null; }

    static Intent intent(Context c, String route) {
        Intent i = new Intent(Intent.ACTION_MAIN);
        try { i.setClassName(c.getPackageName(), "com.instinct.relay.FlutterBridgeActivity"); }
        catch (Throwable t) { i.setClassName(c.getPackageName(), "com.instinct.relay.MainActivity"); }
        i.addCategory(Intent.CATEGORY_LAUNCHER);
        // The data URI makes intents for different routes distinct for PendingIntent matching.
        i.setData(Uri.parse("relay://open/" + route));
        i.putExtra(EXTRA, route);
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        return i;
    }

    static PendingIntent pending(Context c, String route) {
        return PendingIntent.getActivity(c, route.hashCode(), intent(c, route),
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }

    /** Route for a PollService.notifyMsg id. */
    static String forMsgId(int id) {
        switch (id) {
            case 16: case 17: return "steps";
            case 15: return "habits";
            case 11: return "reminders";
            case 14: case 12: case 13: return "chat";
            default: return "home";
        }
    }
}
