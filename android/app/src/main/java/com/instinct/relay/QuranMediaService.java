package com.instinct.relay;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.ServiceInfo;
import android.media.AudioManager;
import android.media.MediaMetadata;
import android.media.session.MediaSession;
import android.media.session.PlaybackState;
import android.os.Build;
import android.os.IBinder;
import android.os.SystemClock;

import io.flutter.plugin.common.MethodChannel;

/** Android surface for the existing Flutter recitation player. Never opens another audio source. */
public final class QuranMediaService extends Service {
    static final String CHANNEL = "com.instinct.relay/quran_media";
    private static final String NOTIFICATION_CHANNEL = "quran_recitation";
    private static final int NOTIFICATION_ID = 6731;
    private static final int PENDING_FLAGS = PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE;
    private static QuranMediaService running;
    private static Snapshot snapshot;
    private static MethodChannel bridge;
    private MediaSession session;
    private boolean inForeground;
    private Boolean notificationPlaying;
    private boolean watchingAudioRoute;
    private final BroadcastReceiver routeChanges = new BroadcastReceiver() {
        @Override public void onReceive(Context context, Intent intent) {
            if (AudioManager.ACTION_AUDIO_BECOMING_NOISY.equals(intent.getAction())
                    && snapshot != null && snapshot.playing) {
                command("pause", null);
            }
        }
    };

    static void connect(MethodChannel channel) {
        bridge = channel;
    }

    static void disconnect(Context context, MethodChannel channel) {
        if (bridge != channel) return;
        bridge = null;
        snapshot = null;
        context.stopService(new Intent(context, QuranMediaService.class));
    }

    static void update(Context context, long owner, String title, String reciter,
                       boolean playing, long at, long duration, float rate) {
        if (snapshot == null && !playing) return;
        Snapshot next = new Snapshot(owner, title, reciter, playing, at, duration, rate);
        if (running != null && running.inForeground) {
            snapshot = next;
            running.render();
            return;
        }
        Snapshot previous = snapshot;
        snapshot = next;
        if (previous == null) {
            try {
                context.startForegroundService(new Intent(context, QuranMediaService.class));
            } catch (RuntimeException e) {
                snapshot = null;
                throw e;
            }
        }
    }

    static void clear(Context context, long owner) {
        if (snapshot == null || snapshot.owner != owner) return;
        snapshot = null;
        if (running != null && running.inForeground) {
            running.session.setActive(false);
            running.stopForeground(STOP_FOREGROUND_REMOVE);
            running.inForeground = false;
            running.stopSelf();
        }
        // A pending foreground-service start consumes the empty state in onStartCommand.
    }

    @Override public void onCreate() {
        super.onCreate();
        running = this;
        getSystemService(NotificationManager.class).createNotificationChannel(
            new NotificationChannel(NOTIFICATION_CHANNEL, "تلاوة القرآن", NotificationManager.IMPORTANCE_LOW));
        session = new MediaSession(this, "QuranRecitation");
        session.setSessionActivity(openApp());
        IntentFilter noisy = new IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY);
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(routeChanges, noisy, Context.RECEIVER_NOT_EXPORTED);
        else registerReceiver(routeChanges, noisy);
        watchingAudioRoute = true;
        session.setCallback(new MediaSession.Callback() {
            @Override public void onPlay() { command("play", null); }
            @Override public void onPause() { command("pause", null); }
            @Override public void onStop() { command("stop", null); }
            @Override public void onSeekTo(long pos) { command("seek", pos); }
        });
    }

    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent == null ? null : intent.getAction();
        if (snapshot == null) {
            // A quick stop can overtake the service start. Meet Android's foreground deadline,
            // then remove the notification without restoring the ended track.
            if (action == null) {
                promote(new Notification.Builder(this, NOTIFICATION_CHANNEL)
                    .setSmallIcon(R.drawable.ic_quran_media).setContentTitle("تلاوة القرآن").build());
                stopForeground(STOP_FOREGROUND_REMOVE);
                inForeground = false;
            }
            stopSelf(startId);
            return START_NOT_STICKY;
        }
        if (action != null) {
            long owner = intent.getLongExtra("owner", -1);
            if (owner == snapshot.owner && (action.equals("play") || action.equals("pause") || action.equals("stop"))) {
                command(action, null);
            }
        } else {
            render();
        }
        return START_NOT_STICKY;
    }

    private void command(String method, Long position) {
        if (snapshot == null || bridge == null) return;
        java.util.Map<String, Object> args = new java.util.HashMap<>();
        args.put("owner", snapshot.owner);
        if (position != null) args.put("position", position);
        bridge.invokeMethod(method, args);
    }

    private void render() {
        Snapshot s = snapshot;
        if (s == null) return;
        session.setMetadata(new MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, s.title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, s.reciter)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, s.duration).build());
        long actions = PlaybackState.ACTION_PLAY_PAUSE | PlaybackState.ACTION_PLAY
            | PlaybackState.ACTION_PAUSE | PlaybackState.ACTION_STOP;
        if (s.duration > 0) actions |= PlaybackState.ACTION_SEEK_TO;
        session.setPlaybackState(new PlaybackState.Builder().setActions(actions)
            .setState(s.playing ? PlaybackState.STATE_PLAYING : PlaybackState.STATE_PAUSED,
                      s.at, s.playing ? s.rate : 0, SystemClock.elapsedRealtime()).build());
        session.setActive(true);
        if (!inForeground || notificationPlaying == null || notificationPlaying != s.playing
            || notificationOwner != s.owner || !s.title.equals(notificationTitle)
            || !s.reciter.equals(notificationReciter)) {
            Notification notification = notification(s);
            if (inForeground) getSystemService(NotificationManager.class).notify(NOTIFICATION_ID, notification);
            else promote(notification);
            notificationPlaying = s.playing;
            notificationOwner = s.owner;
            notificationTitle = s.title;
            notificationReciter = s.reciter;
        }
    }

    private long notificationOwner;
    private String notificationTitle;
    private String notificationReciter;

    private Notification notification(Snapshot s) {
        return new Notification.Builder(this, NOTIFICATION_CHANNEL)
            .setSmallIcon(R.drawable.ic_quran_media)
            .setContentTitle(s.title).setContentText(s.reciter)
            .setCategory(Notification.CATEGORY_TRANSPORT).setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(openApp()).setOnlyAlertOnce(true).setShowWhen(false)
            .setOngoing(s.playing).setDeleteIntent(control("stop", 3, s.owner))
            .addAction(new Notification.Action.Builder(
                s.playing ? android.R.drawable.ic_media_pause : android.R.drawable.ic_media_play,
                s.playing ? "إيقاف مؤقت" : "تشغيل", control(s.playing ? "pause" : "play", 1, s.owner)).build())
            .addAction(new Notification.Action.Builder(R.drawable.ic_quran_stop, "إيقاف", control("stop", 2, s.owner)).build())
            .setStyle(new Notification.MediaStyle().setMediaSession(session.getSessionToken()).setShowActionsInCompactView(0, 1))
            .build();
    }

    private void promote(Notification n) {
        if (Build.VERSION.SDK_INT >= 29) startForeground(NOTIFICATION_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK);
        else startForeground(NOTIFICATION_ID, n);
        inForeground = true;
    }

    private PendingIntent openApp() {
        Intent intent = new Intent(this, FlutterBridgeActivity.class)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        return PendingIntent.getActivity(this, 0, intent, PENDING_FLAGS);
    }

    private PendingIntent control(String action, int id, long owner) {
        return PendingIntent.getService(this, id, new Intent(this, QuranMediaService.class)
            .setAction(action).putExtra("owner", owner), PENDING_FLAGS);
    }

    @Override public IBinder onBind(Intent intent) { return null; }

    @Override public void onDestroy() {
        if (watchingAudioRoute) {
            unregisterReceiver(routeChanges);
            watchingAudioRoute = false;
        }
        if (running == this) {
            if (inForeground) snapshot = null;
            running = null;
        }
        session.setActive(false);
        session.release();
        super.onDestroy();
    }

    private static final class Snapshot {
        final long owner, at, duration;
        final String title, reciter;
        final boolean playing;
        final float rate;
        Snapshot(long owner, String title, String reciter, boolean playing, long at, long duration, float rate) {
            this.owner = owner; this.title = title; this.reciter = reciter; this.playing = playing;
            this.at = at; this.duration = duration; this.rate = rate;
        }
    }
}
