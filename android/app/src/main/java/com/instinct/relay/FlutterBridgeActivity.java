package com.instinct.relay;

import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Bundle;
import android.os.Build;

import androidx.annotation.NonNull;

import com.instinct.relay.PollService;
import com.instinct.relay.Prayer;
import com.instinct.relay.Store;
import com.instinct.relay.Streaks;
import com.instinct.relay.Points;
import com.instinct.relay.Uplink;
import com.instinct.relay.ScreenModeService;
import com.instinct.relay.AskActivity;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Date;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.ByteArrayOutputStream;

public class FlutterBridgeActivity extends FlutterActivity {
    public static final String WA = "https://wa.me/YOUR_ASSISTANT_WHATSAPP_NUMBER";
    private static final String CHANNEL = "com.instinct.relay/app";
    private static final int REQUEST_EXPORT_BACKUP = 9411;
    private static final int REQUEST_IMPORT_BACKUP = 9412;
    private MethodChannel.Result backupResult;
    private String backupPassword;

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), CHANNEL)
            .setMethodCallHandler(this::handle);
        SharedPreferences settings = getSharedPreferences("settings", MODE_PRIVATE);
        if (settings.getBoolean("service_enabled", true)) startRelay();
        if (settings.getBoolean("screen_mode", false) && ScreenModeService.canOverlay(this)) {
            ScreenModeService.start(this);
        }
    }

    private void handle(MethodCall call, MethodChannel.Result result) {
        try {
            switch (call.method) {
                case "dashboard": result.success(dashboard()); break;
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
                case "memory": result.success(memory()); break;
                case "systemInfo": result.success(systemInfo()); break;
                case "exportBackup": chooseBackupExport(call, result); break;
                case "importBackup": chooseBackupImport(call, result); break;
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
    }

    private void chooseBackupExport(MethodCall call, MethodChannel.Result result) {
        backupPassword = stringArg(call, "password");
        if (backupPassword.length() < 8) { result.error("password", "كلمة السر يجب أن تكون 8 أحرف على الأقل", null); return; }
        backupResult = result;
        Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("application/octet-stream");
        intent.putExtra(Intent.EXTRA_TITLE, "instinct-backup-" + Streaks.day(0) + ".irb");
        startActivityForResult(intent, REQUEST_EXPORT_BACKUP);
    }

    private void chooseBackupImport(MethodCall call, MethodChannel.Result result) {
        backupPassword = stringArg(call, "password");
        if (backupPassword.length() < 1) { result.error("password", "أدخل كلمة سر النسخة", null); return; }
        backupResult = result;
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        startActivityForResult(intent, REQUEST_IMPORT_BACKUP);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != REQUEST_EXPORT_BACKUP && requestCode != REQUEST_IMPORT_BACKUP) return;
        MethodChannel.Result callback = backupResult;
        backupResult = null;
        if (resultCode != RESULT_OK || data == null || data.getData() == null) {
            backupPassword = null;
            if (callback != null) callback.success(false);
            return;
        }
        final Uri uri = data.getData();
        final String password = backupPassword;
        backupPassword = null;
        new Thread(() -> {
            String message;
            try {
                if (requestCode == REQUEST_EXPORT_BACKUP) {
                    byte[] encrypted = Backup.export(this, password.toCharArray());
                    OutputStream stream = getContentResolver().openOutputStream(uri);
                    if (stream == null) throw new Exception("تعذر فتح الملف");
                    stream.write(encrypted);
                    stream.close();
                    message = "انحفظت النسخة المشفرة";
                } else {
                    InputStream stream = getContentResolver().openInputStream(uri);
                    if (stream == null) throw new Exception("تعذر فتح الملف");
                    ByteArrayOutputStream bytes = new ByteArrayOutputStream();
                    byte[] buffer = new byte[8192];
                    int count;
                    while ((count = stream.read(buffer)) > 0) bytes.write(buffer, 0, count);
                    stream.close();
                    String reminders = Backup.restore(this, password.toCharArray(), bytes.toByteArray());
                    message = "انرجعت النسخة: " + reminders + " تذكيرات والعادات والذاكرة";
                }
            } catch (Exception error) {
                message = requestCode == REQUEST_IMPORT_BACKUP ? "كلمة السر غلط أو الملف تالف" : "تعذر إنشاء النسخة الاحتياطية";
            }
            final String resultText = message;
            runOnUiThread(() -> { if (callback != null) callback.success(resultText); });
        }).start();
    }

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
        data.put("chat", collection("chat"));
        data.put("reminders", collection("rem"));
        data.put("logs", collection("log"));
        data.put("habits", habits());
        data.put("points", Points.total(this));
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
            row.put("name", Streaks.NAMES[java.util.Arrays.asList(Streaks.KEYS).indexOf(key)]);
            out.put(key, row);
        }
        return out;
    }

    private Object collection(String key) {
        JSONArray array = Store.get(this, key == null ? "" : key);
        java.util.ArrayList<Map<String, Object>> list = new java.util.ArrayList<>();
        for (int i = 0; i < array.length(); i++) {
            JSONObject obj = array.optJSONObject(i);
            if (obj == null) continue;
            Map<String, Object> row = new HashMap<>();
            java.util.Iterator<String> keys = obj.keys();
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
        if (value instanceof java.util.List) {
            for (Object item : (java.util.List<?>) value) array.put(new JSONObject((Map<?, ?>) item));
        }
        Store.put(this, key, array);
        result.success(true);
    }

    private void setPreference(MethodCall call, MethodChannel.Result result) {
        String key = stringArg(call, "key");
        Object value = call.argument("value");
        SharedPreferences.Editor editor = getSharedPreferences("settings", MODE_PRIVATE).edit();
        if (value instanceof Boolean) editor.putBoolean(key, (Boolean) value);
        else if (("poll_ms".equals(key) || "alarm_ms".equals(key)) && value instanceof Number) editor.putLong(key, ((Number) value).longValue());
        else if (value instanceof Integer) editor.putInt(key, (Integer) value);
        else if (value instanceof Long) editor.putLong(key, (Long) value);
        else if (value instanceof Number) editor.putFloat(key, ((Number) value).floatValue());
        else if (value instanceof String) editor.putString(key, (String) value);
        editor.apply();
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
        Uplink.send(this, text, "app", ok -> runOnUiThread(() -> {
            if (!ok) Store.chat(this, true, "تنبيه: الرسالة ما وصلت، تأكد من اتصال الخدمة وحاول مرة ثانية.");
            result.success(ok);
        }));
    }

    private void setHabit(MethodCall call, MethodChannel.Result result) {
        String key = stringArg(call, "key");
        int state = call.argument("state") == null ? 0 : ((Number) call.argument("state")).intValue();
        if (!java.util.Arrays.asList(Streaks.KEYS).contains(key)) { result.error("habit", "Unknown habit", null); return; }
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
        double[] values = Prayer.times(Prayer.CITY[city][0], Prayer.CITY[city][1], day);
        Map<String, Object> out = new HashMap<>();
        out.put("city", Prayer.CITY_NAMES[city]);
        out.put("names", java.util.Arrays.asList(Prayer.NAMES));
        java.util.ArrayList<String> times = new java.util.ArrayList<>();
        for (double value : values) times.add(Prayer.fmt(value));
        out.put("times", times);
        return out;
    }

    private Map<String, Object> systemInfo() {
        Map<String, Object> out = new HashMap<>();
        out.put("serviceEnabled", getSharedPreferences("settings", MODE_PRIVATE).getBoolean("service_enabled", true));
        out.put("overlayAllowed", ScreenModeService.canOverlay(this));
        out.put("androidVersion", Build.VERSION.RELEASE);
        out.put("appVersion", "2.26");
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
        java.util.ArrayList<Map<String, Object>> rows = new java.util.ArrayList<>();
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
        java.util.ArrayList<String> permissions = new java.util.ArrayList<>();
        if (Build.VERSION.SDK_INT >= 33) permissions.add("android.permission.POST_NOTIFICATIONS");
        permissions.add("android.permission.RECORD_AUDIO");
        permissions.add("android.permission.READ_CONTACTS");
        permissions.add("android.permission.CALL_PHONE");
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

    private String stringArg(MethodCall call, String name) {
        String value = call.argument(name);
        return value == null ? "" : value;
    }
}
