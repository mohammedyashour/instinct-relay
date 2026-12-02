package com.instinct.relay;

import android.app.Activity;
import android.graphics.Color;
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
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** Full-screen alarm page, shown over the lock screen while the alarm rings. */
public class AlarmActivity extends Activity {
    private final Handler h = new Handler(Looper.getMainLooper());
    private TextView clock;
    private final Runnable tick = new Runnable() {
        @Override public void run() {
            clock.setText(new SimpleDateFormat("HH:mm", Locale.US).format(new Date()));
            if (!PollService.alarmActive) { finish(); return; }
            h.postDelayed(this, 1000);
        }
    };

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true); }
        else getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON | WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD);
        getWindow().setStatusBarColor(Color.rgb(7, 48, 42));
        getWindow().setNavigationBarColor(Color.rgb(7, 48, 42));
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setBackground(new android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                new int[]{Color.rgb(7, 48, 42), Color.rgb(11, 64, 54), Color.rgb(8, 38, 35)}));
        root.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        int p = Ui.dp(this, 28);
        root.setPadding(p, p, p, p);
        TextView title = new TextView(this);
        title.setText(PollService.alarmReason);
        title.setTextColor(Color.rgb(160, 230, 200));
        title.setTextSize(18);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setGravity(Gravity.CENTER);
        title.setPadding(Ui.dp(this, 18), Ui.dp(this, 10), Ui.dp(this, 18), Ui.dp(this, 10));
        title.setBackground(Ui.rounded(0x2222D69B, 18, this));
        root.addView(title);
        clock = new TextView(this);
        clock.setTextColor(Color.WHITE);
        clock.setTextSize(82);
        clock.setTypeface(Typeface.DEFAULT_BOLD);
        clock.setGravity(Gravity.CENTER);
        clock.setLetterSpacing(-0.035f);
        clock.setPadding(0, Ui.dp(this, 24), 0, Ui.dp(this, 8));
        root.addView(clock);
        TextView sub = new TextView(this);
        sub.setText("اضغط إيقاف لإسكات الجوال");
        sub.setTextColor(Color.rgb(200, 220, 212));
        sub.setTextSize(15);
        sub.setGravity(Gravity.CENTER);
        root.addView(sub);
        TextView stop = new TextView(this);
        stop.setText("إيقاف");
        stop.setTextSize(22);
        stop.setTypeface(Typeface.DEFAULT_BOLD);
        stop.setTextColor(Color.rgb(7, 48, 42));
        stop.setGravity(Gravity.CENTER);
        stop.setBackground(Ui.rounded(Color.WHITE, 40, this));
        stop.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { PollService.stopAll(); finish(); }
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, Ui.dp(this, 72));
        lp.topMargin = Ui.dp(this, 52);
        root.addView(stop, lp);
        setContentView(root);
        tick.run();
    }

    @Override protected void onDestroy() { h.removeCallbacksAndMessages(null); super.onDestroy(); }
}

