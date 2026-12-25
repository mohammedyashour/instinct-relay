package com.instinct.relay;

import android.Manifest;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.StatFs;

import androidx.annotation.NonNull;
import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialException;

import com.google.android.libraries.identity.googleid.GetGoogleIdOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;
import com.google.firebase.auth.AuthCredential;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;
import com.google.firebase.auth.GoogleAuthProvider;
import com.google.firebase.auth.UserInfo;
import com.google.zxing.BarcodeFormat;
import com.google.zxing.common.BitMatrix;
import com.google.zxing.qrcode.QRCodeWriter;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import android.graphics.Bitmap;
import android.graphics.Color;
import androidx.core.content.FileProvider;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Calendar;
import java.util.HashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Map;

public class FlutterBridgeActivity extends FlutterActivity {
    public static final String WA = "https://wa.me/YOUR_ASSISTANT_WHATSAPP_NUMBER";
    private static final String CHANNEL = "com.instinct.relay/app";
    private static final int REQUEST_EXPORT_BACKUP = 9411;
    private static final int REQUEST_IMPORT_BACKUP = 9412;
    private static final int REQUEST_PICK_IMAGE = 9414;
    private static final int REQUEST_STEPS = 9415;
    private static final int REQUEST_PICK_ADHAN = 9416;
    private static final int REQUEST_MODEL_EXPORT = 9417;
    private static final int REQUEST_MODEL_IMPORT = 9418;
    private MethodChannel appChannel;
    private MethodChannel quranMedia;
    private MethodChannel.Result pendingModelResult;
    private String pendingModelKey = "";
    private MethodChannel.Result pendingAdhanResult;
    private MethodChannel.Result pendingStepsResult;
    private MethodChannel.Result pendingPickResult;
    private String pendingPickPrompt = "";
    private static final int REQUEST_MIC_PHOENIX = 9413;
    private MethodChannel.Result backupResult;
    private String backupPassword;
    private MethodChannel.Result pendingMicResult;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        captureRoute(getIntent());
    }

    @Override
    protected void onNewIntent(@NonNull Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        captureRoute(intent);
    }

    /** A notification tap carries the screen it should open; Dart takes it with "takeRoute". */
    private static void captureRoute(Intent i) {
        try {
            if (i == null) return;
            String r = Route.clean(i.getStringExtra(Route.EXTRA));
            if (r != null) Route.pending = r;
        } catch (Throwable ignored) { }
    }

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        appChannel = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), CHANNEL);
        appChannel.setMethodCallHandler(this::handle);
        quranMedia = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), QuranMediaService.CHANNEL);
        QuranMediaService.connect(quranMedia);
        quranMedia.setMethodCallHandler((call, result) -> {
            try {
                Number owner = call.argument("owner");
                if (owner == null) { result.error("bad_owner", "Missing player", null); return; }
                if (call.method.equals("clear")) {
                    QuranMediaService.clear(this, owner.longValue());
                } else if (call.method.equals("update")) {
                    Number at = call.argument("position"), duration = call.argument("duration"), rate = call.argument("rate");
                    QuranMediaService.update(this, owner.longValue(), call.argument("title"), call.argument("reciter"),
                        Boolean.TRUE.equals(call.argument("playing")), at.longValue(), duration.longValue(), rate.floatValue());
                } else { result.notImplemented(); return; }
                result.success(null);
            } catch (RuntimeException e) {
                result.error("quran_media", "Android media controls unavailable", null);
            }
        });
        SharedPreferences settings = getSharedPreferences("settings", MODE_PRIVATE);
        // Launch must never crash because of a background helper: each start is isolated and logged (Settings > error log).
        try { if (settings.getBoolean("service_enabled", true)) startRelay(); } catch (Throwable t) { CrashLog.record(this, "launch: start relay service", t); }
        try {
            if (settings.getBoolean("screen_mode", false) && ScreenModeService.canOverlay(this)) {
                ScreenModeService.start(this);
            }
        } catch (Throwable t) { CrashLog.record(this, "launch: screen mode service", t); }
        try { StepTracker.sample(this, false); } catch (Throwable t) { CrashLog.record(this, "launch: step sample", t); }
    }

    @Override
    public void cleanUpFlutterEngine(@NonNull FlutterEngine engine) {
        if (quranMedia != null) {
            quranMedia.setMethodCallHandler(null);
            QuranMediaService.disconnect(this, quranMedia);
            quranMedia = null;
        }
        super.cleanUpFlutterEngine(engine);
    }

    private MethodChannel.Result wirdPermissionResult;

    private void handle(MethodCall call, MethodChannel.Result result) {
        try {
            switch (call.method) {
                case "takeRoute": { String r = Route.pending; Route.pending = null; result.success(r); break; }
                case "quranAudioNetwork": {
                    android.net.ConnectivityManager cm = getSystemService(android.net.ConnectivityManager.class);
                    android.net.Network network = cm == null ? null : cm.getActiveNetwork();
                    android.net.NetworkCapabilities caps = network == null ? null : cm.getNetworkCapabilities(network);
                    result.success(cm == null ? "unknown" : network == null ? "offline" :
                            caps != null && caps.hasCapability(android.net.NetworkCapabilities.NET_CAPABILITY_VALIDATED)
                                    ? "online" : "unknown");
                    break;
                }
                case "quranAudioFreeBytes": result.success(new StatFs(getFilesDir().getAbsolutePath()).getAvailableBytes()); break;
                case "reminderHealth": result.success(ReminderHealth.state(this)); break;
                case "reminderTestAlert": result.success(QuranWirdAlarm.scheduleTest(this)); break;
                case "reminderHealthSettings": {
                    String setting = stringArg(call, "kind");
                    Intent target;
                    if ("notifications".equals(setting)) {
                        target = new Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, getPackageName());
                    } else if ("exact".equals(setting) && Build.VERSION.SDK_INT >= 31) {
                        target = new Intent(android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                Uri.parse("package:" + getPackageName()));
                    } else if ("battery".equals(setting)) {
                        target = new Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS);
                    } else { result.success(false); break; }
                    try { startActivity(target); result.success(true); }
                    catch (android.content.ActivityNotFoundException | SecurityException e) { result.success(false); }
                    break;
                }
                case "quranWirdState": result.success(QuranWirdAlarm.state(this)); break;
                case "quranWirdSet": {
                    Number minutes = call.argument("minutes");
                    QuranWirdAlarm.set(this, Boolean.TRUE.equals(call.argument("enabled")), minutes == null ? -1 : minutes.intValue());
                    result.success(QuranWirdAlarm.state(this)); break;
                }
                case "quranWirdNotificationSettings": {
                    if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission("android.permission.POST_NOTIFICATIONS") != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                        wirdPermissionResult = result;
                        requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"}, 32);
                        break;
                    } else {
                        startActivity(new Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, getPackageName()));
                    }
                    result.success(true); break;
                }
                case "dashboard": result.success(dashboard()); break;
                case "codeAiStart": {
                    Number mt = call.argument("maxTokens"), tp = call.argument("temp");
                    result.success(CodeAi.start(this, stringArg(call, "id"), stringArg(call, "model"), stringArg(call, "system"),
                            call.argument("roles"), call.argument("texts"),
                            mt == null ? 1024 : mt.intValue(), tp == null ? 0.2f : tp.floatValue(), appChannel));
                    break;
                }
                case "codeAiCancel": CodeAi.cancel(); result.success(true); break;
                case "collection": result.success(collection(call.argument("key"))); break;
                case "saveCollection": saveCollection(call, result); break;
                case "setPreference": setPreference(call, result); break;
                case "sendChat": sendChat(call, result); break;
                case "toggleService": toggleService(result); break;
                case "alarm": PollService.executeAlarm(this); result.success(true); break;
                case "say": PollService.executeSay(this, stringArg(call, "text")); result.success(true); break;
                case "stopAll": PollService.stopAll(); result.success(true); break;
                case "setHabit": setHabit(call, result); break;
                case "clearFinishedReminders": clearFinishedReminders(result); break;
                case "clearLog": Store.put(this, "log", new JSONArray()); result.success(true); break;
                case "clearMemory": Store.sp(this).edit().remove("mem").apply(); result.success(true); break;
                case "screenMode": setScreenMode(call, result); break;
                case "openAssistant": startActivity(new Intent(this, AskActivity.class)); result.success(true); break;
                case "requestPermissions": requestAppPermissions(); result.success(true); break;
                case "batterySettings": openBatterySettings(result); break;
                case "openWhatsApp": openWhatsApp(stringArg(call, "text"), result); break;
                case "prayerTimes": result.success(prayerTimes()); break;
                case "adhanPreview": result.success(Adhan.preview(this, stringArg(call, "voice"))); break;
                case "openTanzil": {
                    try {
                        startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://tanzil.net/")));
                        result.success(true);
                    } catch (android.content.ActivityNotFoundException ignored) {
                        result.success(false);
                    }
                    break;
                }
                case "openAppSettings": {
                    try {
                        android.content.Intent i = new android.content.Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:" + getPackageName()));
                        i.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK);
                        startActivity(i);
                    } catch (Exception ignored) {}
                    result.success(true); break;
                }
                case "adhanPreviewAlarm": result.success(Adhan.previewAlarm(this, stringArg(call, "voice"))); break;
                case "adhanDiagnose": result.success(Adhan.diagnose(this)); break;
                case "adhanStopPreview": Adhan.stop(this); result.success(true); break;
                case "modelExport": {
                    OfflineAi.M mm = ModelBackup.fromKey(stringArg(call, "key"));
                    if (mm == null || !OfflineAi.installed(this, mm)) { Map<String, Object> e = new HashMap<>(); e.put("ok", false); e.put("error", "النموذج مو منزّل أو ما ينفع للنسخ"); result.success(e); break; }
                    if (pendingModelResult != null) { Map<String, Object> e = new HashMap<>(); e.put("ok", false); e.put("error", "في عملية ثانية شغالة"); result.success(e); break; }
                    pendingModelResult = result; pendingModelKey = stringArg(call, "key");
                    Intent ei = new Intent(Intent.ACTION_CREATE_DOCUMENT);
                    ei.addCategory(Intent.CATEGORY_OPENABLE);
                    ei.setType("application/octet-stream");
                    ei.putExtra(Intent.EXTRA_TITLE, ModelBackup.suggestedName(mm));
                    startActivityForResult(ei, REQUEST_MODEL_EXPORT);
                    break;
                }
                case "modelImport": {
                    if (pendingModelResult != null) { Map<String, Object> e = new HashMap<>(); e.put("ok", false); e.put("error", "في عملية ثانية شغالة"); result.success(e); break; }
                    pendingModelResult = result;
                    Intent ii = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                    ii.addCategory(Intent.CATEGORY_OPENABLE);
                    ii.setType("*/*");
                    startActivityForResult(ii, REQUEST_MODEL_IMPORT);
                    break;
                }
                case "modelShare": {
                    Map<String, Object> e = new HashMap<>();
                    OfflineAi.M mm = ModelBackup.fromKey(stringArg(call, "key"));
                    if (mm == null || !OfflineAi.installed(this, mm)) { e.put("ok", false); e.put("error", "النموذج مو منزّل أو ما ينفع للمشاركة"); result.success(e); break; }
                    try {
                        android.net.Uri su = androidx.core.content.FileProvider.getUriForFile(this, "com.instinct.relay.files", OfflineAi.fileOf(this, mm));
                        Intent si = new Intent(Intent.ACTION_SEND);
                        si.setType("application/octet-stream");
                        si.putExtra(Intent.EXTRA_STREAM, su);
                        si.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                        startActivity(Intent.createChooser(si, "مشاركة النموذج"));
                        e.put("ok", true);
                    } catch (Throwable t) { e.put("ok", false); e.put("error", "تعذّرت المشاركة"); }
                    result.success(e);
                    break;
                }
                case "pickAdhanFile": {
                    pendingAdhanResult = result;
                    Intent pi = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                    pi.addCategory(Intent.CATEGORY_OPENABLE);
                    pi.setType("audio/*");
                    startActivityForResult(pi, REQUEST_PICK_ADHAN);
                    break;
                }
                case "exactAlarmStatus": { Map<String, Object> m = new HashMap<>(); m.put("allowed", Adhan.canExact(this)); result.success(m); break; }
                case "requestExactAlarm":
                    if (Build.VERSION.SDK_INT >= 31) startActivity(new Intent(android.provider.Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, android.net.Uri.parse("package:" + getPackageName())));
                    result.success(true); break;
                case "nextAlarms": {
                    List<Object> items = new ArrayList<>();
                    int cnt = 0;
                    for (Adhan.Ev e : Adhan.plan(this)) { if (cnt++ >= 6) break; Map<String, Object> m = new HashMap<>(); m.put("label", e.label); m.put("atMillis", e.at); items.add(m); }
                    Map<String, Object> out = new HashMap<>(); out.put("items", items); out.put("exact", Adhan.canExact(this)); result.success(out); break;
                }
                case "testChallengeAlarm": Adhan.fajrAlarm(this); result.success(true); break;
                case "memory": result.success(memory()); break;
                case "systemInfo": result.success(systemInfo()); break;
                case "filesDir": result.success(getFilesDir().getAbsolutePath()); break;
                case "exportBackup": chooseBackupExport(call, result); break;
                case "importBackup": chooseBackupImport(call, result); break;
                // Models & Offline AI
                case "modelsState": result.success(modelsState()); break;
                case "pickAndDescribe": pickAndDescribe(call, result); break;
                case "generateImage": {
                    final String gp = stringArg(call, "prompt");
                    new Thread(() -> {
                        final Map<String, Object> m = new HashMap<>();
                        try {
                            org.json.JSONObject r = ImageGen.generate(this, gp);
                            m.put("ok", r.optBoolean("ok")); m.put("path", r.optString("path")); m.put("error", r.optString("error")); m.put("left", r.optInt("left", -1));
                        } catch (Throwable e) { m.put("ok", false); m.put("error", "فشل التوليد"); }
                        runOnUiThread(() -> result.success(m));
                    }).start();
                    break;
                }
                case "imageOfflineModels": result.success(ImageOffline.list(this)); break;
                case "imageOfflineDownload": result.success(ImageOffline.download(this, stringArg(call, "id"), Boolean.TRUE.equals(call.argument("accepted")))); break;
                case "imageOfflinePause": ImageOffline.pause(this, stringArg(call, "id")); result.success(true); break;
                case "imageOfflineDelete": ImageOffline.delete(this, stringArg(call, "id")); result.success(true); break;
                case "imageOfflineStart": {
                    Number sz = call.argument("size"), stp = call.argument("steps"), sd = call.argument("seed");
                    result.success(ImageOffline.start(this, stringArg(call, "id"), stringArg(call, "prompt"), sz == null ? 0 : sz.intValue(), stp == null ? 0 : stp.intValue(), sd == null ? 0L : sd.longValue()));
                    break;
                }
                case "imageOfflineStatus": result.success(ImageOffline.status(this)); break;
                case "imageOfflineCancel": ImageOffline.cancel(this); result.success(true); break;
                case "alarmScreenState": result.success(AlarmScreenFix.state(this)); break;
                case "openAlarmScreenFix": result.success(AlarmScreenFix.openFix(this)); break;
                case "selfTestAlarm": { Number sec = call.argument("seconds"); result.success(SelfTest.scheduleAlarmTest(this, sec == null ? 0 : sec.intValue())); break; }
                case "saveGeneratedImage": result.success(ImageGen.saveToGallery(this, stringArg(call, "path"))); break;
                case "setVisionMode": getSharedPreferences("settings", MODE_PRIVATE).edit().putString("vision_mode", "online".equals(stringArg(call, "mode")) ? "online" : "offline").apply(); result.success(true); break;
                case "visionCancel": VisionAi.cancelRun(); result.success(true); break;
                case "modelAction": modelAction(call, result); break;
                case "speakText": { // games caller voice: the chosen offline voice first, then the system voice. Never the online voice.
                    final String say = stringArg(call, "text");
                    if (say != null && say.trim().length() > 0) {
                        final android.content.Context sctx = getApplicationContext();
                        final String st = say.length() > 300 ? say.substring(0, 300) : say;
                        final String loc = stringArg(call, "locale");
                        if (loc != null && loc.toLowerCase(java.util.Locale.ROOT).startsWith("en")) { gameSpeakEnglish(sctx, st); }
                        else if (OfflineVoice.ready(sctx)) OfflineVoice.speak(sctx, st, null, new Runnable() { @Override public void run() { PollService.executeSaySystem(sctx, st); } });
                        else PollService.executeSaySystem(sctx, st);
                    }
                    result.success(true); break;
                }
                case "stopSpeech": Orus.stop(); try { if (gameTts != null) gameTts.stop(); } catch (Throwable ignored) {} result.success(true); break;
                case "openModels": startActivity(new Intent(this, ModelsActivity.class)); result.success(true); break;
                case "openOfflineChat": startActivity(new Intent(this, OfflineChatActivity.class)); result.success(true); break;
                // Phoenix Siri-like Assistant
                case "phoenixState": result.success(phoenixState()); break;
                case "phoenixAskVoice": phoenixAskVoice(result); break;
                case "phoenixAskText": phoenixAskText(call, result); break;
                case "phoenixConfirm": phoenixConfirm(call, result); break;
                case "phoenixStop": phoenixStop(result); break;
                case "phoenixToggleListen": phoenixToggleListen(call, result); break;
                case "phoenixSaveConfig": phoenixSaveConfig(call, result); break;
                case "openPhoenixScreen": PhoenixScreen.open(this); result.success(true); break;
                case "bootPending": result.success(Mailbox.bootstrapPending(this)); break;
                case "linkState": result.success(Mailbox.bootstrapPending(this) ? "pending" : (Account.linked(this) && "ok".equals(getSharedPreferences("mailbox", MODE_PRIVATE).getString("rekey_diag", "")) ? "linked" : "none")); break;
                case "getMirror": result.success(Mailbox.mirrorOn(this)); break;
                case "setMirror": Mailbox.setMirror(this, Boolean.TRUE.equals(call.argument("on"))); result.success(true); break;
                case "askNotifications": {
                    SharedPreferences np = getSharedPreferences("settings", MODE_PRIVATE);
                    Map<String, Object> o = new HashMap<>();
                    boolean needPerm = android.os.Build.VERSION.SDK_INT >= 33
                            && checkSelfPermission("android.permission.POST_NOTIFICATIONS") != android.content.pm.PackageManager.PERMISSION_GRANTED;
                    if (needPerm && !np.getBoolean("notif_asked", false)) {
                        np.edit().putBoolean("notif_asked", true).apply();
                        requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"}, 31);
                    }
                    o.put("showBatteryHint", !np.getBoolean("battery_hint", false));
                    np.edit().putBoolean("battery_hint", true).apply();
                    result.success(o);
                    break;
                }
                case "openBatterySettings":
                    try { startActivity(new Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)); } catch (Throwable ignored) {}
                    result.success(true);
                    break;
                case "openPhoenixSettings": startActivity(new Intent(this, PhoenixActivity.class)); result.success(true); break;
                // Auth & Account Linking
                case "authState": result.success(authState()); break;
                case "pointsWalletSync": pointsWalletSync(call, result); break;
                case "authSignInGoogle": authSignInGoogle(call, result); break;
                case "authSignInEmail": authSignInEmail(call, result); break;
                case "authSignUpEmail": authSignUpEmail(call, result); break;
                case "authVerifyAndBind": authVerifyAndBind(call, result); break;
                case "authResetPassword": authResetPassword(call, result); break;
                case "authSignOut": authSignOut(result); break;
                case "needsReauth": new Thread(() -> { Map<String, Object> o = new HashMap<>(); try { JSONObject j = AccountDelete.reauthState(); o.put("needed", j.optBoolean("needed", true)); o.put("provider", j.optString("provider", "")); o.put("ageSeconds", j.optLong("ageSeconds", -1)); } catch (Throwable e) { o.put("needed", true); o.put("provider", ""); o.put("ageSeconds", -1L); } runOnUiThread(() -> result.success(o)); }, "needs-reauth").start(); break;
                case "deleteAccountFully": {
                    final boolean keep = Boolean.TRUE.equals(call.argument("keepModels"));
                    new Thread(() -> {
                        JSONObject j = AccountDelete.run(this, keep);
                        Map<String, Object> o = new HashMap<>(); o.put("ok", j.optBoolean("ok", false)); o.put("stage", j.optString("stage", "")); o.put("error", j.optString("error", ""));
                        runOnUiThread(() -> result.success(o));
                        if (j.optBoolean("ok", false)) new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> { finishAffinity(); System.exit(0); }, 1500);
                    }, "delete-account").start();
                    break;
                }
                case "accountAction": accountAction(call, result); break;
                case "openAuth":
                    startActivity(new Intent(this, AuthActivity.class).putExtra("mode", stringArg(call, "mode")));
                    result.success(true);
                    break;
                case "openAccount": startActivity(new Intent(this, AccountActivity.class)); result.success(true); break;
                // v2.92 native pages
                case "openPrayer": startActivity(new Intent(this, PrayerActivity.class)); result.success(true); break;
                case "openSteps": // old plain Steps screen removed: same as requestStepsPermission
                case "requestStepsPermission": requestStepsPermission(result); break;
                case "stepsStatus": result.success(stepsStatus()); break;
                case "openDeliveryCheck": startActivity(new Intent(this, DeliveryCheckActivity.class)); result.success(true); break;
                // Profile & QR WhatsApp share
                case "getProfile": result.success(getProfile()); break;
                case "saveProfile": saveProfile(call, result); break;
                case "sharePairQrWhatsApp": sharePairQrWhatsApp(call, result); break;
                default: result.notImplemented();
            }
        } catch (Exception e) {
            result.error("native_error", e.getMessage(), null);
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        SharedPreferences settings = getSharedPreferences("settings", MODE_PRIVATE);
        if (settings.getBoolean("screen_mode_pending", false) && ScreenModeService.canOverlay(this)) {
            settings.edit().putBoolean("screen_mode_pending", false).putBoolean("screen_mode", true).apply();
            ScreenModeService.start(this);
        }
        StepTracker.sample(this, false);
        Adhan.scheduleAll(this);
        // linked phone: fetch commands right now and keep the fast 20 s window open while the app is on screen
        if (Account.linked(this)) { PollService.kick(this); new Thread(() -> { try { synchronized (Mailbox.class) { Mailbox.pollOnce(getApplicationContext(), 0); } } catch (Throwable ignored) {} }, "resume-poll").start(); }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, @NonNull String[] permissions, @NonNull int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults);
        if (requestCode == 32 && wirdPermissionResult != null) {
            MethodChannel.Result cb = wirdPermissionResult;
            wirdPermissionResult = null;
            cb.success(true);
            return;
        }
        if (requestCode == REQUEST_STEPS && pendingStepsResult != null) {
            MethodChannel.Result cb = pendingStepsResult;
            pendingStepsResult = null;
            if (StepTracker.permitted(this)) StepTracker.sample(this, true);
            cb.success(stepsStatus());
            return;
        }
        if (requestCode == REQUEST_MIC_PHOENIX && pendingMicResult != null) {
            MethodChannel.Result cb = pendingMicResult;
            pendingMicResult = null;
            if (grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                startPhoenixService(true);
                cb.success(true);
            } else {
                cb.success(false);
            }
        }
    }

    // ---------- Backup ----------
    private void chooseBackupExport(MethodCall call, MethodChannel.Result result) {
        if (backupResult != null) { result.error("busy", "في عملية نسخة احتياطية شغّالة", null); return; }
        backupPassword = stringArg(call, "password");
        if (backupPassword.length() < 8) { result.error("password", "كلمة السر يجب أن تكون 8 أحرف على الأقل", null); return; }
        backupResult = result;
        Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("application/octet-stream");
        intent.putExtra(Intent.EXTRA_LOCAL_ONLY, true);
        intent.putExtra(Intent.EXTRA_TITLE, "instinct-backup-" + Streaks.day(0) + ".irb");
        try { startActivityForResult(intent, REQUEST_EXPORT_BACKUP); }
        catch (RuntimeException e) { backupResult = null; backupPassword = null; throw e; }
    }

    private void chooseBackupImport(MethodCall call, MethodChannel.Result result) {
        if (backupResult != null) { result.error("busy", "في عملية نسخة احتياطية شغّالة", null); return; }
        backupPassword = stringArg(call, "password");
        if (backupPassword.isEmpty()) { result.error("password", "أدخل كلمة سر النسخة", null); return; }
        backupResult = result;
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        intent.putExtra(Intent.EXTRA_LOCAL_ONLY, true);
        try { startActivityForResult(intent, REQUEST_IMPORT_BACKUP); }
        catch (RuntimeException e) { backupResult = null; backupPassword = null; throw e; }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQUEST_MODEL_EXPORT || requestCode == REQUEST_MODEL_IMPORT) {
            final MethodChannel.Result cb = pendingModelResult; pendingModelResult = null;
            final String mkey = pendingModelKey; pendingModelKey = "";
            if (cb == null) return;
            if (resultCode != RESULT_OK || data == null || data.getData() == null) { Map<String, Object> m = new HashMap<>(); m.put("ok", false); m.put("cancelled", true); m.put("error", "ما اخترت شي"); cb.success(m); return; }
            final android.net.Uri mu = data.getData();
            final boolean isExport = requestCode == REQUEST_MODEL_EXPORT;
            new Thread(() -> {
                Map<String, Object> r;
                OfflineAi.M mm = isExport ? ModelBackup.fromKey(mkey) : null;
                if (isExport) {
                    if (mm == null) { r = new HashMap<>(); r.put("ok", false); r.put("error", "نموذج غير معروف"); }
                    else r = ModelBackup.exportTo(this, mm, mu);
                } else r = ModelBackup.importFrom(this, mu);
                final Map<String, Object> fr = r;
                runOnUiThread(() -> cb.success(fr));
            }).start();
            return;
        }
        if (requestCode == REQUEST_PICK_ADHAN) {
            MethodChannel.Result cb = pendingAdhanResult; pendingAdhanResult = null;
            if (cb == null) return;
            Map<String, Object> m = new HashMap<>();
            if (resultCode != RESULT_OK || data == null || data.getData() == null) { m.put("ok", false); m.put("error", "ما اخترت ملف"); cb.success(m); return; }
            final android.net.Uri u = data.getData();
            new Thread(() -> {
                Map<String, Object> r = new HashMap<>();
                try (java.io.InputStream in = getContentResolver().openInputStream(u); java.io.FileOutputStream out = new java.io.FileOutputStream(Adhan.customFile(this))) {
                    byte[] buf = new byte[65536]; long total = 0; int n;
                    while ((n = in.read(buf)) > 0) { total += n; if (total > 30L * 1024 * 1024) throw new java.io.IOException("big"); out.write(buf, 0, n); }
                    String name = "ملفي";
                    try (android.database.Cursor cu = getContentResolver().query(u, null, null, null, null)) { if (cu != null && cu.moveToFirst()) { int i = cu.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME); if (i >= 0) name = cu.getString(i); } } catch (Throwable ignored) {}
                    boolean playable = Adhan.preview(this, "custom");
                    Adhan.stop(this);
                    if (!playable) { Adhan.customFile(this).delete(); r.put("ok", false); r.put("error", "الملف مو صوتي أو ما انفتح"); }
                    else { getSharedPreferences("settings", MODE_PRIVATE).edit().putString("adhanCustomName", name).apply(); r.put("ok", true); r.put("name", name); }
                } catch (Throwable e) { Adhan.customFile(this).delete(); r.put("ok", false); r.put("error", "تعذّر نسخ الملف (الحد 30 ميغا)"); }
                runOnUiThread(() -> cb.success(r));
            }).start();
            return;
        }
        if (requestCode == REQUEST_PICK_IMAGE) {
            MethodChannel.Result cb = pendingPickResult; pendingPickResult = null;
            if (cb == null) return;
            if (resultCode != RESULT_OK || data == null || data.getData() == null) { cb.success(visionFail("ما اخترت صورة")); return; }
            describePicked(data.getData(), pendingPickPrompt, cb);
            return;
        }
        if (requestCode != REQUEST_EXPORT_BACKUP && requestCode != REQUEST_IMPORT_BACKUP) return;
        MethodChannel.Result callback = backupResult;
        if (callback == null || backupPassword == null) return;
        if (resultCode != RESULT_OK || data == null || data.getData() == null) {
            backupResult = null;
            backupPassword = null;
            callback.success(false);
            return;
        }
        final Uri uri = data.getData();
        final String password = backupPassword;
        backupPassword = null;
        new Thread(() -> {
            String message;
            boolean ok = false;
            try {
                if (requestCode == REQUEST_EXPORT_BACKUP) {
                    byte[] encrypted = Backup.export(this, password.toCharArray());
                    try (OutputStream stream = getContentResolver().openOutputStream(uri)) {
                        if (stream == null) throw new Exception("تعذر فتح الملف");
                        stream.write(encrypted);
                    }
                    message = "انحفظت النسخة المشفرة";
                } else {
                    ByteArrayOutputStream bytes = new ByteArrayOutputStream();
                    try (InputStream stream = getContentResolver().openInputStream(uri)) {
                        if (stream == null) throw new Exception("تعذر فتح الملف");
                        byte[] buffer = new byte[8192];
                        int count;
                        while ((count = stream.read(buffer)) != -1) {
                            if (bytes.size() + count > Backup.MAX_FILE_BYTES) throw new IllegalArgumentException("Backup too large");
                            bytes.write(buffer, 0, count);
                        }
                    }
                    String reminders = Backup.restore(this, password.toCharArray(), bytes.toByteArray());
                    message = "انرجعت البيانات المتوفرة بالنسخة، ومنها " + reminders + " تذكيرات";
                }
                ok = true;
            } catch (Exception error) {
                message = requestCode == REQUEST_IMPORT_BACKUP ? "ما اكتمل الاستيراد. افحص كلمة السر وملف النسخة." : "تعذر إنشاء النسخة الاحتياطية";
            }
            Map<String, Object> outcome = new HashMap<>();
            outcome.put("ok", ok);
            outcome.put("message", message);
            runOnUiThread(() -> {
                backupResult = null;
                callback.success(outcome);
            });
        }).start();
    }

    // ---------- Dashboard & Preferences ----------
    private Map<String, Object> dashboard() {
        SharedPreferences settings = getSharedPreferences("settings", MODE_PRIVATE);
        SharedPreferences relay = getSharedPreferences("relay", MODE_PRIVATE);
        Map<String, Object> data = new HashMap<>();
        data.put("serviceEnabled", PollService.running);
        data.put("lastOk", relay.getLong("last_ok", 0L));
        data.put("lastError", relay.getString("last_error", ""));
        data.put("lastCommand", relay.getString("last_cmd", ""));
        data.put("lastCommandAt", relay.getLong("last_cmd_ts", 0L));
        data.put("prayerEnabled", settings.getBoolean("prayer_on", false));
        data.put("focusEnabled", settings.getBoolean("focus_on", false));
        data.put("screenMode", settings.getBoolean("screen_mode", false));
        data.put("city", settings.getInt("city", 0));
        data.put("prayerSpeak", settings.getBoolean("prayer_speak", false));
        data.put("prayerBefore", settings.getInt("prayer_before", 0));
        data.put("speakAll", settings.getBoolean("speak_all", false));
        data.put("speakReminder", settings.getBoolean("speak_rem", true));
        data.put("speakMessages", settings.getBoolean("speak_msg", true));
        data.put("speakHabits", settings.getBoolean("speak_habit", true));
        data.put("habitNotify", settings.getBoolean("habit_notify", true));
        data.put("pollMs", settings.getLong("poll_ms", 30000L));
        data.put("alarmMs", settings.getLong("alarm_ms", 60000L));
        data.put("alarmVol", settings.getInt("alarm_vol", 0));
        data.put("respectDnd", settings.getBoolean("respect_dnd", false));
        data.put("ttsLang", settings.getString("tts_lang", "ar"));
        data.put("ttsRate", settings.getFloat("tts_rate", 0.95f));
        data.put("ttsPitch", settings.getFloat("tts_pitch", 1.0f));
        data.put("focusStart", settings.getInt("focus_start", 900));
        data.put("focusEnd", settings.getInt("focus_end", 1410));
        data.put("uiTheme", settings.getString("ui_theme", "system"));
        long steps = StepTracker.todaySteps(this);
        data.put("steps", steps);
        data.put("visionMode", getSharedPreferences("settings", MODE_PRIVATE).getString("vision_mode", "offline"));
        data.put("stepsPermitted", StepTracker.permitted(this));
        data.put("linkDiag", Mailbox.diag(this).toString());
        {
            SharedPreferences ps = getSharedPreferences("settings", MODE_PRIVATE);
            data.put("adhanOn", ps.getBoolean("adhanOn", false));
            data.put("adhanPrayers", ps.getString("adhanPrayers", "0,2,3,4,5"));
            data.put("adhanRhythmOn", ps.getBoolean("adhanRhythmOn", false));
            data.put("adhanRhythmPre", ps.getInt("adhanRhythmPre", 10));
            data.put("adhanRhythmAfter", ps.getString("adhanRhythmAfter", "4:20"));
            data.put("adhanFlipSilence", ps.getBoolean("adhanFlipSilence", true));
            data.put("adhanVoice", ps.getString("adhanVoice", "cc0"));
            data.put("adhanCustomName", ps.getString("adhanCustomName", ""));
            data.put("fajrAlarmOn", ps.getBoolean("fajrAlarmOn", false));
            data.put("fajrOffsetMin", ps.getInt("fajrOffsetMin", 0));
            data.put("alarmChallenge", ps.getString("alarmChallenge", "none"));
            data.put("challengeLevel", ps.getString("challengeLevel", "easy"));
            data.put("exactAlarmAllowed", Adhan.canExact(this));
            data.put("nextAlarm", Adhan.nextText(this));
            data.put("stepsGoal", ps.getInt("stepsGoal", 5000));
            data.put("stepsGoalNotify", ps.getBoolean("stepsGoalNotify", true));
            String today = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US).format(new java.util.Date());
            java.util.List<Object> sh = new java.util.ArrayList<>();
            String sday = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ENGLISH).format(new java.util.Date());
            boolean hasToday = false;
            org.json.JSONArray hj = StepTracker.history(this);
            for (int i = 0; i < hj.length(); i++) {
                org.json.JSONObject ho = hj.optJSONObject(i);
                if (ho == null) continue;
                Map<String, Object> hm = new HashMap<>();
                hm.put("d", ho.optString("d")); hm.put("s", ho.optLong("s"));
                if (sday.equals(ho.optString("d"))) hasToday = true;
                sh.add(hm);
            }
            if (!hasToday) { Map<String, Object> hm = new HashMap<>(); hm.put("d", sday); hm.put("s", StepTracker.todaySteps(this)); sh.add(hm); }
            data.put("stepsHistory", sh);
            data.put("creditsLimit", 50);
            data.put("creditsLeft", Credits.leftLocal(this));
            data.put("creditsOptIn", Credits.optedIn(this));
            data.put("imagesDailyLimit", 3);
            data.put("imagesLeftToday", today.equals(ps.getString("imgLeftDay", "")) ? Math.max(0, ps.getInt("imgLeft", 3)) : 3);
            String iv = ps.getString("interests", "");
            java.util.List<String> ia = new java.util.ArrayList<>();
            if (!iv.isEmpty()) for (String x : iv.split(",")) ia.add(x);
            data.put("interests", ia);
            data.put("imageGenNoticeAck", ps.getBoolean("imageGenNoticeAck", false));
        }
        data.put("stepsSensor", StepTracker.hasSensor(this));
        data.put("stepMeters", StepTracker.meters(steps));
        data.put("stepKcal", StepTracker.kcal(this, steps));
        data.put("phoenixRunning", PhoenixService.running);
        data.put("chosenLlm", OfflineAi.chosenLlm(this));
        data.put("chosenLlmLabel", OfflineAi.chosenLabel(this));
        data.put("chosenLlmParamsB", OfflineAi.paramsB(OfflineAi.chosenLlm(this)));
        data.put("chosenVoice", OfflineVoice.selected(this));
        int installedCount = 0;
        for (OfflineAi.M m : OfflineAi.MODELS) if (OfflineAi.installed(this, m)) installedCount++;
        for (OfflineVoice.M m : OfflineVoice.MODELS) if (OfflineVoice.installed(this, m)) installedCount++;
        data.put("installedModelsCount", installedCount);
        data.put("accountLinked", Account.linked(this) && !Mailbox.bootstrapPending(this));
        data.put("accountLinkPending", Account.linked(this) && Mailbox.bootstrapPending(this));
        data.put("accountBound", settings.getBoolean("acct_bound", false));
        data.put("accountBaked", Account.baked());
        boolean profileDone = isProfileDoneForCurrentUser(settings);
        data.put("pairSkipped", profileDone && settings.getBoolean("pair_skipped", false));
        data.put("profileDone", profileDone);
        data.put("religion", settings.getString("religion", "muslim"));
        Map<String, Object> prof = getProfile();
        data.put("profileName", prof.get("name"));
        data.put("profileCountry", prof.get("country"));
        data.put("profileBirth", prof.get("birthDate"));
        boolean signedIn = false;
        String email = "";
        String displayName = "";
        try {
            if (FirebaseBoot.init(this)) {
                FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
                if (u != null) {
                    signedIn = true;
                    if (u.getEmail() != null) email = u.getEmail();
                    if (u.getDisplayName() != null) displayName = u.getDisplayName();
                }
            }
        } catch (Throwable ignored) {}
        data.put("signedIn", signedIn);
        data.put("accountEmail", email);
        data.put("accountDisplayName", displayName);
        data.put("chat", collection("chat"));
        data.put("reminders", collection("rem"));
        data.put("logs", collection("log"));
        data.put("receipts", collection("receipts"));
        data.put("habits", habits());
        data.put("points", Points.total(this));
        try { data.put("appVersion", getPackageManager().getPackageInfo(getPackageName(), 0).versionName); } catch (Throwable ignored) {}
        data.put("prayer", prayerTimes());
        return data;
    }

    private Map<String, Object> habits() {
        JSONObject all = Streaks.load(this);
        Map<String, Object> out = new HashMap<>();
        for (String key : Streaks.KEYS) {
            Map<String, Object> row = new HashMap<>();
            row.put("state", Streaks.state(all, key, Streaks.day(0)));
            row.put("streak", Streaks.streak(all, key));
            row.put("name", Streaks.NAMES[Arrays.asList(Streaks.KEYS).indexOf(key)]);
            out.put(key, row);
        }
        return out;
    }

    private Object collection(String key) {
        JSONArray array = Store.get(this, key == null ? "" : key);
        ArrayList<Map<String, Object>> list = new ArrayList<>();
        for (int i = 0; i < array.length(); i++) {
            JSONObject obj = array.optJSONObject(i);
            if (obj == null) continue;
            Map<String, Object> row = new HashMap<>();
            Iterator<String> keys = obj.keys();
            while (keys.hasNext()) {
                String name = keys.next();
                Object value = obj.opt(name);
                if (value == JSONObject.NULL) value = null;
                row.put(name, value);
            }
            list.add(row);
        }
        return list;
    }

    private void saveCollection(MethodCall call, MethodChannel.Result result) throws Exception {
        String key = stringArg(call, "key");
        JSONArray array = new JSONArray();
        Object value = call.argument("items");
        if (value instanceof List) {
            for (Object item : (List<?>) value) array.put(new JSONObject((Map<?, ?>) item));
        }
        Store.put(this, key, array);
        result.success(true);
    }

    private void setPreference(MethodCall call, MethodChannel.Result result) {
        String key = stringArg(call, "key");
        Object value = call.argument("value");
        SharedPreferences.Editor editor = getSharedPreferences("settings", MODE_PRIVATE).edit();
        if ("interests".equals(key) && value instanceof java.util.List) {
            final java.util.ArrayList<String> ids = new java.util.ArrayList<>();
            for (Object o : (java.util.List<?>) value) { String x = String.valueOf(o).replaceAll("[^a-z0-9_]", ""); if (!x.isEmpty() && x.length() <= 24 && !ids.contains(x) && ids.size() < 20) ids.add(x); }
            editor.putString("interests", android.text.TextUtils.join(",", ids)).apply();
            try { if (FirebaseBoot.init(this) && FirebaseAuth.getInstance().getCurrentUser() != null) new Thread(() -> ProfileSync.pushInterests(ids), "interests-push").start(); } catch (Throwable ignored) {}
            result.success(true);
            return;
        }
        if (value instanceof Boolean) editor.putBoolean(key, (Boolean) value);
        else if (("poll_ms".equals(key) || "alarm_ms".equals(key)) && value instanceof Number) editor.putLong(key, ((Number) value).longValue());
        else if (value instanceof Integer) editor.putInt(key, (Integer) value);
        else if (value instanceof Long) editor.putLong(key, (Long) value);
        else if (value instanceof Number) editor.putFloat(key, ((Number) value).floatValue());
        else if (value instanceof String) editor.putString(key, (String) value);
        editor.apply();
        if (key != null && (key.startsWith("adhan") || key.startsWith("fajr") || "alarmChallenge".equals(key) || "challengeLevel".equals(key) || "city".equals(key) || "prayer_on".equals(key) || "religion".equals(key))) Adhan.scheduleAll(this);
        if ("service_enabled".equals(key)) {
            if (Boolean.TRUE.equals(value)) startRelay(); else stopService(new Intent(this, PollService.class));
        }
        if ("prayer_on".equals(key) || "city".equals(key) || "focus_on".equals(key)) {
            if (getSharedPreferences("settings", MODE_PRIVATE).getBoolean("service_enabled", true)) startRelay();
        }
        result.success(true);
    }

    private void toggleService(MethodChannel.Result result) {
        boolean enabled = !PollService.running;
        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("service_enabled", enabled).apply();
        if (enabled) startRelay(); else stopService(new Intent(this, PollService.class));
        result.success(enabled);
    }

    private void startRelay() {
        Intent service = new Intent(this, PollService.class);
        if (Build.VERSION.SDK_INT >= 26) startForegroundService(service); else startService(service);
    }

    private void sendChat(MethodCall call, MethodChannel.Result result) {
        String text = stringArg(call, "text").trim();
        if (text.isEmpty()) { result.success(false); return; }
        Store.chat(this, false, text);
        if (Account.linked(this)) { // linked phone: seal the message into the encrypted mailbox (server sees only ciphertext)
            final String t = text;
            new Thread(() -> {
                boolean ok = false;
                try { ok = Mailbox.sendReply(this, new org.json.JSONObject().put("type", "chat").put("text", t).put("ts", System.currentTimeMillis() / 1000L)); } catch (Throwable ignored) {}
                final boolean fok = ok;
                runOnUiThread(() -> {
                    if (!fok) Store.chat(this, true, "تنبيه: الرسالة ما وصلت، تأكد من الإنترنت وحاول مرة ثانية.");
                    result.success(fok);
                });
            }).start();
            return;
        }
        Uplink.send(this, text, "app", ok -> runOnUiThread(() -> {
            if (!ok) Store.chat(this, true, "تنبيه: الرسالة ما وصلت، تأكد من اتصال الخدمة وحاول مرة ثانية.");
            result.success(ok);
        }));
    }

    private void setHabit(MethodCall call, MethodChannel.Result result) {
        String key = stringArg(call, "key");
        int state = call.argument("state") == null ? 0 : ((Number) call.argument("state")).intValue();
        if (!Arrays.asList(Streaks.KEYS).contains(key)) { result.error("habit", "Unknown habit", null); return; }
        Streaks.set(this, key, Streaks.day(0), state);
        Points.onChange(this, key, Streaks.day(0), state);
        result.success(dashboard());
    }

    private void clearFinishedReminders(MethodChannel.Result result) {
        JSONArray reminders = Store.get(this, "rem"), keep = new JSONArray();
        for (int i = 0; i < reminders.length(); i++) {
            JSONObject item = reminders.optJSONObject(i);
            if (item != null && !item.optBoolean("done")) keep.put(item);
        }
        Store.put(this, "rem", keep);
        result.success(true);
    }

    private void setScreenMode(MethodCall call, MethodChannel.Result result) {
        boolean enabled = Boolean.TRUE.equals(call.argument("enabled"));
        SharedPreferences settings = getSharedPreferences("settings", MODE_PRIVATE);
        if (enabled) {
            if (ScreenModeService.canOverlay(this)) {
                settings.edit().putBoolean("screen_mode", true).apply();
                ScreenModeService.start(this);
                result.success(true);
            } else {
                settings.edit().putBoolean("screen_mode_pending", true).apply();
                Intent intent = new Intent(android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:" + getPackageName()));
                startActivity(intent);
                result.success(false);
            }
        } else {
            settings.edit().putBoolean("screen_mode", false).putBoolean("screen_mode_pending", false).apply();
            ScreenModeService.stop(this);
            result.success(true);
        }
    }

    private Map<String, Object> prayerTimes() {
        SharedPreferences settings = getSharedPreferences("settings", MODE_PRIVATE);
        int city = Math.max(0, Math.min(settings.getInt("city", 0), Prayer.CITY.length - 1));
        Calendar day = Calendar.getInstance();
        double[] values = Prayer.times(this, Prayer.CITY[city][0], Prayer.CITY[city][1], day);
        Map<String, Object> out = new HashMap<>();
        out.put("city", Prayer.CITY_NAMES[city]);
        out.put("names", Arrays.asList(Prayer.NAMES));
        ArrayList<String> times = new ArrayList<>();
        for (double value : values) times.add(Prayer.fmt(value));
        out.put("times", times);
        return out;
    }

    private Map<String, Object> systemInfo() {
        Map<String, Object> out = new HashMap<>();
        out.put("serviceEnabled", getSharedPreferences("settings", MODE_PRIVATE).getBoolean("service_enabled", true));
        out.put("overlayAllowed", ScreenModeService.canOverlay(this));
        out.put("androidVersion", Build.VERSION.RELEASE);
        out.put("appVersion", "2.92");
        out.put("speechStatus", getSharedPreferences("settings", MODE_PRIVATE).getString("speech_status", "لا يوجد"));
        out.put("commandStatus", getSharedPreferences("settings", MODE_PRIVATE).getString("cmd_status", "لا يوجد"));
        return out;
    }

    private Object memory() {
        JSONObject memory = Memory.current(this);
        if (memory == null) return null;
        Map<String, Object> out = new HashMap<>();
        out.put("at", memory.optLong("at", 0));
        out.put("exp", memory.optLong("exp", 0));
        JSONArray items = memory.optJSONArray("items");
        ArrayList<Map<String, Object>> rows = new ArrayList<>();
        for (int i = 0; items != null && i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            Map<String, Object> row = new HashMap<>();
            row.put("section", item.optString("s"));
            row.put("text", item.optString("t"));
            rows.add(row);
        }
        out.put("items", rows);
        return out;
    }

    private void openWhatsApp(String text, MethodChannel.Result result) {
        try {
            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(WA + "?text=" + Uri.encode(text)));
            startActivity(intent);
            result.success(true);
        } catch (Exception error) { result.success(false); }
    }

    private void requestAppPermissions() {
        ArrayList<String> permissions = new ArrayList<>();
        if (Build.VERSION.SDK_INT >= 33) permissions.add("android.permission.POST_NOTIFICATIONS");
        permissions.add("android.permission.RECORD_AUDIO");
        permissions.add("android.permission.READ_CONTACTS");
        permissions.add("android.permission.CALL_PHONE");
        if (Build.VERSION.SDK_INT >= 29) permissions.add("android.permission.ACTIVITY_RECOGNITION");
        if (Build.VERSION.SDK_INT >= 23) requestPermissions(permissions.toArray(new String[0]), 72);
    }

    private void openBatterySettings(MethodChannel.Result result) {
        try {
            android.os.PowerManager power = (android.os.PowerManager) getSystemService(POWER_SERVICE);
            if (Build.VERSION.SDK_INT >= 23 && !power.isIgnoringBatteryOptimizations(getPackageName())) {
                Intent intent = new Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    Uri.parse("package:" + getPackageName()));
                startActivity(intent);
            } else {
                Intent intent = new Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:" + getPackageName()));
                startActivity(intent);
            }
            result.success(true);
        } catch (Exception error) { result.success(false); }
    }

    // ---------- Models & Offline AI ----------
    private static long dirSize(File f) {
        if (f == null || !f.exists()) return 0;
        if (f.isFile()) return f.length();
        long s = 0;
        File[] k = f.listFiles();
        if (k != null) for (File x : k) s += dirSize(x);
        return s;
    }

    private static String modelLicense(String id) {
        switch (id) {
            case "asr": return "Moonshine Community";
            case "v256": case "v500": case "v22": return "Apache-2.0";
            case "llm05": case "llm15": case "smol360": case "nabra": return "Apache-2.0";
            case "gemma270": case "gemma1b": return "Gemma Terms";
            case "supertonic3": return "MIT";
            case "miro": return "CC BY-NC-ND 4.0";
            default: return "شخصي";
        }
    }

    private Map<String, Object> modelEntry(String dlKey, String id, String category, String label, String desc, int mb, boolean installed, boolean selected, boolean canSelect, File part) {
        ModelDl.S st = ModelDl.state(dlKey);
        boolean active = st != null;
        boolean paused = !active && !installed && part != null && part.isFile() && part.length() > 0;
        Map<String, Object> m = new HashMap<>();
        m.put("key", dlKey);
        m.put("id", id);
        m.put("category", category);
        m.put("label", label);
        m.put("desc", desc);
        m.put("license", modelLicense(id));
        m.put("mb", mb);
        m.put("paramsB", "chat".equals(category) ? OfflineAi.paramsB(id) : 0.0);
        m.put("installed", installed);
        m.put("selected", selected);
        m.put("canSelect", canSelect);
        m.put("active", active);
        m.put("paused", paused);
        m.put("progress", active ? st.progress : (paused && mb > 0 ? (int) Math.min(99, (part.length() * 100L) / (mb * 1000000L)) : 0));
        m.put("gotMb", active ? (int) (st.got / 1000000L) : (paused ? (int) (part.length() / 1000000L) : 0));
        m.put("phase", active ? st.phase : "");
        String note = active ? st.note : ModelDl.lastNotes.get(dlKey);
        m.put("note", note == null ? "" : note);
        return m;
    }

    private Map<String, Object> modelsState() {
        long used = dirSize(OfflineAi.root(this)) + dirSize(OfflineVoice.root(this));
        long free = new StatFs(getFilesDir().getAbsolutePath()).getAvailableBytes();
        String chosenLlm = OfflineAi.chosenLlm(this);
        String chosenVoice = OfflineVoice.selected(this);
        ArrayList<Map<String, Object>> list = new ArrayList<>();
        for (OfflineAi.M m : OfflineAi.MODELS) {
            if ("vgguf".equals(m.kind)) continue;
            boolean inst = OfflineAi.installed(this, m);
            boolean llm = "gguf".equals(m.kind);
            Map<String, Object> me = modelEntry("ai:" + m.id, m.id, llm ? "chat" : "asr", m.label, m.desc, m.mb, inst, llm && inst && m.id.equals(chosenLlm), llm, OfflineAi.partOf(this, m));
            OfflineAi.Info inf = OfflineAi.info(m.id);
            if (inf != null) { // big chat models: licence must be shown and accepted, RAM is a warning the user can override
                android.app.ActivityManager.MemoryInfo mi = new android.app.ActivityManager.MemoryInfo();
                ((android.app.ActivityManager) getSystemService(ACTIVITY_SERVICE)).getMemoryInfo(mi);
                long totalMb = mi.totalMem / 1048576L;
                me.put("license", inf.license); me.put("licenseUrl", inf.url); me.put("needsAccept", true);
                me.put("minRamMb", inf.minRamMb); me.put("deviceRamMb", (int) totalMb); me.put("availRamMb", (int) (mi.availMem / 1048576L));
                me.put("ramOk", totalMb >= (inf.minRamMb * 9L) / 10L); // false = show the warning with "continue anyway", never a hard block
            }
            list.add(me);
        }
        String chosenVis = VisionAi.chosen(this);
        for (String[] t : VisionAi.TIERS) {
            boolean inst = VisionAi.installed(this, t[0]);
            Map<String, Object> e = modelEntry("ai:" + t[0], t[0], "vision", t[1], t[2], Integer.parseInt(t[3]), inst, inst && t[0].equals(chosenVis), true, OfflineAi.partOf(this, OfflineAi.byId(t[0])));
            if (!Boolean.TRUE.equals(e.get("active")) && ModelDl.state("ai:" + t[0] + "p") != null) { ModelDl.S ps = ModelDl.state("ai:" + t[0] + "p"); e.put("active", true); e.put("progress", ps.progress); e.put("phase", ps.phase); }
            list.add(e);
        }
        for (OfflineVoice.M m : OfflineVoice.MODELS) {
            boolean inst = OfflineVoice.installed(this, m);
            list.add(modelEntry("tts:" + m.id, m.id, "voice", m.label, m.desc, m.mb, inst, inst && m.id.equals(chosenVoice), true, OfflineVoice.partOf(this, m)));
        }
        Map<String, Object> out = new HashMap<>();
        out.put("usedMb", used / 1e6);
        out.put("visionMode", getSharedPreferences("settings", MODE_PRIVATE).getString("vision_mode", "offline"));
        out.put("freeGb", free / 1e9);
        out.put("online", OfflineVoice.online(this));
        out.put("chosenLlm", chosenLlm);
        out.put("chosenLlmLabel", OfflineAi.chosenLabel(this));
        out.put("chosenLlmParamsB", OfflineAi.paramsB(chosenLlm));
        out.put("chosenVoice", chosenVoice);
        out.put("activeCount", ModelDl.activeCount());
        out.put("models", list);
        return out;
    }

    private Map<String, Object> stepsStatus() {
        Map<String, Object> m = new HashMap<>();
        m.put("hasSensor", StepTracker.hasSensor(this));
        m.put("permitted", StepTracker.permitted(this));
        m.put("steps", StepTracker.todaySteps(this));
        return m;
    }

    /** Asks for ACTIVITY_RECOGNITION (Android 10+) and starts counting. Returns {hasSensor, permitted, steps}. */
    private void requestStepsPermission(MethodChannel.Result result) {
        if (!StepTracker.hasSensor(this)) { result.success(stepsStatus()); return; }
        if (StepTracker.permitted(this)) { StepTracker.sample(this, true); result.success(stepsStatus()); return; }
        if (pendingStepsResult != null) { result.success(stepsStatus()); return; }
        pendingStepsResult = result;
        requestPermissions(new String[]{Manifest.permission.ACTIVITY_RECOGNITION}, REQUEST_STEPS);
    }

    /** Opens the system image picker (no storage permission needed), then describes the chosen picture with the offline vision model. */
    private void pickAndDescribe(MethodCall call, MethodChannel.Result result) {
        if (pendingPickResult != null) { result.success(visionFail("في عملية ثانية شغالة")); return; }
        if (!visionOnline() && VisionAi.chosen(this).isEmpty()) { result.success(visionFail("نزّل نموذج رؤية محلي أولاً، أو بدّل لوضع أونلاين.")); return; }
        pendingPickResult = result;
        pendingPickPrompt = stringArg(call, "prompt");
        try {
            Intent i = new Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE);
            startActivityForResult(Intent.createChooser(i, "اختر صورة"), REQUEST_PICK_IMAGE);
        } catch (Throwable e) { pendingPickResult = null; result.success(visionFail("تعذر فتح المعرض")); }
    }

    private boolean visionOnline() { return "online".equals(getSharedPreferences("settings", MODE_PRIVATE).getString("vision_mode", "offline")); }

    private Map<String, Object> visionFail(String msg) { Map<String, Object> m = new HashMap<>(); m.put("ok", false); m.put("error", msg); return m; }

    private void describePicked(final Uri uri, final String prompt, final MethodChannel.Result cb) {
        new Thread(() -> {
            Map<String, Object> out;
            try {
                byte[] jpeg;
                try (InputStream in = getContentResolver().openInputStream(uri)) {
                    android.graphics.BitmapFactory.Options o = new android.graphics.BitmapFactory.Options();
                    o.inJustDecodeBounds = true;
                    try (InputStream in2 = getContentResolver().openInputStream(uri)) { android.graphics.BitmapFactory.decodeStream(in2, null, o); }
                    int s = 1; while (Math.max(o.outWidth, o.outHeight) / s > 1536) s *= 2;
                    o = new android.graphics.BitmapFactory.Options(); o.inSampleSize = s;
                    Bitmap b = android.graphics.BitmapFactory.decodeStream(in, null, o);
                    if (b == null) throw new Exception("تعذر قراءة الصورة");
                    int mx = Math.max(b.getWidth(), b.getHeight());
                    if (mx > 1024) { float k = 1024f / mx; b = Bitmap.createScaledBitmap(b, Math.max(1, Math.round(b.getWidth() * k)), Math.max(1, Math.round(b.getHeight() * k)), true); }
                    ByteArrayOutputStream bos = new ByteArrayOutputStream();
                    b.compress(Bitmap.CompressFormat.JPEG, 90, bos);
                    jpeg = bos.toByteArray();
                }
                String text; String used;
                if (visionOnline()) { text = ImageGen.describeOnline(jpeg, prompt); used = "online"; }
                else { text = VisionAi.describe(this, VisionAi.chosen(this), jpeg, prompt); used = VisionAi.chosen(this); }
                out = new HashMap<>(); out.put("ok", true); out.put("text", text); out.put("model", used);
            } catch (Throwable e) { out = visionFail(e.getMessage() == null ? "فشل وصف الصورة" : e.getMessage()); }
            final Map<String, Object> fin = out;
            runOnUiThread(() -> cb.success(fin));
        }).start();
    }

    private void modelAction(MethodCall call, MethodChannel.Result result) {
        String action = stringArg(call, "action");
        String key = stringArg(call, "key");
        boolean isAi = key.startsWith("ai:");
        String id = isAi ? key.substring(3) : (key.startsWith("tts:") ? key.substring(4) : key);
        if (isAi && VisionAi.isVision(id)) {
            switch (action) {
                case "download":
                    if (!OfflineVoice.online(this)) { result.success("لا يوجد اتصال بالإنترنت للتنزيل"); return; }
                    ModelDl.lastNotes.remove(key); ModelDl.lastNotes.remove(key + "p");
                    VisionAi.download(this, id); result.success("ok"); return;
                case "pause": ModelDl.pause(key); ModelDl.pause(key + "p"); result.success("ok"); return;
                case "cancel": VisionAi.cancel(id); VisionAi.delete(this, id); result.success("ok"); return;
                case "delete": VisionAi.delete(this, id); result.success("ok"); return;
                case "select": VisionAi.select(this, id); result.success("ok"); return;
                default: result.success("ok"); return;
            }
        }
        switch (action) {
            case "download":
                if (!OfflineVoice.online(this)) { result.success("لا يوجد اتصال بالإنترنت للتنزيل"); return; }
                ModelDl.lastNotes.remove(key);
                if (isAi && OfflineAi.info(id) != null && !Boolean.TRUE.equals(call.argument("accepted"))) { result.success("licence_required"); return; } // big models: the user must see and accept the licence first
                if (isAi) OfflineAi.download(this, id); else OfflineVoice.download(this, id);
                result.success("ok");
                break;
            case "pause":
                ModelDl.pause(key);
                result.success("ok");
                break;
            case "cancel":
                ModelDl.cancel(key);
                if (isAi) OfflineAi.delete(this, id); else OfflineVoice.delete(this, id);
                result.success("ok");
                break;
            case "delete":
                if (isAi) OfflineAi.delete(this, id); else OfflineVoice.delete(this, id);
                result.success("ok");
                break;
            case "select":
                if (isAi) OfflineAi.prefs(this).edit().putString("off_llm", id).apply();
                else OfflineVoice.select(this, id);
                result.success("ok");
                break;
            case "test":
                if (!isAi) OfflineVoice.speakWith(this, id, OfflineVoiceUi.SAMPLE, null, null);
                result.success("ok");
                break;
            default:
                result.success("unknown");
        }
    }

    // ---------- Phoenix Siri-like Assistant ----------
    private Map<String, Object> phoenixState() {
        SharedPreferences s = getSharedPreferences("settings", MODE_PRIVATE);
        Map<String, Object> out = new HashMap<>();
        out.put("running", PhoenixService.running);
        out.put("state", PhoenixScreen.state);
        out.put("user", PhoenixScreen.user);
        out.put("answer", PhoenixScreen.answer);
        out.put("level", PhoenixScreen.level);
        out.put("pendingAction", PhoenixActions.pending != null);
        out.put("status", s.getString("ph_status", "جاهز للاستماع"));
        out.put("speechStatus", s.getString("speech_status", ""));
        out.put("gemKey", SecureStore.getKey(this, "gem_key"));
        out.put("aiBase", s.getString("ai_base", ""));
        out.put("aiKey", SecureStore.getKey(this, "ai_key"));
        out.put("aiModel", s.getString("ai_model", ""));
        out.put("gemTtsModel", s.getString("gem_tts_model", ""));
        out.put("orusOn", s.getBoolean("orus_on", true));
        out.put("autoListen", s.getBoolean("ph_listen", false));
        out.put("showText", s.getBoolean("ph_text", true));
        out.put("offlineMode", OfflineAi.offlineMode(this));
        out.put("autoOffline", s.getBoolean("ph_autooff", true));
        out.put("bargeIn", OfflineAi.bargeInOn(this));
        out.put("defaultModel", Phoenix.DEFAULT_MODEL);
        out.put("offlineReady", OfflineAi.llmReady(this));
        return out;
    }

    private void startPhoenixService(boolean ask) {
        Intent i = new Intent(this, PhoenixService.class);
        if (ask) i.setAction(PhoenixService.ACT_ASK);
        if (Build.VERSION.SDK_INT >= 26) startForegroundService(i); else startService(i);
    }

    private android.speech.tts.TextToSpeech gameTts;
    private boolean gameTtsReady;
    private final java.util.ArrayList<String> gameTtsQueue = new java.util.ArrayList<>();

    /** English call-outs for the games caller: the phone's own (local) text-to-speech engine set to US English. Never online. */
    private void gameSpeakEnglish(final android.content.Context ctx, final String text) {
        synchronized (gameTtsQueue) {
            if (gameTts != null && gameTtsReady) { gameTts.speak(text, android.speech.tts.TextToSpeech.QUEUE_FLUSH, null, "game-" + System.nanoTime()); return; }
            gameTtsQueue.clear(); gameTtsQueue.add(text);
            if (gameTts != null) return;
            gameTts = new android.speech.tts.TextToSpeech(ctx, new android.speech.tts.TextToSpeech.OnInitListener() {
                @Override public void onInit(int status) {
                    synchronized (gameTtsQueue) {
                        if (status != android.speech.tts.TextToSpeech.SUCCESS) { gameTts = null; gameTtsQueue.clear(); return; }
                        gameTts.setLanguage(java.util.Locale.US);
                        gameTtsReady = true;
                        for (String t : gameTtsQueue) gameTts.speak(t, android.speech.tts.TextToSpeech.QUEUE_FLUSH, null, "game-" + System.nanoTime());
                        gameTtsQueue.clear();
                    }
                }
            });
        }
    }

    private void phoenixAskVoice(MethodChannel.Result result) {
        if (Build.VERSION.SDK_INT >= 23 && checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            pendingMicResult = result;
            requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, REQUEST_MIC_PHOENIX);
            return;
        }
        startPhoenixService(true);
        result.success(true);
    }

    private void phoenixAskText(MethodCall call, MethodChannel.Result result) {
        final String text = stringArg(call, "text").trim();
        final boolean speak = Boolean.TRUE.equals(call.argument("speak"));
        if (text.isEmpty()) { result.error("empty", "اكتب سؤالك أولاً", null); return; }
        PhoenixScreen.set("thinking", text, "");
        new Thread(() -> {
            Map<String, Object> out = new HashMap<>();
            try {
                boolean offline = OfflineAi.useOffline(this);
                String ans = offline
                    ? OfflineAi.chat(this, new ArrayList<>(), text)
                    : Phoenix.ask(this, new ArrayList<>(), text);
                PhoenixScreen.set("speaking", text, ans);
                if (speak) PollService.executeSay(getApplicationContext(), ans);
                out.put("ok", true);
                out.put("answer", ans);
                out.put("offline", offline);
            } catch (Throwable e) {
                String msg = String.valueOf(e.getMessage()).replaceAll("key=[^&\\s]+", "");
                PhoenixScreen.set("idle", text, msg);
                out.put("ok", false);
                out.put("error", msg);
            }
            runOnUiThread(() -> result.success(out));
        }, "phoenix-flutter-ask").start();
    }

    private void phoenixConfirm(MethodCall call, MethodChannel.Result result) {
        boolean yes = Boolean.TRUE.equals(call.argument("yes"));
        startService(new Intent(this, PhoenixService.class).setAction(yes ? PhoenixService.ACT_YES : PhoenixService.ACT_NO));
        result.success(true);
    }

    private void phoenixStop(MethodChannel.Result result) {
        startService(new Intent(this, PhoenixService.class).setAction(PhoenixService.ACT_HALT));
        result.success(true);
    }

    private void phoenixToggleListen(MethodCall call, MethodChannel.Result result) {
        boolean enabled = Boolean.TRUE.equals(call.argument("enabled"));
        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("ph_listen", enabled).apply();
        if (enabled) {
            if (Build.VERSION.SDK_INT >= 23 && checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 73);
                result.success(false);
                return;
            }
            startPhoenixService(false);
        } else {
            startService(new Intent(this, PhoenixService.class).setAction(PhoenixService.ACT_STOP));
        }
        result.success(true);
    }

    private void phoenixSaveConfig(MethodCall call, MethodChannel.Result result) {
        SharedPreferences.Editor e = getSharedPreferences("settings", MODE_PRIVATE).edit();
        if (call.argument("gemKey") != null) SecureStore.putKey(e, "gem_key", stringArg(call, "gemKey"));
        if (call.argument("aiBase") != null) e.putString("ai_base", stringArg(call, "aiBase").trim());
        if (call.argument("aiKey") != null) SecureStore.putKey(e, "ai_key", stringArg(call, "aiKey"));
        if (call.argument("aiModel") != null) e.putString("ai_model", stringArg(call, "aiModel").trim());
        if (call.argument("gemTtsModel") != null) e.putString("gem_tts_model", stringArg(call, "gemTtsModel").trim());
        if (call.argument("orusOn") != null) e.putBoolean("orus_on", Boolean.TRUE.equals(call.argument("orusOn")));
        if (call.argument("showText") != null) e.putBoolean("ph_text", Boolean.TRUE.equals(call.argument("showText")));
        if (call.argument("offlineMode") != null) e.putString("ph_mode", Boolean.TRUE.equals(call.argument("offlineMode")) ? "offline" : "online");
        if (call.argument("autoOffline") != null) e.putBoolean("ph_autooff", Boolean.TRUE.equals(call.argument("autoOffline")));
        if (call.argument("bargeIn") != null) e.putBoolean("ph_bargein", Boolean.TRUE.equals(call.argument("bargeIn")));
        e.apply();
        result.success(true);
    }

    // ---------- Points wallet sync (max-merge on the relay server, per account) ----------
    private void pointsWalletSync(MethodCall call, MethodChannel.Result result) {
        final Number t = call.argument("total"), l = call.argument("lifetime"), u = call.argument("updatedAt");
        final Number ce = call.argument("coinsEarned"), cs = call.argument("coinsSpent");
        final String w1s = call.argument("wardrobe");
        new Thread(() -> {
            Map<String, Object> o = new HashMap<>();
            try {
                if (t == null || l == null) { o.put("ok", false); o.put("reason", "error"); }
                else {
                    PairApi.Result r = PairApi.wallet(Math.max(0L, t.longValue()), Math.max(0L, l.longValue()), u == null ? System.currentTimeMillis() : u.longValue(), ce == null ? -1L : Math.max(0L, ce.longValue()), cs == null ? -1L : Math.max(0L, cs.longValue()), w1s);
                    if (r.code == 200 && r.json != null && r.json.optBoolean("ok")) {
                        o.put("ok", true); o.put("total", r.json.optLong("total")); o.put("lifetime", r.json.optLong("lifetime")); o.put("updatedAt", r.json.optLong("updatedAt"));
                        org.json.JSONObject cj = r.json.optJSONObject("coins");
                        if (cj != null) { Map<String, Object> cm = new HashMap<>(); cm.put("earned", cj.optLong("earned")); cm.put("spent", cj.optLong("spent")); cm.put("total", cj.optLong("total")); cm.put("clamped", cj.optBoolean("clamped")); o.put("coins", cm); }
                        org.json.JSONObject wj = r.json.optJSONObject("w1");
                        if (wj != null) o.put("wardrobe", wj.toString());
                    } else if (r.code == 403) { o.put("ok", false); o.put("reason", "account_required"); }
                    else if (r.code == 404 || r.code == 410) { o.put("ok", false); o.put("reason", "offline"); }
                    else { o.put("ok", false); o.put("reason", "error"); }
                }
            } catch (Throwable e) { o.put("ok", false); o.put("reason", "offline"); }
            runOnUiThread(() -> result.success(o));
        }, "wallet-sync").start();
    }

    // ---------- Auth & Account ----------
    private Map<String, Object> authState() {
        boolean fb = FirebaseBoot.init(this);
        FirebaseUser u = fb ? FirebaseAuth.getInstance().getCurrentUser() : null;
        SharedPreferences sp = getSharedPreferences("settings", MODE_PRIVATE);
        Map<String, Object> out = new HashMap<>();
        out.put("firebaseReady", fb);
        out.put("googleReady", fb && !FirebaseBoot.webClientId(this).isEmpty());
        out.put("signedIn", u != null);
        out.put("email", u != null && u.getEmail() != null ? u.getEmail() : "");
        out.put("displayName", u != null && u.getDisplayName() != null ? u.getDisplayName() : "");
        out.put("emailVerified", u != null && u.isEmailVerified());
        out.put("linked", Account.linked(this) && !Mailbox.bootstrapPending(this)); // a code that Instinct has not redeemed yet is NOT a link
        out.put("linkPending", Account.linked(this) && Mailbox.bootstrapPending(this));
        out.put("bound", sp.getBoolean("acct_bound", false));
        out.put("baked", Account.baked());
        out.put("pairingEnabled", PairApi.enabled());
        out.put("profileDone", isProfileDoneForCurrentUser(sp));
        out.put("pairSkipped", sp.getBoolean("pair_skipped", false));
        out.put("religion", sp.getString("religion", "muslim"));
        return out;
    }

    private boolean isProfileDoneForCurrentUser(SharedPreferences sp) {
        if (!sp.getBoolean("profile_done", false)) return false;
        try {
            if (FirebaseBoot.init(this)) {
                FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
                String savedUid = sp.getString("profile_uid", "");
                if (u != null && !savedUid.isEmpty() && !u.getUid().equals(savedUid)) {
                    return false;
                }
            }
        } catch (Throwable ignored) {}
        return true;
    }

    private void authReply(MethodChannel.Result result, boolean ok, String message, boolean needsVerify) {
        Map<String, Object> out = authState();
        out.put("ok", ok);
        out.put("message", message);
        out.put("needsVerify", needsVerify);
        runOnUiThread(() -> result.success(out));
    }

    private void bindAfterSignIn(String mode, MethodChannel.Result result) {
        FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
        if (u == null) { authReply(result, false, "سجّل دخول أولاً.", false); return; }
        u.reload().addOnCompleteListener(rt -> {
            FirebaseUser u2 = FirebaseAuth.getInstance().getCurrentUser();
            if (u2 == null) { authReply(result, false, "سجّل دخول أولاً.", false); return; }
            boolean pw = false;
            for (UserInfo ui : u2.getProviderData()) if ("password".equals(ui.getProviderId())) pw = true;
            if (pw && !u2.isEmailVerified()) {
                u2.sendEmailVerification();
                authReply(result, false, "لازم تفعّل إيميلك أولاً. بعتنالك رابط تفعيل على البريد.", true);
                return;
            }
            u2.getIdToken(true).addOnCompleteListener(tt -> {
                if (!tt.isSuccessful() || tt.getResult() == null || tt.getResult().getToken() == null) {
                    authReply(result, false, "تعذّر الحصول على إذن الدخول.", false);
                    return;
                }
                final String tok = tt.getResult().getToken();
                final boolean recover = "recover".equals(mode);
                new Thread(() -> {
                    try {
                        PairApi.Result r = recover ? PairApi.recover(tok) : PairApi.bind(tok);
                        // Reinstall: the old phone key is gone and the account may be full (5 devices). Move the account to this phone instead of failing.
                        if (!recover && r.code == 409) r = PairApi.recover(tok);
                        if (r.code == 200 || r.code == 204) {
                            restoreProfileIfMissing();
                            getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("acct_bound", true).apply();
                            authReply(result, true, recover ? "تم استرجاع حسابك على هذا الجهاز." : "تم تسجيل الدخول وربط الحساب بنجاح.", false);
                        } else if (r.code == 409) authReply(result, false, "وصلت الحد الأقصى من الأجهزة لهالحساب (5). افصل جهاز قبل ما تضيف هاد.", false);
                        else if (r.code == 403) authReply(result, false, "الإيميل لسا مو مفعّل.", true);
                        else if (r.code == 401) authReply(result, false, "رفض الخادم الدخول. تأكد من وقت الجوال وجرّب مرة ثانية.", false);
                        else authReply(result, false, "تعذّر الربط بالحساب (" + r.code + ").", false);
                    } catch (Throwable e) {
                        authReply(result, false, "تعذّر الاتصال بالخادم.", false);
                    }
                }, "flutter-auth-bind").start();
            });
        });
    }

    private void authSignInGoogle(MethodCall call, MethodChannel.Result result) {
        if (!FirebaseBoot.init(this)) { authReply(result, false, "تسجيل الدخول غير مفعّل بهالنسخة.", false); return; }
        String wc = FirebaseBoot.webClientId(this);
        if (wc.isEmpty()) { authReply(result, false, "دخول Google غير جاهز بعد بهالنسخة.", false); return; }
        String mode = stringArg(call, "mode");
        try {
            GetGoogleIdOption opt = new GetGoogleIdOption.Builder().setFilterByAuthorizedAccounts(false).setServerClientId(wc).build();
            GetCredentialRequest req = new GetCredentialRequest.Builder().addCredentialOption(opt).build();
            CredentialManager.create(this).getCredentialAsync(this, req, null, getMainExecutor(), new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                @Override public void onResult(GetCredentialResponse r) {
                    try {
                        if (r.getCredential() instanceof CustomCredential && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(r.getCredential().getType())) {
                            GoogleIdTokenCredential gc = GoogleIdTokenCredential.createFrom(((CustomCredential) r.getCredential()).getData());
                            AuthCredential ac = GoogleAuthProvider.getCredential(gc.getIdToken(), null);
                            FirebaseAuth.getInstance().signInWithCredential(ac).addOnCompleteListener(t -> {
                                if (t.isSuccessful()) bindAfterSignIn(mode, result);
                                else authReply(result, false, "تعذّر الدخول بحساب Google.", false);
                            });
                        } else authReply(result, false, "نوع الحساب غير مدعوم.", false);
                    } catch (Throwable e) { authReply(result, false, "تعذّر الدخول بحساب Google.", false); }
                }
                @Override public void onError(GetCredentialException e) {
                    authReply(result, false, "تم إلغاء الدخول أو تعذّر الوصول لحسابات Google.", false);
                }
            });
        } catch (Throwable e) {
            authReply(result, false, "تعذّر فتح Google. تأكد من خدمات Google بالجوال.", false);
        }
    }

    private void authSignInEmail(MethodCall call, MethodChannel.Result result) {
        if (!FirebaseBoot.init(this)) { authReply(result, false, "تسجيل الدخول غير مفعّل بهالنسخة.", false); return; }
        String email = stringArg(call, "email").trim();
        String pass = stringArg(call, "password");
        String mode = stringArg(call, "mode");
        FirebaseAuth.getInstance().signInWithEmailAndPassword(email, pass)
            .addOnCompleteListener(t -> {
                if (t.isSuccessful()) bindAfterSignIn(mode, result);
                else authReply(result, false, "البريد الإلكتروني أو كلمة المرور غير صحيحة.", false);
            });
    }

    private void authSignUpEmail(MethodCall call, MethodChannel.Result result) {
        if (!FirebaseBoot.init(this)) { authReply(result, false, "تسجيل الدخول غير مفعّل بهالنسخة.", false); return; }
        String email = stringArg(call, "email").trim();
        String pass = stringArg(call, "password");
        FirebaseAuth.getInstance().createUserWithEmailAndPassword(email, pass)
            .addOnCompleteListener(t -> {
                if (!t.isSuccessful()) {
                    authReply(result, false, "تعذّر إنشاء الحساب. قد يكون البريد مستخدماً مسبقاً أو كلمة السر ضعيفة.", false);
                    return;
                }
                FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
                getSharedPreferences("settings", MODE_PRIVATE).edit()
                    .putBoolean("profile_done", false)
                    .putBoolean("pair_skipped", false)
                    .putString("profile_uid", u != null ? u.getUid() : "")
                    .apply();
                if (u != null) u.sendEmailVerification();
                authReply(result, false, "تم إرسال رابط التفعيل إلى بريدك. افتحه ثم اضغط «فعّلت الإيميل، متابعة».", true);
            });
    }

    private void authVerifyAndBind(MethodCall call, MethodChannel.Result result) {
        if (!FirebaseBoot.init(this)) { authReply(result, false, "تسجيل الدخول غير مفعّل.", false); return; }
        bindAfterSignIn(stringArg(call, "mode"), result);
    }

    private void authResetPassword(MethodCall call, MethodChannel.Result result) {
        if (!FirebaseBoot.init(this)) { authReply(result, false, "تسجيل الدخول غير مفعّل.", false); return; }
        String email = stringArg(call, "email").trim();
        if (!email.contains("@")) { authReply(result, false, "أدخل بريداً إلكترونياً صحيحاً.", false); return; }
        FirebaseAuth.getInstance().sendPasswordResetEmail(email)
            .addOnCompleteListener(t -> authReply(result, true, "إذا كان البريد مسجلاً، أرسلنا لك رابط إعادة تعيين كلمة المرور.", false));
    }

    private void authSignOut(MethodChannel.Result result) {
        try {
            if (FirebaseBoot.init(this)) FirebaseAuth.getInstance().signOut();
        } catch (Throwable ignored) {}
        getSharedPreferences("settings", MODE_PRIVATE).edit()
            .putBoolean("acct_bound", false)
            .putBoolean("pair_skipped", false)
            .apply();
        authReply(result, true, "تم تسجيل الخروج من الحساب.", false);
    }

    private static final Object LINK_LOCK = new Object();
    private static String cachedBlob; private static byte[] cachedPng; private static long cachedUntil;

    private void accountAction(MethodCall call, MethodChannel.Result result) {
        String action = stringArg(call, "action");
        if ("link".equals(action)) {
            final boolean force = Boolean.TRUE.equals(call.argument("force"));
            new Thread(() -> {
                Map<String, Object> out = new HashMap<>();
                // Idempotent: while a QR is still fresh, hand back the SAME code. A second issue would kill the first token (the server keeps only the newest),
                // and resume/double calls were killing the code the user had just sent. Kept in process memory only, never on disk.
                synchronized (LINK_LOCK) {
                    if (!force && cachedBlob != null && Mailbox.bootstrapPending(this) && System.currentTimeMillis() < cachedUntil) {
                        out.put("ok", true); out.put("blob", cachedBlob); if (cachedPng != null) out.put("qrPng", cachedPng); out.put("message", "رمز الربط الحالي ما زال صالحاً.");
                        runOnUiThread(() -> result.success(out));
                        return;
                    }
                    cachedBlob = null; cachedPng = null; cachedUntil = 0;
                }
                try {
                    byte[] key = PairCrypto.rand(32);
                    PairApi.Result r = PairApi.issueBootToken();
                    if (r.code == 404 || r.code == 405) r = PairApi.issueAssistantToken(); // server without the one-time flag
                    if (r.code == 403 && r.json != null && "account_required".equals(r.json.optString("error"))) {
                        out.put("ok", false);
                        out.put("accountRequired", true);
                        out.put("message", "يرجى تسجيل الدخول بحسابك أولاً.");
                        runOnUiThread(() -> result.success(out));
                        return;
                    }
                    if (r.code != 200 || r.json == null || r.json.optString("assistant_token").isEmpty()) {
                        out.put("ok", false);
                        out.put("message", "تعذّر الربط (" + r.code + ")");
                        runOnUiThread(() -> result.success(out));
                        return;
                    }
                    String token = r.json.getString("assistant_token");
                    PairChannel.forget(this, Mailbox.ASSISTANT);
                    PairCrypto.saveDataKey(this, Mailbox.ASSISTANT, key);
                    PairChannel.setSections(this, Mailbox.ASSISTANT, Arrays.asList("cmd", "reply", "mem"));
                    getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("acct_linked", true).commit();
                    JSONObject blob = new JSONObject().put("v", 1).put("server", PairApi.ORIGIN).put("phone_id", PairCrypto.phoneId()).put("token", token).put("key", PairCrypto.b64u(key)).put("exp", System.currentTimeMillis() / 1000L + 150L).put("boot", 1);
                    Arrays.fill(key, (byte) 0);
                    String blobStr = "instinct-assistant1:" + PairCrypto.b64u(blob.toString().getBytes(StandardCharsets.UTF_8));
                    Mailbox.startBootstrap(this);
                    new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> Mailbox.expireBootstrap(this), Mailbox.BOOT_TTL_MS + 2000L);
                    PollService.kick(this);
                    byte[] qrBytes = buildQrPng(blobStr);
                    if (qrBytes != null) {
                        File shareDir = new File(getCacheDir(), "share");
                        shareDir.mkdirs();
                        try (FileOutputStream fos = new FileOutputStream(new File(shareDir, "instinct-pair-qr.png"))) {
                            fos.write(qrBytes);
                        }
                    }
                    synchronized (LINK_LOCK) { cachedBlob = blobStr; cachedPng = qrBytes; cachedUntil = System.currentTimeMillis() + 240000L; }
                    out.put("ok", true);
                    out.put("blob", blobStr);
                    if (qrBytes != null) out.put("qrPng", qrBytes);
                    out.put("message", "تم إنشاء رمز الربط بنجاح.");
                } catch (Throwable e) {
                    Mailbox.forgetLocal(this);
                    out.put("ok", false);
                    out.put("message", "تعذّر الاتصال بالخادم.");
                }
                runOnUiThread(() -> result.success(out));
            }, "flutter-acct-link").start();
        } else if ("revoke".equals(action)) {
            synchronized (LINK_LOCK) { cachedBlob = null; cachedPng = null; cachedUntil = 0; }
            Mailbox.forgetLocal(this);
            new Thread(() -> {
                Map<String, Object> out = new HashMap<>();
                try {
                    PairApi.Result r = PairApi.revokeAssistantToken();
                    out.put("ok", true);
                    out.put("message", r.code < 300 ? "تم فصل المساعد بنجاح." : "فُصل على الهاتف، ولم يؤكد الخادم.");
                } catch (Throwable e) {
                    out.put("ok", true);
                    out.put("message", "فُصل المساعد محلياً.");
                }
                runOnUiThread(() -> result.success(out));
            }).start();
        } else if ("delete".equals(action)) {
            new Thread(() -> {
                Map<String, Object> out = new HashMap<>();
                try {
                    PairApi.Result r = PairApi.deleteAccount();
                    if (r.code == 204 || r.code == 200) {
                        Mailbox.forgetLocal(this);
                        PairCrypto.dropAllDataKeys(this);
                        PairChannel.forgetAll(this);
                        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("acct_bound", false).apply();
                        out.put("ok", true);
                        out.put("message", "تم حذف جميع بياناتك من الخادم.");
                    } else {
                        out.put("ok", false);
                        out.put("message", "تعذّر الحذف (" + r.code + ")");
                    }
                } catch (Throwable e) {
                    out.put("ok", false);
                    out.put("message", "تعذّر الاتصال بالخادم.");
                }
                runOnUiThread(() -> result.success(out));
            }).start();
        } else {
            result.success(new HashMap<String, Object>());
        }
    }

    private Map<String, Object> getProfile() {
        SharedPreferences sp = getSharedPreferences("settings", MODE_PRIVATE);
        Map<String, Object> out = new HashMap<>();
        String n = "", c = "", b = "", r = sp.getString("religion", "");
        try {
            String raw = Store.sp(this).getString("profile", "");
            if (raw.length() > 0) {
                JSONObject o = new JSONObject(SecureStore.dec("profile", raw));
                n = o.optString("n", "");
                c = o.optString("c", "");
                b = o.optString("b", "");
                if (r.isEmpty()) r = o.optString("r", "");
            }
        } catch (Throwable ignored) {}
        out.put("name", n);
        out.put("country", c);
        out.put("birthDate", b);
        out.put("religion", r);
        out.put("profileDone", sp.getBoolean("profile_done", false));
        return out;
    }

    private void saveProfile(MethodCall call, MethodChannel.Result result) {
        String n = stringArg(call, "name").trim().replace('\n', ' ');
        String c = stringArg(call, "country").trim().replace('\n', ' ');
        String b = stringArg(call, "birthDate").trim();
        String r = stringArg(call, "religion").trim();
        if (!"christian".equals(r)) r = "muslim";
        applyProfile(n, c, b, r);
        final String fn = n, fc = c, fb = b, fr = r;
        new Thread(() -> ProfileSync.push(fn, fc, fb, fr), "profile-push").start();
        result.success(true);
    }

    /** Writes the profile locally (encrypted) and marks it done for the current account. */
    private void applyProfile(String n, String c, String b, String r) {
        try {
            JSONObject o = new JSONObject().put("n", n).put("c", c).put("b", b).put("r", r);
            Store.sp(this).edit().putString("profile", SecureStore.enc("profile", o.toString())).apply();
            LocalMemory.putPinned(this, "profile_name", n.length() > 0 ? "اسم المستخدم: " + n : "");
            LocalMemory.putPinned(this, "profile_birth", b.length() > 0 ? "تاريخ ميلاد المستخدم: " + b : "");
            LocalMemory.putPinned(this, "profile_country", c.length() > 0 ? "دولة المستخدم: " + c : "");
            LocalMemory.putPinned(this, "profile_religion", "christian".equals(r) ? "الديانة: مسيحي" : "الديانة: مسلم");
        } catch (Throwable ignored) {}
        String uid = "";
        try {
            if (FirebaseBoot.init(this)) {
                FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
                if (u != null) uid = u.getUid();
            }
        } catch (Throwable ignored) {}
        SharedPreferences.Editor ed = getSharedPreferences("settings", MODE_PRIVATE).edit()
            .putBoolean("profile_done", true)
            .putString("profile_uid", uid)
            .putString("religion", r);
        if ("christian".equals(r)) ed.putBoolean("prayer_on", false);
        ed.apply();
    }

    /** After sign-in: if this device has no profile for this account, restore the one saved on the server. Blocking. */
    private void restoreProfileIfMissing() {
        try {
            SharedPreferences sp = getSharedPreferences("settings", MODE_PRIVATE);
            StepTracker.syncWithAccount(this);
            if (sp.getString("interests", "").isEmpty()) { java.util.List<String> ri = ProfileSync.pullInterests(); if (ri != null && !ri.isEmpty()) sp.edit().putString("interests", android.text.TextUtils.join(",", ri)).apply(); } else { java.util.List<String> ri2 = ProfileSync.pullInterests(); if (ri2 == null || ri2.isEmpty()) ProfileSync.pushInterests(java.util.Arrays.asList(sp.getString("interests", "").split(","))); }
            if (isProfileDoneForCurrentUser(sp)) return;
            JSONObject p = ProfileSync.pull();
            if (p == null) return;
            String n = p.optString("name", "");
            if (n.isEmpty() && p.optString("country", "").isEmpty() && p.optString("birthDate", "").isEmpty()) return;
            applyProfile(n, p.optString("country", ""), p.optString("birthDate", ""), "christian".equals(p.optString("religion")) ? "christian" : "muslim");
        } catch (Throwable ignored) {}
    }

    private byte[] buildQrPng(String text) {
        try {
            BitMatrix m = new QRCodeWriter().encode(text, BarcodeFormat.QR_CODE, 640, 640);
            Bitmap bmp = Bitmap.createBitmap(640, 640, Bitmap.Config.ARGB_8888);
            for (int x = 0; x < 640; x++) {
                for (int y = 0; y < 640; y++) {
                    bmp.setPixel(x, y, m.get(x, y) ? Color.BLACK : Color.WHITE);
                }
            }
            ByteArrayOutputStream baos = new ByteArrayOutputStream();
            bmp.compress(Bitmap.CompressFormat.PNG, 100, baos);
            return baos.toByteArray();
        } catch (Throwable t) {
            return null;
        }
    }

    private void sharePairQrWhatsApp(MethodCall call, MethodChannel.Result result) {
        String blob = stringArg(call, "blob");
        try {
            File qrFile = new File(new File(getCacheDir(), "share"), "instinct-pair-qr.png");
            if (!qrFile.exists() && !blob.isEmpty()) {
                byte[] bytes = buildQrPng(blob);
                if (bytes != null) {
                    qrFile.getParentFile().mkdirs();
                    try (FileOutputStream fos = new FileOutputStream(qrFile)) { fos.write(bytes); }
                }
            }
            if (!qrFile.exists()) { result.success(false); return; }
            Uri u = FileProvider.getUriForFile(this, "com.instinct.relay.files", qrFile);
            String num = WA.substring(WA.lastIndexOf('/') + 1);
            Intent s = new Intent(Intent.ACTION_SEND);
            s.setType("image/png");
            s.putExtra(Intent.EXTRA_STREAM, u);
            s.putExtra(Intent.EXTRA_TEXT, "ربط جوالي مع مساعد إنستينكت");
            if (!num.startsWith("YOUR_") && !num.isEmpty()) s.putExtra("jid", num + "@s.whatsapp.net");
            s.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            s.setPackage("com.whatsapp");
            try { startActivity(s); }
            catch (Exception e) {
                s.setPackage(null);
                s.removeExtra("jid");
                startActivity(Intent.createChooser(s, "أرسل رمز QR إلى إنستينكت").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION));
            }
            result.success(true);
        } catch (Throwable e) {
            result.success(false);
        }
    }

    private String stringArg(MethodCall call, String name) {
        String value = call.argument(name);
        return value == null ? "" : value;
    }
}
