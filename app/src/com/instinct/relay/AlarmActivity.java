package com.instinct.relay;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** Full-screen alarm page, shown over the lock screen while the alarm rings. */
public class AlarmActivity extends Activity {
    private final Handler h = new Handler(Looper.getMainLooper());
    private TextView clock;
    private TextView emergency;
    private long presentedFajrStart;
    private final Runnable tick = new Runnable() {
        @Override public void run() {
            clock.setText(new SimpleDateFormat("HH:mm", Locale.US).format(new Date()));
            if (!PollService.alarmActive) { finish(); return; }
            if (emergency != null && emergency.getVisibility() != View.VISIBLE && Adhan.emergencyAvailable()) {
                emergency.setVisibility(View.VISIBLE);
            }
            h.postDelayed(this, 1000);
        }
    };

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        final boolean fajr = Adhan.fajrActive;
        presentedFajrStart = fajr ? Adhan.fajrStartedAt : 0;
        final FajrChallengeRules.Placement placement = fajr ? new FajrChallengeRules.Placement(Adhan.fajrLayoutSlot) : null;
        final boolean largeText = getResources().getConfiguration().fontScale > 1.4f;
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true); }
        else getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON | WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD);
        getWindow().setStatusBarColor(Ui.PRIMARY_DARK);
        getWindow().setNavigationBarColor(Ui.PRIMARY_DARK);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(fajr ? Gravity.TOP | Gravity.CENTER_HORIZONTAL : Gravity.CENTER);
        root.setBackground(new android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                new int[]{Color.rgb(6, 36, 29), Color.rgb(11, 79, 62), Color.rgb(7, 32, 27)}));
        root.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        int p = Ui.dp(this, 28);
        root.setPadding(p, p, p, p);

        TextView brand = new TextView(this);
        brand.setText("Instinct Relay · منبه");
        brand.setTextColor(Color.rgb(159, 232, 198));
        brand.setTextSize(12);
        brand.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        brand.setGravity(Gravity.CENTER);
        brand.setPadding(0, 0, 0, Ui.dp(this, 14));
        root.addView(brand);

        TextView title = new TextView(this);
        title.setText(PollService.alarmReason);
        title.setTextColor(Color.rgb(214, 249, 232));
        title.setTextSize(18);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setGravity(Gravity.CENTER);
        title.setPadding(Ui.dp(this, 20), Ui.dp(this, 11), Ui.dp(this, 20), Ui.dp(this, 11));
        android.graphics.drawable.GradientDrawable pill = Ui.rounded(0x283FE0AB, 24, this);
        pill.setStroke(Ui.dp(this, 1), 0x449DF5C6);
        title.setBackground(pill);
        root.addView(title);

        clock = new TextView(this);
        clock.setTextColor(Color.WHITE);
        clock.setTextSize(64);
        clock.setSingleLine(true);
        clock.setAutoSizeTextTypeUniformWithConfiguration(32, 64, 2, android.util.TypedValue.COMPLEX_UNIT_SP);
        clock.setTypeface(Typeface.create("sans-serif-light", Typeface.BOLD));
        clock.setGravity(Gravity.CENTER);
        clock.setLetterSpacing(-0.04f);
        clock.setPadding(0, Ui.dp(this, 26), 0, Ui.dp(this, 8));
        root.addView(clock, new LinearLayout.LayoutParams(-1, Ui.dp(this, 105)));

        final boolean ch = Adhan.challengeOn();
        TextView sub = new TextView(this);
        sub.setText(ch ? "حلّ التحدي لإيقاف المنبه" : "اضغط إيقاف لإسكات المنبه");
        sub.setTextColor(Color.rgb(194, 224, 211));
        sub.setTextSize(15);
        sub.setGravity(Gravity.CENTER);
        root.addView(sub);

        if (ch) {
            final AlarmChallenge.Done dismiss = () -> { PollService.stopAll(); finish(); };
            String kind = Adhan.challenge;
            View chosen = AlarmChallenge.build(this, kind, Adhan.level, dismiss);
            final View panel = chosen != null ? chosen : AlarmChallenge.build(this, "math", Adhan.level, dismiss);
            LinearLayout.LayoutParams pl = new LinearLayout.LayoutParams(-1, -2);
            place(pl, placement, 22, largeText);
            root.addView(panel, pl);
            if (AlarmChallenge.offersMathFallback(kind)) {
                Button fallback = new Button(this);
                fallback.setText("استخدم المسائل الحسابية بدلًا من هذا التحدي");
                fallback.setAllCaps(false);
                fallback.setTextColor(Color.WHITE);
                fallback.setBackground(Ui.rounded(0x3357C9A3, 20, this));
                fallback.setOnClickListener(v -> {
                    int index = root.indexOfChild(panel);
                    root.removeView(panel);
                    View math = AlarmChallenge.build(this, "math", Adhan.level, dismiss);
                    root.addView(math, index, pl);
                    root.removeView(fallback);
                    math.announceForAccessibility("تحدّي المسائل الحسابية");
                });
                LinearLayout.LayoutParams fl = new LinearLayout.LayoutParams(-1, -2);
                place(fl, placement, 18, largeText, false);
                root.addView(fallback, fl);
            }
            // Never lock the user out. The emergency stop appears after 10 minutes of ringing.
            final Button em = new Button(this);
            em.setAllCaps(false);
            em.setText("إيقاف طارئ");
            em.setTextSize(16); em.setTextColor(Color.WHITE); em.setGravity(Gravity.CENTER);
            em.setBackground(Ui.rounded(0x55FFFFFF, 20, this));
            em.setVisibility(View.GONE);
            em.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { PollService.stopAll(); finish(); } });
            emergency = em;
        } else {
            Button stop = new Button(this);
            stop.setAllCaps(false);
            stop.setText("إيقاف المنبه");
            stop.setTextSize(20);
            stop.setTypeface(Typeface.DEFAULT_BOLD);
            stop.setTextColor(Color.rgb(7, 57, 48));
            stop.setGravity(Gravity.CENTER);
            stop.setBackground(Ui.rounded(Color.WHITE, 28, this));
            stop.setElevation(Ui.dp(this, 6));
            stop.setOnClickListener(new View.OnClickListener() {
                @Override public void onClick(View v) { PollService.stopAll(); finish(); }
            });
            stop.setMinimumHeight(Ui.dp(this, 68));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2);
            place(lp, placement, 56, largeText);
            root.addView(stop, lp);
        }
        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.setBackgroundColor(Ui.PRIMARY_DARK);
        scroll.addView(root, new ScrollView.LayoutParams(-1, -2));
        if (emergency == null) setContentView(scroll);
        else {
            LinearLayout shell = new LinearLayout(this);
            shell.setOrientation(LinearLayout.VERTICAL);
            shell.setBackgroundColor(Ui.PRIMARY_DARK);
            shell.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1f));
            // The safety control is deliberately outside the shuffled/scrollable region.
            LinearLayout.LayoutParams footer = new LinearLayout.LayoutParams(-1, -2);
            footer.setMargins(p, Ui.dp(this, 8), p, Ui.dp(this, 12));
            shell.addView(emergency, footer);
            setContentView(shell);
        }
        tick.run();
    }

    private void place(LinearLayout.LayoutParams lp, FajrChallengeRules.Placement placement,
                       int normalTopDp, boolean largeText) {
        place(lp, placement, normalTopDp, largeText, true);
    }

    private void place(LinearLayout.LayoutParams lp, FajrChallengeRules.Placement placement,
                       int normalTopDp, boolean largeText, boolean firstControl) {
        lp.topMargin = Ui.dp(this, placement != null && firstControl ? placement.topDp : normalTopDp);
        if (placement != null && !largeText) {
            lp.leftMargin = Ui.dp(this, placement.leftDp);
            lp.rightMargin = Ui.dp(this, placement.rightDp);
        }
    }

    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        long currentFajrStart = Adhan.fajrActive ? Adhan.fajrStartedAt : 0;
        if (currentFajrStart != presentedFajrStart) recreate();
    }

    @Override protected void onDestroy() { h.removeCallbacksAndMessages(null); super.onDestroy(); }
}
