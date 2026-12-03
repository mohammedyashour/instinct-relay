package com.instinct.relay;

import android.app.Activity;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RadialGradient;
import android.graphics.Shader;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

// Full-screen Phoenix assistant view (like the Gemini / Siri overlay): animated orb, live transcript, the answer, stop button.
// Shown over the lock screen where Android allows it. The service feeds it through the static fields below.
public class PhoenixScreen extends Activity {
    static PhoenixScreen cur;
    static volatile String state = "idle", user = "", answer = "";
    static volatile String err = "";
    static volatile float level = 0f;
    private OrbView orb;
    private TextView stateTv, userTv, ansTv, errTv;
    private LinearLayout confirmRow;
    private final Handler h = new Handler(Looper.getMainLooper());
    private final Runnable autoClose = new Runnable() { @Override public void run() { finish(); } };

    static void set(String st, String u, String a) {
        state = st; if (u != null) user = u; if (a != null) answer = a;
        final PhoenixScreen s = cur;
        if (s != null) s.runOnUiThread(new Runnable() { @Override public void run() { s.render(); } });
    }

    /** Persistent on-screen failure reason: stays until the next successful answer, a settings save, or a tap to dismiss. */
    static void setError(String e) {
        err = e == null ? "" : e;
        final PhoenixScreen s = cur;
        if (s != null) s.runOnUiThread(new Runnable() { @Override public void run() { s.render(); } });
    }

    /** Opens the screen over whatever is showing: overlay-window route, plus a full-screen-intent notification for a locked or dark screen. */
    static void open(final Context ctx0) {
        final Context ctx = ctx0.getApplicationContext();
        if (cur != null && !cur.isFinishing()) return;
        final Intent i = new Intent(ctx, PhoenixScreen.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_NO_ANIMATION | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        try {
            NotificationManager nm = (NotificationManager) ctx.getSystemService(Context.NOTIFICATION_SERVICE);
            if (Build.VERSION.SDK_INT >= 26) {
                NotificationChannel ch = new NotificationChannel("phoenix_screen", "Phoenix screen", NotificationManager.IMPORTANCE_HIGH);
                ch.setSound(null, null); ch.enableVibration(false);
                nm.createNotificationChannel(ch);
            }
            PendingIntent pi = PendingIntent.getActivity(ctx, 99, i, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, "phoenix_screen") : new Notification.Builder(ctx);
            b.setContentTitle("نبض").setContentText("بسمعك").setSmallIcon(android.R.drawable.ic_btn_speak_now)
             .setCategory(Notification.CATEGORY_CALL).setContentIntent(pi).setFullScreenIntent(pi, true).setAutoCancel(true).setTimeoutAfter(8000);
            nm.notify(99, b.build());
        } catch (Throwable ignored) {}
        final View[] hold = new View[1];
        final android.view.WindowManager wm = (android.view.WindowManager) ctx.getSystemService(Context.WINDOW_SERVICE);
        final Handler mh = new Handler(Looper.getMainLooper());
        mh.post(new Runnable() { @Override public void run() {
            try {
                if (ScreenModeService.canOverlay(ctx)) {
                    View v = new View(ctx);
                    WindowManager.LayoutParams lp = new WindowManager.LayoutParams(1, 1,
                        Build.VERSION.SDK_INT >= 26 ? WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY : WindowManager.LayoutParams.TYPE_PHONE,
                        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE, android.graphics.PixelFormat.TRANSLUCENT);
                    wm.addView(v, lp);
                    hold[0] = v;
                }
            } catch (Throwable ignored) {}
            mh.postDelayed(new Runnable() { @Override public void run() { try { ctx.startActivity(i); } catch (Throwable ignored) {} } }, hold[0] != null ? 150 : 0);
            mh.postDelayed(new Runnable() { @Override public void run() { try { if (hold[0] != null) wm.removeView(hold[0]); } catch (Throwable ignored) {} } }, 2500);
        } });
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true); }
        else getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        getWindow().setStatusBarColor(Color.TRANSPARENT);
        getWindow().setNavigationBarColor(Color.parseColor("#0B1220"));
        cur = this;
        FrameLayout root = new FrameLayout(this);
        root.setBackground(new android.graphics.drawable.GradientDrawable(android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM, new int[]{Color.parseColor("#0B1220"), Color.parseColor("#141B34"), Color.parseColor("#1B1340")}));
        Ui.rtl(root);
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        col.setGravity(Gravity.CENTER_HORIZONTAL);
        int p = Ui.dp(this, 22);
        col.setPadding(p, Ui.dp(this, 56), p, Ui.dp(this, 28));
        root.addView(col, new FrameLayout.LayoutParams(-1, -1));

        TextView name = new TextView(this);
        name.setText("نبض");
        name.setTextSize(20); name.setTextColor(Color.parseColor("#C9D4FF"));
        name.setTypeface(android.graphics.Typeface.create("sans-serif-medium", android.graphics.Typeface.NORMAL));
        col.addView(name);

        userTv = new TextView(this);
        userTv.setTextSize(22); userTv.setTextColor(Color.WHITE); userTv.setGravity(Gravity.CENTER);
        userTv.setLineSpacing(Ui.dp(this, 4), 1f);
        LinearLayout.LayoutParams ulp = new LinearLayout.LayoutParams(-1, -2);
        ulp.topMargin = Ui.dp(this, 26);
        col.addView(userTv, ulp);

        ScrollView sc = new ScrollView(this);
        ansTv = new TextView(this);
        ansTv.setTextSize(17); ansTv.setTextColor(Color.parseColor("#B8C4E8")); ansTv.setGravity(Gravity.CENTER);
        ansTv.setLineSpacing(Ui.dp(this, 5), 1f);
        ansTv.setPadding(0, Ui.dp(this, 14), 0, Ui.dp(this, 14));
        sc.addView(ansTv);
        col.addView(sc, new LinearLayout.LayoutParams(-1, 0, 1f));

        errTv = new TextView(this);
        errTv.setTextSize(14); errTv.setTextColor(Color.WHITE); errTv.setGravity(Gravity.CENTER);
        errTv.setLineSpacing(Ui.dp(this, 3), 1f);
        errTv.setPadding(Ui.dp(this, 14), Ui.dp(this, 10), Ui.dp(this, 14), Ui.dp(this, 10));
        errTv.setBackground(Ui.rounded(Color.parseColor("#7F1D1D"), 18, this));
        errTv.setVisibility(View.GONE);
        errTv.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { err = ""; render(); } });
        LinearLayout.LayoutParams elp = new LinearLayout.LayoutParams(-1, -2);
        elp.topMargin = Ui.dp(this, 8);
        col.addView(errTv, elp);

        stateTv = new TextView(this);
        stateTv.setTextSize(15); stateTv.setTextColor(Color.parseColor("#8FA0D6")); stateTv.setGravity(Gravity.CENTER);
        col.addView(stateTv);

        orb = new OrbView(this);
        col.addView(orb, new LinearLayout.LayoutParams(-1, Ui.dp(this, 190)));

        confirmRow = new LinearLayout(this);
        confirmRow.setOrientation(LinearLayout.HORIZONTAL);
        confirmRow.setGravity(Gravity.CENTER);
        confirmRow.addView(circleBtn("إرسال", Color.parseColor("#2E7D32"), new View.OnClickListener() { @Override public void onClick(View v) {
            h.removeCallbacks(autoClose); startService(new Intent(PhoenixScreen.this, PhoenixService.class).setAction(PhoenixService.ACT_YES)); } }));
        confirmRow.addView(circleBtn("إلغاء", Color.parseColor("#C62828"), new View.OnClickListener() { @Override public void onClick(View v) {
            h.removeCallbacks(autoClose); startService(new Intent(PhoenixScreen.this, PhoenixService.class).setAction(PhoenixService.ACT_NO)); } }));
        LinearLayout.LayoutParams crlp = new LinearLayout.LayoutParams(-1, -2);
        crlp.bottomMargin = Ui.dp(this, 10);
        col.addView(confirmRow, crlp);
        LinearLayout btns = new LinearLayout(this);
        btns.setOrientation(LinearLayout.HORIZONTAL);
        btns.setGravity(Gravity.CENTER);
        btns.addView(circleBtn("تحدث", Color.parseColor("#3D5AFE"), new View.OnClickListener() { @Override public void onClick(View v) {
            h.removeCallbacks(autoClose);
            startService(new Intent(PhoenixScreen.this, PhoenixService.class).setAction(PhoenixService.ACT_ASK)); } }));
        btns.addView(circleBtn("إيقاف", Color.parseColor("#C62828"), new View.OnClickListener() { @Override public void onClick(View v) {
            startService(new Intent(PhoenixScreen.this, PhoenixService.class).setAction(PhoenixService.ACT_HALT)); finish(); } }));
        capBtn = circleBtn("النص", capsOn() ? Color.parseColor("#3D5AFE") : Color.parseColor("#37474F"), new View.OnClickListener() { @Override public void onClick(View v) {
            boolean n = !capsOn(); getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("ph_text", n).apply();
            ((TextView) v).setBackground(Ui.rounded(n ? Color.parseColor("#3D5AFE") : Color.parseColor("#37474F"), 32, PhoenixScreen.this)); render(); } });
        btns.addView(capBtn);
        btns.addView(circleBtn("إغلاق", Color.parseColor("#37474F"), new View.OnClickListener() { @Override public void onClick(View v) { finish(); } }));
        col.addView(btns);
        setContentView(root);
        render();
    }

    private View capBtn;
    private boolean capsOn() { return getSharedPreferences("settings", MODE_PRIVATE).getBoolean("ph_text", false); }

    private View circleBtn(String t, int color, View.OnClickListener l) {
        TextView b = new TextView(this);
        b.setText(t); b.setTextColor(Color.WHITE); b.setTextSize(15); b.setGravity(Gravity.CENTER);
        b.setBackground(Ui.rounded(color, 32, this));
        b.setOnClickListener(l);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(Ui.dp(this, 78), Ui.dp(this, 56));
        lp.setMargins(Ui.dp(this, 4), 0, Ui.dp(this, 4), 0);
        b.setLayoutParams(lp);
        return b;
    }

    private void render() {
        if (stateTv == null) return;
        String lab = "listening".equals(state) ? "بسمعك..." : "thinking".equals(state) ? "عم فكّر..." : "speaking".equals(state) ? "عم جاوبك" : "جاهز";
        stateTv.setText(lab);
        boolean showTxt = getSharedPreferences("settings", MODE_PRIVATE).getBoolean("ph_text", false);
        userTv.setText(showTxt ? user : "");
        ansTv.setText(showTxt ? answer : "");
        orb.setState(state);
        boolean pend = PhoenixActions.pending != null;
        confirmRow.setVisibility(pend ? View.VISIBLE : View.GONE);
        errTv.setText(err);
        errTv.setVisibility(err.length() > 0 ? View.VISIBLE : View.GONE);
        h.removeCallbacks(autoClose);
        if (!pend && err.length() == 0 && "idle".equals(state)) h.postDelayed(autoClose, 5000);
    }

    @Override protected void onDestroy() {
        // leaving the Phoenix screen silences it: no background playback
        try { Orus.stop(); } catch (Throwable ignored) {}
        try { if (PhoenixService.running) startService(new Intent(this, PhoenixService.class).setAction(PhoenixService.ACT_HALT)); } catch (Throwable ignored) {}
        h.removeCallbacksAndMessages(null);
        if (cur == this) cur = null;
        super.onDestroy();
    }

    // Gemini-style orb: soft colored blobs orbiting and pulsing with the voice level.
    static class OrbView extends View {
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        private String st = "idle";
        private float lvl = 0f;
        private final int[] cols = {Color.parseColor("#4285F4"), Color.parseColor("#9B72CB"), Color.parseColor("#D96570"), Color.parseColor("#2DD4BF")};
        OrbView(Context c) { super(c); }
        void setState(String s) { st = s; }
        @Override protected void onDraw(Canvas c) {
            float w = getWidth(), hh = getHeight(), cx = w / 2f, cy = hh / 2f;
            long t = android.os.SystemClock.uptimeMillis();
            float target = "listening".equals(st) ? 0.25f + PhoenixScreen.level * 0.75f : "speaking".equals(st) ? 0.45f + 0.25f * (float) Math.sin(t / 180.0) : "thinking".equals(st) ? 0.5f : 0.15f;
            lvl += (target - lvl) * 0.12f;
            float base = Math.min(w, hh) * (0.20f + 0.14f * lvl);
            float speed = "thinking".equals(st) ? 2.4f : 1f;
            for (int i = 0; i < 4; i++) {
                double a = t / (1400.0 / speed) + i * Math.PI / 2;
                float ox = (float) Math.cos(a) * base * 0.55f, oy = (float) Math.sin(a * 1.3) * base * 0.45f;
                float r = base * (1.05f + 0.15f * (float) Math.sin(t / 500.0 + i));
                p.setShader(new RadialGradient(cx + ox, cy + oy, r, (cols[i] & 0x00FFFFFF) | 0xB0000000, cols[i] & 0x00FFFFFF, Shader.TileMode.CLAMP));
                c.drawCircle(cx + ox, cy + oy, r, p);
            }
            p.setShader(new RadialGradient(cx, cy, base * 0.8f, 0xFFFFFFFF, 0x00FFFFFF, Shader.TileMode.CLAMP));
            p.setAlpha(110);
            c.drawCircle(cx, cy, base * 0.8f, p);
            p.setAlpha(255);
            postInvalidateOnAnimation();
        }
    }
}
