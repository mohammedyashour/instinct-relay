package com.instinct.relay;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.graphics.PixelFormat;
import android.graphics.drawable.GradientDrawable;
import android.os.Build;
import android.os.IBinder;
import android.provider.Settings;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowManager;
import android.widget.FrameLayout;

// Screen mode: a small draggable Fanak bubble over other apps. Tap opens AskActivity.
public class ScreenModeService extends Service {
    static boolean running = false;
    private WindowManager wm;
    private View bubble;

    static void start(Context c) {
        Intent i = new Intent(c, ScreenModeService.class);
        if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i); else c.startService(i);
    }
    static void stop(Context c) { c.stopService(new Intent(c, ScreenModeService.class)); }
    static boolean canOverlay(Context c) { return Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(c); }

    @Override public IBinder onBind(Intent i) { return null; }

    @Override public int onStartCommand(Intent in, int flags, int id) {
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        nm.createNotificationChannel(new NotificationChannel("screen_mode", "Screen mode", NotificationManager.IMPORTANCE_LOW));
        Intent open = new Intent(this, AskActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        PendingIntent pi = PendingIntent.getActivity(this, 5, open, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification n = new Notification.Builder(this, "screen_mode")
                .setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F)
                .setContentTitle("وضع الشاشة شغال")
                .setContentText("اضغط هون أو على فقاعة فنك لتسأل")
                .setContentIntent(pi).setOngoing(true).build();
        if (Build.VERSION.SDK_INT >= 34) startForeground(77, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE);
        else startForeground(77, n);
        running = true;
        if (bubble == null && canOverlay(this)) addBubble();
        return START_STICKY;
    }

    private void addBubble() {
        wm = (WindowManager) getSystemService(WINDOW_SERVICE);
        final int size = Ui.dp(this, 58);
        FrameLayout f = new FrameLayout(this);
        GradientDrawable bg = new GradientDrawable();
        bg.setShape(GradientDrawable.OVAL);
        bg.setColor(0xFF0E7A5F);
        bg.setStroke(Ui.dp(this, 2), 0xFFFFFFFF);
        f.setBackground(bg);
        f.setElevation(Ui.dp(this, 6));
        Mascot m = new Mascot(this);
        m.setClickable(false); m.setFocusable(false);
        m.setContentDescription(null);
        int pad = Ui.dp(this, 6);
        f.addView(m, new FrameLayout.LayoutParams(size - 0, size - 0));
        f.setPadding(0, pad / 2, 0, 0);
        f.setContentDescription("اسأل فنك عن الشاشة");
        final WindowManager.LayoutParams lp = new WindowManager.LayoutParams(size, size,
                Build.VERSION.SDK_INT >= 26 ? WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY : WindowManager.LayoutParams.TYPE_PHONE,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                PixelFormat.TRANSLUCENT);
        lp.gravity = Gravity.TOP | Gravity.START;
        lp.x = 0; lp.y = Ui.dp(this, 220);
        f.setOnTouchListener(new View.OnTouchListener() {
            float dx, dy; int sx, sy; boolean moved;
            @Override public boolean onTouch(View v, MotionEvent e) {
                switch (e.getAction()) {
                    case MotionEvent.ACTION_DOWN: dx = e.getRawX(); dy = e.getRawY(); sx = lp.x; sy = lp.y; moved = false; return true;
                    case MotionEvent.ACTION_MOVE:
                        if (Math.abs(e.getRawX() - dx) > 12 || Math.abs(e.getRawY() - dy) > 12) {
                            if (!moved) showBin();
                            moved = true;
                        }
                        if (moved) {
                            lp.x = sx + (int) (e.getRawX() - dx); lp.y = sy + (int) (e.getRawY() - dy);
                            wm.updateViewLayout(bubble, lp);
                            setBinActive(overBin(lp, size));
                        }
                        return true;
                    case MotionEvent.ACTION_UP:
                    case MotionEvent.ACTION_CANCEL:
                        boolean drop = moved && overBin(lp, size);
                        hideBin();
                        if (drop) { dismissForGood(); return true; }
                        if (!moved && e.getAction() == MotionEvent.ACTION_UP)
                            startActivity(new Intent(ScreenModeService.this, AskActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                        return true;
                }
                return false;
            }
        });
        bubble = f;
        try { wm.addView(bubble, lp); } catch (Exception e) { bubble = null; }
    }

    // ---- bin target (drag the bubble onto it to dismiss, like chat heads) ----
    private View bin;
    private WindowManager.LayoutParams binLp;
    private boolean binActive = false;

    private void showBin() {
        if (bin != null) return;
        int s = Ui.dp(this, 72);
        FrameLayout f = new FrameLayout(this);
        f.setBackground(binBg(0xCC202A26));
        android.widget.ImageView ic = Ui.iconView(this, R.drawable.ic_trash, 0xFFFFFFFF, 30);
        FrameLayout.LayoutParams ilp = new FrameLayout.LayoutParams(Ui.dp(this, 30), Ui.dp(this, 30), Gravity.CENTER);
        f.addView(ic, ilp);
        binLp = new WindowManager.LayoutParams(s, s,
                Build.VERSION.SDK_INT >= 26 ? WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY : WindowManager.LayoutParams.TYPE_PHONE,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE | WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                PixelFormat.TRANSLUCENT);
        binLp.gravity = Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL;
        binLp.y = Ui.dp(this, 64);
        bin = f;
        binActive = false;
        try { wm.addView(bin, binLp); } catch (Exception e) { bin = null; }
    }

    private GradientDrawable binBg(int color) {
        GradientDrawable g = new GradientDrawable();
        g.setShape(GradientDrawable.OVAL);
        g.setColor(color);
        return g;
    }

    private void setBinActive(boolean on) {
        if (bin == null || on == binActive) return;
        binActive = on;
        bin.setBackground(binBg(on ? 0xFFD64545 : 0xCC202A26));
        bin.setScaleX(on ? 1.25f : 1f); bin.setScaleY(on ? 1.25f : 1f);
    }

    private void hideBin() {
        if (bin != null && wm != null) { try { wm.removeView(bin); } catch (Exception ignored) {} }
        bin = null; binActive = false;
    }

    private boolean overBin(WindowManager.LayoutParams lp, int size) {
        android.util.DisplayMetrics dm = getResources().getDisplayMetrics();
        float bx = lp.x + size / 2f, by = lp.y + size / 2f;
        float cx = dm.widthPixels / 2f, cy = dm.heightPixels - Ui.dp(this, 64) - Ui.dp(this, 36);
        float d = (float) Math.hypot(bx - cx, by - cy);
        return d < Ui.dp(this, 80);
    }

    private void dismissForGood() {
        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("screen_mode", false).apply();
        android.widget.Toast.makeText(this, "انشالت الفقاعة. فعّلها من الرئيسية متى بدك", android.widget.Toast.LENGTH_LONG).show();
        stopSelf();
    }

    @Override public void onDestroy() {
        hideBin();
        running = false;
        if (bubble != null && wm != null) { try { wm.removeView(bubble); } catch (Exception ignored) {} bubble = null; }
        super.onDestroy();
    }
}
