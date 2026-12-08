package com.instinct.relay;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.IBinder;
import android.os.PowerManager;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileReader;

/** Runs one offline image generation in its own process (android:process=":img") so an out-of-memory kill never takes the app down. Talks to the app only through files. */
public class ImageGenService extends Service {
    static final int ID = 7312;
    private volatile boolean cancel;
    private volatile boolean busy;
    @Override public IBinder onBind(Intent i) { return null; }

    @Override public int onStartCommand(Intent i, int f, int s) {
        if (i != null && "cancel".equals(i.getAction())) {
            cancel = true;
            try { JSONObject j = ImageOffline.readStatus(this); if (j != null) { j.put("state", "cancelled"); j.put("ts", System.currentTimeMillis()); ImageOffline.writeAtomic(ImageOffline.statusFile(this), j.toString()); } } catch (Throwable ignored) { }
            android.os.Process.killProcess(android.os.Process.myPid()); // the model is mid-step: the only way to stop it now
            return START_NOT_STICKY;
        }
        NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        nm.createNotificationChannel(new NotificationChannel("img_gen", "توليد الصور", NotificationManager.IMPORTANCE_LOW));
        Notification n = new Notification.Builder(this, "img_gen").setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F)
            .setContentTitle("عم يولّد صورة بدون إنترنت").setContentText("ممكن ياخذ عدة دقائق").setOngoing(true).setContentIntent(Route.pending(this, "images")).build();
        try {
            if (android.os.Build.VERSION.SDK_INT >= 29) startForeground(ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC); else startForeground(ID, n);
        } catch (Throwable t) { fail("تعذّر تشغيل الخدمة: " + t.getMessage()); stopSelf(); return START_NOT_STICKY; }
        if (busy) return START_NOT_STICKY;
        busy = true;
        new Thread(new Runnable() { @Override public void run() { work(); } }, "imggen").start();
        return START_NOT_STICKY;
    }

    private static int kb(String key) {
        try {
            BufferedReader r = new BufferedReader(new FileReader("/proc/self/status"));
            try {
                String l;
                while ((l = r.readLine()) != null) if (l.startsWith(key)) return Integer.parseInt(l.replaceAll("[^0-9]", "")) / 1024;
            } finally { r.close(); }
        } catch (Throwable ignored) { }
        return 0;
    }

    private void write(String state, String phase, int step, int steps, long t0, String path, String err, String log) {
        try {
            JSONObject j = new JSONObject().put("state", state).put("phase", phase).put("step", step).put("steps", steps).put("ts", System.currentTimeMillis())
                .put("elapsedMs", System.currentTimeMillis() - t0).put("rssMb", kb("VmRSS")).put("peakRssMb", kb("VmHWM")).put("path", path == null ? "" : path).put("log", log == null ? "" : log);
            JSONObject req = ImageOffline.readReq(this);
            if (req != null) j.put("model", req.optString("model"));
            if (err != null) j.put("error", err);
            ImageOffline.writeAtomic(ImageOffline.statusFile(this), j.toString());
        } catch (Throwable ignored) { }
    }

    private void fail(String msg) { write("error", "", 0, 0, System.currentTimeMillis(), null, msg, ""); }

    private void work() {
        final long t0 = System.currentTimeMillis();
        PowerManager.WakeLock wl = null;
        final StringBuilder log = new StringBuilder();
        try {
            wl = ((PowerManager) getSystemService(Context.POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "relay:imggen");
            wl.acquire(30L * 60L * 1000L);
            JSONObject req = ImageOffline.readReq(this);
            if (req == null) { fail("ما لقيت الطلب"); return; }
            ImageEngine.Req q = new ImageEngine.Req();
            q.model = req.getString("model"); q.prompt = req.getString("prompt"); q.size = req.getInt("size"); q.steps = req.getInt("steps"); q.seed = req.getLong("seed");
            q.root = ImageOffline.root(this); q.out = new File(req.getString("out"));
            int cores = Runtime.getRuntime().availableProcessors();
            q.threads = Math.max(2, Math.min(6, cores - 2));
            log.append("model=").append(q.model).append(" size=").append(q.size).append(" steps=").append(q.steps).append(" threads=").append(q.threads).append(" cores=").append(cores).append('\n');
            final long[] stepStart = {0}; final long[] perStep = {0};
            ImageEngine.Progress p = new ImageEngine.Progress() {
                @Override public void on(String phase, int step, int steps, String note) {
                    long now = System.currentTimeMillis();
                    if ("unet".equals(phase)) {
                        if (step > 0 && stepStart[0] > 0) { perStep[0] = now - stepStart[0]; log.append("step ").append(step).append(" took ").append(perStep[0]).append(" ms, rss ").append(kb("VmRSS")).append(" MB\n"); }
                        stepStart[0] = now;
                    } else if ("vae".equals(phase)) {
                        if (stepStart[0] > 0) log.append("last step took ").append(now - stepStart[0]).append(" ms\n");
                    }
                    log.append(phase).append(" at ").append(now - t0).append(" ms, rss ").append(kb("VmRSS")).append(" MB\n");
                    write("running", phase, step, steps, t0, null, null, log.toString());
                }
                @Override public boolean cancelled() { return cancel; }
            };
            // heartbeat while a single long call (model load, one slow step) is running, so the app can tell "slow" from "dead"
            final boolean[] alive = {true};
            Thread hb = new Thread(new Runnable() { @Override public void run() {
                while (alive[0]) { try { Thread.sleep(4000); } catch (InterruptedException e) { return; } if (alive[0]) { JSONObject cur = ImageOffline.readStatus(ImageGenService.this); if (cur != null && "running".equals(cur.optString("state"))) write("running", cur.optString("phase"), cur.optInt("step"), cur.optInt("steps"), t0, null, null, cur.optString("log")); } }
            } });
            hb.setDaemon(true); hb.start();
            try { ImageEngine.run(q, p); } finally { alive[0] = false; }
            if (cancel) return;
            if (!q.out.isFile()) { write("error", "", 0, 0, t0, null, "ما انكتبت الصورة", log.toString()); return; }
            log.append("done in ").append(System.currentTimeMillis() - t0).append(" ms, peak ").append(kb("VmHWM")).append(" MB\n");
            write("done", "done", q.steps, q.steps, t0, q.out.getAbsolutePath(), null, log.toString());
        } catch (Throwable t) {
            String m = t.getClass().getSimpleName() + ": " + String.valueOf(t.getMessage());
            if (m.length() > 300) m = m.substring(0, 300);
            log.append("error ").append(m).append('\n');
            write("error", "", 0, 0, t0, null, "فشل التوليد (" + m + ")", log.toString());
        } finally {
            try { if (wl != null && wl.isHeld()) wl.release(); } catch (Throwable ignored) { }
            busy = false;
            stopForeground(true);
            stopSelf();
        }
    }
}
