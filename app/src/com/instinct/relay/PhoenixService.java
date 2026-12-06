package com.instinct.relay;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.media.AudioManager;
import android.media.ToneGenerator;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.Looper;
import android.view.View;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.speech.tts.TextToSpeech;
import android.speech.tts.UtteranceProgressListener;

import java.util.ArrayList;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

// "Hey Phoenix": loops Android's speech recognizer, wakes on the phrase, takes the question, asks the AI, answers by voice.
// Not a true low-power wake-word engine: it costs battery, shows the mic indicator while on, and Android only lets it START while the app is open.
public class PhoenixService extends Service {
    static final String ACT_ASK = "ask", ACT_STOP = "stop", ACT_HALT = "halt", ACT_YES = "yes", ACT_NO = "no";
    static volatile boolean running;
    private static final Pattern WAKE = Pattern.compile("(هاي|هي|هاى|هيي|هلا|اهلا|hey|hi|hay|ay|يا)\\s*(فينكس|فونكس|فنكس|فينيكس|فونيكس|فينيكيس|phoenix|phonix|finix|fenix|feenix|phenix)");

    private final Handler h = new Handler(Looper.getMainLooper());
    private SpeechRecognizer rec;
    private boolean cmdMode, busy;
    private volatile boolean wakeRec;
    private int errStreak;
    private long lastTurn;
    private final ArrayList<String[]> hist = new ArrayList<String[]>();
    private TextToSpeech sysTts; private boolean sysReady;
    private final Runnable relisten = new Runnable() { @Override public void run() { listen(); } };

    @Override public IBinder onBind(Intent i) { return null; }

    @Override public int onStartCommand(Intent in, int flags, int id) {
        if (!running) repairMute();
        String act = in == null ? null : in.getAction();
        if (ACT_STOP.equals(act)) {
            getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("ph_listen", false).apply(); // explicit stop: no auto restart until he turns it on again
            running = false; h.removeCallbacksAndMessages(null); stopSpeechNow(); OfflineAi.stopRecording(); killRec(); busy = false; cmdMode = false;
            status("تم إيقاف الاستماع (التشغيل التلقائي مطفي)");
            PhoenixScreen.set("idle", "", "");
            stopSelf(); return START_NOT_STICKY;
        }
        if (ACT_HALT.equals(act)) {
            Orus.stop(); try { if (sysTts != null) sysTts.stop(); } catch (Exception ignored) {}
            OfflineAi.stopRecording(); busy = false; cmdMode = false; killRec();
            PhoenixScreen.set("idle", "", "");
            if (running) h.postDelayed(relisten, 300);
            return START_STICKY;
        }
        if ((ACT_YES.equals(act) || ACT_NO.equals(act)) && running) {
            h.removeCallbacks(relisten); killRec(); cmdMode = false;
            confirmReply(ACT_YES.equals(act) ? "ارسل" : "الغي");
            return START_STICKY;
        }
        if (!running) {
            Notification n = buildNote();
            try {
                if (Build.VERSION.SDK_INT >= 29) startForeground(98, n, 128 /* FOREGROUND_SERVICE_TYPE_MICROPHONE */);
                else startForeground(98, n);
            } catch (Throwable t) {
                // Android refused a microphone service from the background. Satisfy the foreground rule with the special-use type, then ask for one tap.
                try { if (Build.VERSION.SDK_INT >= 29) startForeground(98, n, 1073741824 /* SPECIAL_USE */); else startForeground(98, n); } catch (Throwable ignored) {}
                status("أندرويد منع تشغيل المايك بالخلفية، اضغط الإشعار لتشغيل فينكس");
                tapNote(this);
                stopSelf();
                return START_NOT_STICKY;
            }
            running = true;
            if (!OfflineAi.useOffline(this) && !SpeechRecognizer.isRecognitionAvailable(this)) { status("الجهاز ما عنده خدمة تعرف على الصوت (Google)"); stopSelf(); return START_NOT_STICKY; }
            try { ((NotificationManager) getSystemService(NOTIFICATION_SERVICE)).cancel(100); } catch (Exception ignored) {}
            status("أسمعك، قول «هاي فينكس»");
            if (ACT_ASK.equals(act)) { cmdMode = true; beep(); PhoenixScreen.set("listening", "", ""); PhoenixScreen.open(this); }
            h.postDelayed(relisten, 400);
        } else if (ACT_ASK.equals(act) && (!busy || wakeRec)) {
            cmdMode = true; beep(); if (wakeRec) OfflineAi.stopRecording();
            PhoenixScreen.set("listening", "", ""); PhoenixScreen.open(this);
            h.removeCallbacks(relisten);
            killRec();
            h.postDelayed(relisten, 300);
        }
        return START_STICKY;
    }

    /** Swiping the app away means "Phoenix off": nothing restarts listening until he opens the app/page or turns it on again. */
    static void userOpened(Context c) { c.getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("ph_swiped", false).apply(); }

    static boolean wanted(Context c) {
        return c.getSharedPreferences("settings", MODE_PRIVATE).getBoolean("ph_listen", false)
            && !c.getSharedPreferences("settings", MODE_PRIVATE).getBoolean("ph_swiped", false)
            && (Build.VERSION.SDK_INT < 23 || c.checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) == android.content.pm.PackageManager.PERMISSION_GRANTED);
    }

    /** Best allowed way to start listening with nobody touching the phone: a 1 px overlay window (the app's "appear on top" permission)
     *  is what lets a background app start a microphone service. If Android still refuses, the service posts a one-tap notification. */
    static void startBest(final Context ctx0) {
        final Context ctx = ctx0.getApplicationContext();
        if (running || !wanted(ctx)) return;
        final Handler mh = new Handler(Looper.getMainLooper());
        mh.post(new Runnable() { @Override public void run() {
            final View[] hold = new View[1];
            final android.view.WindowManager wm = (android.view.WindowManager) ctx.getSystemService(Context.WINDOW_SERVICE);
            try {
                if (ScreenModeService.canOverlay(ctx)) {
                    View v = new View(ctx);
                    android.view.WindowManager.LayoutParams lp = new android.view.WindowManager.LayoutParams(1, 1,
                        Build.VERSION.SDK_INT >= 26 ? android.view.WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY : android.view.WindowManager.LayoutParams.TYPE_PHONE,
                        android.view.WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | android.view.WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE, android.graphics.PixelFormat.TRANSLUCENT);
                    wm.addView(v, lp);
                    hold[0] = v;
                }
            } catch (Throwable ignored) {}
            mh.postDelayed(new Runnable() { @Override public void run() {
                try {
                    Intent i = new Intent(ctx, PhoenixService.class);
                    if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i); else ctx.startService(i);
                } catch (Throwable t) { tapNote(ctx); }
            } }, hold[0] != null ? 200 : 0);
            mh.postDelayed(new Runnable() { @Override public void run() { try { if (hold[0] != null) wm.removeView(hold[0]); } catch (Throwable ignored) {} } }, 3000);
        } });
    }

    // one-tap fallback: opening the app screen is allowed to start the microphone service
    static void tapNote(Context ctx) {
        try {
            SharedPreferences sp = ctx.getSharedPreferences("settings", MODE_PRIVATE);
            long now = System.currentTimeMillis();
            if (now - sp.getLong("ph_tapnote_ts", 0) < 10 * 60000L) return;
            sp.edit().putLong("ph_tapnote_ts", now).apply();
            NotificationManager nm = (NotificationManager) ctx.getSystemService(NOTIFICATION_SERVICE);
            if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(new NotificationChannel("phoenix_tap", "Phoenix start", NotificationManager.IMPORTANCE_HIGH));
            PendingIntent pi = PendingIntent.getActivity(ctx, 4, new Intent(ctx, PhoenixActivity.class).putExtra("auto", true).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
            Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(ctx, "phoenix_tap") : new Notification.Builder(ctx);
            b.setContentTitle("فينكس متوقف").setContentText("اضغط مرة وحدة وبرجع أسمعك").setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F).setContentIntent(pi).setAutoCancel(true);
            nm.notify(100, b.build());
        } catch (Throwable ignored) {}
    }

    private Notification buildNote() {
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(new NotificationChannel("phoenix", "Phoenix", NotificationManager.IMPORTANCE_LOW));
        PendingIntent ask = PendingIntent.getService(this, 1, new Intent(this, PhoenixService.class).setAction(ACT_ASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        PendingIntent stop = PendingIntent.getService(this, 2, new Intent(this, PhoenixService.class).setAction(ACT_STOP), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        PendingIntent open = PendingIntent.getActivity(this, 3, new Intent(this, PhoenixActivity.class), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(this, "phoenix") : new Notification.Builder(this);
        b.setContentTitle("فينكس بيسمعك").setContentText("قول «هاي فينكس» أو اضغط اسأل الآن").setSmallIcon(R.mipmap.ic_stat_fenek).setColor(0xFFE63E1F)
         .setOngoing(true).setContentIntent(open)
         .addAction(new Notification.Action.Builder(null, "اسأل الآن", ask).build())
         .addAction(new Notification.Action.Builder(null, "إيقاف", stop).build());
        return b.build();
    }

    private void status(String s) {
        try {
            java.text.SimpleDateFormat f = new java.text.SimpleDateFormat("HH:mm:ss", Locale.US);
            getSharedPreferences("settings", MODE_PRIVATE).edit().putString("ph_status", f.format(new java.util.Date()) + "  " + s).apply();
        } catch (Exception ignored) {}
    }

    private void beep() { try { new ToneGenerator(AudioManager.STREAM_MUSIC, 80).startTone(ToneGenerator.TONE_PROP_BEEP, 150); } catch (Exception ignored) {} }

    // Google's recognizer plays start/stop sounds. We only ever touch the MEDIA stream for that, briefly, never notification/system/ring (his notification sounds
    // must not be muted by this app), never while other media is playing, and we remember in prefs that we muted it so a killed process can undo it on the next start.
    private final boolean[] mutedByUs = new boolean[1];
    private final int[] QS = {AudioManager.STREAM_MUSIC};
    private void setMutedFlag(boolean v) { try { getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("ph_muted_by_us", v).apply(); } catch (Throwable ignored) {} }
    /** Undo a media mute left behind by a previous process that died while muted. Only acts when our own flag says we muted it. */
    private void repairMute() {
        try {
            if (!getSharedPreferences("settings", MODE_PRIVATE).getBoolean("ph_muted_by_us", false)) return;
            AudioManager am = (AudioManager) getSystemService(AUDIO_SERVICE);
            am.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_UNMUTE, 0);
        } catch (Throwable ignored) {}
        setMutedFlag(false);
    }
    private final Runnable unquiet = new Runnable() { @Override public void run() { unquietNow(); } };
    private void quiet(long ms) {
        try {
            AudioManager am = (AudioManager) getSystemService(AUDIO_SERVICE);
            if (am.isMusicActive()) { h.removeCallbacks(unquiet); h.postDelayed(unquiet, ms); return; } // someone is playing media: leave it alone
            for (int k = 0; k < QS.length; k++) {
                if (mutedByUs[k]) continue;
                try {
                    if (android.os.Build.VERSION.SDK_INT >= 23 && am.isStreamMute(QS[k])) continue;
                    am.adjustStreamVolume(QS[k], AudioManager.ADJUST_MUTE, 0); mutedByUs[k] = true; setMutedFlag(true);
                } catch (Throwable ignored) {}
            }
        } catch (Throwable ignored) {}
        h.removeCallbacks(unquiet); h.postDelayed(unquiet, ms);
    }
    private void unquietNow() {
        h.removeCallbacks(unquiet);
        try {
            AudioManager am = (AudioManager) getSystemService(AUDIO_SERVICE);
            for (int k = 0; k < QS.length; k++) if (mutedByUs[k]) { try { am.adjustStreamVolume(QS[k], AudioManager.ADJUST_UNMUTE, 0); } catch (Throwable ignored) {} mutedByUs[k] = false; }
        } catch (Throwable ignored) {}
        setMutedFlag(false);
    }

    private void killRec() {
        if (rec != null) { try { rec.setRecognitionListener(null); rec.cancel(); rec.destroy(); } catch (Exception ignored) {} rec = null; }
    }

    private void listen() {
        if (!running || busy) return;
        killRec();
        if (OfflineAi.useOffline(this)) { offlineTurn(!cmdMode); return; }
        try {
            rec = SpeechRecognizer.createSpeechRecognizer(this);
            rec.setRecognitionListener(new RecognitionListener() {
                @Override public void onReadyForSpeech(Bundle p) {}
                @Override public void onBeginningOfSpeech() {}
                @Override public void onRmsChanged(float v) { PhoenixScreen.level = Math.max(0f, Math.min(1f, (v + 2f) / 12f)); }
                @Override public void onBufferReceived(byte[] b) {}
                @Override public void onEndOfSpeech() { quiet(1100); }
                @Override public void onPartialResults(Bundle p) {
                    ArrayList<String> l = p.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
                    if (l == null || l.isEmpty()) return;
                    if (cmdMode) { PhoenixScreen.set("listening", l.get(0), ""); return; }
                    for (String a : l) if (WAKE.matcher(PollService.normAr(a)).find()) { PhoenixScreen.set("listening", "", ""); PhoenixScreen.open(PhoenixService.this); return; }
                }
                @Override public void onEvent(int t, Bundle p) {}
                @Override public void onResults(Bundle r) { quiet(1100); errStreak = 0; onText(r.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)); }
                @Override public void onError(int e) {
                    quiet(1100); errStreak++;
                    if (e == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) { status("ما في إذن المايك. افتح صفحة فينكس واسمح"); stopSelf(); return; }
                    if (cmdMode && (e == SpeechRecognizer.ERROR_NO_MATCH || e == SpeechRecognizer.ERROR_SPEECH_TIMEOUT)) { cmdMode = false; status("انتهت المحادثة، قول «هاي فينكس»"); PhoenixScreen.set("idle", null, null); }
                    long d = e == SpeechRecognizer.ERROR_RECOGNIZER_BUSY ? 1500 : (e == SpeechRecognizer.ERROR_NO_MATCH || e == SpeechRecognizer.ERROR_SPEECH_TIMEOUT) ? 250 : 1200;
                    if (errStreak > 20) { d = 6000; status("الاستماع متقطع (خطأ " + e + "). تأكد من الإنترنت وخدمة Google"); }
                    h.postDelayed(relisten, d);
                }
            });
            Intent i = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
            i.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
            i.putExtra(RecognizerIntent.EXTRA_LANGUAGE, getSharedPreferences("settings", MODE_PRIVATE).getString("ph_lang", "ar"));
            i.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 4);
            i.putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, getPackageName());
            quiet(1100);
            rec.startListening(i);
        } catch (Throwable t) {
            status("تعذر تشغيل التعرف على الصوت: " + t.getClass().getSimpleName());
            h.postDelayed(relisten, 3000);
        }
    }

    // Offline listening, no internet. wake=true: always listening, each speech segment is recognised on the phone and only used if it
    // starts with "هاي فينكس" (everything else is thrown away, nothing is stored or sent). wake=false: one turn of the conversation.
    private void offlineTurn(final boolean wake) {
        busy = true; wakeRec = wake;
        final android.content.Context ctx = getApplicationContext();
        if (!wake) PhoenixScreen.set("listening", "", "");
        new Thread(new Runnable() { @Override public void run() {
            String heard = ""; String err = null; boolean nr = false;
            try {
                if (!OfflineAi.ready(ctx)) { nr = true; err = "الوضع أوفلاين بس النماذج مو جاهزة. نزّلها من صفحة فينكس بدون إنترنت."; }
                else {
                    float[] pcm = OfflineAi.record(ctx, null);
                    if (pcm != null) { if (!wake) PhoenixScreen.set("thinking", "", ""); heard = OfflineAi.transcribe(ctx, pcm); }
                }
            } catch (Throwable t) { err = "تعذر فهم الكلام بدون إنترنت."; status("خطأ الأوفلاين: " + String.valueOf(t.getMessage())); }
            final String hh = heard, ee = err; final boolean notReady = nr;
            h.post(new Runnable() { @Override public void run() {
                busy = false; wakeRec = false;
                if (!running) return;
                if (wake && cmdMode) { h.postDelayed(relisten, 50); return; } // he tapped Phoenix while it was waiting: go straight to the conversation
                if (ee != null) {
                    if (notReady) {
                        // only "models not ready" is a full stop: nothing can work until he downloads them
                        if (wake) { status(ee + " (فينكس واقف لحد ما تفتح التطبيق)"); getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("ph_swiped", true).apply(); tapNote(PhoenixService.this); stopSelf(); return; }
                        cmdMode = false; deliverOnce(ctx, ee, true); return;
                    }
                    // transient error (mic / recognition hiccup): say it once and keep listening with a back-off
                    errStreak++;
                    if (wake) { status(ee); h.postDelayed(relisten, Math.min(30000L, 2000L * errStreak)); return; }
                    cmdMode = false; deliverOnce(ctx, ee, false); return;
                }
                errStreak = 0;
                if (wake) {
                    String n = PollService.normAr(hh);
                    Matcher m = WAKE.matcher(n);
                    if (!m.find()) { h.postDelayed(relisten, 50); return; } // not for Phoenix: dropped
                    String rest = n.substring(Math.min(n.length(), m.end())).trim();
                    PhoenixScreen.open(PhoenixService.this);
                    if (rest.length() > 2) { handle(rest); return; }
                    cmdMode = true; beep(); status("تفضل، أنا أسمعك"); PhoenixScreen.set("listening", "", "");
                    h.postDelayed(relisten, 250);
                    return;
                }
                if (hh.length() == 0) { cmdMode = false; status("انتهت المحادثة، قول «هاي فينكس»"); PhoenixScreen.set("idle", null, null); h.postDelayed(relisten, 300); return; }
                cmdMode = false;
                if (PhoenixActions.pending != null) confirmReply(hh);
                else if (isBye(hh)) { PhoenixScreen.set("idle", null, null); h.postDelayed(relisten, 300); }
                else handle(hh);
            } });
        } }).start();
    }

    private static boolean isBye(String heard) {
        String t = " " + PollService.normAr(heard) + " ";
        String[] w = {"شكرا", "يسلمو", "خلص", "خلصنا", "باي", "مع السلامه", "بس هيك", "كفايه", "بلاش", "اسكت", "وقف", "bye", "thanks", "stop"};
        for (String x : w) if (t.contains(" " + x + " ")) return true;
        return false;
    }

    private void onText(ArrayList<String> alts) {
        if (alts == null || alts.isEmpty()) { h.postDelayed(relisten, 250); return; }
        if (cmdMode && PhoenixActions.pending == null && isBye(alts.get(0))) { cmdMode = false; PhoenixScreen.set("idle", null, null); h.postDelayed(relisten, 300); return; }
        if (cmdMode) { cmdMode = false; if (PhoenixActions.pending != null) confirmReply(alts.get(0)); else handle(alts.get(0)); return; }
        for (String a : alts) {
            Matcher m = WAKE.matcher(PollService.normAr(a));
            if (m.find()) {
                String rest = PollService.normAr(a);
                rest = rest.substring(Math.min(rest.length(), m.end())).trim();
                if (rest.length() > 2) { PhoenixScreen.open(this); handle(rest); return; }
                cmdMode = true; beep(); status("تفضل، أنا أسمعك"); PhoenixScreen.set("listening", "", ""); PhoenixScreen.open(this);
                h.postDelayed(relisten, 250);
                return;
            }
        }
        h.postDelayed(relisten, 200);
    }

    private void handle(final String q) {
        busy = true; killRec();
        status("بفكر...");
        PhoenixScreen.set("thinking", q, "");
        final android.content.Context ctx = getApplicationContext();
        if (System.currentTimeMillis() - lastTurn > 5 * 60000L) hist.clear();
        lastTurn = System.currentTimeMillis();
        if (OfflineAi.useOffline(ctx)) { handleOffline(q, ctx); return; }
        new Thread(new Runnable() {
            @Override public void run() {
                String ans;
                try {
                    if (OfflineAi.useOffline(ctx)) {
                        ans = OfflineAi.chat(ctx, new ArrayList<String[]>(hist), q); // offline: text only, never runs an action
                    } else {
                        String raw = Phoenix.ask(ctx, new ArrayList<String[]>(hist), q);
                        ans = PhoenixActions.run(ctx, raw).say; // runs calls, alarms, app opening; SMS only stages a confirmation
                    }
                    hist.add(new String[]{"user", q}); hist.add(new String[]{"assistant", ans});
                    while (hist.size() > 12) hist.remove(0);
                    status("جاوبت");
                    PhoenixScreen.setError(null);
                } catch (Throwable e) {
                    String why = String.valueOf(e.getMessage()).replaceAll("key=[^&\\s]+", "");
                    status("تعذر سؤال الذكاء الاصطناعي: " + why);
                    if (OfflineAi.llmReady(ctx)) {
                        // automatic fallback to the offline model (user directive): text only, never an action
                        try {
                            String off = OfflineAi.chat(ctx, new ArrayList<String[]>(hist), q);
                            ans = "حوّلتك ع الأوفلاين " + shortWhy(ctx, why) + ". " + off;
                            hist.add(new String[]{"user", q}); hist.add(new String[]{"assistant", off});
                            while (hist.size() > 12) hist.remove(0);
                            status("جاوبت (أوفلاين)");
                        } catch (Throwable e2) {
                            String why2 = String.valueOf(e2.getMessage());
                            status("تعذر الرد أوفلاين بعد فشل السحابة: " + why2);
                            ans = aiFailSay(ctx, why) + " وجربت الأوفلاين وما مشي: " + why2;
                            PhoenixScreen.setError(aiFailErr(ctx, why) + "\nوالأوفلاين: " + why2);
                        }
                    } else {
                        ans = aiFailSay(ctx, why) + " لو نزّلت موديل محادثة من صفحة الموديلات بحوّلك ع الأوفلاين تلقائياً وقت أي فشل.";
                        PhoenixScreen.setError(aiFailErr(ctx, why));
                    }
                }
                deliver(ctx, ans, q);
            }
        }).start();
    }

    // Offline answer: the model writes, and every finished sentence is spoken right away (no waiting for the whole reply).
    // While it talks the mic is watched: when he starts speaking, it stops at once and listens. Text only, never an action.
    private void handleOffline(final String q, final android.content.Context ctx) {
        final java.util.concurrent.LinkedBlockingQueue<String> sq = new java.util.concurrent.LinkedBlockingQueue<String>();
        final String END = "\u0000end";
        final java.util.concurrent.atomic.AtomicBoolean stopWatch = new java.util.concurrent.atomic.AtomicBoolean(false), barged = new java.util.concurrent.atomic.AtomicBoolean(false);
        final boolean[] watching = new boolean[1];
        final StringBuilder spoken = new StringBuilder();
        new Thread(new Runnable() { @Override public void run() {
            try {
                final String[] full = new String[1];
                Thread gen = new Thread(new Runnable() { @Override public void run() {
                    String ans = null;
                    try {
                        ans = OfflineAi.chatStream(ctx, new ArrayList<String[]>(hist), q, new OfflineAi.Sink() { @Override public void sentence(String sn) {
                            if (barged.get()) return;
                            sq.offer(sn);
                            if (!watching[0]) {
                                watching[0] = true;
                                if (OfflineAi.bargeInOn(ctx)) OfflineAi.watchVoice(ctx, stopWatch, new Runnable() { @Override public void run() {
                                    barged.set(true); Native.llmCancel(); Orus.stop();
                                    h.post(new Runnable() { @Override public void run() { try { if (sysTts != null) sysTts.stop(); } catch (Exception ignored) {} } });
                                    sq.clear(); sq.offer(END);
                                } });
                            }
                        } });
                        full[0] = ans;
                        hist.add(new String[]{"user", q}); hist.add(new String[]{"assistant", ans});
                        while (hist.size() > 12) hist.remove(0);
                        status("جاوبت");
                        PhoenixScreen.setError(null);
                    } catch (Throwable e) {
                        String why = String.valueOf(e.getMessage());
                        status("تعذر الرد بدون إنترنت: " + why);
                        sq.offer("ما قدرت أجاوب بدون إنترنت. شوف إعدادات الأوفلاين.");
                        PhoenixScreen.setError("فشل الأوفلاين: " + why);
                    }
                    sq.offer(END);
                } });
                gen.start();
                h.post(new Runnable() { @Override public void run() { unquietNow(); } });
                PhoenixScreen.set("thinking", q, "");
                while (true) {
                    String sn = sq.take();
                    if (END.equals(sn)) break;
                    if (barged.get()) continue;
                    spoken.append(spoken.length() > 0 ? " " : "").append(sn);
                    PhoenixScreen.set("speaking", q, spoken.toString());
                    speakBlocking(ctx, sn);
                }
                if (barged.get()) { try { gen.join(3000); } catch (Exception ignored) {} }
            } catch (Throwable ignored) {
            } finally {
                stopWatch.set(true);
                final boolean b = barged.get();
                h.postDelayed(new Runnable() { @Override public void run() {
                    busy = false; cmdMode = true; if (b) beep();
                    PhoenixScreen.set("listening", null, null);
                    h.postDelayed(relisten, 300);
                } }, 350);
            }
        } }).start();
    }

    private void speakBlocking(final android.content.Context ctx, final String text) {
        final java.util.concurrent.CountDownLatch latch = new java.util.concurrent.CountDownLatch(1);
        final Runnable cd = new Runnable() { @Override public void run() { latch.countDown(); } };
        final Runnable sys = new Runnable() { @Override public void run() { h.post(new Runnable() { @Override public void run() { sysSpeak(text, cd); } }); } };
        if (OfflineVoice.ready(ctx)) OfflineVoice.speak(ctx, text, cd, OfflineAi.useOffline(ctx) ? cd : sys); else if (OfflineAi.useOffline(ctx)) { noVoiceNotice(ctx); cd.run(); } else sys.run();
        try { latch.await(90, java.util.concurrent.TimeUnit.SECONDS); } catch (InterruptedException ignored) {}
    }

    // spoken reply to "أرسل أو إلغاء" (or the on-screen buttons)
    private void confirmReply(final String heard) {
        busy = true; killRec();
        final android.content.Context ctx = getApplicationContext();
        new Thread(new Runnable() {
            @Override public void run() {
                boolean[] open = new boolean[1];
                String say = PhoenixActions.confirm(ctx, heard, open);
                deliver(ctx, say, heard);
            }
        }).start();
    }

    /** Spoken failure reason: specific and short, with the offline suggestion when the key is missing. */
    private String aiFailSay(final android.content.Context ctx, String why) {
        if (OfflineAi.useOffline(ctx)) return "ما قدرت أجاوب بدون إنترنت. شوف إعدادات الأوفلاين.";
        if (Phoenix.key(ctx).length() < 10) return "ما في مفتاح ذكاء اصطناعي. افتح صفحة فينكس وحط مفتاح Gemini، أو فعّل فينكس أوفلاين ونزّل موديل محادثة.";
        if (why.contains("401") || why.contains("403")) return "مفتاح الذكاء الاصطناعي غير مقبول. جدده من صفحة فينكس، أو فعّل فينكس أوفلاين.";
        if (why.contains("404")) return "اسم النموذج مش موجود عند المزود. راجع حقل اسم النموذج بصفحة فينكس.";
        if (why.contains("429")) return "حصة المزود خلصت مؤقتاً. جرب بعد شوي، أو فعّل فينكس أوفلاين.";
        if (why.contains("HTTP")) return "المزود رفض الطلب. السبب الدقيق مكتوب على الشاشة.";
        return "ما قدرت أوصل للذكاء الاصطناعي. تأكد من الإنترنت ومن المفتاح بصفحة فينكس.";
    }

    /** Persistent on-screen reason: the specific cause, plus the fix hint. A tap dismisses it; the next successful answer clears it. */
    private String aiFailErr(final android.content.Context ctx, String why) {
        String r;
        if (Phoenix.key(ctx).length() < 10) r = "ما في مفتاح AI — ادخله في صفحة فينكس، أو فعّل فينكس أوفلاين";
        else r = why;
        if (r.length() > 180) r = r.substring(0, 180);
        return "تعذر سؤال الذكاء الاصطناعي\nالسبب: " + r + "\n(المس هنا للإخفاء)";
    }

    /** Short spoken reason for the automatic offline switch. */
    private String shortWhy(final android.content.Context ctx, String why) {
        if (Phoenix.key(ctx).length() < 10) return "لأن ما في مفتاح";
        if (why.contains("401") || why.contains("403")) return "لأن المفتاح مرفوض";
        if (why.contains("404")) return "لأن اسم النموذج غلط";
        if (why.contains("429")) return "لأن حصة المزود خلصت";
        if (why.contains("HTTP")) return "لأن المزود رفض الطلب";
        return "لأن ما في اتصال";
    }

    /** Speaks a setup/error notice a single time and goes back to idle. It never re-listens in conversation mode, so an error cannot repeat itself in a loop. */
    private void deliverOnce(final android.content.Context ctx, final String say, final boolean stopAfter) {
        h.post(new Runnable() { @Override public void run() { unquietNow(); } });
        PhoenixScreen.set("speaking", "", say);
        final Runnable done = new Runnable() { @Override public void run() { h.post(new Runnable() { @Override public void run() {
            busy = false; cmdMode = false; PhoenixScreen.set("idle", null, null);
            if (!running) return;
            if (stopAfter) { getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("ph_swiped", true).apply(); tapNote(PhoenixService.this); stopSelf(); }
            else h.postDelayed(relisten, Math.min(30000L, 2000L * Math.max(1, errStreak)));
        } }); } };
        speakChunks(ctx, chunk(say), 0, done);
    }

    /** Stops every kind of speech right now (cloud voice, on-device voice, system voice). */
    private void stopSpeechNow() {
        try { Orus.stop(); } catch (Throwable ignored) {}
        try { if (sysTts != null) sysTts.stop(); } catch (Throwable ignored) {}
    }

    private void deliver(final android.content.Context ctx, final String say, final String q) {
        h.post(new Runnable() { @Override public void run() { unquietNow(); } });
        PhoenixScreen.set("speaking", q, say);
        final Runnable done = new Runnable() { @Override public void run() { h.post(new Runnable() { @Override public void run() {
            busy = false;
            cmdMode = true; PhoenixScreen.set("listening", null, null); // stay in conversation: listen again right after speaking (also covers the SMS yes/no)
            h.postDelayed(relisten, 400);
        } }); } };
        speakChunks(ctx, chunk(say), 0, done);
    }

    private static ArrayList<String> chunk(String t) {
        ArrayList<String> out = new ArrayList<String>();
        String r = t.trim();
        while (r.length() > 900) {
            int cut = -1;
            for (int i = 900; i > 300; i--) { char c = r.charAt(i); if (c == '.' || c == '؟' || c == '?' || c == '!' || c == '\n' || c == '،') { cut = i + 1; break; } }
            if (cut < 0) cut = 900;
            out.add(r.substring(0, cut).trim()); r = r.substring(cut).trim();
        }
        if (r.length() > 0) out.add(r);
        return out;
    }

    // speaks every part in order (the whole answer, not a cut-off), then runs done
    // Offline mode never uses the system TTS (it can go through the network). Without a downloaded voice we stay silent and say why.
    private void noVoiceNotice(final android.content.Context ctx) {
        h.post(new Runnable() { @Override public void run() { android.widget.Toast.makeText(ctx, "الوضع أوفلاين: نزّل صوتاً من إعدادات الصوت عشان يحكي (ما بستخدم صوت النظام لأنه ممكن يستخدم الإنترنت)", android.widget.Toast.LENGTH_LONG).show(); } });
    }

    private void speakChunks(final android.content.Context ctx, final ArrayList<String> parts, final int i, final Runnable done) {
        if (i >= parts.size()) { done.run(); return; }
        final String part = parts.get(i);
        final Runnable next = new Runnable() { @Override public void run() { speakChunks(ctx, parts, i + 1, done); } };
        final Runnable sys = new Runnable() { @Override public void run() { h.post(new Runnable() { @Override public void run() { sysSpeak(part, next); } }); } };
        if (OfflineAi.useOffline(ctx)) { if (OfflineVoice.ready(ctx)) OfflineVoice.speak(ctx, part, next, next); else { noVoiceNotice(ctx); done.run(); } }
        else if (Orus.enabled(ctx) || OfflineVoice.ready(ctx)) Speech.say(ctx, part, next, sys);
        else sys.run();
    }

    private void sysSpeak(final String text, final Runnable done) {
        final SharedPreferences s = getSharedPreferences("settings", MODE_PRIVATE);
        final Runnable go = new Runnable() {
            @Override public void run() {
                try {
                    sysTts.setLanguage(new Locale(s.getString("tts_lang", "ar")));
                    sysTts.setSpeechRate(s.getFloat("tts_rate", 0.95f));
                    sysTts.setOnUtteranceProgressListener(new UtteranceProgressListener() {
                        @Override public void onStart(String u) {}
                        @Override public void onDone(String u) { done.run(); }
                        @Override public void onError(String u) { done.run(); }
                    });
                    Bundle p = new Bundle(); p.putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_MUSIC);
                    if (sysTts.speak(text, TextToSpeech.QUEUE_FLUSH, p, "ph" + System.currentTimeMillis()) != TextToSpeech.SUCCESS) done.run();
                } catch (Exception e) { done.run(); }
            }
        };
        if (sysTts != null && sysReady) { go.run(); return; }
        sysTts = new TextToSpeech(this, new TextToSpeech.OnInitListener() {
            @Override public void onInit(int st) { sysReady = st == TextToSpeech.SUCCESS; if (sysReady) go.run(); else done.run(); }
        });
    }

    // app swiped away: some phones stop the service with it. Ask the system to start it again in a moment (only if auto-start is on and he did not stop it)
    @Override public void onTaskRemoved(Intent rootIntent) {
        // closing the app = Phoenix off: silence, release the mic, stop the service, and do not schedule any restart
        h.removeCallbacksAndMessages(null); stopSpeechNow(); OfflineAi.stopRecording(); killRec(); busy = false; cmdMode = false;
        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("ph_swiped", true).apply();
        running = false;
        PhoenixScreen.set("idle", "", "");
        stopSelf();
        super.onTaskRemoved(rootIntent);
    }

    @Override public void onDestroy() {
        running = false;
        h.removeCallbacksAndMessages(null);
        stopSpeechNow(); OfflineAi.stopRecording();
        killRec();
        try { if (sysTts != null) sysTts.shutdown(); } catch (Exception ignored) {}
        unquietNow(); super.onDestroy();
    }
}
