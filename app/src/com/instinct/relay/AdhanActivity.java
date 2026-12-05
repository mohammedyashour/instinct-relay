package com.instinct.relay;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * Full-screen adhan page over the lock screen. Layout: our own mosque icon, prayer name, time, Arabic | English switch,
 * one short Quran verse or hadith with its exact source and a copy button, and a Dismiss button. Emerald palette from Ui.
 * Language: the user's last choice on this screen, else English if the phone language is English, else Arabic.
 */
public class AdhanActivity extends Activity {
    private static final String[] EN = {"Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"};
    private final Handler h = new Handler(Looper.getMainLooper());
    private boolean ar = true;
    private int idx = -1;
    private LinearLayout root;
    private TextView clock, title, subtitle, kind, body, source, langAr, langEn, stop;
    private AdhanTexts.T text;
    private final Runnable tick = new Runnable() {
        @Override public void run() {
            clock.setText(timeText());
            if (!Adhan.adhanActive) { finish(); return; }
            h.postDelayed(this, 1000);
        }
    };

    private String timeText() {
        String s = new SimpleDateFormat("h:mm a", Locale.US).format(new Date());
        return ar ? s.replace("AM", "ص").replace("PM", "م") : s;
    }

    /** Draws a small mosque (dome, two minarets, crescent). Our own shape, not the reference icon. */
    private static final class Icon extends View {
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        Icon(Context c) { super(c); }
        @Override protected void onDraw(Canvas cv) {
            float w = getWidth(), hh = getHeight();
            p.setStyle(Paint.Style.FILL);
            p.setColor(Color.rgb(159, 232, 198));
            // crescent
            Path moon = new Path();
            moon.addCircle(w * 0.5f, hh * 0.13f, w * 0.085f, Path.Direction.CW);
            Path cut = new Path();
            cut.addCircle(w * 0.5f + w * 0.04f, hh * 0.115f, w * 0.075f, Path.Direction.CW);
            moon.op(cut, Path.Op.DIFFERENCE);
            cv.drawPath(moon, p);
            // dome
            p.setColor(Color.rgb(214, 249, 232));
            cv.drawArc(new RectF(w * 0.27f, hh * 0.24f, w * 0.73f, hh * 0.24f + w * 0.46f), 180, 180, true, p);
            cv.drawRect(w * 0.27f, hh * 0.24f + w * 0.23f, w * 0.73f, hh * 0.86f, p);
            // door
            p.setColor(Color.rgb(11, 79, 62));
            Path door = new Path();
            door.addRoundRect(new RectF(w * 0.44f, hh * 0.58f, w * 0.56f, hh * 0.86f), w * 0.06f, w * 0.06f, Path.Direction.CW);
            cv.drawPath(door, p);
            // minarets
            p.setColor(Color.rgb(159, 232, 198));
            cv.drawRect(w * 0.12f, hh * 0.40f, w * 0.20f, hh * 0.86f, p);
            cv.drawRect(w * 0.80f, hh * 0.40f, w * 0.88f, hh * 0.86f, p);
            cv.drawArc(new RectF(w * 0.115f, hh * 0.33f, w * 0.205f, hh * 0.33f + w * 0.09f), 180, 180, true, p);
            cv.drawArc(new RectF(w * 0.795f, hh * 0.33f, w * 0.885f, hh * 0.33f + w * 0.09f), 180, 180, true, p);
            // base
            cv.drawRect(w * 0.06f, hh * 0.86f, w * 0.94f, hh * 0.92f, p);
        }
    }

    /** Copy glyph: two overlapping rounded squares. */
    private static final class CopyIcon extends View {
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        CopyIcon(Context c) { super(c); }
        @Override protected void onDraw(Canvas cv) {
            float w = getWidth();
            p.setStyle(Paint.Style.STROKE);
            p.setStrokeWidth(w * 0.08f);
            p.setColor(Color.rgb(194, 224, 211));
            cv.drawRoundRect(new RectF(w * 0.30f, w * 0.12f, w * 0.84f, w * 0.68f), w * 0.08f, w * 0.08f, p);
            cv.drawRoundRect(new RectF(w * 0.14f, w * 0.30f, w * 0.68f, w * 0.88f), w * 0.08f, w * 0.08f, p);
        }
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true); }
        else getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON | WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD);
        getWindow().setStatusBarColor(Color.rgb(6, 36, 29));
        getWindow().setNavigationBarColor(Color.rgb(7, 32, 27));
        idx = Adhan.adhanIdx;
        text = AdhanTexts.pick(idx);
        String saved = Adhan.s(this).getString("adhanLang", "");
        if ("en".equals(saved)) ar = false;
        else if ("ar".equals(saved)) ar = true;
        else ar = !"en".equals(Locale.getDefault().getLanguage());

        root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER_HORIZONTAL);
        root.setBackground(new android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                new int[]{Color.rgb(11, 79, 62), Color.rgb(8, 52, 41), Color.rgb(5, 24, 20)}));
        int p = Ui.dp(this, 24);
        root.setPadding(p, Ui.dp(this, 56), p, Ui.dp(this, 28));

        Icon icon = new Icon(this);
        root.addView(icon, new LinearLayout.LayoutParams(Ui.dp(this, 150), Ui.dp(this, 150)));

        title = new TextView(this);
        title.setTextColor(Color.WHITE);
        title.setTextSize(34);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setGravity(Gravity.CENTER);
        title.setPadding(0, Ui.dp(this, 22), 0, 0);
        root.addView(title);

        subtitle = new TextView(this);
        subtitle.setTextColor(Color.rgb(159, 232, 198));
        subtitle.setTextSize(14);
        subtitle.setGravity(Gravity.CENTER);
        root.addView(subtitle);

        clock = new TextView(this);
        clock.setTextColor(Color.WHITE);
        clock.setTextSize(44);
        clock.setTypeface(Typeface.create("sans-serif-light", Typeface.BOLD));
        clock.setGravity(Gravity.CENTER);
        clock.setPadding(0, Ui.dp(this, 10), 0, Ui.dp(this, 14));
        root.addView(clock);

        LinearLayout langs = new LinearLayout(this);
        langs.setOrientation(LinearLayout.HORIZONTAL);
        langs.setGravity(Gravity.CENTER);
        langAr = langView("العربية", true);
        TextView sep = new TextView(this); sep.setText("  |  "); sep.setTextColor(Color.rgb(194, 224, 211)); sep.setTextSize(15);
        langEn = langView("English", false);
        langs.addView(langAr); langs.addView(sep); langs.addView(langEn);
        root.addView(langs);

        kind = new TextView(this);
        kind.setTextColor(Color.rgb(214, 249, 232));
        kind.setTextSize(15);
        kind.setGravity(Gravity.CENTER);
        kind.setPadding(0, Ui.dp(this, 22), 0, Ui.dp(this, 6));
        root.addView(kind);

        body = new TextView(this);
        body.setTextColor(Color.WHITE);
        body.setTextSize(19);
        body.setGravity(Gravity.CENTER);
        body.setLineSpacing(0, 1.3f);
        root.addView(body);

        LinearLayout srcRow = new LinearLayout(this);
        srcRow.setOrientation(LinearLayout.HORIZONTAL);
        srcRow.setGravity(Gravity.CENTER);
        srcRow.setPadding(0, Ui.dp(this, 16), 0, 0);
        source = new TextView(this);
        source.setTextColor(Color.rgb(194, 224, 211));
        source.setTextSize(14);
        source.setGravity(Gravity.CENTER);
        srcRow.addView(source, new LinearLayout.LayoutParams(0, -2, 1f));
        CopyIcon cp = new CopyIcon(this);
        cp.setContentDescription("copy");
        cp.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { copy(); } });
        srcRow.addView(cp, new LinearLayout.LayoutParams(Ui.dp(this, 30), Ui.dp(this, 30)));
        root.addView(srcRow);

        View spacer = new View(this);
        root.addView(spacer, new LinearLayout.LayoutParams(1, 0, 1f));

        stop = new TextView(this);
        stop.setTextSize(18);
        stop.setTypeface(Typeface.DEFAULT_BOLD);
        stop.setTextColor(Color.rgb(7, 57, 48));
        stop.setGravity(Gravity.CENTER);
        stop.setBackground(Ui.rounded(Color.WHITE, 28, this));
        stop.setElevation(Ui.dp(this, 6));
        stop.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { Adhan.stop(AdhanActivity.this); finish(); }
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(Ui.dp(this, 180), Ui.dp(this, 56));
        root.addView(stop, lp);

        setContentView(root);
        render();
        tick.run();
    }

    private TextView langView(String label, final boolean toAr) {
        TextView t = new TextView(this);
        t.setText(label);
        t.setTextSize(15);
        t.setTextColor(Color.WHITE);
        t.setPadding(Ui.dp(this, 6), Ui.dp(this, 8), Ui.dp(this, 6), Ui.dp(this, 8));
        t.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            ar = toAr;
            Adhan.s(AdhanActivity.this).edit().putString("adhanLang", toAr ? "ar" : "en").apply();
            render();
        } });
        return t;
    }

    private void render() {
        root.setLayoutDirection(ar ? View.LAYOUT_DIRECTION_RTL : View.LAYOUT_DIRECTION_LTR);
        String nm = idx >= 0 && idx < EN.length ? (ar ? Prayer.NAMES[idx] : EN[idx]) : (ar ? "الأذان" : "Adhan");
        title.setText(nm);
        subtitle.setText(ar ? "حان الآن موعد الأذان" : "It is time for the adhan");
        clock.setText(timeText());
        langAr.setPaintFlags(ar ? langAr.getPaintFlags() | Paint.UNDERLINE_TEXT_FLAG : langAr.getPaintFlags() & ~Paint.UNDERLINE_TEXT_FLAG);
        langEn.setPaintFlags(!ar ? langEn.getPaintFlags() | Paint.UNDERLINE_TEXT_FLAG : langEn.getPaintFlags() & ~Paint.UNDERLINE_TEXT_FLAG);
        langAr.setAlpha(ar ? 1f : 0.6f);
        langEn.setAlpha(ar ? 0.6f : 1f);
        if (text.hadith) kind.setText(ar ? "قال رسول الله ﷺ:" : "The Prophet ﷺ said:");
        else kind.setText(ar ? "قال الله تعالى:" : "Allah says:");
        body.setText(ar ? (text.hadith ? "«" + text.ar + "»" : "﴿" + text.ar + "﴾") : "\u201C" + text.en + "\u201D");
        source.setText(ar ? text.srcAr : text.srcEn);
        stop.setText(ar ? "إيقاف" : "Dismiss");
    }

    private void copy() {
        try {
            String s = (ar ? text.ar + "\n" + text.srcAr : text.en + "\n" + text.srcEn);
            ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("adhan", s));
            Toast.makeText(this, ar ? "تم النسخ" : "Copied", Toast.LENGTH_SHORT).show();
        } catch (Throwable ignored) {}
    }

    @Override protected void onDestroy() { h.removeCallbacksAndMessages(null); super.onDestroy(); }
}
