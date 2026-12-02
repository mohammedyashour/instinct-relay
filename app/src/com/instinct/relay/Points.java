package com.instinct.relay;

import android.content.Context;
import org.json.JSONObject;
import java.util.Iterator;

public class Points {
    static JSONObject load(Context c) {
        try { return new JSONObject(Store.sp(c).getString("pts", "{}")); } catch (Exception e) { return new JSONObject(); }
    }

    static int total(Context c) {
        JSONObject o = load(c); int t = 0; Iterator<String> it = o.keys();
        while (it.hasNext()) t += o.optInt(it.next(), 0);
        return t;
    }

    static final int[] MS = {3, 7, 14, 30, 60, 100};
    static final int[] MS_PTS = {10, 25, 50, 100, 150, 250};

    // call after Streaks.set(); returns points gained (can be negative)
    static synchronized int onChange(Context c, String habit, String day, int state) {
        int before = total(c);
        try {
            JSONObject o = load(c);
            Iterator<String> it = o.keys();
            java.util.ArrayList<String> del = new java.util.ArrayList<String>();
            while (it.hasNext()) {
                String k = it.next();
                if (k.equals("h|" + habit + "|" + day) || k.equals("all|" + day) || (k.startsWith("ms|" + habit + "|") && k.endsWith("|" + day))) del.add(k);
            }
            for (String k : del) o.remove(k);
            if (state == 1 || state == 2) {
                o.put("h|" + habit + "|" + day, state == 2 ? 3 : "p".equals(habit) ? 15 : 10);
                JSONObject all = Streaks.load(c);
                if (state == 1) {
                    int n = Streaks.streak(all, habit);
                    for (int i = 0; i < MS.length; i++) if (n == MS[i]) o.put("ms|" + habit + "|" + n + "|" + day, MS_PTS[i]);
                }
                boolean allDone = true;
                for (String k : Streaks.KEYS) if (Streaks.state(all, k, day) != 1) allDone = false;
                if (allDone) o.put("all|" + day, 20);
            }
            Store.sp(c).edit().putString("pts", o.toString()).apply();
        } catch (Exception ignored) {}
        int after = total(c);
        int lvB = Mascot.levelOf(before), lvA = Mascot.levelOf(after);
        Store.sp(c).edit().putLong("cheer_until", System.currentTimeMillis() + 5000L)
            .putString("cheer_txt", after > before ? "+" + (after - before) + " نقطة!" : "")
            .putString("levelup", lvA > lvB ? "ترقيت للمستوى " + lvA + ": " + Mascot.UNLOCK[lvA - 1] + " جديد!" : "").apply();
        return after - before;
    }

    static int mood(Context c) {
        if (System.currentTimeMillis() < Store.sp(c).getLong("cheer_until", 0)) return Mascot.CHEER;
        java.util.Calendar cal = java.util.Calendar.getInstance();
        int hr = cal.get(java.util.Calendar.HOUR_OF_DAY);
        JSONObject all = Streaks.load(c);
        if (Streaks.pendingToday(all) == 0) return Mascot.CHEER;
        if (hr >= 23 || hr < 5) return Mascot.SLEEPY;
        for (String k : Streaks.KEYS) if (Streaks.brokeYesterday(all, k)) return Mascot.SAD;
        return Mascot.HAPPY;
    }
}
