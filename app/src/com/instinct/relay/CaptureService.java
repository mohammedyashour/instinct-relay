package com.instinct.relay;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.graphics.Bitmap;
import android.graphics.PixelFormat;
import android.hardware.display.DisplayManager;
import android.hardware.display.VirtualDisplay;
import android.media.Image;
import android.media.ImageReader;
import android.media.projection.MediaProjection;
import android.media.projection.MediaProjectionManager;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.util.DisplayMetrics;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.ByteBuffer;

// Takes ONE screenshot after the user approved the system capture dialog, then stops itself.
public class CaptureService extends Service {
    static final String DONE = "com.instinct.relay.SHOT_DONE";
    private MediaProjection mp;
    private VirtualDisplay vd;
    private ImageReader reader;
    private final Handler h = new Handler(Looper.getMainLooper());
    private int tries = 0;

    @Override public IBinder onBind(Intent i) { return null; }

    @Override public int onStartCommand(Intent in, int flags, int id) {
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        nm.createNotificationChannel(new NotificationChannel("screen_mode", "Screen mode", NotificationManager.IMPORTANCE_LOW));
        Notification n = new Notification.Builder(this, "screen_mode")
                .setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F)
                .setContentTitle("لقطة شاشة وحدة").setContentText("بتنأخذ لقطة وبتتوقف").build();
        if (Build.VERSION.SDK_INT >= 29) startForeground(78, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION);
        else startForeground(78, n);
        try {
            int code = in.getIntExtra("code", 0);
            Intent data = in.getParcelableExtra("data");
            MediaProjectionManager mpm = (MediaProjectionManager) getSystemService(Context.MEDIA_PROJECTION_SERVICE);
            mp = mpm.getMediaProjection(code, data);
            mp.registerCallback(new MediaProjection.Callback() {}, h);
            DisplayMetrics dm = getResources().getDisplayMetrics();
            final int w = dm.widthPixels, hh = dm.heightPixels;
            reader = ImageReader.newInstance(w, hh, PixelFormat.RGBA_8888, 2);
            vd = mp.createVirtualDisplay("shot", w, hh, dm.densityDpi, DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                    reader.getSurface(), null, h);
            h.postDelayed(new Runnable() { @Override public void run() { grab(w, hh); } }, 700);
        } catch (Exception e) { finish(null, "capture_failed"); }
        return START_NOT_STICKY;
    }

    private void grab(int w, int hh) {
        Image img = null;
        try { img = reader.acquireLatestImage(); } catch (Exception ignored) {}
        if (img == null) {
            if (++tries < 8) { h.postDelayed(new Runnable() { @Override public void run() { grab(w, hh); } }, 250); return; }
            finish(null, "no_frame"); return;
        }
        try {
            Image.Plane pl = img.getPlanes()[0];
            ByteBuffer buf = pl.getBuffer();
            int rowPad = pl.getRowStride() - pl.getPixelStride() * w;
            Bitmap full = Bitmap.createBitmap(w + rowPad / pl.getPixelStride(), hh, Bitmap.Config.ARGB_8888);
            full.copyPixelsFromBuffer(buf);
            img.close();
            Bitmap shot = Bitmap.createBitmap(full, 0, 0, w, hh);
            // keep the file small enough to send comfortably
            int maxW = 1080;
            if (w > maxW) shot = Bitmap.createScaledBitmap(shot, maxW, hh * maxW / w, true);
            File dir = new File(getCacheDir(), "shots");
            dir.mkdirs();
            File[] old = dir.listFiles();
            if (old != null) for (File o : old) o.delete();
            File out = new File(dir, "screen-" + System.currentTimeMillis() + ".png");
            FileOutputStream fo = new FileOutputStream(out);
            shot.compress(Bitmap.CompressFormat.PNG, 100, fo);
            fo.close();
            finish(out.getAbsolutePath(), null);
        } catch (Exception e) { finish(null, "save_failed"); }
    }

    private void finish(String path, String err) {
        try { if (vd != null) vd.release(); } catch (Exception ignored) {}
        try { if (mp != null) mp.stop(); } catch (Exception ignored) {}
        Intent r = new Intent(DONE).setPackage(getPackageName());
        if (path != null) r.putExtra("path", path);
        if (err != null) r.putExtra("error", err);
        sendBroadcast(r);
        stopForeground(true);
        stopSelf();
    }
}
