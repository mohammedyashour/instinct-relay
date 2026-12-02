package com.instinct.relay;

import android.content.Context;
import org.json.JSONObject;
import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Locale;

public class Streaks {
    static final String[] KEYS = {"p", "s", "g", "m"};
    static final String[] NAMES = {"الصلاة بوقتها", "11,000 خطوة", "النادي", "تسجيل الوجبات"};

    static String day(int offset) {
        Calendar c = Calendar.getInstance();
        c.add(Calendar.DAY_OF_YEAR, -offset);
        return new SimpleDateFormat("yyyy-MM-dd", Locale.US).format(c.getTime());
    }

    static synchronized JSONObject load(Context c) {
        try { return new JSONObject(Store.sp(c).getString("streaks", "{}")); } catch (Exception e) { return new JSONObject(); }
    }

    // 0 none, 1 done, 2 rest day (gym only, keeps the streak)
    static int state(JSONObject all, String h, String d) {
        JSONObject o = all.optJSONObject(h);
        return o == null ? 0 : o.optInt(d, 0);
    }

    static synchronized void set(Context c, String h, String d, int st) {
        try {
            JSONObject all = load(c);
            JSONObject o = all.optJSONObject(h);
            if (o == null) { o = new JSONObject(); all.put(h, o); }
            if (st == 0) o.remove(d); else o.put(d, st);
            // keep about 120 days
            String cutoff = day(120);
            java.util.Iterator<String> it = o.keys();
            java.util.ArrayList<String> del = new java.util.ArrayList<String>();
            while (it.hasNext()) { String k = it.next(); if (k.compareTo(cutoff) < 0) del.add(k); }
            for (String k : del) o.remove(k);
            Store.sp(c).edit().putString("streaks", all.toString()).apply();
        } catch (Exception ignored) {}
    }

    static int streak(JSONObject all, String h) {
        int start = state(all, h, day(0)) > 0 ? 0 : 1;
        int n = 0;
        for (int i = start; i < 120; i++) { if (state(all, h, day(i)) > 0) n++; else break; }
        return n;
    }

    static boolean brokeYesterday(JSONObject all, String h) {
        if (state(all, h, day(0)) > 0 || state(all, h, day(1)) > 0) return false;
        for (int i = 2; i < 10; i++) if (state(all, h, day(i)) > 0) return true;
        return false;
    }

    static int week(JSONObject all, String h) {
        int n = 0;
        for (int i = 0; i < 7; i++) if (state(all, h, day(i)) == 1) n++;
        return n;
    }

    static int pendingToday(JSONObject all) {
        int n = 0;
        for (String k : KEYS) if (state(all, k, day(0)) == 0) n++;
        return n;
    }

    static String gentle(JSONObject all, int hi) {
        String h = KEYS[hi];
        int n = streak(all, h);
        if (brokeYesterday(all, h)) return "السلسلة انقطعت، وهاد عادي. ابدأ من جديد اليوم، يوم واحد بيكفي.";
        if (n == 0) return "ابدأ اليوم. خطوة صغيرة بتبني سلسلة.";
        if (n < 3) return "بداية حلوة. كمّل بكرا كمان.";
        if (n < 7) return "ماشي صح، " + n + " أيام ورا بعض. ما تكسرها.";
        if (n < 30) return "ما شاء الله، " + n + " يوم. هاي عادة صارت إلك.";
        return n + " يوم! التزام حقيقي، الله يثبتك.";
    }

    static String todaySummary(JSONObject all) {
        StringBuilder b = new StringBuilder("عادات اليوم:");
        for (int i = 0; i < KEYS.length; i++) {
            int s = state(all, KEYS[i], day(0));
            b.append("\n").append(s == 1 ? "\u2705 " : s == 2 ? "\uD83D\uDECC " : "\u2B1C ").append(NAMES[i]).append(" (سلسلة ").append(streak(all, KEYS[i])).append(")");
        }
        return b.toString();
    }

    static String weekSummary(JSONObject all) {
        StringBuilder b = new StringBuilder("ملخص الأسبوع:");
        for (int i = 0; i < KEYS.length; i++)
            b.append("\n").append(NAMES[i]).append(": ").append(week(all, KEYS[i])).append("/7 (سلسلة ").append(streak(all, KEYS[i])).append(")");
        return b.toString();
    }
}
