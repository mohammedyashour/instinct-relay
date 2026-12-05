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

/** Full-screen adhan page, shown over the lock screen while the adhan plays (like the alarm screen). */
public class AdhanActivity extends Activity {
    private final Handler h = new Handler(Looper.getMainLooper());
    private TextView clock;
    private final Runnable tick = new Runnable() {
        @Override public void run() {
            clock.setText(new SimpleDateFormat("HH:mm", Locale.US).format(new Date()));
            if (!Adhan.adhanActive) { finish(); return; }
            h.postDelayed(this, 1000);
        }
    };

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true); }
        else getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON | WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD);
        getWindow().setStatusBarColor(Ui.PRIMARY_DARK);
        getWindow().setNavigationBarColor(Ui.PRIMARY_DARK);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setBackground(new android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                new int[]{Color.rgb(6, 36, 29), Color.rgb(11, 79, 62), Color.rgb(7, 32, 27)}));
        root.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        int p = Ui.dp(this, 28);
        root.setPadding(p, p, p, p);

        TextView brand = new TextView(this);
        brand.setText("Instinct Relay · أذان");
        brand.setTextColor(Color.rgb(159, 232, 198));
        brand.setTextSize(12);
        brand.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        brand.setGravity(Gravity.CENTER);
        brand.setPadding(0, 0, 0, Ui.dp(this, 14));
        root.addView(brand);

        TextView title = new TextView(this);
        title.setText(Adhan.adhanName.isEmpty() ? "حان الآن موعد الأذان" : "أذان " + Adhan.adhanName);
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
        clock.setTextSize(84);
        clock.setTypeface(Typeface.create("sans-serif-light", Typeface.BOLD));
        clock.setGravity(Gravity.CENTER);
        clock.setLetterSpacing(-0.04f);
        clock.setPadding(0, Ui.dp(this, 26), 0, Ui.dp(this, 8));
        root.addView(clock);

        TextView sub = new TextView(this);
        sub.setText("اضغط إيقاف لإسكات الأذان");
        sub.setTextColor(Color.rgb(194, 224, 211));
        sub.setTextSize(15);
        sub.setGravity(Gravity.CENTER);
        root.addView(sub);

        TextView stop = new TextView(this);
        stop.setText("إيقاف الأذان");
        stop.setTextSize(20);
        stop.setTypeface(Typeface.DEFAULT_BOLD);
        stop.setTextColor(Color.rgb(7, 57, 48));
        stop.setGravity(Gravity.CENTER);
        stop.setBackground(Ui.rounded(Color.WHITE, 28, this));
        stop.setElevation(Ui.dp(this, 6));
        stop.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { Adhan.stop(AdhanActivity.this); finish(); }
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, Ui.dp(this, 68));
        lp.topMargin = Ui.dp(this, 56);
        root.addView(stop, lp);

        setContentView(root);
        tick.run();
    }

    @Override protected void onDestroy() { h.removeCallbacksAndMessages(null); super.onDestroy(); }
}
