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
    static final String ACT_ASK = "ask", ACT_STOP = "stop";
    static volatile boolean running;
    private static final Pattern WAKE = Pattern.compile("(هاي|هي|هاى|هيي|هلا|اهلا|hey|hi|hay|ay|يا)\\s*(فينكس|فونكس|فنكس|فينيكس|فونيكس|فينيكيس|phoenix|phonix|finix|fenix|feenix|phenix)");

    private final Handler h = new Handler(Looper.getMainLooper());
    private SpeechRecognizer rec;
    private boolean cmdMode, busy;
    private int errStreak;
    private long lastTurn;
    private final ArrayList<String[]> hist = new ArrayList<String[]>();
    private TextToSpeech sysTts; private boolean sysReady;
    private final Runnable relisten = new Runnable() { @Override public void run() { listen(); } };

    @Override public IBinder onBind(Intent i) { return null; }

    @Override public int onStartCommand(Intent in, int flags, int id) {
        String act = in == null ? null : in.getAction();
        if (ACT_STOP.equals(act)) { status("تم إيقاف الاستماع"); stopSelf(); return START_NOT_STICKY; }
        if (!running) {
            try {
                Notification n = buildNote();
                if (Build.VERSION.SDK_INT >= 29) startForeground(98, n, 128 /* FOREGROUND_SERVICE_TYPE_MICROPHONE */);
                else startForeground(98, n);
            } catch (Throwable t) {
                status("أندرويد رفض تشغيل المايك بالخلفية: " + t.getClass().getSimpleName() + ". افتح صفحة فينكس واضغط تشغيل");
                stopSelf();
                return START_NOT_STICKY;
            }
            running = true;
            if (!SpeechRecognizer.isRecognitionAvailable(this)) { status("الجهاز ما عنده خدمة تعرف على الصوت (Google)"); stopSelf(); return START_NOT_STICKY; }
            status("أسمعك، قول «هاي فينكس»");
            if (ACT_ASK.equals(act)) { cmdMode = true; beep(); }
            h.postDelayed(relisten, 400);
        } else if (ACT_ASK.equals(act) && !busy) {
            cmdMode = true; beep();
            h.removeCallbacks(relisten);
            killRec();
            h.postDelayed(relisten, 300);
        }
        return START_STICKY;
    }

    private Notification buildNote() {
        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (Build.VERSION.SDK_INT >= 26) nm.createNotificationChannel(new NotificationChannel("phoenix", "Phoenix", NotificationManager.IMPORTANCE_LOW));
        PendingIntent ask = PendingIntent.getService(this, 1, new Intent(this, PhoenixService.class).setAction(ACT_ASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        PendingIntent stop = PendingIntent.getService(this, 2, new Intent(this, PhoenixService.class).setAction(ACT_STOP), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        PendingIntent open = PendingIntent.getActivity(this, 3, new Intent(this, PhoenixActivity.class), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification.Builder b = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(this, "phoenix") : new Notification.Builder(this);
        b.setContentTitle("فينكس بيسمعك").setContentText("قول «هاي فينكس» أو اضغط اسأل الآن").setSmallIcon(android.R.drawable.ic_btn_speak_now)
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

    private void killRec() {
        if (rec != null) { try { rec.setRecognitionListener(null); rec.cancel(); rec.destroy(); } catch (Exception ignored) {} rec = null; }
    }

    private void listen() {
        if (!running || busy) return;
        killRec();
        try {
            rec = SpeechRecognizer.createSpeechRecognizer(this);
            rec.setRecognitionListener(new RecognitionListener() {
                @Override public void onReadyForSpeech(Bundle p) {}
                @Override public void onBeginningOfSpeech() {}
                @Override public void onRmsChanged(float v) {}
                @Override public void onBufferReceived(byte[] b) {}
                @Override public void onEndOfSpeech() {}
                @Override public void onPartialResults(Bundle p) {}
                @Override public void onEvent(int t, Bundle p) {}
                @Override public void onResults(Bundle r) { errStreak = 0; onText(r.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)); }
                @Override public void onError(int e) {
                    errStreak++;
                    if (e == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) { status("ما في إذن المايك. افتح صفحة فينكس واسمح"); stopSelf(); return; }
                    if (cmdMode && (e == SpeechRecognizer.ERROR_NO_MATCH || e == SpeechRecognizer.ERROR_SPEECH_TIMEOUT)) { cmdMode = false; status("ما سمعتك، قول «هاي فينكس» تاني"); }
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
            rec.startListening(i);
        } catch (Throwable t) {
            status("تعذر تشغيل التعرف على الصوت: " + t.getClass().getSimpleName());
            h.postDelayed(relisten, 3000);
        }
    }

    private void onText(ArrayList<String> alts) {
        if (alts == null || alts.isEmpty()) { h.postDelayed(relisten, 250); return; }
        if (cmdMode) { cmdMode = false; handle(alts.get(0)); return; }
        for (String a : alts) {
            Matcher m = WAKE.matcher(PollService.normAr(a));
            if (m.find()) {
                String rest = PollService.normAr(a);
                rest = rest.substring(Math.min(rest.length(), m.end())).trim();
                if (rest.length() > 2) { handle(rest); return; }
                cmdMode = true; beep(); status("تفضل، أنا أسمعك");
                h.postDelayed(relisten, 250);
                return;
            }
        }
        h.postDelayed(relisten, 200);
    }

    private void handle(final String q) {
        busy = true; killRec();
        status("بفكر...");
        final android.content.Context ctx = getApplicationContext();
        if (System.currentTimeMillis() - lastTurn > 5 * 60000L) hist.clear();
        lastTurn = System.currentTimeMillis();
        new Thread(new Runnable() {
            @Override public void run() {
                String ans;
                try {
                    ans = Phoenix.ask(ctx, new ArrayList<String[]>(hist), q);
                    hist.add(new String[]{"user", q}); hist.add(new String[]{"assistant", ans});
                    while (hist.size() > 12) hist.remove(0);
                    status("جاوبت");
                } catch (Throwable e) {
                    status("تعذر سؤال الذكاء الاصطناعي: " + String.valueOf(e.getMessage()).replaceAll("key=[^&\\s]+", ""));
                    ans = "ما قدرت أوصل للذكاء الاصطناعي. شوف صفحة فينكس.";
                }
                final String say = ans;
                final Runnable done = new Runnable() { @Override public void run() { h.post(new Runnable() { @Override public void run() { busy = false; h.postDelayed(relisten, 400); } }); } };
                if (Orus.enabled(ctx)) Orus.speak(ctx, say.length() > 1500 ? say.substring(0, 1500) : say, done, new Runnable() { @Override public void run() { h.post(new Runnable() { @Override public void run() { sysSpeak(say, done); } }); } });
                else h.post(new Runnable() { @Override public void run() { sysSpeak(say, done); } });
            }
        }).start();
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

    @Override public void onDestroy() {
        running = false;
        h.removeCallbacksAndMessages(null);
        killRec();
        try { if (sysTts != null) sysTts.shutdown(); } catch (Exception ignored) {}
        super.onDestroy();
    }
}
