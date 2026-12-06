package com.instinct.relay;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.IBinder;

// Keeps model downloads alive when the app is left (foreground service with a progress notification). It does nothing else: no network code of its own.
public class DownloadService extends Service {
    static final int ID = 7311;
    static volatile DownloadService inst;
    @Override public void onDestroy() { if (inst == this) inst = null; super.onDestroy(); }
    @Override public IBinder onBind(Intent i) { return null; }
    @Override public int onStartCommand(Intent i, int f, int s) {
        NotificationManager nm = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        nm.createNotificationChannel(new NotificationChannel("model_dl", "تنزيل النماذج", NotificationManager.IMPORTANCE_LOW));
        Notification n = build(this);
        try {
            if (android.os.Build.VERSION.SDK_INT >= 29) startForeground(ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC); else startForeground(ID, n);
            inst = this; // only after startForeground succeeded, so stopSelf can never come first
        } catch (Throwable t) { android.util.Log.w("relay", "dl service fg failed: " + t); stopSelf(); return START_NOT_STICKY; }
        if (ModelDl.activeCount() == 0) stopSelf();
        return START_NOT_STICKY;
    }
    static Notification build(Context c) {
        int cnt = ModelDl.activeCount(); long got = 0, tot = 0;
        for (ModelDl.S s : ModelDl.states.values()) { got += s.got; tot += s.total; }
        int pct = tot > 0 ? (int) Math.min(100, got * 100 / tot) : 0;
        PendingIntent pi = PendingIntent.getActivity(c, 0, new Intent(c, ModelsActivity.class), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        return new Notification.Builder(c, "model_dl").setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F)
            .setContentTitle("عم ينزّل " + cnt + " نموذج").setContentText(pct + "٪")
            .setProgress(100, pct, tot == 0).setOngoing(true).setOnlyAlertOnce(true).setContentIntent(pi).build();
    }
    static void update(Context c) {
        DownloadService d = inst;
        if (ModelDl.activeCount() == 0) { if (d != null) d.stopSelf(); return; } // only the service stops itself, never from outside
        try { ((NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE)).notify(ID, build(c)); } catch (Throwable ignored) { }
    }
}
