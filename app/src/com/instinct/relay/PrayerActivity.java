package com.instinct.relay;

import android.app.Activity;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.os.Handler;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.util.Calendar;
import java.util.Locale;

/** Full prayer page: next prayer with a live countdown, all times, night thirds, Hijri date (only if the optional online refresh is on), source and method. */
public class PrayerActivity extends Activity {
    private final Handler h = new Handler();
    private TextView nextName, nextTime, countdown, hijriChip, srcChip;
    private double[] t, tomorrow; private Calendar today; private int city;
    private long nextAt; private String nextLabel;
    private final Runnable tick = new Runnable() { @Override public void run() { updateCountdown(); h.postDelayed(this, 1000); } };

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        SharedPreferences ss = getSharedPreferences("settings", MODE_PRIVATE);
        city = Math.min(Math.max(ss.getInt("city", 0), 0), Prayer.CITY.length - 1);
        today = Calendar.getInstance();
        t = Prayer.times(this, Prayer.CITY[city][0], Prayer.CITY[city][1], today);
        Calendar tm = (Calendar) today.clone(); tm.add(Calendar.DAY_OF_MONTH, 1);
        tomorrow = Prayer.times(this, Prayer.CITY[city][0], Prayer.CITY[city][1], tm);
        // next prayer: Fajr, Dhuhr, Asr, Maghrib, Isha today, else tomorrow's Fajr
        int[] idx = {0, 2, 3, 4, 5}; long now = System.currentTimeMillis(); nextAt = 0; nextLabel = "";
        for (int k = 0; k < 5; k++) { long at = Prayer.toMillis(today, t[idx[k]]); if (at > now) { nextAt = at; nextLabel = Prayer.NAMES[idx[k]]; break; } }
        int nextIdx = -1;
        for (int k = 0; k < 5; k++) if (Prayer.NAMES[idx[k]].equals(nextLabel)) nextIdx = idx[k];
        if (nextAt == 0) { nextAt = Prayer.toMillis(tm, tomorrow[0]); nextLabel = "الفجر (بكرا)"; }

        ScrollView sv = new ScrollView(this); sv.setBackgroundColor(Ui.BG); sv.setFillViewport(true);
        LinearLayout root = new LinearLayout(this); root.setOrientation(LinearLayout.VERTICAL);
        sv.addView(root);
        LinearLayout head = new LinearLayout(this); head.setOrientation(LinearLayout.VERTICAL); head.setGravity(Gravity.CENTER_HORIZONTAL);
        float rr = Ui.dp(this, 28);
        GradientDrawable hg = new GradientDrawable(GradientDrawable.Orientation.TL_BR, new int[]{Ui.PRIMARY_DARK, Ui.PRIMARY});
        hg.setCornerRadii(new float[]{0, 0, 0, 0, rr, rr, rr, rr}); head.setBackground(hg);
        head.setPadding(Ui.dp(this, 16), Ui.dp(this, 40), Ui.dp(this, 16), Ui.dp(this, 22));
        TextView ttl = Ui.title(this, "أوقات الصلاة", 22, Color.WHITE); ttl.setGravity(Gravity.CENTER); head.addView(ttl);
        TextView city_ = new TextView(this); city_.setText(Prayer.CITY_NAMES[city]); city_.setTextSize(13); city_.setTextColor(Color.rgb(203, 231, 215)); city_.setGravity(Gravity.CENTER); head.addView(city_);
        TextView lab = new TextView(this); lab.setText("الصلاة القادمة"); lab.setTextSize(13); lab.setTextColor(Color.rgb(170, 214, 191)); lab.setGravity(Gravity.CENTER); lab.setPadding(0, Ui.dp(this, 14), 0, 0); head.addView(lab);
        nextName = Ui.title(this, nextLabel, 32, Color.WHITE); nextName.setGravity(Gravity.CENTER); head.addView(nextName);
        nextTime = Ui.title(this, Prayer.fmt(nextAtHour()), 44, Color.WHITE); nextTime.setGravity(Gravity.CENTER); nextTime.setMaxLines(1); nextTime.setAutoSizeTextTypeUniformWithConfiguration(26, 44, 1, android.util.TypedValue.COMPLEX_UNIT_SP); nextTime.setTextDirection(View.TEXT_DIRECTION_LTR); head.addView(nextTime);
        countdown = new TextView(this); countdown.setTextSize(15); countdown.setTextColor(Color.WHITE); countdown.setGravity(Gravity.CENTER); countdown.setTextDirection(View.TEXT_DIRECTION_LTR);
        countdown.setBackground(Ui.rounded(0x33FFFFFF, 20, this)); countdown.setPadding(Ui.dp(this, 16), Ui.dp(this, 6), Ui.dp(this, 16), Ui.dp(this, 6));
        LinearLayout.LayoutParams cl = new LinearLayout.LayoutParams(-2, -2); cl.topMargin = Ui.dp(this, 10); head.addView(countdown, cl);
        LinearLayout chips = new LinearLayout(this); chips.setOrientation(LinearLayout.HORIZONTAL); chips.setGravity(Gravity.CENTER); chips.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        hijriChip = chip("التاريخ الهجري: بدون إنترنت"); srcChip = chip(sourceText());
        LinearLayout.LayoutParams cp = new LinearLayout.LayoutParams(-2, -2); cp.setMargins(Ui.dp(this, 4), Ui.dp(this, 12), Ui.dp(this, 4), 0);
        chips.addView(srcChip, cp); chips.addView(hijriChip, cp); head.addView(chips);
        root.addView(head, new LinearLayout.LayoutParams(-1, -2));

        LinearLayout card = Ui.card(this);
        int[] rows = {0, 1, 2, 3, 4, 5};
        for (int i : rows) {
            boolean isNext = i == nextIdx;
            card.addView(row(Prayer.NAMES[i], Prayer.fmt(t[i]), isNext));
        }
        double[] nt = Prayer.nightThirds(t[4], tomorrow[0]);
        card.addView(row("منتصف الليل (تقريبي)", Prayer.fmt(nt[1]), false));
        card.addView(row("الثلث الأخير من الليل (تقريبي)", Prayer.fmt(nt[0]), false));
        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(-1, -2); cardLp.setMargins(Ui.dp(this, 16), Ui.dp(this, 16), Ui.dp(this, 16), 0);
        root.addView(card, cardLp);

        LinearLayout info = Ui.card(this);
        info.addView(Ui.label(this, "طريقة الحساب: " + Prayer.METHOD_NAMES[Prayer.method(this)] + ". الأوقات تقريبية، قارنها مع مسجدك. تغيير الطريقة والمدينة والتنبيهات من الإعدادات."));
        info.addView(Ui.label(this, "الحساب على الجوال بدون إنترنت. التاريخ الهجري من AlAdhan.com بيظهر بس إذا فعّلت تحسين الإنترنت بإعدادات الصلاة (مطفي افتراضياً، وبيشوف AlAdhan عنوان الـ IP تبعك). مش له علاقة بالذكاء الأوفلاين."));
        LinearLayout.LayoutParams il = new LinearLayout.LayoutParams(-1, -2); il.setMargins(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 24));
        root.addView(info, il);
        Ui.rtl(root);
        setContentView(sv);

        final android.content.Context app = getApplicationContext(); final double la = Prayer.CITY[city][0], lo = Prayer.CITY[city][1]; final Calendar cd = today;
        new Thread(new Runnable() { @Override public void run() {
            try {
                org.json.JSONObject d = PrayerNet.day(app, la, lo, cd);
                final String hj = d == null ? null : PrayerNet.hijri(d);
                if (hj != null) runOnUiThread(new Runnable() { @Override public void run() { hijriChip.setText(hj); srcChip.setText("مخزّن من AlAdhan.com"); } });
            } catch (Throwable ignored) {}
        } }).start();
    }

    private double nextAtHour() { Calendar c = Calendar.getInstance(); c.setTimeInMillis(nextAt); return c.get(Calendar.HOUR_OF_DAY) + c.get(Calendar.MINUTE) / 60.0; }

    private String sourceText() { return PrayerNet.enabled(this) ? "حساب على الجوال (تحسين الإنترنت شغال)" : "حساب على الجوال"; }

    private TextView chip(String s) {
        TextView c = new TextView(this); c.setText(s); c.setTextSize(12); c.setTextColor(Color.WHITE);
        c.setBackground(Ui.rounded(0x33FFFFFF, 16, this)); c.setPadding(Ui.dp(this, 12), Ui.dp(this, 5), Ui.dp(this, 12), Ui.dp(this, 5)); return c;
    }

    private View row(String name, String time, boolean highlight) {
        LinearLayout r = new LinearLayout(this); r.setOrientation(LinearLayout.HORIZONTAL); r.setLayoutDirection(View.LAYOUT_DIRECTION_RTL); r.setGravity(Gravity.CENTER_VERTICAL);
        r.setMinimumHeight(Ui.dp(this, 52)); r.setPadding(Ui.dp(this, 12), 0, Ui.dp(this, 12), 0);
        if (highlight) r.setBackground(Ui.rounded(Color.rgb(225, 242, 233), 14, this));
        TextView n = new TextView(this); n.setText(name); n.setTextSize(15.5f); n.setTextColor(Ui.TEXT); n.setTypeface(highlight ? android.graphics.Typeface.DEFAULT_BOLD : android.graphics.Typeface.DEFAULT);
        TextView v = new TextView(this); v.setText(time); v.setTextSize(16); v.setTextColor(highlight ? Ui.PRIMARY_DARK : Ui.TEXT); v.setTypeface(android.graphics.Typeface.DEFAULT_BOLD); v.setTextDirection(View.TEXT_DIRECTION_LTR);
        r.addView(n, new LinearLayout.LayoutParams(0, -2, 1f)); r.addView(v);
        return r;
    }

    private void updateCountdown() {
        long left = nextAt - System.currentTimeMillis();
        if (left <= 0) { recreate(); return; }
        long s = left / 1000;
        countdown.setText(String.format(Locale.ENGLISH, "باقي %02d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60));
    }

    @Override protected void onResume() { super.onResume(); h.post(tick); }
    @Override protected void onPause() { super.onPause(); h.removeCallbacks(tick); }
}
