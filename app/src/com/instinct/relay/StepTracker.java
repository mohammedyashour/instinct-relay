package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import android.os.Build;

/** Daily step counting on the hardware TYPE_STEP_COUNTER. The sensor hub keeps counting even while the app is closed,
 *  so no foreground service is needed: we sample the cumulative counter and fold the delta into a per-day running total.
 *  Distance = steps x ~0.7 m stride, calories = steps x ~0.04 kcal (rough averages; no weight or height on file). */
public class StepTracker {
    private static SharedPreferences sp(Context c) { return c.getSharedPreferences("steps", Context.MODE_PRIVATE); }
    private static String day() { return new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ENGLISH).format(new java.util.Date()); }

    static boolean hasSensor(Context c) {
        try {
            SensorManager sm = (SensorManager) c.getSystemService(Context.SENSOR_SERVICE);
            return sm != null && sm.getDefaultSensor(Sensor.TYPE_STEP_COUNTER) != null;
        } catch (Throwable t) { return false; }
    }

    static boolean permitted(Context c) {
        return Build.VERSION.SDK_INT < 29 || c.checkSelfPermission("android.permission.ACTIVITY_RECOGNITION") == PackageManager.PERMISSION_GRANTED;
    }

    /** One-shot read of the cumulative counter, folded into today's total. Throttled to once a minute unless forced. Any thread. */
    static synchronized void sample(final Context c, boolean force) {
        try {
            SharedPreferences p = sp(c);
            if (!force && System.currentTimeMillis() - p.getLong("last_sample", 0) < 60000L) return;
            if (!permitted(c) || !hasSensor(c)) return;
            p.edit().putLong("last_sample", System.currentTimeMillis()).apply();
            SensorManager sm = (SensorManager) c.getSystemService(Context.SENSOR_SERVICE);
            Sensor s = sm.getDefaultSensor(Sensor.TYPE_STEP_COUNTER);
            sm.registerListener(new SensorEventListener() {
                @Override public void onSensorChanged(SensorEvent e) {
                    try { fold(c, (long) e.values[0]); } catch (Throwable ignored) {}
                    try { ((SensorManager) c.getSystemService(Context.SENSOR_SERVICE)).unregisterListener(this); } catch (Throwable ignored) {}
                }
                @Override public void onAccuracyChanged(Sensor s2, int a) {}
            }, s, SensorManager.SENSOR_DELAY_NORMAL);
        } catch (Throwable ignored) {}
    }

    /** Folds one counter reading into today, handling midnight rollover and reboots (the counter restarts at 0). */
    private static synchronized void fold(Context c, long counter) {
        SharedPreferences p = sp(c);
        String d = day();
        long last = p.getLong("last_counter", -1);
        long delta = last < 0 ? 0 : counter >= last ? counter - last : counter; // first reading: count from now; reboot: take the new total
        if (!d.equals(p.getString("day", ""))) {
            String prevDay = p.getString("day", "");
            long prev = p.getLong("today", 0);
            if (prevDay.length() > 0) pushHistory(c, prevDay, prev);
            p.edit().putString("day", d).putLong("today", 0).apply();
        }
        p.edit().putLong("today", p.getLong("today", 0) + delta).putLong("last_counter", counter).apply();
    }

    private static void pushHistory(Context c, String day, long steps) {
        try {
            org.json.JSONArray a = new org.json.JSONArray(sp(c).getString("hist", "[]"));
            org.json.JSONArray n = new org.json.JSONArray();
            for (int i = 0; i < a.length(); i++) { org.json.JSONObject o = a.optJSONObject(i); if (o != null && !day.equals(o.optString("d"))) n.put(o); }
            n.put(new org.json.JSONObject().put("d", day).put("s", steps));
            while (n.length() > 30) n.remove(0);
            sp(c).edit().putString("hist", n.toString()).apply();
            final String fd = day; final long fs = steps;
            new Thread(new Runnable() { @Override public void run() { try { if (FirebaseBoot.init(c)) ProfileSync.pushStepDay(fd, fs); } catch (Throwable ignored) {} } }, "steps-push").start();
        } catch (Throwable ignored) {}
    }

    /** Merge days restored from the account into the local history (local wins for days it has), keep the newest 30, and upload local days the account lacks. Blocking: worker thread only. */
    static void syncWithAccount(Context c) {
        try {
            java.util.Map<String, Long> remote = ProfileSync.pullStepDays();
            if (remote == null) return;
            org.json.JSONArray a = history(c);
            java.util.TreeMap<String, Long> all = new java.util.TreeMap<>(remote);
            java.util.ArrayList<String[]> toPush = new java.util.ArrayList<>();
            for (int i = 0; i < a.length(); i++) { org.json.JSONObject o = a.optJSONObject(i); if (o == null) continue; String d = o.optString("d"); long st = o.optLong("s"); if (!remote.containsKey(d)) toPush.add(new String[]{d, String.valueOf(st)}); all.put(d, st); }
            org.json.JSONArray n = new org.json.JSONArray();
            java.util.ArrayList<String> keys = new java.util.ArrayList<>(all.keySet());
            for (int i = Math.max(0, keys.size() - 30); i < keys.size(); i++) n.put(new org.json.JSONObject().put("d", keys.get(i)).put("s", all.get(keys.get(i))));
            sp(c).edit().putString("hist", n.toString()).apply();
            for (String[] t : toPush) ProfileSync.pushStepDay(t[0], Long.parseLong(t[1]));
        } catch (Throwable ignored) {}
    }

    static long todaySteps(Context c) { return day().equals(sp(c).getString("day", "")) ? sp(c).getLong("today", 0) : 0; }
    static long meters(long steps) { return Math.round(steps * 0.7); }
    static long kcal(long steps) { return Math.round(steps * 0.04); }

    /** Optional weight (kg) for better calorie math: ~0.53 kcal per kg per walked km. Falls back to the fixed average. */
    static void setWeight(Context c, float kg) { sp(c).edit().putFloat("weight_kg", kg).apply(); }
    static float weight(Context c) { return sp(c).getFloat("weight_kg", 0f); }
    static long kcal(Context c, long steps) {
        float w = weight(c);
        return w > 0 ? Math.round(steps * 0.7 / 1000.0 * 0.53 * w) : kcal(steps);
    }
    static org.json.JSONArray history(Context c) { try { return new org.json.JSONArray(sp(c).getString("hist", "[]")); } catch (Throwable t) { return new org.json.JSONArray(); } }
}
