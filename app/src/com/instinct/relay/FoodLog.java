package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONObject;

/** Manual food log per day: the user types what he ate and its calories. On-device only, 7-day history. */
public class FoodLog {
    private static SharedPreferences sp(Context c) { return c.getSharedPreferences("food", Context.MODE_PRIVATE); }
    private static String day() { return new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ENGLISH).format(new java.util.Date()); }

    /** Rolls the stored day over: pushes its total into the history and starts fresh. */
    private static synchronized void roll(Context c) {
        SharedPreferences p = sp(c);
        String d = day();
        if (d.equals(p.getString("day", ""))) return;
        try {
            String prevDay = p.getString("day", "");
            if (prevDay.length() > 0) {
                JSONArray items = new JSONArray(p.getString("items", "[]"));
                int tot = 0;
                for (int i = 0; i < items.length(); i++) { JSONObject o = items.optJSONObject(i); if (o != null) tot += o.optInt("k"); }
                if (items.length() > 0) {
                    JSONArray h = new JSONArray(p.getString("hist", "[]"));
                    JSONArray n = new JSONArray();
                    for (int i = 0; i < h.length(); i++) { JSONObject o = h.optJSONObject(i); if (o != null && !prevDay.equals(o.optString("d"))) n.put(o); }
                    n.put(new JSONObject().put("d", prevDay).put("k", tot));
                    while (n.length() > 7) n.remove(0);
                    p.edit().putString("hist", n.toString()).apply();
                }
            }
            p.edit().putString("day", d).putString("items", "[]").apply();
        } catch (Throwable ignored) {}
    }

    static synchronized void add(Context c, String name, int kcal) {
        roll(c);
        try {
            JSONArray a = new JSONArray(sp(c).getString("items", "[]"));
            a.put(new JSONObject().put("t", name).put("k", kcal));
            sp(c).edit().putString("items", a.toString()).apply();
        } catch (Throwable ignored) {}
    }

    static synchronized void delete(Context c, int idx) {
        roll(c);
        try {
            JSONArray a = new JSONArray(sp(c).getString("items", "[]"));
            if (idx >= 0 && idx < a.length()) { a.remove(idx); sp(c).edit().putString("items", a.toString()).apply(); }
        } catch (Throwable ignored) {}
    }

    static JSONArray todayItems(Context c) { roll(c); try { return new JSONArray(sp(c).getString("items", "[]")); } catch (Throwable t) { return new JSONArray(); } }
    static int todayTotal(Context c) { JSONArray a = todayItems(c); int t = 0; for (int i = 0; i < a.length(); i++) { JSONObject o = a.optJSONObject(i); if (o != null) t += o.optInt("k"); } return t; }
    static JSONArray history(Context c) { roll(c); try { return new JSONArray(sp(c).getString("hist", "[]")); } catch (Throwable t) { return new JSONArray(); } }
}
