package com.instinct.relay;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Color;
import android.os.Bundle;
import android.os.Handler;
import android.view.Gravity;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

public class SplashActivity extends Activity {
    private final Handler handler = new Handler();
    private final Runnable openApp = new Runnable() {
        @Override public void run() {
            if (isFinishing()) return;
            startActivity(new Intent(SplashActivity.this, MainActivity.class));
            finish();
            overridePendingTransition(android.R.anim.fade_in, android.R.anim.fade_out);
        }
    };

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().setStatusBarColor(Color.rgb(7, 48, 42));
        getWindow().setNavigationBarColor(Color.rgb(7, 48, 42));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setBackgroundColor(Color.rgb(7, 48, 42));
        root.setPadding(dp(28), dp(24), dp(28), dp(24));

        ImageView mark = new ImageView(this);
        mark.setImageResource(com.instinct.relay.R.drawable.brand_mark);
        mark.setScaleType(ImageView.ScaleType.FIT_CENTER);
        root.addView(mark, new LinearLayout.LayoutParams(dp(176), dp(176)));

        TextView title = new TextView(this);
        title.setText("Instinct Relay");
        title.setTextColor(Color.WHITE);
        title.setTextSize(25);
        title.setTypeface(android.graphics.Typeface.create("sans-serif", android.graphics.Typeface.BOLD));
        title.setGravity(Gravity.CENTER);
        LinearLayout.LayoutParams titleLp = new LinearLayout.LayoutParams(-1, -2);
        titleLp.topMargin = dp(22);
        root.addView(title, titleLp);

        TextView subtitle = new TextView(this);
        subtitle.setText("ذكاءٌ يفهمك… واتصالٌ يرافقك");
        subtitle.setTextColor(Color.rgb(166, 207, 192));
        subtitle.setTextSize(14);
        subtitle.setGravity(Gravity.CENTER);
        LinearLayout.LayoutParams subLp = new LinearLayout.LayoutParams(-1, -2);
        subLp.topMargin = dp(8);
        root.addView(subtitle, subLp);

        TextView footer = new TextView(this);
        footer.setText("YOUR PERSONAL AI COMPANION");
        footer.setTextColor(Color.rgb(106, 159, 143));
        footer.setTextSize(9);
        footer.setLetterSpacing(0.16f);
        footer.setGravity(Gravity.CENTER);
        LinearLayout.LayoutParams footerLp = new LinearLayout.LayoutParams(-1, -2);
        footerLp.topMargin = dp(54);
        root.addView(footer, footerLp);

        setContentView(root);
        handler.postDelayed(openApp, 1050L);
    }

    private int dp(float value) {
        return (int) (value * getResources().getDisplayMetrics().density + 0.5f);
    }

    @Override protected void onDestroy() {
        handler.removeCallbacks(openApp);
        super.onDestroy();
    }
}