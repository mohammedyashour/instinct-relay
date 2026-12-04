package com.instinct.relay;

import android.app.Activity;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.speech.tts.TextToSpeech;
import android.widget.Toast;
import android.os.Handler;
import android.text.InputType;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.appbar.MaterialToolbar;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Date;
import java.util.Locale;

public class MainActivity extends Activity {
    static final String WA = "https://wa.me/YOUR_ASSISTANT_WHATSAPP_NUMBER";
    private FrameLayout content;
    private LinearLayout tabBar;
    private final String[] navNames = {"home", "chat", "habits", "rem", "settings"};
    private final int[] navIcons = {R.drawable.ic_nav_home, R.drawable.ic_nav_chat,
            R.drawable.ic_nav_habits, R.drawable.ic_nav_reminders, R.drawable.ic_nav_settings};
    private final String[] tabLabels = {"الرئيسية", "المحادثة", "العادات", "التذكيرات", "الإعدادات"};

    // App sections the user can enable or hide (settings > الأقسام). The tab bar and the home dashboard follow these flags.
    private static final String[][] APP_SECTIONS = {
        {"chat", "المحادثة", "رسائلك مع إنستينكت"},
        {"health", "الصحة", "خطوات وسعرات وأكل"},
        {"habits", "العادات", "سلسلة التزامك اليومي"},
        {"rem", "التذكيرات", "تنبيهات بتنفذ على جوالك"},
        {"me", "حسابي", "بياناتك وذاكرتك وخصوصيتك"},
        {"ai", "نظام الذكاء", "فينكس والموديلات والأوفلاين"},
        {"sync", "المزامنة", "لقطة الذاكرة من إنستينكت"}};

    private boolean secOn(String id) { return getSharedPreferences("settings", MODE_PRIVATE).getBoolean("sec_" + id, true); }
    private void openSection(String id) { show("me".equals(id) ? "mem" : id); }
    private int secIcon(String id) {
        int r = getResources().getIdentifier("ic_sec_" + id, "drawable", getPackageName());
        return r != 0 ? r : R.drawable.ic_star;
    }
    private boolean pageAllowed(String name) {
        if ("home".equals(name) || "settings".equals(name) || "log".equals(name)) return true;
        if (!"chat".equals(name) && !"mem".equals(name) && !"habits".equals(name) && !"rem".equals(name)
                && !"health".equals(name) && !"ai".equals(name) && !"sync".equals(name)) return true;
        return secOn("mem".equals(name) ? "me" : name);
    }
    private String screen = "home";
    private Runnable screenRefresh;
    private TextView stService, stContact, stCmd, toggleBtn;
    private TextView prayerCd;
    private long prayerNextAt = -1;
    private String prayerDayStamp = "";
    private final Runnable prayerTick = new Runnable() {
        @Override public void run() {
            if (prayerCd == null || !"home".equals(screen)) return;
            if (prayerNextAt <= 0) { // after Isha: keep a slow tick so the card re-renders at midnight
                if (!prayerDayStamp.equals(new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ENGLISH).format(new java.util.Date()))) { show("home"); return; }
                h.postDelayed(this, 30000);
                return;
            }
            long rem = prayerNextAt - System.currentTimeMillis();
            if (rem <= 0) { show("home"); return; }
            long sec = rem / 1000;
            prayerCd.setText("المتبقي من الأذان:  " + (sec >= 3600
                ? String.format(java.util.Locale.ENGLISH, "%02d:%02d:%02d", sec / 3600, (sec / 60) % 60, sec % 60)
                : String.format(java.util.Locale.ENGLISH, "%02d:%02d", sec / 60, sec % 60)));
            h.postDelayed(this, 1000);
        }
    };
    private TextView stepsSummary;
    private TextView profileSummary;
    private EditText input;
    private String memoryFilter = "";
    private final Handler h = new Handler();
    private final Runnable refresher = new Runnable() {
        @Override public void run() { if (screenRefresh != null) screenRefresh.run(); h.postDelayed(this, 5000); }
    };

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        try { // one time: undo any notification/system mute an older version of this app left behind
            android.content.SharedPreferences sp = getSharedPreferences("settings", MODE_PRIVATE);
            if (!sp.getBoolean("unmute_ns_done", false)) {
                android.media.AudioManager am = (android.media.AudioManager) getSystemService(AUDIO_SERVICE);
                am.adjustStreamVolume(android.media.AudioManager.STREAM_NOTIFICATION, android.media.AudioManager.ADJUST_UNMUTE, 0);
                am.adjustStreamVolume(android.media.AudioManager.STREAM_SYSTEM, android.media.AudioManager.ADJUST_UNMUTE, 0);
                sp.edit().putBoolean("unmute_ns_done", true).apply();
            }
        } catch (Throwable ignored) {}
        String died = CrashLog.openingNow(this);
        if (!died.isEmpty()) {
            // last run ended while this screen was opening: remember it and use the minimal version of that screen
            CrashLog.setSafe(this, died, true);
            CrashLog.record(this, "app died while opening screen '" + died + "' (no Java exception caught: native or hard kill)", new Exception("died-opening-" + died));
            CrashLog.opening(this, "");
        }
        try { java.io.File old = new java.io.File(getCacheDir(), "share/contacts.vcf"); if (old.exists()) old.delete(); } catch (Exception ignored) {}
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);
        content = new FrameLayout(this);
        root.addView(content, new LinearLayout.LayoutParams(-1, 0, 1f));
        tabBar = new LinearLayout(this);
        tabBar.setOrientation(LinearLayout.HORIZONTAL);
        tabBar.setGravity(Gravity.CENTER);
        tabBar.setBackgroundColor(Color.WHITE);
        tabBar.setElevation(Ui.dp(this, 8));
        tabBar.setPadding(Ui.dp(this, 7), Ui.dp(this, 8), Ui.dp(this, 7), Ui.dp(this, 8));
        root.addView(tabBar, new LinearLayout.LayoutParams(-1, Ui.dp(this, 68)));
        setContentView(root);
        Ui.rtl(root);
        renderNavigation("home");
        applySecure();
        if (getSharedPreferences("settings", MODE_PRIVATE).getBoolean("service_enabled", true)) startRelay();
        if (getSharedPreferences("settings", MODE_PRIVATE).getBoolean("screen_mode", false) && ScreenModeService.canOverlay(this)) ScreenModeService.start(this);
        show("home");
        askBatteryOnce();
        SharedPreferences wsp = getSharedPreferences("settings", MODE_PRIVATE);
        if (wsp.getBoolean("intro_seen", false) && (!wsp.getBoolean("wiz_done", false) || (Build.VERSION.SDK_INT >= 23 && checkSelfPermission("android.permission.RECORD_AUDIO") != android.content.pm.PackageManager.PERMISSION_GRANTED && !wsp.getBoolean("mic_asked", false)))) {
            wsp.edit().putBoolean("mic_asked", true).apply();
            new Handler().postDelayed(new Runnable() { @Override public void run() { if (!isFinishing()) { wizIndex = 0; wizNext(); } } }, 700);
        }
        if (!wsp.getBoolean("onboarding_done", false)) {
            if (wsp.getBoolean("intro_seen", false)) {
                // existing install updated: the old intro was already seen, do not force the tour again (replay stays in Home > System)
                wsp.edit().putBoolean("onboarding_done", true).apply();
            } else {
                startActivity(new Intent(this, OnboardingActivity.class));
                needWizAfterIntro = true;
            }
        }
    }

    private void show(String name) {
        if (!pageAllowed(name)) name = "home";
        screen = name;
        content.removeAllViews();
        renderNavigation(name);
        screenRefresh = null;
        if (needsLock(name)) {
            CrashLog.opening(this, "lock-" + name);
            CrashLog.crumb(this, "lock:" + name);
            buildLock(name);
            content.postDelayed(new Runnable() { @Override public void run() { if (CrashLog.openingNow(MainActivity.this).startsWith("lock-")) CrashLog.opening(MainActivity.this, ""); } }, 2500);
            return;
        }
        CrashLog.opening(this, name);
        CrashLog.crumb(this, "show:" + name);
        try {
            if ("home".equals(name)) buildHome();
            else if ("chat".equals(name)) buildChat();
            else if ("mem".equals(name)) buildMem();
            else if ("habits".equals(name)) buildHabits();
            else if ("rem".equals(name)) buildRem();
            else if ("log".equals(name)) buildLog();
            else if ("health".equals(name)) buildHealth();
            else if ("ai".equals(name)) buildAi();
            else if ("sync".equals(name)) buildSync();
            else buildSettings();
            CrashLog.crumb(this, "built:" + name);
            if (screenRefresh != null) screenRefresh.run();
            CrashLog.crumb(this, "refreshed:" + name);
            final String nm = name;
            content.postDelayed(new Runnable() { @Override public void run() {
                if (nm.equals(CrashLog.openingNow(MainActivity.this))) { CrashLog.crumb(MainActivity.this, "drawn:" + nm); CrashLog.opening(MainActivity.this, ""); }
            } }, 1500);
        } catch (Throwable t) {
            CrashLog.opening(this, "");
            CrashLog.record(this, "screen " + name, t);
            screenRefresh = null;
            content.removeAllViews();
            content.addView(errorView(name, t));
        }
    }

    private void renderNavigation(String current) {
        if (tabBar == null) return;
        tabBar.removeAllViews();
        String selected = "mem".equals(current) ? "settings" : ("log".equals(current) ? "home" : current);
        for (int i = 0; i < navNames.length; i++) {
            final String destination = navNames[i];
            final boolean active = destination.equals(selected);
            if (!"home".equals(destination) && !"settings".equals(destination)
                    && !secOn("mem".equals(destination) ? "me" : destination)) continue;
            LinearLayout item = new LinearLayout(this);
            item.setOrientation(LinearLayout.VERTICAL);
            item.setGravity(Gravity.CENTER);
            item.setClickable(true);
            item.setFocusable(true);
            item.setSelected(active);
            item.setContentDescription(tabLabels[i]);
            item.setBackground(new android.graphics.drawable.RippleDrawable(
                    android.content.res.ColorStateList.valueOf(Color.rgb(205, 229, 213)),
                    Ui.rounded(active ? Ui.SOFT : Color.TRANSPARENT, 16, this),
                    Ui.rounded(Color.WHITE, 16, this)));
            int horizontal = Ui.dp(this, 3);
            item.setPadding(horizontal, Ui.dp(this, 5), horizontal, Ui.dp(this, 4));
            android.widget.ImageView icon = Ui.iconView(this, navIcons[i], active ? Ui.PRIMARY : Ui.TEXT_DIM, 22);
            item.addView(icon, new LinearLayout.LayoutParams(Ui.dp(this, 23), Ui.dp(this, 23)));
            TextView label = new TextView(this);
            label.setText(tabLabels[i]);
            label.setTextSize(10f);
            label.setSingleLine(true);
            label.setGravity(Gravity.CENTER);
            label.setTextColor(active ? Ui.PRIMARY_DARK : Ui.TEXT_DIM);
            label.setTypeface(active ? android.graphics.Typeface.DEFAULT_BOLD : android.graphics.Typeface.DEFAULT);
            label.setPadding(0, Ui.dp(this, 3), 0, 0);
            item.addView(label, new LinearLayout.LayoutParams(-1, -2));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, -1, 1f);
            lp.setMargins(Ui.dp(this, 2), 0, Ui.dp(this, 2), 0);
            tabBar.addView(item, lp);
            item.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                if ("settings".equals(destination)) settingsSection = null;
                show(destination);
            } });
        }
    }

    private View errorView(String name, Throwable t) {
        ScrollView sv = new ScrollView(this);
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 18);
        col.setPadding(p, p, p, p);
        col.addView(Ui.title(this, "صار خطأ بهالشاشة", 20, Ui.DANGER));
        col.addView(Ui.label(this, "التطبيق ما سكّر. الخطأ انحفظ. ابعت النص تحت لفنك (انسخه بالزر)."));
        final String txt = "screen " + name + "\n" + CrashLog.trace(t);
        TextView tv = new TextView(this);
        tv.setText(txt);
        tv.setTextSize(11);
        tv.setTextDirection(View.TEXT_DIRECTION_LTR);
        tv.setTextIsSelectable(true);
        tv.setBackground(Ui.rounded(Color.WHITE, 12, this));
        tv.setPadding(p, p, p, p);
        col.addView(tv);
        TextView copy = Ui.button(this, "نسخ الخطأ", true);
        copy.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            android.content.ClipboardManager cm = (android.content.ClipboardManager) getSystemService(CLIPBOARD_SERVICE);
            cm.setPrimaryClip(android.content.ClipData.newPlainText("error", txt));
            android.widget.Toast.makeText(MainActivity.this, "اننسخ", android.widget.Toast.LENGTH_SHORT).show();
        } });
        col.addView(copy);
        sv.addView(col);
        return sv;
    }

    private void showCrashLog() {
        String log = CrashLog.last(this);
        TextView tv = new TextView(this);
        tv.setText(log.isEmpty() ? "ما في أخطاء مسجلة." : log);
        tv.setTextSize(11);
        tv.setTextDirection(View.TEXT_DIRECTION_LTR);
        tv.setTextIsSelectable(true);
        int p = Ui.dp(this, 16);
        tv.setPadding(p, p, p, p);
        ScrollView sv = new ScrollView(this);
        sv.addView(tv);
        new android.app.AlertDialog.Builder(this).setTitle("سجل الأخطاء").setView(sv)
                .setPositiveButton("نسخ", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w) {
                    android.content.ClipboardManager cm = (android.content.ClipboardManager) getSystemService(CLIPBOARD_SERVICE);
                    cm.setPrimaryClip(android.content.ClipData.newPlainText("log", CrashLog.last(MainActivity.this)));
                } })
                .setNegativeButton("مسح", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w) { CrashLog.clear(MainActivity.this); } })
                .show();
        CrashLog.seen(this);
    }

    private LinearLayout page(String title, String sub, boolean scroll) {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int pad = Ui.dp(this, 20);
        root.setPadding(pad, Ui.dp(this, 16), pad, Ui.dp(this, 30));
        root.setClipToPadding(false);
        root.setFocusableInTouchMode(true);
        TextView brand = new TextView(this);
        brand.setText("I N S T I N C T   •   R E L A Y");
        brand.setTextSize(9);
        brand.setLetterSpacing(0.08f);
        brand.setTypeface(android.graphics.Typeface.create("sans-serif-medium", android.graphics.Typeface.NORMAL));
        brand.setTextColor(Ui.PRIMARY);
        LinearLayout.LayoutParams brandLp = new LinearLayout.LayoutParams(-1, -2);
        brandLp.bottomMargin = Ui.dp(this, 8);
        root.addView(brand, brandLp);
        TextView heading = Ui.title(this, title, 27, Ui.TEXT);
        heading.setLineSpacing(Ui.dp(this, 1), 1f);
        root.addView(heading);
        TextView s = new TextView(this);
        s.setText(sub);
        s.setTextSize(14);
        s.setTextColor(Ui.TEXT_DIM);
        s.setLineSpacing(Ui.dp(this, 4), 1f);
        s.setPadding(0, Ui.dp(this, 5), 0, Ui.dp(this, 22));
        root.addView(s);
        if (scroll) {
            androidx.core.widget.NestedScrollView sv = new androidx.core.widget.NestedScrollView(this);
            sv.setFillViewport(true);
            sv.setClipToPadding(false);
            sv.setBackgroundColor(Ui.BG);
            sv.setVerticalScrollBarEnabled(false);
            sv.addView(root);
            content.addView(sv, new FrameLayout.LayoutParams(-1, -1));
        } else {
            content.addView(root, new FrameLayout.LayoutParams(-1, -1));
        }
        return root;
    }

    private TextView note(String text) {
        TextView t = new TextView(this);
        t.setText(text);
        t.setTextSize(14);
        t.setLineSpacing(Ui.dp(this, 4), 1f);
        t.setTextColor(Ui.TEXT_DIM);
        t.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        t.setGravity(Gravity.CENTER);
        int p = Ui.dp(this, 20);
        t.setPadding(p, p, p, p);
        t.setMinHeight(Ui.dp(this, 112));
        t.setBackground(Ui.rounded(Color.rgb(235, 246, 240), 18, this));
        return t;
    }

    // ---------------- Home ----------------
    // ---------------- Screen mode (one-tap enable) ----------------
    private boolean screenModeOn() {
        return getSharedPreferences("settings", MODE_PRIVATE).getBoolean("screen_mode", false) && ScreenModeService.canOverlay(this) && ScreenModeService.running;
    }

    private void enableScreenMode() {
        SharedPreferences sp0 = getSharedPreferences("settings", MODE_PRIVATE);
        if (!ScreenModeService.canOverlay(this)) {
            sp0.edit().putBoolean("screen_mode_pending", true).apply();
            android.widget.Toast.makeText(this, "فعّل «السماح بالظهور فوق التطبيقات» لـ Instinct Relay، وبعدين ارجع", android.widget.Toast.LENGTH_LONG).show();
            try {
                startActivity(new Intent(android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + getPackageName())));
            } catch (Exception e) {
                try { startActivity(new Intent(android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION)); } catch (Exception ignored) {}
            }
            return;
        }
        sp0.edit().putBoolean("screen_mode", true).putBoolean("screen_mode_pending", false).apply();
        try { ScreenModeService.start(this); } catch (Throwable t) { CrashLog.record(this, "screen mode start", t); }
        android.widget.Toast.makeText(this, "تفعّل. بتلاقي فقاعة فنك على الشاشة", android.widget.Toast.LENGTH_LONG).show();
        h.postDelayed(new Runnable() { @Override public void run() { show(screen); } }, 600);
    }

    private void disableScreenMode() {
        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("screen_mode", false).putBoolean("screen_mode_pending", false).apply();
        ScreenModeService.stop(this);
        h.postDelayed(new Runnable() { @Override public void run() { show(screen); } }, 300);
    }

    private void screenModeCard(LinearLayout root) {
        LinearLayout c = Ui.card(this);
        LinearLayout top = new LinearLayout(this);
        top.setOrientation(LinearLayout.HORIZONTAL);
        top.setGravity(Gravity.CENTER_VERTICAL);
        LinearLayout copy = new LinearLayout(this);
        copy.setOrientation(LinearLayout.VERTICAL);
        copy.addView(Ui.title(this, "فنك معك بكل تطبيق", 16, Ui.TEXT));
        TextView desc = Ui.label(this, "افتح السؤال السريع من الفقاعة العائمة");
        desc.setTextSize(12);
        desc.setPadding(0, Ui.dp(this, 3), 0, 0);
        copy.addView(desc);
        top.addView(copy, new LinearLayout.LayoutParams(0, -2, 1f));
        boolean on = screenModeOn();
        top.addView(Ui.badge(this, on ? "مفعّل" : "متوقف", on ? Ui.PRIMARY_DARK : Ui.TEXT_DIM,
                on ? Ui.SOFT : Color.rgb(241, 243, 241)));
        c.addView(top);
        if (!on) {
            TextView b = Ui.button(this, "تفعيل الفقاعة", true);
            b.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { enableScreenMode(); } });
            c.addView(b);
        } else {
            TextView open = Ui.button(this, "اسأل فنك الآن", true);
            open.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                startActivity(new Intent(MainActivity.this, AskActivity.class));
            } });
            c.addView(open);
            TextView off = Ui.button(this, "إيقاف", false);
            off.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { disableScreenMode(); } });
            c.addView(off);
        }
        root.addView(c);
    }

    private LinearLayout homeHeroCard() {
        final int pts = Points.total(this), level = Mascot.levelOf(pts), mood = Points.mood(this);
        LinearLayout hero = Ui.heroCard(this);
        hero.setOrientation(LinearLayout.HORIZONTAL);
        hero.setPadding(Ui.dp(this, 15), Ui.dp(this, 13), Ui.dp(this, 15), Ui.dp(this, 13));
        hero.setGravity(Gravity.CENTER_VERTICAL);
        hero.setMinimumHeight(Ui.dp(this, 144));
        LinearLayout copy = new LinearLayout(this);
        copy.setOrientation(LinearLayout.VERTICAL);
        TextView eyebrow = new TextView(this);
        eyebrow.setText("✦  مساعدك الشخصي");
        eyebrow.setTextSize(11);
        eyebrow.setTextColor(Color.rgb(157, 205, 169));
        eyebrow.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        eyebrow.setBackground(Ui.rounded(Color.rgb(9, 60, 48), 14, this));
        eyebrow.setPadding(Ui.dp(this, 10), Ui.dp(this, 5), Ui.dp(this, 10), Ui.dp(this, 5));
        LinearLayout.LayoutParams eb = new LinearLayout.LayoutParams(-2, -2);
        copy.addView(eyebrow, eb);
        TextView heading = Ui.title(this, "كل يومك\nبمكان واحد", 20, Color.WHITE);
        heading.setGravity(Gravity.RIGHT);
        heading.setLineSpacing(Ui.dp(this, 1), 1f);
        LinearLayout.LayoutParams hp = new LinearLayout.LayoutParams(-1, -2);
        hp.topMargin = Ui.dp(this, 5);
        copy.addView(heading, hp);
        TextView detail = new TextView(this);
        detail.setText("عاداتك، تذكيراتك، وفنك قريب منك.");
        detail.setGravity(Gravity.RIGHT);
        detail.setTextSize(11);
        detail.setTextColor(Color.rgb(220, 239, 228));
        detail.setLineSpacing(Ui.dp(this, 3), 1f);
        LinearLayout.LayoutParams dp = new LinearLayout.LayoutParams(-1, -2);
        dp.topMargin = Ui.dp(this, 4);
        copy.addView(detail, dp);
        TextView link = new TextView(this);
        link.setText("تابع تقدّمك  ←");
        link.setTextSize(12);
        link.setTextColor(Color.WHITE);
        link.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        link.setBackground(Ui.rounded(Color.rgb(43, 160, 116), 18, this));
        link.setPadding(Ui.dp(this, 16), Ui.dp(this, 8), Ui.dp(this, 16), Ui.dp(this, 8));
        LinearLayout.LayoutParams cta = new LinearLayout.LayoutParams(-2, -2);
        cta.topMargin = Ui.dp(this, 10);
        copy.addView(link, cta);
        hero.addView(copy, new LinearLayout.LayoutParams(0, -2, 1f));
        Mascot fox = new Mascot(this);
        fox.set(mood, level);
        fox.setHero(true);
        LinearLayout.LayoutParams foxLp = new LinearLayout.LayoutParams(Ui.dp(this, 106), Ui.dp(this, 124));
        foxLp.setMargins(Ui.dp(this, 8), 0, 0, 0);
        hero.addView(fox, foxLp);
        hero.setClickable(true);
        hero.setFocusable(true);
        hero.setContentDescription("افتح صفحة العادات وتقدّم فنك");
        hero.setForeground(new android.graphics.drawable.RippleDrawable(
                android.content.res.ColorStateList.valueOf(0x33FFFFFF), null,
                Ui.rounded(Color.WHITE, 26, this)));
        hero.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { show("habits"); } });
        return hero;
    }

    // one row of a grouped list (same look as the Settings hub): colored icon tile, title, subtitle, arrow
    private LinearLayout listRow(int iconRes, String fg, String bg, String title, String sub, boolean arrow, View.OnClickListener click, TextView[] titleOut) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(Ui.dp(this, 14), Ui.dp(this, 12), Ui.dp(this, 10), Ui.dp(this, 12));
        FrameLayout tile = new FrameLayout(this);
        tile.setBackground(Ui.rounded(Color.parseColor(bg), 14, this));
        tile.addView(Ui.iconView(this, iconRes, Color.parseColor(fg), 23), new FrameLayout.LayoutParams(Ui.dp(this, 23), Ui.dp(this, 23), Gravity.CENTER));
        row.addView(tile, new LinearLayout.LayoutParams(Ui.dp(this, 44), Ui.dp(this, 44)));
        LinearLayout tx = new LinearLayout(this);
        tx.setOrientation(LinearLayout.VERTICAL);
        tx.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        TextView t1 = Ui.title(this, title, 15.5f, Ui.TEXT);
        t1.setGravity(Gravity.RIGHT);
        tx.addView(t1);
        if (sub != null && sub.length() > 0) {
            TextView t2 = new TextView(this);
            t2.setText(sub); t2.setTextSize(12); t2.setTextColor(Ui.TEXT_DIM);
            t2.setGravity(Gravity.RIGHT); t2.setLineSpacing(Ui.dp(this, 2), 1f);
            tx.addView(t2);
        }
        LinearLayout.LayoutParams txLp = new LinearLayout.LayoutParams(0, -2, 1f);
        txLp.setMargins(Ui.dp(this, 8), 0, Ui.dp(this, 13), 0);
        row.addView(tx, txLp);
        if (arrow) {
            TextView ar = Ui.title(this, "‹", 27, Color.rgb(154, 169, 161));
            ar.setGravity(Gravity.CENTER);
            row.addView(ar, new LinearLayout.LayoutParams(Ui.dp(this, 26), Ui.dp(this, 30)));
        }
        row.setClickable(true);
        row.setFocusable(true);
        row.setForeground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(Color.rgb(220, 240, 229)), null, null));
        row.setOnClickListener(click);
        if (titleOut != null) titleOut[0] = t1;
        return row;
    }

    private void listDivider(LinearLayout card) {
        View div = new View(this);
        div.setBackgroundColor(Color.rgb(238, 242, 239));
        LinearLayout.LayoutParams dl = new LinearLayout.LayoutParams(-1, Ui.dp(this, 1));
        dl.setMargins(Ui.dp(this, 72), 0, Ui.dp(this, 14), 0);
        card.addView(div, dl);
    }

    private LinearLayout miniCard() {
        LinearLayout c = Ui.card(this);
        c.setPadding(Ui.dp(this, 14), Ui.dp(this, 14), Ui.dp(this, 14), Ui.dp(this, 14));
        return c;
    }

    // two equal status cards per the design: the family list (placeholder until the feature is defined) and the Instinct connection
    private void statusRow(LinearLayout root) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        row.setGravity(Gravity.TOP);

        // family list: not built yet, shown as a visible "قريباً" placeholder per the approved plan
        LinearLayout fam = miniCard();
        fam.setMinimumHeight(Ui.dp(this, 118));
        LinearLayout fh = new LinearLayout(this);
        fh.setOrientation(LinearLayout.HORIZONTAL);
        fh.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        fh.setGravity(Gravity.CENTER_VERTICAL);
        LinearLayout ft = new LinearLayout(this);
        ft.setOrientation(LinearLayout.VERTICAL);
        ft.setGravity(Gravity.RIGHT);
        ft.addView(Ui.title(this, "القائمة العائلية", 14, Ui.TEXT));
        TextView fsub = new TextView(this);
        fsub.setText("مراقبة");
        fsub.setTextSize(11);
        fsub.setTextColor(Ui.TEXT_DIM);
        fsub.setGravity(Gravity.RIGHT);
        fsub.setPadding(0, Ui.dp(this, 2), 0, 0);
        ft.addView(fsub);
        fh.addView(ft, new LinearLayout.LayoutParams(0, -2, 1f));
        FrameLayout fsh = new FrameLayout(this);
        fsh.setBackground(Ui.rounded(Ui.SOFT, 18, this));
        fsh.addView(Ui.iconView(this, R.drawable.ic_s_privacy, Ui.PRIMARY, 19),
                new FrameLayout.LayoutParams(Ui.dp(this, 19), Ui.dp(this, 19), Gravity.CENTER));
        fh.addView(fsh, new LinearLayout.LayoutParams(Ui.dp(this, 38), Ui.dp(this, 38)));
        fam.addView(fh);
        TextView soon = Ui.badge(this, "قريباً", Ui.TEXT_DIM, Color.rgb(241, 243, 241));
        soon.setTextSize(11);
        LinearLayout.LayoutParams soonLp = new LinearLayout.LayoutParams(-2, -2);
        soonLp.topMargin = Ui.dp(this, 8);
        fam.addView(soon, soonLp);
        TextView open = Ui.button(this, "عرض القائمة  ←", true);
        open.setMinHeight(Ui.dp(this, 40)); open.setMinimumHeight(Ui.dp(this, 40));
        open.setTextSize(12);
        LinearLayout.LayoutParams openLp = new LinearLayout.LayoutParams(-1, -2);
        openLp.topMargin = Ui.dp(this, 8);
        fam.addView(open, openLp);
        open.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            android.widget.Toast.makeText(MainActivity.this, "قريباً: القائمة العائلية لسا تحت التطوير", android.widget.Toast.LENGTH_SHORT).show();
        } });

        // connection card (live data, refreshed by refreshHome)
        LinearLayout st = miniCard();
        st.setMinimumHeight(Ui.dp(this, 118));
        LinearLayout ch = new LinearLayout(this);
        ch.setOrientation(LinearLayout.HORIZONTAL);
        ch.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        ch.setGravity(Gravity.CENTER_VERTICAL);
        LinearLayout ct = new LinearLayout(this);
        ct.setOrientation(LinearLayout.VERTICAL);
        ct.setGravity(Gravity.RIGHT);
        ct.addView(Ui.title(this, "اتصال إنستينكت", 14, Ui.TEXT));
        stService = Ui.badge(this, "", Ui.PRIMARY_DARK, Ui.SOFT);
        stService.setTextSize(11);
        LinearLayout.LayoutParams bl = new LinearLayout.LayoutParams(-2, -2);
        bl.topMargin = Ui.dp(this, 4);
        ct.addView(stService, bl);
        ch.addView(ct, new LinearLayout.LayoutParams(0, -2, 1f));
        FrameLayout csh = new FrameLayout(this);
        csh.setBackground(Ui.rounded(Color.rgb(231, 238, 255), 18, this));
        csh.addView(Ui.iconView(this, R.drawable.ic_s_phoenix, Color.rgb(47, 107, 215), 19),
                new FrameLayout.LayoutParams(Ui.dp(this, 19), Ui.dp(this, 19), Gravity.CENTER));
        ch.addView(csh, new LinearLayout.LayoutParams(Ui.dp(this, 38), Ui.dp(this, 38)));
        st.addView(ch);
        stContact = Ui.value(this, "");
        stContact.setTextSize(12.5f);
        stContact.setPadding(0, Ui.dp(this, 10), 0, Ui.dp(this, 2));
        stCmd = Ui.label(this, "");
        stCmd.setTextSize(11);
        st.addView(stContact);
        st.addView(stCmd);

        LinearLayout.LayoutParams a = new LinearLayout.LayoutParams(0, -2, 1f);
        a.setMargins(Ui.dp(this, 6), 0, 0, 0);
        LinearLayout.LayoutParams b2 = new LinearLayout.LayoutParams(0, -2, 1f);
        b2.setMargins(0, 0, Ui.dp(this, 6), 0);
        row.addView(fam, a);
        row.addView(st, b2);
        LinearLayout.LayoutParams rowParams = new LinearLayout.LayoutParams(-1, -2);
        rowParams.bottomMargin = Ui.dp(this, 12);
        root.addView(row, rowParams);
    }

    private void compactHomeHeader(LinearLayout root) {
        root.setPadding(Ui.dp(this, 14), Ui.dp(this, 5), Ui.dp(this, 14), Ui.dp(this, 20));
        if (root.getChildCount() < 3) return;
        View brand = root.getChildAt(0);
        View heading = root.getChildAt(1);
        View subtitle = root.getChildAt(2);
        if (brand instanceof TextView) {
            ((TextView) brand).setTextSize(9);
            ((TextView) brand).setLetterSpacing(0.12f);
        }
        if (heading instanceof TextView) ((TextView) heading).setTextSize(24);
        if (subtitle instanceof TextView) {
            ((TextView) subtitle).setTextSize(12);
            subtitle.setPadding(0, Ui.dp(this, 2), 0, Ui.dp(this, 14));
        }
    }

    private TextView homeSectionTitle(String text) {
        TextView t = Ui.title(this, text, 16, Ui.TEXT);
        t.setGravity(Gravity.RIGHT);
        t.setPadding(0, Ui.dp(this, 5), 0, Ui.dp(this, 8));
        return t;
    }

    private void buildHome() {
        LinearLayout root = page("أهلاً فيك", "مساحة واحدة ليومك واتصالك مع فنك", true);
        compactHomeHeader(root);
        { // header row per the design: brand on the left, a notifications bell on the right (opens the command log until the notifications screen lands)
            View brandV = root.getChildAt(0);
            root.removeViewAt(0);
            if (brandV instanceof TextView) ((TextView) brandV).setText("●  INSTINCT  /  RELAY");
            LinearLayout hdr = new LinearLayout(this);
            hdr.setOrientation(LinearLayout.HORIZONTAL);
            hdr.setLayoutDirection(View.LAYOUT_DIRECTION_LTR);
            hdr.setGravity(Gravity.CENTER_VERTICAL);
            hdr.addView(brandV, new LinearLayout.LayoutParams(0, -2, 1f));
            FrameLayout bell = new FrameLayout(this);
            bell.setBackground(Ui.rounded(Color.WHITE, 20, this));
            bell.addView(Ui.iconView(this, R.drawable.ic_nav_reminders, Ui.TEXT_DIM, 18),
                    new FrameLayout.LayoutParams(Ui.dp(this, 18), Ui.dp(this, 18), Gravity.CENTER));
            View dot = new View(this);
            dot.setBackground(Ui.rounded(Ui.DANGER, 4, this));
            FrameLayout.LayoutParams dotLp = new FrameLayout.LayoutParams(Ui.dp(this, 7), Ui.dp(this, 7), Gravity.TOP | Gravity.RIGHT);
            dotLp.setMargins(0, Ui.dp(this, 9), Ui.dp(this, 10), 0);
            bell.addView(dot, dotLp);
            bell.setContentDescription("الإشعارات وسجل الأوامر");
            bell.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { show("log"); } });
            hdr.addView(bell, new LinearLayout.LayoutParams(Ui.dp(this, 40), Ui.dp(this, 40)));
            LinearLayout.LayoutParams hdrLp = new LinearLayout.LayoutParams(-1, -2);
            hdrLp.bottomMargin = Ui.dp(this, 6);
            root.addView(hdr, 0, hdrLp);
        }
        LinearLayout hero = homeHeroCard();
        LinearLayout.LayoutParams heroLp = new LinearLayout.LayoutParams(-1, -2);
        heroLp.bottomMargin = Ui.dp(this, 9);
        root.addView(hero, heroLp);
        statusRow(root);

        SharedPreferences ss = getSharedPreferences("settings", MODE_PRIVATE);
        LinearLayout pc = Ui.heroCard(this);
        int city = Math.min(Math.max(ss.getInt("city", 0), 0), Prayer.CITY.length - 1);
        Calendar day = Calendar.getInstance();
        double[] t = Prayer.times(this, Prayer.CITY[city][0], Prayer.CITY[city][1], day);
        long now = System.currentTimeMillis();
        int next = -1;
        int[] idx = {0, 2, 3, 4, 5};
        for (int k = 0; k < 5; k++) if (Prayer.toMillis(day, t[idx[k]]) > now) { next = k; break; }
        pc.setOrientation(LinearLayout.HORIZONTAL);
        pc.setGravity(Gravity.CENTER_VERTICAL);
        {
            LinearLayout col = new LinearLayout(this);
            col.setOrientation(LinearLayout.VERTICAL);
            TextView eyebrow = new TextView(this);
            eyebrow.setText("مواقيت الصلاة  ·  " + Prayer.CITY_NAMES[city]);
            eyebrow.setTextSize(12);
            eyebrow.setTextColor(Color.rgb(203, 231, 215));
            eyebrow.setGravity(Gravity.RIGHT);
            col.addView(eyebrow);
            LinearLayout nx = new LinearLayout(this);
            nx.setOrientation(LinearLayout.HORIZONTAL);
            nx.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
            nx.setGravity(Gravity.BOTTOM);
            LinearLayout.LayoutParams nxLp = new LinearLayout.LayoutParams(-1, -2);
            nxLp.topMargin = Ui.dp(this, 6);
            LinearLayout nameCol = new LinearLayout(this);
            nameCol.setOrientation(LinearLayout.VERTICAL);
            nameCol.setGravity(Gravity.RIGHT);
            TextView nxName = Ui.title(this, next >= 0 ? Prayer.NAMES[idx[next]] : "اكتملت صلوات اليوم", 19, Color.WHITE);
            nxName.setGravity(Gravity.RIGHT);
            nameCol.addView(nxName);
            TextView rem = new TextView(this);
            rem.setText(next >= 0 ? "التوقيت المتبقي" : "ما في صلوات تبقت اليوم");
            rem.setTextSize(10.5f);
            rem.setTextColor(Color.rgb(170, 214, 191));
            rem.setGravity(Gravity.RIGHT);
            nameCol.addView(rem);
            nx.addView(nameCol, new LinearLayout.LayoutParams(0, -2, 1f));
            if (next >= 0) {
                TextView nxTime = Ui.title(this, Prayer.fmt(t[idx[next]]), 26, Color.WHITE);
                nxTime.setTextDirection(View.TEXT_DIRECTION_LTR);
                nx.addView(nxTime);
            }
            col.addView(nx, nxLp);
            LinearLayout row = new LinearLayout(this);
            row.setOrientation(LinearLayout.HORIZONTAL);
            row.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
            LinearLayout.LayoutParams rowLp = new LinearLayout.LayoutParams(-1, -2);
            rowLp.topMargin = Ui.dp(this, 10);
            for (int k = 0; k < 5; k++) {
                LinearLayout cell = new LinearLayout(this);
                cell.setOrientation(LinearLayout.VERTICAL);
                cell.setGravity(Gravity.CENTER);
                cell.setPadding(0, Ui.dp(this, 6), 0, Ui.dp(this, 6));
                cell.setBackground(Ui.rounded(k == next ? Color.rgb(43, 160, 116) : 0x22FFFFFF, 12, this));
                TextView n = new TextView(this); n.setText(Prayer.NAMES[idx[k]]); n.setTextSize(10); n.setTextColor(k == next ? Color.WHITE : Color.rgb(200, 226, 211)); n.setGravity(Gravity.CENTER);
                TextView v = new TextView(this); v.setText(Prayer.fmt(t[idx[k]])); v.setTextSize(12); v.setTextColor(Color.WHITE); v.setTypeface(android.graphics.Typeface.DEFAULT_BOLD); v.setGravity(Gravity.CENTER);
                v.setTextDirection(View.TEXT_DIRECTION_LTR);
                cell.addView(n); cell.addView(v);
                LinearLayout.LayoutParams cellLp = new LinearLayout.LayoutParams(0, -2, 1f);
                if (k > 0) cellLp.setMargins(Ui.dp(this, 4), 0, 0, 0);
                row.addView(cell, cellLp);
            }
            col.addView(row, rowLp);
            LinearLayout foot = new LinearLayout(this);
            foot.setOrientation(LinearLayout.HORIZONTAL);
            foot.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
            foot.setGravity(Gravity.CENTER_VERTICAL);
            LinearLayout.LayoutParams footLp = new LinearLayout.LayoutParams(-1, -2);
            footLp.topMargin = Ui.dp(this, 10);
            prayerCd = new TextView(this);
            prayerCd.setTextSize(12);
            prayerCd.setTextColor(Color.WHITE);
            prayerCd.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
            prayerCd.setGravity(Gravity.RIGHT);
            foot.addView(prayerCd, new LinearLayout.LayoutParams(0, -2, 1f));
            TextView dt = new TextView(this);
            dt.setText(new java.text.SimpleDateFormat("EEEE، dd-MM-yyyy", new java.util.Locale("ar")).format(day.getTime()));
            dt.setTextSize(11);
            dt.setTextColor(Color.rgb(203, 231, 215));
            foot.addView(dt);
            col.addView(foot, footLp);
            pc.addView(col, new LinearLayout.LayoutParams(0, -2, 1f));
            MosqueArt mosque = new MosqueArt(this);
            LinearLayout.LayoutParams mq = new LinearLayout.LayoutParams(Ui.dp(this, 92), Ui.dp(this, 150));
            mq.setMargins(Ui.dp(this, 10), 0, 0, 0);
            pc.addView(mosque, mq);
            pc.setPadding(Ui.dp(this, 16), Ui.dp(this, 14), Ui.dp(this, 12), Ui.dp(this, 13));
            if (next >= 0) {
                prayerNextAt = Prayer.toMillis(day, t[idx[next]]);
                prayerDayStamp = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ENGLISH).format(day.getTime());
                h.removeCallbacks(prayerTick);
                h.postDelayed(prayerTick, 300);
            } else {
                prayerNextAt = -1;
                prayerDayStamp = new java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ENGLISH).format(day.getTime());
                prayerCd.setText("مواقيت بكرة بتظهر بعد منتصف الليل");
                h.removeCallbacks(prayerTick);
                h.postDelayed(prayerTick, 30000);
            }
        }
        {
            final double[] fts = t; final int fcity = city; final Calendar fday = day;
            final TextView extra = new TextView(this); extra.setTextSize(10.5f); extra.setTextColor(Color.rgb(203, 231, 215)); extra.setGravity(Gravity.RIGHT);
            extra.setPadding(0, Ui.dp(this, 7), 0, 0);
            double[] nt = Prayer.nightThirds(fts[4], fts[0]);
            final String base = "الشروق " + Prayer.fmt(fts[1]) + "  ·  الثلث الأخير ~" + Prayer.fmt(nt[0]) + "  ·  " + Prayer.METHOD_NAMES[Prayer.method(this)];
            extra.setText(base + "\nحساب على الجوال (تقريبي، قارن مع مسجدك)");
            ((LinearLayout) pc.getChildAt(0)).addView(extra);
            final android.content.Context fctx = getApplicationContext();
            new Thread(new Runnable() { @Override public void run() {
                try {
                    org.json.JSONObject d = PrayerNet.day(fctx, Prayer.CITY[fcity][0], Prayer.CITY[fcity][1], fday);
                    if (d == null) return;
                    final String hj = PrayerNet.hijri(d);
                    if (hj == null) return;
                    runOnUiThread(new Runnable() { @Override public void run() { extra.setText(base + "\n" + hj + "  ·  مخزّن من AlAdhan.com (تقريبي، قارن مع مسجدك)"); } });
                } catch (Throwable ignored) {}
            } }).start();
        }
        LinearLayout.LayoutParams pcLp = new LinearLayout.LayoutParams(-1, -2);
        pcLp.bottomMargin = Ui.dp(this, 12);
        pc.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new android.content.Intent(MainActivity.this, PrayerActivity.class)); } });
        root.addView(pc, pcLp);

        if (secOn("health")) {
            LinearLayout stc = Ui.card(this);
            LinearLayout stcTop = new LinearLayout(this);
            stcTop.setOrientation(LinearLayout.HORIZONTAL);
            stcTop.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
            stcTop.setGravity(Gravity.CENTER_VERTICAL);
            stcTop.addView(Ui.title(this, "الخطوات اليوم", 15, Ui.TEXT), new LinearLayout.LayoutParams(0, -2, 1f));
            FrameLayout ok = new FrameLayout(this);
            ok.setBackground(Ui.rounded(Ui.PRIMARY, 14, this));
            ok.addView(Ui.iconView(this, R.drawable.ic_check, Color.WHITE, 14),
                    new FrameLayout.LayoutParams(Ui.dp(this, 14), Ui.dp(this, 14), Gravity.CENTER));
            stcTop.addView(ok, new LinearLayout.LayoutParams(Ui.dp(this, 28), Ui.dp(this, 28)));
            stc.addView(stcTop);
            stepsSummary = Ui.label(this, "");
            stepsSummary.setTextSize(13);
            stepsSummary.setTextColor(Ui.TEXT);
            stepsSummary.setPadding(0, Ui.dp(this, 5), 0, 0);
            stc.setBackground(Ui.rounded(Color.rgb(237, 245, 242), 22, this));
            stc.setElevation(Ui.dp(this, 1));
            stc.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 10));
            stc.setMinimumHeight(Ui.dp(this, 64));
            stc.addView(stepsSummary);
            if (Build.VERSION.SDK_INT >= 29 && StepTracker.hasSensor(this) && !StepTracker.permitted(this)
                    && !ss.getBoolean("steps_perm_asked", false)) { // he approved enabling the step counter: ask once, the card keeps a tap-to-allow hint if denied
                ss.edit().putBoolean("steps_perm_asked", true).apply();
                requestPermissions(new String[]{"android.permission.ACTIVITY_RECOGNITION"}, 9);
            }
            LinearLayout.LayoutParams stcLp = new LinearLayout.LayoutParams(-1, -2);
            stcLp.bottomMargin = Ui.dp(this, 12);
            stc.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { openSection("health"); } });
            root.addView(stc, stcLp);
            updateStepsCard();
        }

        root.addView(homeSectionTitle("الأقسام"));
        LinearLayout dash = new LinearLayout(this);
        dash.setOrientation(LinearLayout.VERTICAL);
        // fixed 2x3 grid per the approved design; التخزين ونظم الأذكار are "قريباً" placeholders until he defines them
        final String[][] DASH = {
            {"health", "الصحة", "معلومات ونصائح وأكثر", "sec_health", "go"},
            {"chat", "المحادثة", "محادثتك مع المساعد", "sec_chat", "go"},
            {"storage", "التخزين", "تنظيم ممتد على جوالك", "sec_sync", "soon"},
            {"settings", "الإعدادات", "مهمة البرنامج", "nav_settings", "go"},
            {"athkar", "نظم الأذكار", "أذكارك والوردات والأوقات", "s_prayer", "soon"},
            {"me", "حسابي", "بياناتك وذاكرتك وخصوصيتك", "sec_me", "go"},
        };
        LinearLayout dashRow = null;
        int dcnt = 0;
        for (final String[] sec : DASH) {
            if ("health".equals(sec[0]) && !secOn("health")) continue;
            if ("me".equals(sec[0]) && !secOn("me")) continue;
            if (dcnt % 2 == 0) { dashRow = new LinearLayout(this); dashRow.setOrientation(LinearLayout.HORIZONTAL); dashRow.setLayoutDirection(View.LAYOUT_DIRECTION_RTL); dash.addView(dashRow); }
            final boolean soon = "soon".equals(sec[4]);
            int iconRes = getResources().getIdentifier("ic_" + sec[3], "drawable", getPackageName());
            if (iconRes == 0) iconRes = R.drawable.ic_star;
            LinearLayout dtile = Ui.card(this);
            dtile.setOrientation(LinearLayout.VERTICAL);
            dtile.setPadding(Ui.dp(this, 14), Ui.dp(this, 12), Ui.dp(this, 14), Ui.dp(this, 12));
            dtile.setMinimumHeight(Ui.dp(this, 104));
            dtile.setGravity(Gravity.RIGHT);
            LinearLayout dtop = new LinearLayout(this);
            dtop.setOrientation(LinearLayout.HORIZONTAL);
            dtop.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
            dtop.setGravity(Gravity.CENTER_VERTICAL);
            TextView dtitle = Ui.title(this, sec[1], 14.5f, Ui.TEXT);
            dtitle.setGravity(Gravity.RIGHT);
            dtop.addView(dtitle, new LinearLayout.LayoutParams(0, -2, 1f));
            if (soon) dtop.addView(Ui.badge(this, "قريباً", Ui.TEXT_DIM, Color.rgb(241, 243, 241)));
            dtile.addView(dtop);
            TextView dsub = new TextView(this);
            dsub.setText(sec[2]); dsub.setTextSize(11); dsub.setTextColor(Ui.TEXT_DIM);
            dsub.setGravity(Gravity.RIGHT); dsub.setLineSpacing(Ui.dp(this, 2), 1f);
            LinearLayout.LayoutParams dsubLp = new LinearLayout.LayoutParams(-1, -2);
            dsubLp.topMargin = Ui.dp(this, 3);
            dtile.addView(dsub, dsubLp);
            android.widget.ImageView dicon = Ui.iconView(this, iconRes, Ui.PRIMARY, 26);
            LinearLayout.LayoutParams diconLp = new LinearLayout.LayoutParams(Ui.dp(this, 28), Ui.dp(this, 28));
            diconLp.gravity = Gravity.BOTTOM | Gravity.LEFT;
            diconLp.topMargin = Ui.dp(this, 8);
            dtile.addView(dicon, diconLp);
            if (soon) dtile.setAlpha(0.8f);
            dtile.setClickable(true);
            dtile.setFocusable(true);
            dtile.setForeground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(Color.rgb(220, 240, 229)), null, null));
            dtile.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                if (soon) { android.widget.Toast.makeText(MainActivity.this, "قريباً: " + sec[1] + " لسا تحت التطوير", android.widget.Toast.LENGTH_SHORT).show(); return; }
                if ("chat".equals(sec[0])) show("chat");
                else if ("settings".equals(sec[0])) show("settings");
                else if ("me".equals(sec[0])) show("mem");
                else openSection(sec[0]);
            } });
            LinearLayout.LayoutParams dlp = new LinearLayout.LayoutParams(0, -2, 1f);
            if (dcnt % 2 == 0) dlp.setMargins(Ui.dp(this, 6), 0, 0, Ui.dp(this, 10)); else dlp.setMargins(0, 0, Ui.dp(this, 6), Ui.dp(this, 10));
            dashRow.addView(dtile, dlp);
            dcnt++;
        }
        LinearLayout.LayoutParams dashLp = new LinearLayout.LayoutParams(-1, -2);
        dashLp.bottomMargin = Ui.dp(this, 10);
        root.addView(dash, dashLp);

        LinearLayout q = new LinearLayout(this);
        q.setOrientation(LinearLayout.VERTICAL);
        q.addView(homeSectionTitle("اختصارات"));
        LinearLayout actions = new LinearLayout(this);
        actions.setOrientation(LinearLayout.HORIZONTAL);
        actions.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        LinearLayout tile = Ui.actionTile(this, R.drawable.ic_pin, "رنّ على جوالي", "منبّه عالي", Ui.PRIMARY, Ui.SOFT);
        tile.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { PollService.executeAlarm(MainActivity.this); } });
        LinearLayout stopTile = Ui.actionTile(this, R.drawable.ic_stop, "إيقاف الصوت", "إسكات المنبّه", Color.parseColor("#D4503E"), Color.parseColor("#FBE8E5"));
        stopTile.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { PollService.stopAll(); } });
        LinearLayout tile2 = Ui.actionTile(this, R.drawable.ic_volume, "جرّب الصوت", "اختبر المساعد", Color.parseColor("#8A4FD0"), Color.parseColor("#F0E6FA"));
        tile2.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { PollService.executeSay(MainActivity.this, "أهلا يا معلم، التطبيق شغال تمام"); } });
        LinearLayout chatTile = Ui.actionTile(this, R.drawable.ic_nav_chat, "المحادثة", "افتح رسائلك", Color.parseColor("#2F6BD7"), Color.parseColor("#E6EEFB"));
        chatTile.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { show("chat"); } });
        LinearLayout.LayoutParams l1 = new LinearLayout.LayoutParams(0, -2, 1f); l1.setMargins(Ui.dp(this, 6), 0, 0, 0);
        LinearLayout.LayoutParams l2 = new LinearLayout.LayoutParams(0, -2, 1f); l2.setMargins(0, 0, Ui.dp(this, 6), 0);
        actions.addView(tile, l1); actions.addView(tile2, l2);
        q.addView(actions);
        LinearLayout more = new LinearLayout(this);
        more.setOrientation(LinearLayout.HORIZONTAL);
        more.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        LinearLayout.LayoutParams m1 = new LinearLayout.LayoutParams(0, -2, 1f); m1.setMargins(Ui.dp(this, 6), Ui.dp(this, 12), 0, 0);
        LinearLayout.LayoutParams m2 = new LinearLayout.LayoutParams(0, -2, 1f); m2.setMargins(0, Ui.dp(this, 12), Ui.dp(this, 6), 0);
        more.addView(stopTile, m1); more.addView(chatTile, m2);
        q.addView(more);
        LinearLayout.LayoutParams qlp = new LinearLayout.LayoutParams(-1, -2);
        qlp.bottomMargin = Ui.dp(this, 10);
        root.addView(q, qlp);
        if (Build.VERSION.SDK_INT >= 23 && (checkSelfPermission("android.permission.CALL_PHONE") != android.content.pm.PackageManager.PERMISSION_GRANTED
                || checkSelfPermission("android.permission.READ_CONTACTS") != android.content.pm.PackageManager.PERMISSION_GRANTED)) {
            TextView callBtn = Ui.button(this, "السماح بالاتصال وقراءة جهات الاتصال (على جوالك فقط)", false);
            Ui.btnIcon(callBtn, R.drawable.ic_phone);
            callBtn.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { requestPermissions(new String[]{"android.permission.CALL_PHONE", "android.permission.READ_CONTACTS"}, 7); } });
            root.addView(callBtn);
        }
        if (Build.VERSION.SDK_INT >= 34 && !((android.app.NotificationManager) getSystemService(NOTIFICATION_SERVICE)).canUseFullScreenIntent()) {
            TextView fsBtn = Ui.button(this, "السماح بشاشة المنبه الكاملة", false);
            Ui.btnIcon(fsBtn, R.drawable.ic_volume);
            fsBtn.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                try { startActivity(new Intent(android.provider.Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:" + getPackageName()))); } catch (Exception ignored) {}
            } });
            root.addView(fsBtn);
        }

        TextView sysT = Ui.title(this, "النظام", 13, Ui.PRIMARY);
        sysT.setPadding(Ui.dp(this, 6), Ui.dp(this, 4), Ui.dp(this, 6), Ui.dp(this, 8));
        root.addView(sysT);
        LinearLayout sys = Ui.card(this);
        sys.setPadding(0, Ui.dp(this, 4), 0, Ui.dp(this, 4));
        sys.addView(listRow(R.drawable.ic_s_system, "#4A5A52", "#E9EEEB", "سجل الأوامر", "كل أمر وصل للجوال ونتيجته", true,
            new View.OnClickListener() { @Override public void onClick(View v) { show("log"); } }, null));
        listDivider(sys);
        boolean batOk = false;
        try { batOk = ((android.os.PowerManager) getSystemService(POWER_SERVICE)).isIgnoringBatteryOptimizations(getPackageName()); } catch (Exception ignored) {}
        sys.addView(listRow(R.drawable.ic_flame, "#E0791B", "#FCEFDD", "استثناء من توفير البطارية", batOk ? "مفعّل: الخدمة ما بتتوقف بالخلفية" : "مهم عشان توصلك الأوامر على طول", true,
            new View.OnClickListener() { @Override public void onClick(View v) {
                try {
                    Intent i = new Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS);
                    i.setData(Uri.parse("package:" + getPackageName()));
                    startActivity(i);
                } catch (Exception e) { startActivity(new Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)); }
            } }, null));
        listDivider(sys);
        sys.addView(listRow(R.drawable.ic_star, "#2F6BD7", "#E6EEFB", "جولة التعريف بالتطبيق", "شاشات الشرح والخصوصية، بتقدر تعيدها", true,
            new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new Intent(MainActivity.this, OnboardingActivity.class).putExtra("replay", true)); } }, null));
        listDivider(sys);
        TextView[] out = new TextView[1];
        sys.addView(listRow(R.drawable.ic_stop, "#B53731", "#FAEBE9", "إيقاف الخدمة", "", false,
            new View.OnClickListener() { @Override public void onClick(View v) { toggleService(); } }, out));
        toggleBtn = out[0];
        root.addView(sys);
        screenRefresh = new Runnable() { @Override public void run() { refreshHome(); } };
    }

    // second launch onwards: one polite system prompt so the relay isn't put to sleep
    private void askBatteryOnce() {
        final SharedPreferences sp = getSharedPreferences("settings", MODE_PRIVATE);
        if (!sp.getBoolean("intro_seen", false) || !sp.getBoolean("wiz_done", false) || sp.getBoolean("battery_asked", false)) return;
        try {
            if (((android.os.PowerManager) getSystemService(POWER_SERVICE)).isIgnoringBatteryOptimizations(getPackageName())) return;
            sp.edit().putBoolean("battery_asked", true).apply();
            Intent i = new Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS);
            i.setData(Uri.parse("package:" + getPackageName()));
            startActivity(i);
        } catch (Exception ignored) {}
    }

    private TextView batteryButton() {
        boolean ok = false;
        try { ok = ((android.os.PowerManager) getSystemService(POWER_SERVICE)).isIgnoringBatteryOptimizations(getPackageName()); } catch (Exception ignored) {}
        TextView b = Ui.button(this, ok ? "استثناء البطارية: مفعّل" : "استثناء من توفير البطارية (مهم)", false);
        b.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) {
                try {
                    Intent i = new Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS);
                    i.setData(Uri.parse("package:" + getPackageName()));
                    startActivity(i);
                } catch (Exception e) {
                    startActivity(new Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS));
                }
            }
        });
        return b;
    }

    private void startRelay() {
        Intent s = new Intent(this, PollService.class);
        if (Build.VERSION.SDK_INT >= 26) startForegroundService(s); else startService(s);
    }

    private void toggleService() {
        SharedPreferences s = getSharedPreferences("settings", MODE_PRIVATE);
        if (PollService.running) { s.edit().putBoolean("service_enabled", false).apply(); stopService(new Intent(this, PollService.class)); }
        else { s.edit().putBoolean("service_enabled", true).apply(); startRelay(); }
        refreshHome();
    }

    private void refreshHome() {
        SharedPreferences p = getSharedPreferences("relay", MODE_PRIVATE);
        boolean on = PollService.running;
        stService.setText(on ? "متصل" : "غير متصل");
        stService.setTextColor(on ? Ui.PRIMARY_DARK : Ui.DANGER);
        stService.setBackground(Ui.rounded(on ? Ui.SOFT : Color.rgb(250, 235, 233), 20, this));
        long ok = p.getLong("last_ok", 0);
        String err = p.getString("last_error", "");
        long seconds = ok > 0 ? Math.max(0, (System.currentTimeMillis() - ok) / 1000) : 0;
        String ago = seconds < 60 ? "منذ " + seconds + " ثانية" : "منذ " + (seconds / 60) + " دقيقة";
        if (ok > 0) { stContact.setText("آخر تواصل " + ago); stContact.setTextColor(Ui.TEXT); }
        else { stContact.setText(err.length() > 0 ? ("آخر خطأ: " + err) : "بانتظار أول اتصال بالخادم"); stContact.setTextColor(err.length() > 0 ? Ui.DANGER : Ui.TEXT_DIM); }
        String last = p.getString("last_cmd", "");
        long lts = p.getLong("last_cmd_ts", 0);
        long commandSeconds = Math.max(0, (System.currentTimeMillis() - lts) / 1000);
        stCmd.setText(last.length() > 0 ? "آخر أمر: " + last + " · " + (commandSeconds < 60 ? "منذ " + commandSeconds + "ث" : "منذ " + (commandSeconds / 60) + "د") : "ما وصل أمر جديد بعد");
        toggleBtn.setText(on ? "إيقاف الخدمة" : "تشغيل الخدمة");
        toggleBtn.setTextColor(on ? Ui.DANGER : Ui.PRIMARY_DARK);
    }

    // ---------------- Chat ----------------
    private int chatCount = -1;
    private LinearLayout bubbles;
    private ScrollView chatScroll;

    private void buildChat() {
        if (CrashLog.safe(this, "chat")) { buildChatSafe(); return; }
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        content.addView(col, new FrameLayout.LayoutParams(-1, -1));
        int pad = Ui.dp(this, 18);
        LinearLayout head = new LinearLayout(this);
        head.setOrientation(LinearLayout.VERTICAL);
        head.setPadding(pad, Ui.dp(this, 16), pad, Ui.dp(this, 12));
        MaterialToolbar chatToolbar = new MaterialToolbar(this);
        chatToolbar.setTitle("المحادثة");
        chatToolbar.setTitleTextColor(Ui.TEXT);
        chatToolbar.setTitleTextAppearance(this, com.google.android.material.R.style.TextAppearance_Material3_HeadlineSmall);
        chatToolbar.setBackgroundColor(Color.TRANSPARENT);
        chatToolbar.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        head.addView(chatToolbar, new LinearLayout.LayoutParams(-1, Ui.dp(this, 52)));
        LinearLayout chatIdentity = new LinearLayout(this);
        chatIdentity.setOrientation(LinearLayout.HORIZONTAL);
        chatIdentity.setGravity(Gravity.CENTER_VERTICAL);
        Mascot avatar = new Mascot(this);
        avatar.set(Mascot.HAPPY, Mascot.levelOf(Points.total(this)));
        chatIdentity.addView(avatar, new LinearLayout.LayoutParams(Ui.dp(this, 38), Ui.dp(this, 38)));
        LinearLayout chatCopy = new LinearLayout(this);
        chatCopy.setOrientation(LinearLayout.VERTICAL);
        chatCopy.setPadding(Ui.dp(this, 10), 0, 0, 0);
        chatCopy.addView(Ui.title(this, "فنك", 15, Ui.TEXT));
        TextView s = new TextView(this);
        s.setText((Uplink.configured(this) ? "اكتب أو احكي، والرد بيوصل هون (ممكن ياخد من نص دقيقة لدقيقتين)." : "ردود إنستينكت بتظهر هون. الإرسال بيفتح واتساب لحد ما يتفعّل الإرسال داخل التطبيق."));
        s.setTextSize(11); s.setTextColor(Ui.TEXT_DIM);
        s.setLineSpacing(Ui.dp(this, 3), 1f);
        chatCopy.addView(s);
        chatIdentity.addView(chatCopy, new LinearLayout.LayoutParams(0, -2, 1f));
        head.addView(chatIdentity);
        col.addView(head);
        chatScroll = new ScrollView(this);
        bubbles = new LinearLayout(this);
        bubbles.setOrientation(LinearLayout.VERTICAL);
        bubbles.setPadding(pad, Ui.dp(this, 6), pad, Ui.dp(this, 6));
        chatScroll.addView(bubbles);
        col.addView(chatScroll, new LinearLayout.LayoutParams(-1, 0, 1f));
        LinearLayout bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackground(Ui.rounded(Color.WHITE, 24, this));
        bar.setElevation(Ui.dp(this, 3));
        bar.setClipToPadding(false);
        bar.setPadding(Ui.dp(this, 12), Ui.dp(this, 8), Ui.dp(this, 12), Ui.dp(this, 10));
        input = new EditText(this);
        input.setHint("اكتب رسالتك...");
        input.setTextSize(16);
        input.setGravity(Gravity.RIGHT | Gravity.CENTER_VERTICAL);
        input.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        input.setTextColor(Ui.TEXT);
        input.setHintTextColor(Ui.TEXT_DIM);
        input.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        input.setMaxLines(4);
        input.setMinHeight(Ui.dp(this, 46));
        input.setIncludeFontPadding(false);
        input.setPadding(Ui.dp(this, 16), Ui.dp(this, 8), Ui.dp(this, 16), Ui.dp(this, 8));
        input.setBackground(Ui.rounded(Ui.BG, 18, this));
        bar.addView(input, new LinearLayout.LayoutParams(0, -2, 1f));
        TextView send = Ui.button(this, "إرسال", true);
        send.setTextSize(13);
        send.setMinHeight(Ui.dp(this, 46));
        send.setMinimumHeight(Ui.dp(this, 46));
        send.setMinWidth(Ui.dp(this, 74));
        send.setIncludeFontPadding(false);
        LinearLayout.LayoutParams sp = new LinearLayout.LayoutParams(-2, -2);
        sp.setMargins(Ui.dp(this, 8), 0, 0, 0);
        android.widget.ImageView mic = new android.widget.ImageView(this);
        mic.setImageResource(R.drawable.ic_mic);
        mic.setColorFilter(Ui.PRIMARY_DARK);
        mic.setScaleType(android.widget.ImageView.ScaleType.CENTER_INSIDE);
        mic.setPadding(Ui.dp(this, 11), Ui.dp(this, 11), Ui.dp(this, 11), Ui.dp(this, 11));
        mic.setMinimumHeight(Ui.dp(this, 46));
        mic.setMinimumWidth(Ui.dp(this, 46));
        mic.setBackground(new android.graphics.drawable.RippleDrawable(
                android.content.res.ColorStateList.valueOf(Color.rgb(211, 235, 222)),
                Ui.rounded(Ui.SOFT, 23, this), Ui.rounded(Color.WHITE, 23, this)));
        mic.setContentDescription("إملاء صوتي");
        mic.setClickable(true);
        mic.setFocusable(true);
        mic.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { voiceToChat(); } });
        bar.addView(mic, new LinearLayout.LayoutParams(Ui.dp(this, 46), Ui.dp(this, 46)));
        LinearLayout.LayoutParams sp2 = new LinearLayout.LayoutParams(-2, -2);
        sp2.setMargins(Ui.dp(this, 8), 0, 0, 0);
        bar.addView(send, sp2);
        send.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { sendChat(); } });
        LinearLayout.LayoutParams composerLp = new LinearLayout.LayoutParams(-1, -2);
        composerLp.setMargins(Ui.dp(this, 12), Ui.dp(this, 8), Ui.dp(this, 12), Ui.dp(this, 10));
        col.addView(bar, composerLp);
        chatCount = -1;
        screenRefresh = new Runnable() { @Override public void run() { refreshChat(); } };
    }

    // minimal chat: framework widgets only, used automatically after the normal one killed the app
    private void buildChatSafe() {
        CrashLog.crumb(this, "chat-safe");
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        content.addView(col, new FrameLayout.LayoutParams(-1, -1));
        int pad = Ui.dp(this, 14);
        TextView t = new TextView(this);
        t.setText("المحادثة (نسخة مبسطة)");
        t.setTextSize(20); t.setTextColor(Ui.TEXT);
        t.setPadding(pad, pad, pad, pad);
        col.addView(t);
        chatScroll = new ScrollView(this);
        bubbles = new LinearLayout(this);
        bubbles.setOrientation(LinearLayout.VERTICAL);
        bubbles.setPadding(pad, 0, pad, 0);
        chatScroll.addView(bubbles);
        col.addView(chatScroll, new LinearLayout.LayoutParams(-1, 0, 1f));
        LinearLayout bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setPadding(pad, pad, pad, pad);
        input = new EditText(this);
        input.setHint("اكتب رسالتك...");
        bar.addView(input, new LinearLayout.LayoutParams(0, -2, 1f));
        android.widget.Button send = new android.widget.Button(this);
        send.setText("إرسال");
        send.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { sendChat(); } });
        bar.addView(send, new LinearLayout.LayoutParams(-2, -2));
        col.addView(bar, new LinearLayout.LayoutParams(-1, -2));
        chatCount = -1;
        screenRefresh = new Runnable() { @Override public void run() { refreshChat(); } };
    }

    private void sendChat() {
        final String t = input.getText().toString().trim();
        if (t.length() == 0) return;
        Store.chat(this, false, t);
        input.setText("");
        if (Uplink.configured(this)) {
            Uplink.send(this, t, "app", new Uplink.Done() { @Override public void result(final boolean ok) {
                if (!ok) h.post(new Runnable() { @Override public void run() {
                    Store.chat(MainActivity.this, true, "تنبيه: الرسالة ما وصلت، تأكد من الإنترنت وجرب تاني.");
                } });
            } });
        } else {
            try {
                startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(WA + "?text=" + Uri.encode(t))));
            } catch (Exception ignored) {}
        }
        refreshChat();
    }

    private void voiceToChat() {
        try {
            Intent i = new Intent(android.speech.RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
            i.putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE_MODEL, android.speech.RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
            i.putExtra(android.speech.RecognizerIntent.EXTRA_LANGUAGE, "ar");
            i.putExtra(android.speech.RecognizerIntent.EXTRA_PROMPT, "احكي رسالتك");
            authBusy = true;
            startActivityForResult(i, 90);
        } catch (Exception e) {
            authBusy = false;
            android.widget.Toast.makeText(this, "الجهاز ما عنده إملاء صوتي. استعمل مايك لوحة المفاتيح.", android.widget.Toast.LENGTH_LONG).show();
        }
    }

    private void refreshChat() {
        JSONArray a = Store.get(this, "chat");
        if (a.length() == chatCount) return;
        chatCount = a.length();
        bubbles.removeAllViews();
        if (a.length() == 0) bubbles.addView(note("لسا ما في رسائل. لما إنستينكت يبعتلك رسالة رح تظهر هون."));
        SimpleDateFormat f = new SimpleDateFormat("HH:mm", Locale.ENGLISH);
        for (int i = 0; i < a.length(); i++) {
            JSONObject o = a.optJSONObject(i);
            if (o == null) continue;
            boolean in = o.optBoolean("in");
            LinearLayout b = new LinearLayout(this);
            b.setOrientation(LinearLayout.VERTICAL);
            b.setBackground(Ui.rounded(in ? Color.WHITE : Ui.PRIMARY_DARK, 20, this));
            b.setElevation(in ? Ui.dp(this, 1) : 0);
            b.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 10));
            TextView m = new TextView(this);
            m.setText(o.optString("text"));
            m.setTextSize(15);
            m.setLineSpacing(Ui.dp(this, 3), 1f);
            m.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
            m.setTextColor(in ? Ui.TEXT : Color.WHITE);
            m.setMaxWidth(Ui.dp(this, 270));
            TextView tm = new TextView(this);
            tm.setText(f.format(new Date(o.optLong("t"))));
            tm.setTextSize(11);
            tm.setTextColor(in ? Ui.TEXT_DIM : Color.rgb(200, 235, 222));
            b.addView(m); b.addView(tm);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-2, -2);
            lp.gravity = in ? Gravity.START : Gravity.END;
            lp.setMargins(0, Ui.dp(this, 4), 0, Ui.dp(this, 4));
            bubbles.addView(b, lp);
        }
        chatScroll.post(new Runnable() { @Override public void run() { chatScroll.fullScroll(View.FOCUS_DOWN); } });
    }

    // ---------------- Memory ----------------
    private void waOpen(String text) {
        try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(WA + "?text=" + Uri.encode(text)))); } catch (Exception ignored) {}
    }

    private TextView link(String label, int color, View.OnClickListener l) {
        TextView t = new TextView(this);
        t.setText(label);
        t.setTextSize(13);
        t.setTextColor(color);
        t.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        t.setPadding(0, Ui.dp(this, 8), Ui.dp(this, 22), 0);
        t.setOnClickListener(l);
        return t;
    }

    private void editLocalMemory(final LinearLayout box, final String id, String old) {
        final EditText et = new EditText(this); et.setText(old == null ? "" : old); et.setTextSize(15); et.setMinLines(2);
        et.setLayoutDirection(View.LAYOUT_DIRECTION_RTL); et.setGravity(Gravity.RIGHT | Gravity.TOP);
        new android.app.AlertDialog.Builder(this).setTitle(id == null ? "أضف للذاكرة" : "عدّل").setView(et)
            .setPositiveButton("حفظ", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w) {
                if (!LocalMemory.put(MainActivity.this, id, et.getText().toString())) { String lf = LocalMemory.lastFail; Toast.makeText(MainActivity.this, lf.equals("empty") ? "ما انحفظ: النص فاضي" : lf.equals("full") ? "ما انحفظ: الذاكرة ممتلئة" : lf.equals("unreadable") ? "الذاكرة المشفّرة غير مقروءة هلأ، جرّب مرة تانية (ما انكتب فوقها شي)" : "ما انحفظ: تعذر التشفير على هالجهاز", Toast.LENGTH_LONG).show(); }
                fillLocalMemory(box); } })
            .setNegativeButton("إلغاء", null).show();
    }

    // The on-device memory shared by the offline chat model and Phoenix: view, add, edit, delete. Encrypted on the phone; optional pull-only sync.
    private void fillLocalMemory(final LinearLayout box) {
        box.removeAllViews();
        LinearLayout card = Ui.card(this);
        card.addView(Ui.title(this, "ذاكرة الجوال (للذكاء)", 17, Ui.PRIMARY_DARK));
        card.addView(Ui.label(this, "اللي بتكتبه هون بيقراه الذكاء الأوفلاين بالمحادثة (آخر العناصر اللي بتساع بحوالي 400 حرف). فينكس/Nabd ما بيقراها لسا. مشفّرة على جوالك (مفتاح الجهاز)، ما بتنرفع لأي مكان، وبتنمسح إذا حذفت التطبيق. العناصر اللي إنت بتكتبها بتنكتب بإيدك بس، وإذا شغّلت المزامنة بتنضاف عناصر مسحوبة من إنستينكت."));
        java.util.ArrayList<LocalMemory.Item> items = LocalMemory.list(this);
        if (LocalMemory.unreadable(this)) {
            card.addView(Ui.label(this, "الذاكرة المشفّرة ما قدرت أفكها هلأ (مفتاح الجهاز). ما بنكتب فوقها شي. جرّب تفتح الصفحة مرة تانية، وإذا ضلت هيك بتقدر تصفّرها."));
            TextView rs = Ui.button(this, "صفّر الذاكرة (بيمسح المشفّر اللي ما انفك)", false); rs.setTextColor(Ui.DANGER);
            rs.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                new android.app.AlertDialog.Builder(MainActivity.this).setTitle("تصفير الذاكرة؟").setMessage("بينمسح المخزّن المشفّر اللي ما انفك وما في رجعة.").setPositiveButton("صفّر", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w) { LocalMemory.clear(MainActivity.this); fillLocalMemory(box); } }).setNegativeButton("إلغاء", null).show(); } });
            card.addView(rs);
        }
        for (final LocalMemory.Item it : items) {
            LinearLayout row = new LinearLayout(this); row.setOrientation(LinearLayout.VERTICAL); row.setPadding(0, Ui.dp(this, 10), 0, Ui.dp(this, 4));
            TextView t = new TextView(this); t.setText(it.text); t.setTextSize(15); t.setTextColor(Ui.TEXT); row.addView(t);
            LinearLayout acts = new LinearLayout(this); acts.setOrientation(LinearLayout.HORIZONTAL);
            acts.addView(link("تعديل", Ui.PRIMARY, new View.OnClickListener() { @Override public void onClick(View v) { editLocalMemory(box, it.id, it.text); } }));
            acts.addView(link("حذف", Ui.DANGER, new View.OnClickListener() { @Override public void onClick(View v) { LocalMemory.delete(MainActivity.this, it.id); fillLocalMemory(box); } }));
            row.addView(acts); card.addView(row);
        }
        if (items.isEmpty()) card.addView(note("فاضية. أضف شي بيفيد المساعد، مثلاً اسمك أو اهتماماتك."));
        TextView add = Ui.button(this, "أضف للذاكرة", true);
        add.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { editLocalMemory(box, null, ""); } });
        card.addView(add);
        card.addView(Ui.label(this, "استخدام الذاكرة بمحادثة الأوفلاين فقط (فينكس لسا لا)"));
        addOptions(card, new String[]{"مطفي", "شغال"}, LocalMemory.useInAi(this) ? 1 : 0,
            new OnPick() { @Override public void pick(int i) { Store.sp(MainActivity.this).edit().putBoolean("local_mem_ai", i == 1).apply(); } });
        if (!items.isEmpty()) {
            TextView clr = Ui.button(this, "امسح ذاكرة الجوال", false); clr.setTextColor(Ui.DANGER);
            clr.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                new android.app.AlertDialog.Builder(MainActivity.this).setTitle("مسح كل ذاكرة الجوال؟").setPositiveButton("مسح", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w) { LocalMemory.clear(MainActivity.this); fillLocalMemory(box); } }).setNegativeButton("إلغاء", null).show(); } });
            card.addView(clr);
        }
        box.addView(card);
    }

    // The pull-only encrypted sync with the Instinct snapshot, as its own card (used by the sync section).
    private void fillSyncCard(final LinearLayout box) {
        box.removeAllViews();
        final LinearLayout sc = Ui.card(this);
        sc.addView(Ui.title(this, "مزامنة الذاكرة مع إنستينكت", 17, Ui.PRIMARY_DARK));
        sc.addView(Ui.label(this, "سحب فقط وهي مطفية افتراضياً. لما تشغّلها، التطبيق بيحمّل ملف مشفّر (AES-256) من رابط Drive الخاص ويفكه على الجوال ويدمجه بذاكرة الجوال. ما بينرفع منك أي شي: لا ذاكرتك ولا ملفك الشخصي ولا محادثاتك ولا جهات اتصالك. اللي بيشوفه Google هو إنو الجوال حمّل الملف (العنوان وقت التحميل). ما بتشتغل بوضع الأوفلاين ولا بدون إنترنت. لما تطفيها بتنمسح العناصر المتزامنة من الجوال. المزامنة باتجاهين لسا مش جاهزة (بتنتظر سيرفر الربط)، فتعديلاتك هون ما بتروح لإنستينكت."));
        addOptions(sc, new String[]{"مطفية", "شغالة"}, Memory.syncEnabled(this) ? 1 : 0, new OnPick() { @Override public void pick(int i) {
            Memory.setSync(MainActivity.this, i == 1); fillSyncCard(box); box.invalidate(); } });
        sc.addView(Ui.label(this, Memory.statusText(this)));
        if (Memory.syncEnabled(this)) {
            TextView now = Ui.button(this, "زامن هلا", true);
            now.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                new Thread(new Runnable() { @Override public void run() { Memory.fetch(MainActivity.this); runOnUiThread(new Runnable() { @Override public void run() { fillSyncCard(box); } }); } }).start(); } });
            sc.addView(now);
        }
        box.addView(sc);
    }

    // Profile section: personal data + the on-device memory, in one place (user's sections redesign).
    private void buildMem() {
        final LinearLayout root = page("حسابي", "بياناتك وذاكرتك وخصوصيتك بمكان واحد", true);
        root.addView(Ui.sectionTitle(this, "بياناتي الشخصية"));
        LinearLayout pcard = Ui.card(this);
        profileSummary = Ui.label(this, "");
        pcard.addView(profileSummary);
        final TextView pe = Ui.button(this, "", true);
        pe.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new Intent(MainActivity.this, ProfileActivity.class)); } });
        pcard.addView(pe);
        root.addView(pcard);
        root.addView(Ui.sectionTitle(this, "ذاكرة الجوال"));
        final LinearLayout lmBox = new LinearLayout(this); lmBox.setOrientation(LinearLayout.VERTICAL);
        root.addView(lmBox);
        fillLocalMemory(lmBox);
        screenRefresh = new Runnable() {
            long sig = -2;
            @Override public void run() {
                String nm = "", bd = "", co = "";
                try { String raw = Store.sp(MainActivity.this).getString("profile", ""); if (raw.length() > 0) { JSONObject o = new JSONObject(SecureStore.dec("profile", raw)); nm = o.optString("n"); bd = o.optString("b"); co = o.optString("c"); } } catch (Throwable ignored) {}
                long sg = (nm + "|" + bd + "|" + co).hashCode();
                if (sg == sig) return;
                sig = sg;
                boolean empty = nm.length() == 0 && bd.length() == 0 && co.length() == 0;
                profileSummary.setText(empty ? "ما عبيت بياناتك بعد. بتنحفظ مشفرة على جوالك، وبتدخل بذاكرة الذكاء المحلي." : "الاسم: " + (nm.length() > 0 ? nm : "-") + "\nالميلاد: " + (bd.length() > 0 ? bd : "-") + "\nالدولة: " + (co.length() > 0 ? co : "-"));
                pe.setText(empty ? "عبّي بياناتي" : "عدّل بياناتي");
            }
        };
        screenRefresh.run();
    }

    // Sync section: the pull-only encrypted snapshot from Instinct, with its item list and search.
    private void buildSync() {
        memoryFilter = "";
        final LinearLayout root = page("المزامنة", "لقطة مشفرة من إنستينكت، سحب فقط وما بينرفع شي", true);
        final LinearLayout scBox = new LinearLayout(this); scBox.setOrientation(LinearLayout.VERTICAL);
        root.addView(scBox);
        fillSyncCard(scBox);
        root.addView(Ui.sectionTitle(this, "عناصر اللقطة"));
        final EditText search = Ui.searchField(this, "ابحث في ذاكرتك...");
        LinearLayout.LayoutParams searchLp = new LinearLayout.LayoutParams(-1, -2);
        searchLp.bottomMargin = Ui.dp(this, 14);
        root.addView(search, searchLp);
        final LinearLayout lmBox = new LinearLayout(this); lmBox.setOrientation(LinearLayout.VERTICAL);
        root.addView(lmBox);
        fillLocalMemory(lmBox);
        final LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        root.addView(list);
        search.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence v, int start, int count, int after) {}
            @Override public void onTextChanged(CharSequence v, int start, int before, int count) {
                memoryFilter = v.toString().trim().toLowerCase(new Locale("ar"));
                if (screenRefresh != null) screenRefresh.run();
            }
            @Override public void afterTextChanged(Editable v) {}
        });
        screenRefresh = new Runnable() {
            long sig = -2;
            @Override public void run() {
                JSONObject m = Memory.current(MainActivity.this);
                long sg = (m == null ? -1 : m.toString().hashCode()) * 31L + memoryFilter.hashCode();
                if (sg == sig) return;
                sig = sg;
                list.removeAllViews();
                if (m == null) {
                    list.addView(note("ما في ذاكرة معروضة هلأ. اطلب من إنستينكت يبعتها."));
                } else {
                    SimpleDateFormat f = new SimpleDateFormat("d/M HH:mm", Locale.ENGLISH);
                    TextView info = Ui.label(MainActivity.this, "آخر تحديث " + f.format(new Date(m.optLong("at") * 1000L)) + "  -  بتنمسح تلقائيا " + f.format(new Date(m.optLong("exp") * 1000L)));
                    list.addView(info);
                    JSONArray it = m.optJSONArray("items");
                    int visibleItems = 0;
                    String cur = "";
                    LinearLayout card = null;
                    for (int i = 0; it != null && i < it.length(); i++) {
                        JSONObject o = it.optJSONObject(i);
                        if (o == null) continue;
                        String sec = o.optString("s");
                        final String txt = o.optString("t");
                        if (memoryFilter.length() > 0 && !txt.toLowerCase(new Locale("ar")).contains(memoryFilter)
                                && !sec.toLowerCase(new Locale("ar")).contains(memoryFilter)) continue;
                        if (card == null || !sec.equals(cur)) {
                            cur = sec;
                            card = Ui.card(MainActivity.this);
                            card.addView(Ui.title(MainActivity.this, sec, 17, Ui.PRIMARY_DARK));
                            list.addView(card);
                        }
                        visibleItems++;
                        LinearLayout row = new LinearLayout(MainActivity.this);
                        row.setOrientation(LinearLayout.VERTICAL);
                        row.setPadding(0, Ui.dp(MainActivity.this, 10), 0, Ui.dp(MainActivity.this, 4));
                        TextView t = new TextView(MainActivity.this);
                        t.setText(txt); t.setTextSize(15); t.setTextColor(Ui.TEXT);
                        row.addView(t);
                        LinearLayout acts = new LinearLayout(MainActivity.this);
                        acts.setOrientation(LinearLayout.HORIZONTAL);
                        acts.addView(link("تعديل", Ui.PRIMARY, new View.OnClickListener() { @Override public void onClick(View v) { waOpen("عدّل بالذاكرة: \"" + txt + "\" \u2190 "); } }));
                        acts.addView(link("حذف", Ui.DANGER, new View.OnClickListener() { @Override public void onClick(View v) { waOpen("احذف من الذاكرة: \"" + txt + "\""); } }));
                        row.addView(acts);
                        card.addView(row);
                    }
                    if (memoryFilter.length() > 0 && visibleItems == 0)
                        list.addView(note("ما لقينا نتيجة مطابقة. جرّب كلمة ثانية."));
                }
                TextView add = Ui.button(MainActivity.this, "أضف شي للذاكرة", true);
                add.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { waOpen("أضف للذاكرة: "); } });
                list.addView(add);
                TextView ask = Ui.button(MainActivity.this, "اطلب تحديث الذاكرة", false);
                ask.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { waOpen("حدّث الذاكرة بالتطبيق"); } });
                list.addView(ask);
                TextView wipe = Ui.button(MainActivity.this, "امسح الذاكرة من الجوال", false);
                wipe.setTextColor(Ui.DANGER);
                wipe.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { Store.sp(MainActivity.this).edit().remove("mem").apply(); } });
                list.addView(wipe);
                TextView p = note("اللقطة مشفرة بالطريق ومخزنة بالجوال بس. ما فيها أرقام ولا إيميلات ولا حسابات ولا بطاقات.");
                p.setTextSize(12);
                list.addView(p);
            }
        };
        }

    // Health section: steps + calories + food log, plus an optional weight for better calorie math.
    private void buildHealth() {
        final LinearLayout root = page("الصحة", "خطواتك وسعراتك وأكلك، كله على جوالك", true);
        StepTracker.sample(this, true);

        root.addView(Ui.sectionTitle(this, "الخطوات"));
        if (!StepTracker.hasSensor(this)) {
            LinearLayout c = Ui.card(this);
            c.addView(Ui.title(this, "الجوال ما عنده حساس عدّ خطوات", 16, Ui.DANGER));
            c.addView(Ui.label(this, "الميزة بتعتمد على حساس الحركة المدمج بالجهاز، وهذا الجهاز ما بيوفره."));
            root.addView(c);
        } else if (!StepTracker.permitted(this)) {
            LinearLayout c = Ui.card(this);
            c.addView(Ui.title(this, "بدنا إذن تتبع النشاط", 16, Ui.TEXT));
            c.addView(Ui.label(this, "عد الخطوات بيحتاج إذن «النشاط البدني». كل العد بيصير على جوالك."));
            TextView b = Ui.button(this, "افتح صفحة الإذن", true);
            b.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new android.content.Intent(MainActivity.this, StepsActivity.class)); } });
            c.addView(b);
            root.addView(c);
        } else {
            long steps = StepTracker.todaySteps(this);
            LinearLayout c = Ui.card(this);
            TextView big = Ui.title(this, String.valueOf(steps), 40, Ui.PRIMARY); big.setGravity(Gravity.CENTER); c.addView(big);
            TextView cap = Ui.label(this, "خطوة اليوم"); cap.setGravity(Gravity.CENTER); c.addView(cap);
            long m = StepTracker.meters(steps);
            String dist = m >= 1000 ? String.format(Locale.ENGLISH, "%.2f كم", m / 1000.0) : m + " متر";
            TextView stats = Ui.title(this, dist + "  ·  " + StepTracker.kcal(this, steps) + " سعرة حركة", 16, Ui.TEXT); stats.setGravity(Gravity.CENTER); c.addView(stats);
            org.json.JSONArray hh = StepTracker.history(this);
            for (int i = hh.length() - 1; i >= 0; i--) { org.json.JSONObject o = hh.optJSONObject(i); if (o == null) continue; long sv = o.optLong("s"); c.addView(Ui.label(this, o.optString("d") + "  —  " + sv + " خطوة · " + StepTracker.meters(sv) + " متر · " + StepTracker.kcal(this, sv) + " سعرة")); }
            root.addView(c);
        }

        root.addView(Ui.sectionTitle(this, "الوزن (اختياري)"));
        LinearLayout wc = Ui.card(this);
        wc.addView(Ui.label(this, "بتحسّن حساب السعرات. بينحفظ على جوالك بس."));
        final EditText w = new EditText(this); w.setInputType(android.text.InputType.TYPE_CLASS_NUMBER | android.text.InputType.TYPE_NUMBER_FLAG_DECIMAL); w.setHint("مثال 85");
        float cw = StepTracker.weight(this); if (cw > 0) w.setText(String.format(Locale.ENGLISH, "%.0f", cw));
        wc.addView(w);
        TextView ws = Ui.button(this, "احفظ الوزن", true);
        ws.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            try { float kg = Float.parseFloat(w.getText().toString().trim()); if (kg > 20 && kg < 400) { StepTracker.setWeight(MainActivity.this, kg); Toast.makeText(MainActivity.this, "انحفظ", Toast.LENGTH_SHORT).show(); show("health"); } else Toast.makeText(MainActivity.this, "رقم غير منطقي", Toast.LENGTH_SHORT).show(); } catch (Throwable t) { Toast.makeText(MainActivity.this, "اكتب رقم", Toast.LENGTH_SHORT).show(); }
        } });
        wc.addView(ws);
        root.addView(wc);

        root.addView(Ui.sectionTitle(this, "الأكل"));
        LinearLayout fc = Ui.card(this);
        fc.addView(Ui.title(this, FoodLog.todayTotal(this) + " سعرة أكل اليوم", 17, Ui.PRIMARY_DARK));
        org.json.JSONArray fi = FoodLog.todayItems(this);
        for (int i = 0; i < fi.length(); i++) { final int idx = i; org.json.JSONObject o = fi.optJSONObject(i); if (o == null) continue;
            LinearLayout row = new LinearLayout(this); row.setOrientation(LinearLayout.HORIZONTAL); row.setGravity(Gravity.CENTER_VERTICAL);
            TextView t = Ui.label(this, o.optString("t") + " — " + o.optInt("k") + " سعرة");
            row.addView(t, new LinearLayout.LayoutParams(0, -2, 1f));
            row.addView(link("حذف", Ui.DANGER, new View.OnClickListener() { @Override public void onClick(View v) { FoodLog.delete(MainActivity.this, idx); show("health"); } }));
            fc.addView(row);
        }
        TextView fa = Ui.button(this, "سجّل أكل", true);
        fa.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            final EditText nm = new EditText(MainActivity.this); nm.setHint("شو أكلت؟"); nm.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
            final EditText kc = new EditText(MainActivity.this); kc.setHint("السعرات (رقم)"); kc.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
            LinearLayout bx = new LinearLayout(MainActivity.this); bx.setOrientation(LinearLayout.VERTICAL); bx.addView(nm); bx.addView(kc);
            int pd = Ui.dp(MainActivity.this, 16); bx.setPadding(pd, 0, pd, 0);
            new android.app.AlertDialog.Builder(MainActivity.this).setTitle("سجّل أكل").setView(bx)
                .setPositiveButton("حفظ", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w2) {
                    try { int k = Integer.parseInt(kc.getText().toString().trim()); String n = nm.getText().toString().trim(); if (n.length() > 0 && k > 0 && k <= 5000) { FoodLog.add(MainActivity.this, n, k); show("health"); } else if (k > 5000) Toast.makeText(MainActivity.this, "رقم سعرات غير منطقي (الحد 5000 للوجبة)", Toast.LENGTH_SHORT).show(); } catch (Throwable ignored) {}
                } }).setNegativeButton("إلغاء", null).show();
        } });
        fc.addView(fa);
        org.json.JSONArray fh = FoodLog.history(this);
        if (fh.length() > 0) {
            fc.addView(Ui.label(this, "آخر ٧ أيام:"));
            for (int i = fh.length() - 1; i >= 0; i--) { org.json.JSONObject o = fh.optJSONObject(i); if (o == null) continue; fc.addView(Ui.label(this, o.optString("d") + "  —  " + o.optInt("k") + " سعرة")); }
        }
        TextView fnote = Ui.label(this, "الأكل بتسجله بإيدك بالسعرات، والمسافة وسعرات الحركة تقديرية.");
        fnote.setTextSize(12); fnote.setTextColor(Ui.TEXT_DIM); fc.addView(fnote);
        root.addView(fc);
    }

    // AI system section: everything about the assistant and the models in one hub.
    private void buildAi() {
        final LinearLayout root = page("نظام الذكاء", "فينكس والموديلات والأوفلاين بمكان واحد", true);
        LinearLayout card = Ui.card(this);
        card.setPadding(0, Ui.dp(this, 4), 0, Ui.dp(this, 4));
        card.addView(listRow(R.drawable.ic_s_phoenix, "#107056", "#E4F3EC", "نبض (المساعد الصوتي)", "المفتاح والصوت والإعدادات", true,
            new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new Intent(MainActivity.this, PhoenixActivity.class)); } }, null));
        listDivider(card);
        card.addView(listRow(R.drawable.ic_s_offline, "#2F6BD7", "#E6EEFB", "الذكاء بدون إنترنت", "أونلاين أو أوفلاين وتنزيل الموديلات", true,
            new View.OnClickListener() { @Override public void onClick(View v) { settingsSection = "offline"; show("settings"); } }, null));
        listDivider(card);
        card.addView(listRow(R.drawable.ic_s_voice, "#8A4FD0", "#F0E8FA", "الصوت والنطق", "اللغة والسرعة والأصوات المحلية", true,
            new View.OnClickListener() { @Override public void onClick(View v) { settingsSection = "voice"; show("settings"); } }, null));
        listDivider(card);
        card.addView(listRow(R.drawable.ic_s_offline, "#1A8F4C", "#E3F4EA", "مكتبة الموديلات", "نزّل أو احذف موديل محلي", true,
            new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new Intent(MainActivity.this, ModelsActivity.class)); } }, null));
        listDivider(card);
        card.addView(listRow(R.drawable.ic_nav_chat, "#0E8C8C", "#DEF3F3", "محادثة أوفلاين", "دردشة نصية بالموديل المحلي", true,
            new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new Intent(MainActivity.this, OfflineChatActivity.class)); } }, null));
        root.addView(card);
    }

    // ---------------- Reminders ----------------
    private void buildRem() {
        final LinearLayout root = page("التذكيرات", "إنستينكت بيضيفها وبتنفذ حتى لو الجوال بالجيب", true);
        TextView create = Ui.button(this, "＋  اطلب تذكير جديد", true);
        create.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { waOpen("ذكّرني بـ "); } });
        root.addView(create);
        root.addView(Ui.sectionTitle(this, "قائمتك"));
        final LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        root.addView(list);
        screenRefresh = new Runnable() {
            int cnt = -1; long sig = -1;
            @Override public void run() {
                JSONArray a = Store.get(MainActivity.this, "rem");
                long sg = a.toString().hashCode();
                if (sg == sig) return;
                sig = sg;
                list.removeAllViews();
                if (a.length() == 0) list.addView(note("ما في تذكيرات. اطلب من إنستينكت يذكرك بأي شي."));
                SimpleDateFormat f = new SimpleDateFormat("d/M  HH:mm", Locale.ENGLISH);
                int done = 0;
                for (int i = a.length() - 1; i >= 0; i--) {
                    JSONObject o = a.optJSONObject(i);
                    if (o == null) continue;
                    boolean d = o.optBoolean("done");
                    if (d) done++;
                    LinearLayout c = Ui.card(MainActivity.this);
                    TextView t = Ui.title(MainActivity.this, o.optString("text"), 16, d ? Ui.TEXT_DIM : Ui.TEXT);
                    c.addView(t);
                    String mode = o.optString("mode");
                    String md = "alarm".equals(mode) ? "منبه" : "say".equals(mode) ? "صوت" : "إشعار";
                    TextView tm = Ui.label(MainActivity.this, f.format(new Date(o.optLong("due") * 1000L)) + "  -  " + md + "  -  " + (d ? "تم" : "بالانتظار"));
                    tm.setTextColor(d ? Ui.TEXT_DIM : Ui.PRIMARY);
                    tm.setPadding(0, Ui.dp(MainActivity.this, 4), 0, 0);
                    c.addView(tm);
                    list.addView(c);
                }
                if (done > 0) {
                    TextView clr = Ui.button(MainActivity.this, "مسح المنتهية", false);
                    clr.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                        JSONArray src = Store.get(MainActivity.this, "rem");
                        JSONArray keep = new JSONArray();
                        for (int i = 0; i < src.length(); i++) { JSONObject o = src.optJSONObject(i); if (o != null && !o.optBoolean("done")) keep.put(o); }
                        Store.put(MainActivity.this, "rem", keep);
                    }});
                    list.addView(clr);
                }
            }
        };
    }

    // ---------------- Log ----------------
    private void buildLog() {
        LinearLayout root = page("سجل الأوامر", "آخر الأوامر اللي وصلت للجوال", true);
        TextView back = Ui.button(this, "رجوع", false);
        back.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { show("home"); } });
        root.addView(back);
        final LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        root.addView(list);
        screenRefresh = new Runnable() {
            long sig = -1;
            @Override public void run() {
                JSONArray a = Store.get(MainActivity.this, "log");
                long sg = a.toString().hashCode();
                if (sg == sig) return;
                sig = sg;
                list.removeAllViews();
                if (a.length() == 0) list.addView(note("السجل فاضي."));
                SimpleDateFormat f = new SimpleDateFormat("d/M  HH:mm:ss", Locale.ENGLISH);
                for (int i = a.length() - 1; i >= 0; i--) {
                    JSONObject o = a.optJSONObject(i);
                    if (o == null) continue;
                    LinearLayout c = Ui.card(MainActivity.this);
                    c.addView(Ui.title(MainActivity.this, o.optString("type"), 15, Ui.PRIMARY_DARK));
                    String info = o.optString("info");
                    if (info.length() > 0) c.addView(Ui.value(MainActivity.this, info));
                    c.addView(Ui.label(MainActivity.this, f.format(new Date(o.optLong("t")))));
                    list.addView(c);
                }
                if (a.length() > 0) {
                    TextView clr = Ui.button(MainActivity.this, "مسح السجل", false);
                    clr.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { Store.put(MainActivity.this, "log", new JSONArray()); } });
                    list.addView(clr);
                }
            }
        };
    }

    // ---------------- Settings ----------------
    private interface OnPick { void pick(int i); }

    private void addOptions(LinearLayout card, String[] labels, int selected, final OnPick cb) {
        final LinearLayout row = Ui.optionRow(this);
        for (int i = 0; i < labels.length; i++) {
            final int idx = i;
            TextView o = Ui.option(this, labels[i]);
            o.setOnClickListener(new View.OnClickListener() {
                @Override public void onClick(View v) { Ui.selectRow(MainActivity.this, row, idx); cb.pick(idx); }
            });
            row.addView(o);
        }
        Ui.selectRow(this, row, selected);
        card.addView(row);
        LinearLayout sp = new LinearLayout(this);
        sp.setPadding(0, 0, 0, Ui.dp(this, 6));
        card.addView(sp);
    }

    // ---------------- Privacy lock ----------------
    private long unlockedAt = 0, leftAt = 0;
    private boolean authBusy = false;

    private void applySecure() {
        if (getSharedPreferences("settings", MODE_PRIVATE).getInt("lock_mode", 0) > 0)
            getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE);
        else getWindow().clearFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE);
    }

    private boolean deviceSecure() {
        android.app.KeyguardManager km = (android.app.KeyguardManager) getSystemService(KEYGUARD_SERVICE);
        return km != null && km.isDeviceSecure();
    }

    private boolean needsLock(String name) {
        int mode = getSharedPreferences("settings", MODE_PRIVATE).getInt("lock_mode", 0);
        if (mode == 0 || unlockedAt > 0) return false;
        if (mode == 2) return !"settings".equals(name) || true;
        return "chat".equals(name) || "mem".equals(name) || "sync".equals(name) || "health".equals(name);
    }

    private void buildLock(final String target) {
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setGravity(Gravity.CENTER);
        int pad = Ui.dp(this, 28);
        box.setPadding(pad, pad, pad, pad);
        box.addView(Ui.iconView(this, R.drawable.ic_lock, Ui.PRIMARY, 56));
        box.addView(Ui.title(this, "مقفول", 24, Ui.TEXT));
        TextView d = new TextView(this);
        d.setText("افتح ببصمتك أو رمز الجهاز");
        d.setTextSize(15); d.setTextColor(Ui.TEXT_DIM); d.setGravity(Gravity.CENTER);
        d.setPadding(0, Ui.dp(this, 6), 0, Ui.dp(this, 18));
        box.addView(d);
        TextView b = Ui.button(this, "فتح القفل", true);
        b.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { authenticate(target); } });
        box.addView(b);
        content.addView(box, new FrameLayout.LayoutParams(-1, -1));
        Ui.rtl(box);
        authenticate(target);
    }

    private void authDone(String target) {
        authBusy = false;
        unlockedAt = System.currentTimeMillis();
        show(target);
    }

    private void authenticate(final String target) {
        try { authenticate0(target); }
        catch (Throwable t) {
            authBusy = false;
            CrashLog.record(this, "lock/authenticate", t);
            android.widget.Toast.makeText(this, "قفل الخصوصية فشل. الخطأ انحفظ بسجل الأخطاء.", android.widget.Toast.LENGTH_LONG).show();
        }
    }

    private void authenticate0(final String target) {
        CrashLog.crumb(this, "auth:" + target);
        if (authBusy) return;
        if (!deviceSecure()) { unlockedAt = System.currentTimeMillis(); show(target); return; }
        authBusy = true;
        pendingTarget = target;
        if (Build.VERSION.SDK_INT >= 30) {
            try {
                android.hardware.biometrics.BiometricPrompt bp = new android.hardware.biometrics.BiometricPrompt.Builder(this)
                        .setTitle("Instinct Relay")
                        .setSubtitle("افتح القفل")
                        .setAllowedAuthenticators(android.hardware.biometrics.BiometricManager.Authenticators.BIOMETRIC_WEAK
                                | android.hardware.biometrics.BiometricManager.Authenticators.DEVICE_CREDENTIAL)
                        .build();
                bp.authenticate(new android.os.CancellationSignal(), getMainExecutor(),
                        new android.hardware.biometrics.BiometricPrompt.AuthenticationCallback() {
                            @Override public void onAuthenticationSucceeded(android.hardware.biometrics.BiometricPrompt.AuthenticationResult r) { authDone(target); }
                            @Override public void onAuthenticationError(int code, CharSequence msg) { authBusy = false; }
                        });
                return;
            } catch (Exception ignored) { authBusy = false; authBusy = true; }
        }
        android.app.KeyguardManager km = (android.app.KeyguardManager) getSystemService(KEYGUARD_SERVICE);
        Intent i = km.createConfirmDeviceCredentialIntent("Instinct Relay", "افتح القفل");
        if (i == null) { authDone(target); return; }
        startActivityForResult(i, 77);
    }

    private String pendingTarget = "home";

    @Override protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if ((req == 78 || req == 79) && res == RESULT_OK && data != null && data.getData() != null) {
            if (req == 78) doExport(data.getData()); else doImport(data.getData());
        }
        if (req == 90) {
            authBusy = false;
            if (res == RESULT_OK && data != null) {
                java.util.ArrayList<String> r = data.getStringArrayListExtra(android.speech.RecognizerIntent.EXTRA_RESULTS);
                if (r != null && !r.isEmpty() && input != null) { input.setText(r.get(0)); input.setSelection(input.getText().length()); }
            }
        }
        if (req == 77) { if (res == RESULT_OK) authDone(pendingTarget); else authBusy = false; }
    }

    // ---------------- Focus helpers ----------------
    private String hm(int m) { return String.format(Locale.US, "%02d:%02d", m / 60, m % 60); }

    private void timeRow(LinearLayout card, String label, final String key, final int def, final SharedPreferences s) {
        card.addView(Ui.label(this, label));
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        final TextView val = Ui.title(this, hm(s.getInt(key, def)), 22, Ui.TEXT);
        val.setGravity(Gravity.CENTER);
        TextView minus = Ui.button(this, "\u2212", false);
        TextView plus = Ui.button(this, "+", false);
        minus.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            int m = (s.getInt(key, def) - 30 + 1440) % 1440; s.edit().putInt(key, m).apply(); val.setText(hm(m)); } });
        plus.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            int m = (s.getInt(key, def) + 30) % 1440; s.edit().putInt(key, m).apply(); val.setText(hm(m)); } });
        row.addView(minus, new LinearLayout.LayoutParams(Ui.dp(this, 64), -2));
        row.addView(val, new LinearLayout.LayoutParams(0, -2, 1f));
        row.addView(plus, new LinearLayout.LayoutParams(Ui.dp(this, 64), -2));
        card.addView(row);
    }

    // ---------------- Habits ----------------
    private TextView flame(int n, boolean on) {
        TextView t = new TextView(this);
        t.setText(" " + n);
        Ui.iconStart(t, R.drawable.ic_flame, on ? Color.rgb(230, 110, 20) : Ui.TEXT_DIM, 22);
        t.setTextSize(22); t.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        t.setTextColor(on ? Color.rgb(230, 110, 20) : Ui.TEXT_DIM);
        t.setAlpha(on ? 1f : 0.55f);
        return t;
    }

    private void buildHabits() {
        final LinearLayout root = page("العادات", "سلسلتك بتكبر كل يوم بتلتزم فيه", true);
        final LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        root.addView(list);
        screenRefresh = new Runnable() {
            int sig = 0;
            @Override public void run() {
                JSONObject all = Streaks.load(MainActivity.this);
                int sg = all.toString().hashCode() + Streaks.day(0).hashCode() + Points.total(MainActivity.this) * 31 + Points.mood(MainActivity.this) * 7 + Store.sp(MainActivity.this).getString("levelup", "").hashCode();
                if (sg == sig) return;
                sig = sg;
                list.removeAllViews();
                int completedToday = 0;
                for (String key : Streaks.KEYS) if (Streaks.state(all, key, Streaks.day(0)) == 1) completedToday++;
                LinearLayout progress = Ui.card(MainActivity.this);
                LinearLayout progressTop = new LinearLayout(MainActivity.this);
                progressTop.setOrientation(LinearLayout.HORIZONTAL);
                progressTop.setGravity(Gravity.CENTER_VERTICAL);
                progressTop.addView(Ui.title(MainActivity.this, "إنجاز اليوم", 16, Ui.TEXT), new LinearLayout.LayoutParams(0, -2, 1f));
                progressTop.addView(Ui.badge(MainActivity.this, completedToday + " / " + Streaks.KEYS.length, Ui.PRIMARY_DARK, Ui.SOFT));
                progress.addView(progressTop);
                TextView progressHint = Ui.label(MainActivity.this, completedToday == Streaks.KEYS.length ? "أنهيت عادات اليوم كلها، برافو!" : "كل خطوة صغيرة بتفرق. كمّل على راحتك.");
                progressHint.setTextSize(12);
                progressHint.setPadding(0, Ui.dp(MainActivity.this, 8), 0, Ui.dp(MainActivity.this, 4));
                progress.addView(progressHint);
                android.widget.ProgressBar progressBar = new android.widget.ProgressBar(MainActivity.this, null, android.R.attr.progressBarStyleHorizontal);
                progressBar.setMax(Math.max(1, Streaks.KEYS.length));
                progressBar.setProgress(completedToday);
                if (Build.VERSION.SDK_INT >= 21) {
                    progressBar.setProgressTintList(android.content.res.ColorStateList.valueOf(Ui.PRIMARY));
                    progressBar.setProgressBackgroundTintList(android.content.res.ColorStateList.valueOf(Ui.SOFT));
                }
                progress.addView(progressBar, new LinearLayout.LayoutParams(-1, Ui.dp(MainActivity.this, 7)));
                list.addView(progress);
                addMascotCard(list, true);
                for (int i = 0; i < Streaks.KEYS.length; i++) addHabit(list, all, i);
                addOutfits(list);
                LinearLayout wk = Ui.card(MainActivity.this);
                wk.addView(Ui.title(MainActivity.this, "ملخص الأسبوع", 17, Ui.PRIMARY_DARK));
                for (int i = 0; i < Streaks.KEYS.length; i++)
                    wk.addView(Ui.label(MainActivity.this, Streaks.NAMES[i] + ":  " + Streaks.week(all, Streaks.KEYS[i]) + " / 7"));
                TextView sendWeek = Ui.button(MainActivity.this, "ابعت الملخص لإنستينكت (واتساب)", false);
                sendWeek.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { waOpen(Streaks.weekSummary(Streaks.load(MainActivity.this))); } });
                wk.addView(sendWeek);
                TextView sendDay = Ui.button(MainActivity.this, "ابعت حالة اليوم (واتساب)", true);
                sendDay.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { waOpen(Streaks.todaySummary(Streaks.load(MainActivity.this))); } });
                wk.addView(sendDay);
                TextView nt = new TextView(MainActivity.this);
                nt.setText("العلامات بتنحفظ على جوالك. إنستينكت ما بيشوفها إلا لما تبعتها بالواتساب.");
                nt.setTextSize(12.5f); nt.setTextColor(Ui.TEXT_DIM); nt.setPadding(0, Ui.dp(MainActivity.this, 6), 0, 0);
                wk.addView(nt);
                list.addView(wk);
            }
        };
    }

    private void addHabit(LinearLayout list, JSONObject all, final int i) {
        final String key = Streaks.KEYS[i];
        final String today = Streaks.day(0);
        int st = Streaks.state(all, key, today);
        int n = Streaks.streak(all, key);
        LinearLayout card = Ui.card(this);
        LinearLayout top = new LinearLayout(this);
        top.setOrientation(LinearLayout.HORIZONTAL);
        top.setGravity(Gravity.CENTER_VERTICAL);
        TextView name = Ui.title(this, Streaks.NAMES[i], 18, Ui.TEXT);
        top.addView(name, new LinearLayout.LayoutParams(0, -2, 1f));
        top.addView(flame(n, n > 0));
        card.addView(top);
        LinearLayout dots = new LinearLayout(this);
        dots.setOrientation(LinearLayout.HORIZONTAL);
        dots.setGravity(Gravity.CENTER_VERTICAL);
        dots.setPadding(0, Ui.dp(this, 5), 0, Ui.dp(this, 5));
        for (int d = 6; d >= 0; d--) {
            int ds = Streaks.state(all, key, Streaks.day(d));
            TextView dt = new TextView(this);
            dt.setText("");
            dt.setGravity(Gravity.CENTER);
            dt.setContentDescription(ds == 1 ? "مكتمل" : ds == 2 ? "يوم راحة" : "غير مكتمل");
            int dotColor = ds == 1 ? Ui.ACCENT : ds == 2 ? Color.rgb(232, 166, 70) : Color.rgb(222, 231, 226);
            dt.setBackground(Ui.rounded(dotColor, 8, this));
            LinearLayout.LayoutParams dotLp = new LinearLayout.LayoutParams(0, Ui.dp(this, 9), 1f);
            dotLp.setMargins(Ui.dp(this, 3), 0, Ui.dp(this, 3), 0);
            dots.addView(dt, dotLp);
        }
        card.addView(dots);
        TextView g = new TextView(this);
        g.setText(Streaks.gentle(all, i));
        g.setTextSize(13.5f); g.setTextColor(Ui.TEXT_DIM);
        g.setPadding(0, Ui.dp(this, 4), 0, Ui.dp(this, 4));
        card.addView(g);
        TextView b = Ui.button(this, st == 1 ? "تم اليوم (تراجع)" : "تمام اليوم", st != 1);
        b.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            int cur = Streaks.state(Streaks.load(MainActivity.this), key, today);
            Streaks.set(MainActivity.this, key, today, cur == 1 ? 0 : 1);
            Points.onChange(MainActivity.this, key, today, cur == 1 ? 0 : 1);
            if (screenRefresh != null) screenRefresh.run();
        } });
        card.addView(b);
        if ("g".equals(key)) {
            TextView r = Ui.button(this, st == 2 ? "يوم راحة (تراجع)" : "يوم راحة (بيحافظ على السلسلة)", false);
            r.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                int cur = Streaks.state(Streaks.load(MainActivity.this), key, today);
                Streaks.set(MainActivity.this, key, today, cur == 2 ? 0 : 2);
                Points.onChange(MainActivity.this, key, today, cur == 2 ? 0 : 2);
                if (screenRefresh != null) screenRefresh.run();
            } });
            card.addView(r);
        }
        list.addView(card);
    }

    // ---------------- Mascot ----------------
    private int tapSalt = 0;

    private void addMascotCard(LinearLayout list, boolean big) {
        final int pts = Points.total(this), lv = Mascot.levelOf(pts);
        final int mood = Points.mood(this);
        LinearLayout card = Ui.card(this);
        if (big) card = Ui.heroCard(this);
        card.setGravity(Gravity.CENTER_HORIZONTAL);
        final Mascot m = new Mascot(this);
        m.set(mood, lv);
        card.addView(m, new LinearLayout.LayoutParams(-1, Ui.dp(this, big ? 210 : 120)));
        final TextView bub = new TextView(this);
        SharedPreferences sp = Store.sp(this);
        String lu = sp.getString("levelup", ""), ct = sp.getString("cheer_txt", "");
        boolean cheering = System.currentTimeMillis() < sp.getLong("cheer_until", 0);
        bub.setText(cheering && lu.length() > 0 ? lu : cheering && ct.length() > 0 ? ct + "  " + Mascot.say(1, tapSalt) : Mascot.say(mood, tapSalt));
        bub.setTextSize(15); bub.setTextColor(big ? Color.WHITE : Ui.TEXT); bub.setGravity(Gravity.CENTER);
        int bp = Ui.dp(this, 12);
        bub.setPadding(bp, bp / 2, bp, bp / 2);
        bub.setBackground(Ui.rounded(big ? 0x3359BE89 : Color.rgb(222, 245, 236), 14, this));
        card.addView(bub);
        m.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            tapSalt++;
            bub.setText(Mascot.say(mood, tapSalt));
            m.animate().scaleX(1.07f).scaleY(1.07f).setDuration(130).withEndAction(new Runnable() {
                @Override public void run() { m.animate().scaleX(1f).scaleY(1f).setDuration(170).start(); }
            }).start();
        } });
        TextView name = Ui.title(this, "فنك  \u2022  المستوى " + lv + ": " + Mascot.LEVEL_NAMES[lv - 1], 17, big ? Color.WHITE : Ui.PRIMARY_DARK);
        name.setGravity(Gravity.CENTER); name.setPadding(0, Ui.dp(this, 8), 0, 0);
        card.addView(name);
        int next = lv < Mascot.TH.length ? Mascot.TH[lv] : -1;
        TextView pt = Ui.label(this, pts + " نقطة" + (next > 0 ? "   (بعد " + (next - pts) + " بتفتح: " + Mascot.UNLOCK[lv] + ")" : "   (وصلت لأعلى مستوى)"));
        if (big) pt.setTextColor(Color.rgb(202, 228, 214));
        pt.setGravity(Gravity.CENTER);
        card.addView(pt);
        if (next > 0) {
            float frac = (pts - Mascot.TH[lv - 1]) / (float) (next - Mascot.TH[lv - 1]);
            LinearLayout bar = new LinearLayout(this);
            bar.setOrientation(LinearLayout.HORIZONTAL);
            bar.setBackground(Ui.rounded(big ? 0x55FFFFFF : Color.rgb(228, 236, 233), 6, this));
            View fillv = new View(this);
            fillv.setBackground(Ui.rounded(Ui.ACCENT, 6, this));
            bar.addView(fillv, new LinearLayout.LayoutParams(0, Ui.dp(this, 10), Math.max(0.02f, Math.min(1f, frac))));
            bar.addView(new View(this), new LinearLayout.LayoutParams(0, Ui.dp(this, 10), Math.max(0.0f, 1f - Math.max(0.02f, Math.min(1f, frac)))));
            card.addView(bar, new LinearLayout.LayoutParams(-1, Ui.dp(this, 10)));
        }
        list.addView(card);
    }

    private void addOutfits(LinearLayout list) {
        int lv = Mascot.levelOf(Points.total(this));
        LinearLayout c = Ui.card(this);
        c.addView(Ui.title(this, "اللبس والنقاط", 17, Ui.PRIMARY_DARK));
        LinearLayout preview = new LinearLayout(this);
        preview.setOrientation(LinearLayout.HORIZONTAL);
        preview.setGravity(Gravity.CENTER);
        for (int i = 0; i < Mascot.TH.length; i++) {
            final int outfitLevel = i + 1;
            LinearLayout item = new LinearLayout(this);
            item.setOrientation(LinearLayout.VERTICAL);
            item.setGravity(Gravity.CENTER);
            Mascot previewFox = new Mascot(this);
            previewFox.set(Mascot.HAPPY, outfitLevel);
            item.addView(previewFox, new LinearLayout.LayoutParams(Ui.dp(this, 42), Ui.dp(this, 42)));
            TextView unlock = new TextView(this);
            unlock.setText(i < lv ? "مفتوح" : "مقفل");
            unlock.setTextSize(11);
            unlock.setGravity(Gravity.CENTER);
            item.addView(unlock);
            preview.addView(item, new LinearLayout.LayoutParams(0, -2, 1f));
            item.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                toast(outfitLevel <= lv ? "هذا الزي مفتوح عندك" : "باقي " + Math.max(0, Mascot.TH[outfitLevel - 1] - Points.total(MainActivity.this)) + " نقطة لفتح الزي");
            } });
        }
        c.addView(preview);
        for (int i = 0; i < Mascot.TH.length; i++) {
            TextView t = Ui.label(this, (i < lv ? "مفتوح - " : "مقفل - ") + "المستوى " + (i + 1) + ": " + Mascot.UNLOCK[i] + "  (" + Mascot.TH[i] + " نقطة)");
            c.addView(t);
        }
        TextView r = new TextView(this);
        r.setText("النقاط: صلاة بوقتها 15، باقي العادات 10، يوم راحة 3، كل العادات بيوم +20، وجوائز السلسلة عند 3 و7 و14 و30 و60 و100 يوم. النقاط على جوالك بس.");
        r.setTextSize(12.5f); r.setTextColor(Ui.TEXT_DIM);
        c.addView(r);
        list.addView(c);
    }

    // ---------------- Backup ----------------
    private byte[] pendingBackup; private char[] pendingPass;

    private void askPass(String title, final boolean confirm, final java.util.function.Consumer<char[]> cb) {
        final EditText a = new EditText(this), b = new EditText(this);
        a.setHint("كلمة السر (8 أحرف على الأقل)"); b.setHint("أعدها للتأكيد");
        a.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        b.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 20); l.setPadding(p, p / 2, p, 0);
        l.addView(a); if (confirm) l.addView(b);
        new android.app.AlertDialog.Builder(this).setTitle(title).setView(l)
            .setPositiveButton("تابع", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w) {
                String x = a.getText().toString();
                if (x.length() < 8) { toast("كلمة السر أقصر من 8 أحرف"); return; }
                if (confirm && !x.equals(b.getText().toString())) { toast("كلمتي السر مش متطابقتين"); return; }
                cb.accept(x.toCharArray());
            } })
            .setNegativeButton("إلغاء", null).show();
    }

    private void toast(String t) { android.widget.Toast.makeText(this, t, android.widget.Toast.LENGTH_LONG).show(); }

    private void startExport() {
        askPass("كلمة سر النسخة الاحتياطية", true, new java.util.function.Consumer<char[]>() { @Override public void accept(char[] pass) {
            pendingPass = pass;
            Intent i = new Intent(Intent.ACTION_CREATE_DOCUMENT);
            i.addCategory(Intent.CATEGORY_OPENABLE); i.setType("application/octet-stream");
            i.putExtra(Intent.EXTRA_TITLE, "instinct-backup-" + Streaks.day(0) + ".irb");
            startActivityForResult(i, 78);
        } });
    }

    private void startImport() {
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        i.addCategory(Intent.CATEGORY_OPENABLE); i.setType("*/*");
        startActivityForResult(i, 79);
    }

    private void doExport(final Uri uri) {
        final char[] pass = pendingPass; pendingPass = null;
        toast("جاري التشفير...");
        new Thread(new Runnable() { @Override public void run() {
            String msg;
            try {
                byte[] data = Backup.export(MainActivity.this, pass);
                java.io.OutputStream o = getContentResolver().openOutputStream(uri);
                o.write(data); o.close();
                msg = "انحفظت النسخة المشفّرة";
            } catch (Exception e) { msg = "فشل التصدير"; }
            final String m = msg;
            h.post(new Runnable() { @Override public void run() { toast(m); } });
        } }).start();
    }

    private void doImport(final Uri uri) {
        askPass("كلمة سر النسخة", false, new java.util.function.Consumer<char[]>() { @Override public void accept(final char[] pass) {
            toast("جاري فك التشفير...");
            new Thread(new Runnable() { @Override public void run() {
                String msg;
                try {
                    java.io.InputStream in = getContentResolver().openInputStream(uri);
                    java.io.ByteArrayOutputStream bo = new java.io.ByteArrayOutputStream();
                    byte[] buf = new byte[8192]; int r;
                    while ((r = in.read(buf)) > 0) bo.write(buf, 0, r);
                    in.close();
                    String n = Backup.restore(MainActivity.this, pass, bo.toByteArray());
                    msg = "انرجعت النسخة (" + n + " تذكيرات + العادات + الذاكرة)";
                } catch (javax.crypto.AEADBadTagException e) { msg = "كلمة السر غلط أو الملف تالف"; }
                catch (Exception e) { msg = "ما قدرت أفتح الملف"; }
                final String m = msg;
                h.post(new Runnable() { @Override public void run() { toast(m); } });
            } }).start();
        } });
    }

    private TextToSpeech pickTts;
    @Override protected void onDestroy() { try { if (pickTts != null) { pickTts.stop(); pickTts.shutdown(); pickTts = null; } } catch (Exception ignored) {} super.onDestroy(); }

    private void pickEngine() {
        try {
            final SharedPreferences s = getSharedPreferences("settings", MODE_PRIVATE);
            TextToSpeech probe = new TextToSpeech(this, null); final java.util.List<TextToSpeech.EngineInfo> engs = probe.getEngines(); try { probe.shutdown(); } catch (Exception ignored) {}
            String[] names = new String[engs.size() + 1];
            final String[] pk = new String[engs.size() + 1];
            names[0] = "الافتراضي"; pk[0] = "";
            for (int i = 0; i < engs.size(); i++) { names[i + 1] = engs.get(i).label; pk[i + 1] = engs.get(i).name; }
            new android.app.AlertDialog.Builder(this).setTitle("محرك الصوت").setItems(names, new android.content.DialogInterface.OnClickListener() {
                @Override public void onClick(android.content.DialogInterface d, int w) {
                    s.edit().putString("tts_engine", pk[w]).putString("tts_voice", "").apply();
                    PollService.resetTts();
                    Toast.makeText(MainActivity.this, "تم اختيار المحرك", Toast.LENGTH_SHORT).show();
                }
            }).show();
        } catch (Exception e) { Toast.makeText(this, "ما قدرت أعرض المحركات", Toast.LENGTH_SHORT).show(); }
    }

    private void pickVoice() {
        final SharedPreferences s = getSharedPreferences("settings", MODE_PRIVATE);
        try { if (pickTts != null) pickTts.shutdown(); } catch (Exception ignored) {}
        String eng = s.getString("tts_engine", "");
        TextToSpeech.OnInitListener l = new TextToSpeech.OnInitListener() {
            @Override public void onInit(int status) {
                if (status != TextToSpeech.SUCCESS) { Toast.makeText(MainActivity.this, "محرك الصوت ما اشتغل", Toast.LENGTH_LONG).show(); return; }
                try {
                    final java.util.ArrayList<android.speech.tts.Voice> list = new java.util.ArrayList<android.speech.tts.Voice>();
                    for (android.speech.tts.Voice v : pickTts.getVoices()) {
                        if ("ar".equals(v.getLocale().getLanguage())) list.add(v);
                    }
                    if (list.isEmpty()) { Toast.makeText(MainActivity.this, "ما في أصوات عربية. نزّل صوت عربي من إعدادات Text-to-speech", Toast.LENGTH_LONG).show(); return; }
                    String[] names = new String[list.size() + 1];
                    names[0] = "تلقائي";
                    for (int i = 0; i < list.size(); i++) {
                        android.speech.tts.Voice v = list.get(i);
                        names[i + 1] = v.getName() + " (" + v.getLocale() + (v.isNetworkConnectionRequired() ? ", إنترنت" : "") + ")";
                    }
                    new android.app.AlertDialog.Builder(MainActivity.this).setTitle("اختر الصوت").setItems(names, new android.content.DialogInterface.OnClickListener() {
                        @Override public void onClick(android.content.DialogInterface d, int w) {
                            s.edit().putString("tts_voice", w == 0 ? "" : list.get(w - 1).getName()).apply();
                            Toast.makeText(MainActivity.this, "تم، جرب زر تجربة الصوت", Toast.LENGTH_SHORT).show();
                        }
                    }).show();
                } catch (Exception e) { Toast.makeText(MainActivity.this, "ما قدرت أعرض الأصوات", Toast.LENGTH_SHORT).show(); }
            }
        };
        pickTts = eng.length() > 0 ? new TextToSpeech(this, l, eng) : new TextToSpeech(this, l);
    }

    private void buildSettings() {
        if (settingsSection == null) { buildSettingsHub(); return; }
        final SharedPreferences s = getSharedPreferences("settings", MODE_PRIVATE);
        LinearLayout root = page(sectionTitle(settingsSection), "خصص هالقسم بالطريقة اللي بتريحك", true);
        TextView speechLine = new TextView(this);
        speechLine.setText("آخر حالة للصوت: " + s.getString("speech_status", "لا شيء بعد") + "\nآخر أمر هاتف: " + s.getString("cmd_status", "لا شيء بعد"));
        speechLine.setTextSize(13);
        speechLine.setTextColor(Color.parseColor("#2F3B36"));
        speechLine.setGravity(Gravity.RIGHT);
        speechLine.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        speechLine.setPadding(Ui.dp(this, 12), Ui.dp(this, 6), Ui.dp(this, 12), Ui.dp(this, 10));
        LinearLayout stCard = Ui.card(this);
        stCard.addView(Ui.title(this, "آخر حالة", 17, Ui.PRIMARY_DARK));
        stCard.addView(speechLine);
        stCard.setTag("system"); root.addView(stCard);
        LinearLayout conn = Ui.card(this);
        conn.addView(Ui.title(this, "فحص الأوامر من السيرفر", 17, Ui.PRIMARY_DARK));
        conn.addView(Ui.label(this, "كل قديش يفحص الأوامر"));
        long pv = s.getLong("poll_ms", 30000L);
        addOptions(conn, new String[]{"15 ثانية", "30 ثانية", "دقيقة", "دقيقتين"}, pv <= 15000L ? 0 : pv <= 30000L ? 1 : pv <= 60000L ? 2 : 3,
                new OnPick() { @Override public void pick(int i) { s.edit().putLong("poll_ms", i == 0 ? 15000L : i == 1 ? 30000L : i == 2 ? 60000L : 120000L).apply(); } });
        conn.setTag("calls"); root.addView(conn);

        LinearLayout secs = Ui.card(this);
        secs.addView(Ui.title(this, "أقسام التطبيق", 17, Ui.PRIMARY_DARK));
        secs.addView(Ui.label(this, "فعّل الأقسام اللي بتستعملها وطفي الباقي. القسم المطفي بينخبى من الرئيسية ومن الشريط السفلي."));
        for (final String[] sec : APP_SECTIONS) {
            secs.addView(Ui.label(this, sec[1] + " — " + sec[2]));
            addOptions(secs, new String[]{"مطفي", "شغال"}, secOn(sec[0]) ? 1 : 0, new OnPick() { @Override public void pick(int i) {
                getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("sec_" + sec[0], i == 1).apply();
                renderNavigation(screen);
            } });
        }
        secs.setTag("sections"); root.addView(secs);

        LinearLayout alarm = Ui.card(this);
        alarm.addView(Ui.title(this, "المنبه", 17, Ui.PRIMARY_DARK));
        alarm.addView(Ui.label(this, "مدة الرنين"));
        long dv = s.getLong("alarm_ms", 60000L);
        addOptions(alarm, new String[]{"15 ثانية", "30 ثانية", "دقيقة", "دقيقتين"}, dv <= 15000L ? 0 : dv <= 30000L ? 1 : dv <= 60000L ? 2 : 3,
                new OnPick() { @Override public void pick(int i) { s.edit().putLong("alarm_ms", i == 0 ? 15000L : i == 1 ? 30000L : i == 2 ? 60000L : 120000L).apply(); } });
        alarm.addView(Ui.label(this, "الصوت"));
        addOptions(alarm, new String[]{"الأقصى", "متوسط", "منخفض"}, s.getInt("alarm_vol", 0),
                new OnPick() { @Override public void pick(int i) { s.edit().putInt("alarm_vol", i).apply(); } });
        alarm.addView(Ui.label(this, "وضع عدم الإزعاج"));
        addOptions(alarm, new String[]{"تجاهله", "احترمه (إشعار بس)"}, s.getBoolean("respect_dnd", false) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("respect_dnd", i == 1).apply(); } });
        alarm.setTag("alarm"); root.addView(alarm);

        LinearLayout voice = Ui.card(this);
        voice.addView(Ui.title(this, "صوت النطق (صوت النظام)", 17, Ui.PRIMARY_DARK));
        voice.addView(Ui.label(this, "لغة الكلام"));
        addOptions(voice, new String[]{"العربية", "English"}, "ar".equals(s.getString("tts_lang", "ar")) ? 0 : 1,
                new OnPick() { @Override public void pick(int i) { s.edit().putString("tts_lang", i == 0 ? "ar" : "en").apply(); } });
        voice.addView(Ui.label(this, "سرعة الكلام"));
        float rv = s.getFloat("tts_rate", 0.95f);
        addOptions(voice, new String[]{"بطيء", "عادي", "سريع"}, rv < 0.85f ? 0 : rv < 1.05f ? 1 : 2,
                new OnPick() { @Override public void pick(int i) { s.edit().putFloat("tts_rate", i == 0 ? 0.75f : i == 1 ? 0.95f : 1.2f).apply(); } });
        voice.addView(Ui.label(this, "نبرة الصوت"));
        float tpv = s.getFloat("tts_pitch", 1.0f);
        addOptions(voice, new String[]{"أغلظ", "عادي", "أرفع"}, tpv < 0.95f ? 0 : tpv < 1.1f ? 1 : 2,
                new OnPick() { @Override public void pick(int i) { s.edit().putFloat("tts_pitch", i == 0 ? 0.85f : i == 1 ? 1.0f : 1.2f).apply(); } });
        TextView engBtn = Ui.button(this, "اختيار محرك الصوت", false);
        engBtn.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { pickEngine(); } });
        voice.addView(engBtn);
        TextView voiceBtn = Ui.button(this, "اختيار الصوت", false);
        voiceBtn.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { pickVoice(); } });
        voice.addView(voiceBtn);
        TextView testBtn = Ui.button(this, "تجربة الصوت", true);
        Ui.btnIcon(testBtn, R.drawable.ic_volume);
        testBtn.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { PollService.executeSay(MainActivity.this, "أهلا يا معلم، هاد صوتي الجديد. كيف سمعتني؟"); } });
        voice.addView(testBtn);
        voice.setTag("voice"); root.addView(voice);

        LinearLayout pr = Ui.card(this);
        pr.addView(Ui.title(this, "تنبيه الصلاة", 17, Ui.PRIMARY_DARK));
        pr.addView(Ui.label(this, "تنبيه وقت الصلاة (إشعار بصوت، مش تسجيل أذان)"));
        addOptions(pr, new String[]{"مطفي", "شغال"}, s.getBoolean("prayer_on", false) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("prayer_on", i == 1).apply(); } });
        pr.addView(Ui.label(this, "النطق بصوت عالي بدل الإشعار بس (يحتاج صوت عربي بالجهاز وصوت الوسائط مش صفر)"));
        addOptions(pr, new String[]{"مطفي", "شغال"}, s.getBoolean("prayer_speak", false) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("prayer_speak", i == 1).apply(); } });
        pr.addView(Ui.label(this, "تنبيه قبل الأذان"));
        int pb = s.getInt("prayer_before", 0);
        addOptions(pr, new String[]{"بدون", "5 دقايق", "10 دقايق", "15 دقيقة"}, pb == 5 ? 1 : pb == 10 ? 2 : pb == 15 ? 3 : 0,
                new OnPick() { @Override public void pick(int i) { s.edit().putInt("prayer_before", i == 1 ? 5 : i == 2 ? 10 : i == 3 ? 15 : 0).apply(); } });
        pr.addView(Ui.label(this, "طريقة الحساب"));
        addOptions(pr, new String[]{"مصرية (الافتراضي)", "رابطة العالم", "كراتشي", "أم القرى"}, Prayer.method(this),
                new OnPick() { @Override public void pick(int i) { s.edit().putInt("prayer_method", i).apply(); } });
        pr.addView(Ui.label(this, "التاريخ الهجري من الإنترنت (AlAdhan.com) فقط، والمواقيت تبقى محسوبة على الجوال. بيرسل إحداثيات المدينة والتاريخ، والموقع بيشوف عنوان الـ IP تبعك، وبيحفظ نسخة شهر على الجوال. مش له علاقة بالذكاء الأوفلاين. مطفي افتراضياً، وبيشتغل أوفلاين بالحساب المحلي بدونه."));
        addOptions(pr, new String[]{"مطفي", "شغال"}, PrayerNet.enabled(this) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { PrayerNet.setEnabled(MainActivity.this, i == 1); if (i == 0) { java.io.File[] cf = new java.io.File(getFilesDir(), "prayer_cache").listFiles(); if (cf != null) for (java.io.File x : cf) x.delete(); } } });
        pr.addView(Ui.label(this, "المدينة"));
        String[] cn = Prayer.CITY_NAMES;
        addOptions(pr, new String[]{cn[0], cn[1], cn[2]}, s.getInt("city", 0) < 3 ? s.getInt("city", 0) : -1,
                new OnPick() { @Override public void pick(int i) { s.edit().putInt("city", i).apply(); } });
        addOptions(pr, new String[]{cn[3], cn[4], cn[5]}, s.getInt("city", 0) >= 3 ? s.getInt("city", 0) - 3 : -1,
                new OnPick() { @Override public void pick(int i) { s.edit().putInt("city", i + 3).apply(); } });
        pr.setTag("prayer"); root.addView(pr);

        LinearLayout fc = Ui.card(this);
        fc.addView(Ui.title(this, "التركيز: وقت الدوام", 17, Ui.PRIMARY_DARK));
        fc.addView(Ui.label(this, "بكتم إشعارات التطبيق غير المستعجلة وبمنع الصوت الحكي. المنبه والتذكير بنمط منبه والمستعجل بيضلوا يوصلوا. بعد الانتهاء بيجيك ملخص."));
        addOptions(fc, new String[]{"مطفي", "شغال"}, s.getBoolean("focus_on", false) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("focus_on", i == 1).apply(); } });
        timeRow(fc, "بداية الدوام", "focus_start", 15 * 60, s);
        timeRow(fc, "نهاية الدوام", "focus_end", 23 * 60 + 30, s);
        fc.setTag("focus"); root.addView(fc);

        LinearLayout sp = Ui.card(this);
        sp.addView(Ui.title(this, "شو بينطق التطبيق بصوت عالي", 17, Ui.PRIMARY_DARK));
        sp.addView(Ui.label(this, "بدل ما تجيك رسالة مكتوبة بس، التطبيق بيقرأ التنبيه بصوت عالي بالعربي (وجبات، مشي، نادي، فرشاة، ورسائل إنستينكت). بيستعمل صوت الوسائط، فإذا صوت الوسائط صفر أو الجهاز بدون صوت عربي ما بتسمع. وضع التركيز بيسكّت غير المستعجل، وإذا فعّلت «احترام عدم الإزعاج» بيسكت معه."));
        addOptions(sp, new String[]{"مطفي", "شغال"}, s.getBoolean("speak_all", false) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("speak_all", i == 1).apply(); } });
        sp.addView(Ui.label(this, "التذكيرات"));
        addOptions(sp, new String[]{"نطق", "صامت"}, s.getBoolean("speak_rem", true) ? 0 : 1,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("speak_rem", i == 0).apply(); } });
        sp.addView(Ui.label(this, "رسائل إنستينكت"));
        addOptions(sp, new String[]{"نطق", "صامت"}, s.getBoolean("speak_msg", true) ? 0 : 1,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("speak_msg", i == 0).apply(); } });
        sp.addView(Ui.label(this, "العادات (الوجبات والمشي والنادي والفرشاة)"));
        addOptions(sp, new String[]{"نطق", "صامت"}, s.getBoolean("speak_habit", true) ? 0 : 1,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("speak_habit", i == 0).apply(); } });
        TextView test = Ui.button(this, "جرّب الصوت الآن", false);
        test.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { PollService.executeSay(MainActivity.this, "هيك رح أحكيلك التنبيهات يا بطل"); } });
        sp.addView(test);
        sp.setTag("voice"); root.addView(sp);

        int smStart = root.getChildCount();
        screenModeCard(root);
        for (int q = smStart; q < root.getChildCount(); q++) root.getChildAt(q).setTag("screen");

        LinearLayout lk = Ui.card(this);
        lk.addView(Ui.title(this, "قفل الخصوصية", 17, Ui.PRIMARY_DARK));
        lk.addView(Ui.label(this, "بصمة أو رمز الجهاز. بيقفل لحاله بعد ما تطلع من التطبيق نص دقيقة. بيخبي شاشة التطبيق من قائمة التطبيقات الأخيرة وبيمنع لقطة الشاشة."));
        addOptions(lk, new String[]{"مطفي", "المحادثة والذاكرة", "كل التطبيق"}, s.getInt("lock_mode", 0),
                new OnPick() { @Override public void pick(int i) {
                    if (i > 0 && !deviceSecure()) {
                        android.widget.Toast.makeText(MainActivity.this, "فعّل قفل شاشة للجهاز أول (بصمة أو رمز) وبعدين جرب", android.widget.Toast.LENGTH_LONG).show();
                        show("settings"); return;
                    }
                    s.edit().putInt("lock_mode", i).apply();
                    unlockedAt = System.currentTimeMillis();
                    applySecure();
                } });
        lk.setTag("privacy"); root.addView(lk);

        LinearLayout bk = Ui.card(this);
        bk.addView(Ui.title(this, "نسخة احتياطية مشفّرة", 17, Ui.PRIMARY_DARK));
        bk.addView(Ui.label(this, "بتحفظ التذكيرات والعادات ونسخة الذاكرة بملف مشفّر بكلمة سر بتختارها. اسم الملف ما إله علاقة بالتشفير. إذا نسيت كلمة السر ما في طريقة لفتحه."));
        TextView ex = Ui.button(this, "تصدير نسخة", true);
        ex.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startExport(); } });
        bk.addView(ex);
        TextView im = Ui.button(this, "استيراد نسخة", false);
        im.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startImport(); } });
        bk.addView(im);
        bk.setTag("privacy"); root.addView(bk);

        LinearLayout hc = Ui.card(this);
        hc.addView(Ui.title(this, "العادات: التذكير المسائي", 17, Ui.PRIMARY_DARK));
        hc.addView(Ui.label(this, "إشعار لطيف الساعة 9 بالليل إذا في عادات ناقصة، وملخص الأسبوع يوم الجمعة"));
        addOptions(hc, new String[]{"مطفي", "شغال"}, s.getBoolean("habit_notify", true) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { s.edit().putBoolean("habit_notify", i == 1).apply(); } });
        hc.setTag("focus"); root.addView(hc);

        TextView crashBtn = Ui.button(this, "سجل الأخطاء", false);
        crashBtn.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { showCrashLog(); } });

        LinearLayout sys = Ui.card(this);
        sys.addView(Ui.title(this, "النظام", 17, Ui.PRIMARY_DARK));
        sys.addView(batteryButton());
        sys.addView(crashBtn);
        TextView tour = Ui.button(this, "إعادة جولة التعريف بالتطبيق", false);
        tour.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new Intent(MainActivity.this, OnboardingActivity.class)); } });
        sys.addView(tour);
        TextView ver = new TextView(this);
        String _vn = "2.90";
        try { _vn = getPackageManager().getPackageInfo(getPackageName(), 0).versionName; } catch (Exception ignored) { }
        ver.setText("الإصدار " + _vn);
        ver.setTextSize(13); ver.setTextColor(Ui.TEXT_DIM); ver.setGravity(Gravity.CENTER);
        ver.setPadding(0, Ui.dp(this, 8), 0, 0);
        sys.addView(ver);
        sys.setTag("system"); root.addView(sys);
        if ("offline".equals(settingsSection)) { root.addView(OfflineAiUi.build(this), 1); }
        if ("voice".equals(settingsSection)) { View ov = OfflineVoiceUi.build(this); ov.setTag("voice"); root.addView(ov, root.indexOfChild(sp)); }
        if ("calls".equals(settingsSection)) { View cc = callsCard(); cc.setTag("calls"); root.addView(cc, 1); }
        root.addView(backRow(), 1);
        for (int q = root.getChildCount() - 1; q >= 2; q--) {
            View ch = root.getChildAt(q);
            if (!settingsSection.equals(ch.getTag())) root.removeViewAt(q);
        }
    }

    private String settingsSection = null;

    private static final String[][] SECTIONS = {
        {"phoenix", "نبض (المساعد الصوتي)", "هاي فينكس، مفتاح الذكاء الاصطناعي، صوت Orus", "نبض nabd فينكس هاي مساعد ذكاء مفتاح gemini orus", "#107056", "#E4F3EC"},
        {"offline", "الذكاء بدون إنترنت", "أونلاين أو أوفلاين، فهم الكلام ونماذج المحادثة", "اوفلاين بدون انترنت محلي offline نموذج تنزيل محادثة qwen فهم كلام تحويل تلقائي مقاطعة", "#2F6BD7", "#E6EEFB"},
        {"voice", "الصوت والنطق", "اللغة والسرعة، الأصوات المحلية، شو بينطق التطبيق", "صوت نطق tts سرعة نبرة لغة محرك تنبيهات وضوح تنزيل صوت محلي", "#8A4FD0", "#F0E8FA"},
        {"calls", "الاتصال والمكالمات", "الأذونات وفحص الأوامر", "اتصال مكالمة اتصل اذونات إذن مايك جهات contacts dialer فحص", "#1A8F4C", "#E3F4EA"},
        {"alarm", "المنبه", "مدة الرنين، الصوت، عدم الإزعاج", "منبه رنين alarm", "#E0791B", "#FCEFDD"},
        {"prayer", "الصلاة", "التنبيه، النطق، المدينة", "صلاة اذان prayer مدينة", "#0E8C8C", "#DEF3F3"},
        {"focus", "التركيز والعادات", "وقت الدوام وتذكير العادات", "تركيز دوام عادات تذكير", "#D4503E", "#FBE8E5"},
        {"screen", "وضع الشاشة", "فقاعة فنك فوق التطبيقات", "شاشة فقاعة فنك overlay", "#4E5BD6", "#E8EAFB"},
        {"privacy", "الخصوصية والنسخ الاحتياطي", "قفل التطبيق، نسخة مشفرة", "خصوصية قفل بصمة نسخة احتياطية تصدير استيراد", "#6A4B2F", "#F3EBE3"},
        {"system", "النظام والحالة", "الحالة، البطارية، سجل الأخطاء، الإصدار", "نظام بطارية سجل أخطاء حالة إصدار", "#4A5A52", "#E9EEEB"},
        {"sections", "الأقسام", "شغّل أو طفي أقسام التطبيق", "اقسام تفعيل تعطيل اخفاء تبويبات", "#5A6BD0", "#E9ECFB"}};

    private static final String[][] GROUPS = {
        {"المساعد والصوت", "phoenix", "offline", "voice"},
        {"الجوال والتنبيهات", "calls", "alarm", "prayer"},
        {"الحياة اليومية", "focus", "screen", "sections"},
        {"الأمان والنظام", "privacy", "system"}};

    private String sectionTitle(String key) {
        for (String[] r : SECTIONS) if (r[0].equals(key)) return r[1];
        return "الإعدادات";
    }

    private int sectionIcon(String key) {
        return getResources().getIdentifier("ic_s_" + key, "drawable", getPackageName());
    }

    private String[] sectionRow(String key) {
        for (String[] r : SECTIONS) if (r[0].equals(key)) return r;
        return SECTIONS[0];
    }

    private void buildSettingsHub() {
        final LinearLayout root = page("الإعدادات", "اختر القسم اللي بدك تعدله", true);
        final EditText search = Ui.searchField(this, "ابحث عن قسم... مثل الصوت أو الصلاة");
        LinearLayout.LayoutParams searchLp = new LinearLayout.LayoutParams(-1, -2);
        searchLp.bottomMargin = Ui.dp(this, 6);
        root.addView(search, searchLp);
        LinearLayout.LayoutParams linkLp = new LinearLayout.LayoutParams(-1, -2);
        linkLp.bottomMargin = Ui.dp(this, 4);
        if (secOn("me")) {
            LinearLayout memoryTile = Ui.actionTile(this, R.drawable.ic_nav_memory, "حسابي وذاكرتي", "ملفك الشخصي والذاكرة المحلية والخصوصية", Ui.PRIMARY, Ui.SOFT);
            memoryTile.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { show("mem"); } });
            root.addView(memoryTile, linkLp);
        }
        if (Account.isPublic()) {
            LinearLayout acctTile = Ui.actionTile(this, R.drawable.ic_sec_sync, "تسجيل الدخول وربط المساعد", "سجّل دخول بحسابك واربط جوالك بمساعدك Instinct", Ui.PRIMARY, Ui.SOFT);
            acctTile.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new Intent(MainActivity.this, AccountActivity.class)); } });
            root.addView(acctTile, linkLp);
        }
        { // floating bubble controls moved here from the home status row (home now follows his design)
            boolean bubOn = screenModeOn();
            LinearLayout bubTile = Ui.actionTile(this, R.drawable.ic_s_screen, "الفقاعة العائمة",
                    bubOn ? "مفعّلة: فنك معك بكل تطبيق — اضغط للإيقاف" : "متوقفة: فعّلها ليصير فنك معك بكل تطبيق", Ui.PRIMARY, Ui.SOFT);
            bubTile.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                if (screenModeOn()) disableScreenMode(); else enableScreenMode();
                show("settings");
            } });
            root.addView(bubTile, linkLp);
        }
        final java.util.ArrayList<View[]> groups = new java.util.ArrayList<View[]>();
        for (String[] g : GROUPS) {
            TextView gt = Ui.title(this, g[0], 13, Ui.PRIMARY);
            gt.setPadding(Ui.dp(this, 6), Ui.dp(this, 16), Ui.dp(this, 6), Ui.dp(this, 8));
            root.addView(gt);
            LinearLayout card = Ui.card(this);
            card.setPadding(0, Ui.dp(this, 4), 0, Ui.dp(this, 4));
            for (int k = 1; k < g.length; k++) {
                final String[] r = sectionRow(g[k]);
                if (k > 1) {
                    View div = new View(this);
                    div.setBackgroundColor(Color.rgb(238, 242, 239));
                    LinearLayout.LayoutParams dl = new LinearLayout.LayoutParams(-1, Ui.dp(this, 1));
                    dl.setMargins(Ui.dp(this, 72), 0, Ui.dp(this, 14), 0);
                    div.setTag("div");
                    card.addView(div, dl);
                }
                LinearLayout row = new LinearLayout(this);
                row.setOrientation(LinearLayout.HORIZONTAL);
                row.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
                row.setGravity(Gravity.CENTER_VERTICAL);
                row.setPadding(Ui.dp(this, 14), Ui.dp(this, 12), Ui.dp(this, 10), Ui.dp(this, 12));
                row.setTag(r[1] + " " + r[2] + " " + r[3]);
                FrameLayout tile = new FrameLayout(this);
                tile.setBackground(Ui.rounded(Color.parseColor(r[5]), 14, this));
                android.widget.ImageView ic = Ui.iconView(this, sectionIcon(r[0]), Color.parseColor(r[4]), 23);
                tile.addView(ic, new FrameLayout.LayoutParams(Ui.dp(this, 23), Ui.dp(this, 23), Gravity.CENTER));
                row.addView(tile, new LinearLayout.LayoutParams(Ui.dp(this, 44), Ui.dp(this, 44)));
                LinearLayout tx = new LinearLayout(this);
                tx.setOrientation(LinearLayout.VERTICAL);
                tx.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
                TextView t1 = Ui.title(this, r[1], 15.5f, Ui.TEXT);
                t1.setGravity(Gravity.RIGHT);
                TextView t2 = new TextView(this);
                t2.setText(r[2]); t2.setTextSize(12); t2.setTextColor(Ui.TEXT_DIM);
                t2.setGravity(Gravity.RIGHT); t2.setLineSpacing(Ui.dp(this, 2), 1f);
                tx.addView(t1); tx.addView(t2);
                LinearLayout.LayoutParams txLp = new LinearLayout.LayoutParams(0, -2, 1f);
                txLp.setMargins(Ui.dp(this, 8), 0, Ui.dp(this, 13), 0);
                row.addView(tx, txLp);
                TextView arrow = Ui.title(this, "‹", 27, Color.rgb(154, 169, 161));
                arrow.setGravity(Gravity.CENTER);
                row.addView(arrow, new LinearLayout.LayoutParams(Ui.dp(this, 26), Ui.dp(this, 30)));
                row.setClickable(true);
                row.setFocusable(true);
                row.setForeground(new android.graphics.drawable.RippleDrawable(
                        android.content.res.ColorStateList.valueOf(Color.rgb(220, 240, 229)), null, null));
                row.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                    if ("phoenix".equals(r[0])) { startActivity(new Intent(MainActivity.this, PhoenixActivity.class)); return; }
                    settingsSection = r[0]; show("settings");
                } });
                card.addView(row);
            }
            root.addView(card);
            groups.add(new View[]{gt, card});
        }
        search.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence value, int start, int count, int after) {}
            @Override public void onTextChanged(CharSequence value, int start, int before, int count) {
                String q = value.toString().trim().toLowerCase(new Locale("ar"));
                for (View[] g : groups) {
                    LinearLayout card = (LinearLayout) g[1];
                    boolean any = false;
                    for (int i = 0; i < card.getChildCount(); i++) {
                        View child = card.getChildAt(i);
                        if (!(child.getTag() instanceof String) || "div".equals(child.getTag())) { child.setVisibility(q.length() == 0 ? View.VISIBLE : View.GONE); continue; }
                        boolean hit = q.length() == 0 || ((String) child.getTag()).toLowerCase(new Locale("ar")).contains(q);
                        child.setVisibility(hit ? View.VISIBLE : View.GONE);
                        if (hit) any = true;
                    }
                    g[0].setVisibility(any ? View.VISIBLE : View.GONE);
                    g[1].setVisibility(any ? View.VISIBLE : View.GONE);
                }
            }
            @Override public void afterTextChanged(Editable value) {}
        });
    }

    private View backRow() {
        TextView b = Ui.button(this, "رجوع للإعدادات", false);
        b.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { settingsSection = null; show("settings"); } });
        return b;
    }

    @Override public void onBackPressed() {
        if ("settings".equals(screen) && settingsSection != null) { settingsSection = null; show("settings"); return; }
        super.onBackPressed();
    }

    // permissions that calls and the voice assistant need, in one place
    private View callsCard() {
        LinearLayout c = Ui.card(this);
        c.addView(Ui.title(this, "الأذونات", 17, Ui.PRIMARY_DARK));
        c.addView(Ui.label(this, "كل المكالمات بتتم عن طريق تطبيق الهاتف الرسمي بالنظام، مش من داخل التطبيق."));
        TextView p1 = Ui.button(this, "السماح: الاتصال + جهات الاتصال + المايك", true);
        p1.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            requestPermissions(new String[]{"android.permission.CALL_PHONE", "android.permission.READ_CONTACTS", "android.permission.RECORD_AUDIO"}, 7); } });
        c.addView(p1);
        c.addView(Ui.label(this, "الاتصال بالاسم: مباشرة فقط لما يتطابق الاسم تماماً، وغير هيك إشعار تأكيد (الأكثر أماناً). خيار 'دايماً مباشر' بيتصل بأقرب اسم حتى لو مش مضبوط (ممكن يتصل بالشخص الغلط). لو في اسمين متقاربين بيسأل دايماً."));
        final SharedPreferences cs = getSharedPreferences("settings", MODE_PRIVATE);
        addOptions(c, new String[]{"تأكيد لو مش تام", "دايماً مباشر"}, cs.getBoolean("call_weak_direct", false) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { cs.edit().putBoolean("call_weak_direct", i == 1).apply(); } });
        c.addView(Ui.label(this, "اتصال برقم مش محفوظ بجهات الاتصال (أمر من إنستينكت): الافتراضي إشعار تأكيد. 'مباشر' بيتصل بأي رقم يوصل بالأمر."));
        addOptions(c, new String[]{"تأكيد", "مباشر"}, cs.getBoolean("call_unknown_direct", false) ? 1 : 0,
                new OnPick() { @Override public void pick(int i) { cs.edit().putBoolean("call_unknown_direct", i == 1).apply(); } });
        TextView p2 = Ui.button(this, "إعادة تشغيل شاشة الأذونات الأولى", false);
        p2.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { wizIndex = 0; wizNext(); } });
        c.addView(p2);
        return c;
    }

    // ---------------- share contacts (local .vcf + Android share sheet; nothing is uploaded by the app) ----------------
    private void shareContacts() {
        if (Build.VERSION.SDK_INT >= 23 && checkSelfPermission("android.permission.READ_CONTACTS") != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            Toast.makeText(this, "اسمح بجهات الاتصال أولاً من الزر فوق", Toast.LENGTH_LONG).show();
            requestPermissions(new String[]{"android.permission.READ_CONTACTS"}, 22);
            return;
        }
        new android.app.AlertDialog.Builder(this)
            .setTitle("مشاركة جهات الاتصال")
            .setMessage("بيتحول كل جهات الاتصال لملف على جوالك، وبتفتح قائمة المشاركة وإنت بتختار لمين تبعته (مثلاً واتساب إنستينكت). التطبيق ما بيرفع شي لحاله.")
            .setPositiveButton("تابع", new android.content.DialogInterface.OnClickListener() {
                @Override public void onClick(android.content.DialogInterface d, int w) { exportContacts(); }
            })
            .setNegativeButton("إلغاء", null).show();
    }

    private void exportContacts() {
        Toast.makeText(this, "جاري التجهيز...", Toast.LENGTH_SHORT).show();
        new Thread(new Runnable() { @Override public void run() {
            try {
                StringBuilder keys = new StringBuilder();
                android.database.Cursor c = getContentResolver().query(android.provider.ContactsContract.Contacts.CONTENT_URI,
                    new String[]{android.provider.ContactsContract.Contacts.LOOKUP_KEY}, android.provider.ContactsContract.Contacts.HAS_PHONE_NUMBER + "=1", null, null);
                int n = 0;
                while (c != null && c.moveToNext()) { if (n++ > 0) keys.append(':'); keys.append(c.getString(0)); }
                if (c != null) c.close();
                if (n == 0) { toastUi("ما في جهات اتصال"); return; }
                Uri vu = Uri.withAppendedPath(android.provider.ContactsContract.Contacts.CONTENT_MULTI_VCARD_URI, Uri.encode(keys.toString()));
                java.io.File dir = new java.io.File(getCacheDir(), "share");
                dir.mkdirs();
                java.io.File out = new java.io.File(dir, "contacts.vcf");
                java.io.InputStream in = getContentResolver().openInputStream(vu);
                java.io.FileOutputStream fo = new java.io.FileOutputStream(out);
                byte[] buf = new byte[8192]; int r;
                while ((r = in.read(buf)) != -1) fo.write(buf, 0, r);
                fo.close(); in.close();
                final Uri su = androidx.core.content.FileProvider.getUriForFile(MainActivity.this, "com.instinct.relay.files", out);
                final int count = n;
                runOnUiThread(new Runnable() { @Override public void run() {
                    Intent s = new Intent(Intent.ACTION_SEND);
                    s.setType("text/x-vcard");
                    s.putExtra(Intent.EXTRA_STREAM, su);
                    s.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    startActivity(Intent.createChooser(s, "شارك جهات الاتصال (" + count + ")"));
                } });
            } catch (Exception e) { toastUi("تعذر تجهيز الملف"); }
        } }).start();
    }

    private void toastUi(final String t) {
        runOnUiThread(new Runnable() { @Override public void run() { Toast.makeText(MainActivity.this, t, Toast.LENGTH_LONG).show(); } });
    }

    // ---------------- first-run permission walkthrough ----------------
    private boolean needWizAfterIntro = false;
    private int wizIndex = -1;
    private boolean wizWaiting = false;
    private static final String[] WIZ_TITLES = {"الإشعارات", "الظهور فوق التطبيقات", "شاشة المنبه الكاملة", "جهات الاتصال", "الاتصال الهاتفي", "المايك (هاي فينكس)", "توفير البطارية"};
    private static final String[] WIZ_TEXT = {
        "عشان توصلك تنبيهات وتذكيرات إنستينكت.",
        "عشان فقاعة فنك تطفو فوق أي تطبيق (وضع الشاشة).",
        "عشان لما أدور على جوالك تطلع شاشة المنبه فوق القفل.",
        "عشان أقدر أدور على الاسم (مثل أبو العز) داخل جوالك. الأسماء ما بتطلع من الجهاز أبداً.",
        "عشان أتصل بالرقم اللي بتطلبه مني مباشرة.",
        "عشان أسمعك لما تشغّل نبض بالضغط. المايك ما بيشتغل لحاله ولا بالخلفية، والاستماع الدائم لـ«هاي فينكس» مطفي إلا إذا شغّلته إنت. لما يشتغل بيستخدم خدمة التعرف على الصوت بالجوال (SpeechRecognizer)، وعلى أغلب الجوالات هي Google فممكن الصوت يروح لخوادمها.",
        "عشان الخدمة ما تتوقف بالخلفية وتوصلك الأوامر على طول."};

    private boolean wizGranted(int i) {
        try {
            if (i == 0) return Build.VERSION.SDK_INT < 33 || checkSelfPermission("android.permission.POST_NOTIFICATIONS") == android.content.pm.PackageManager.PERMISSION_GRANTED;
            if (i == 1) return ScreenModeService.canOverlay(this);
            if (i == 2) return Build.VERSION.SDK_INT < 34 || ((android.app.NotificationManager) getSystemService(NOTIFICATION_SERVICE)).canUseFullScreenIntent();
            if (i == 3) return Build.VERSION.SDK_INT < 23 || checkSelfPermission("android.permission.READ_CONTACTS") == android.content.pm.PackageManager.PERMISSION_GRANTED;
            if (i == 4) return Build.VERSION.SDK_INT < 23 || checkSelfPermission("android.permission.CALL_PHONE") == android.content.pm.PackageManager.PERMISSION_GRANTED;
            if (i == 5) return Build.VERSION.SDK_INT < 23 || checkSelfPermission("android.permission.RECORD_AUDIO") == android.content.pm.PackageManager.PERMISSION_GRANTED;
            return ((android.os.PowerManager) getSystemService(POWER_SERVICE)).isIgnoringBatteryOptimizations(getPackageName());
        } catch (Exception e) { return true; }
    }

    private void wizNext() {
        if (isFinishing()) return;
        while (wizIndex >= 0 && wizIndex < WIZ_TITLES.length && wizGranted(wizIndex)) wizIndex++;
        if (wizIndex < 0) return;
        if (wizIndex >= WIZ_TITLES.length) {
            wizIndex = -1;
            getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("wiz_done", true).apply();
            Toast.makeText(this, "تمام، كل شي جاهز", Toast.LENGTH_LONG).show();
            show(screen);
            return;
        }
        final int i = wizIndex;
        new android.app.AlertDialog.Builder(this)
            .setTitle((i + 1) + "/" + WIZ_TITLES.length + "  " + WIZ_TITLES[i])
            .setMessage(WIZ_TEXT[i])
            .setCancelable(false)
            .setPositiveButton("السماح", new android.content.DialogInterface.OnClickListener() {
                @Override public void onClick(android.content.DialogInterface d, int w) { wizAllow(i); }
            })
            .setNegativeButton("تخطي", new android.content.DialogInterface.OnClickListener() {
                @Override public void onClick(android.content.DialogInterface d, int w) { wizIndex++; wizNext(); }
            }).show();
    }

    private void wizAllow(int i) {
        try {
            if (i == 0) requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"}, 21);
            else if (i == 3) requestPermissions(new String[]{"android.permission.READ_CONTACTS"}, 21);
            else if (i == 4) requestPermissions(new String[]{"android.permission.CALL_PHONE"}, 21);
            else if (i == 5) requestPermissions(new String[]{"android.permission.RECORD_AUDIO"}, 21);
            else {
                Intent in;
                if (i == 1) in = new Intent(android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + getPackageName()));
                else if (i == 2) in = new Intent("android.settings.MANAGE_APP_USE_FULL_SCREEN_INTENT", Uri.parse("package:" + getPackageName()));
                else in = new Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + getPackageName()));
                wizWaiting = true;
                startActivity(in);
            }
        } catch (Exception e) { wizWaiting = false; wizIndex++; wizNext(); }
    }

    @Override public void onRequestPermissionsResult(int code, String[] perms, int[] res) {
        super.onRequestPermissionsResult(code, perms, res);
        if (code == 21 && wizIndex >= 0) { wizIndex++; wizNext(); }
        else if (code == 9) { StepTracker.sample(this, true); updateStepsCard(); }
    }

    @Override protected void onResume() {
        super.onResume();
        if (needWizAfterIntro && getSharedPreferences("settings", MODE_PRIVATE).getBoolean("onboarding_done", false)) {
            needWizAfterIntro = false; wizIndex = 0; h.post(new Runnable() { @Override public void run() { wizNext(); } });
        }
        if (wizWaiting) { wizWaiting = false; wizIndex++; h.post(new Runnable() { @Override public void run() { wizNext(); } }); }
        h.postDelayed(refresher, 500);
        PhoenixService.userOpened(this);
        try { if (PhoenixService.wanted(this) && !PhoenixService.running && wizIndex < 0 && !wizWaiting) { Intent pi = new Intent(this, PhoenixService.class); if (Build.VERSION.SDK_INT >= 26) startForegroundService(pi); else startService(pi); } } catch (Throwable t) { PhoenixService.tapNote(this); }
        SharedPreferences sp1 = getSharedPreferences("settings", MODE_PRIVATE);
        if (sp1.getBoolean("screen_mode_pending", false) && ScreenModeService.canOverlay(this)) enableScreenMode();
        if (CrashLog.unseen(this)) { CrashLog.seen(this); showCrashLog(); }
        StepTracker.sample(this, false);
        h.postDelayed(new Runnable() { @Override public void run() { updateStepsCard(); } }, 400);
        if ("home".equals(screen) && prayerCd != null) { h.removeCallbacks(prayerTick); h.postDelayed(prayerTick, 300); }
    }

    private void updateStepsCard() {
        if (stepsSummary == null) return;
        if (!StepTracker.hasSensor(this)) { stepsSummary.setText("الجوال ما عنده حساس عدّ خطوات"); return; }
        if (!StepTracker.permitted(this)) { stepsSummary.setText("اضغط هون واسمح بتتبع النشاط لبدء العد"); return; }
        long st = StepTracker.todaySteps(this);
        stepsSummary.setText(st + " خطوة · " + StepTracker.meters(st) + " متر · " + StepTracker.kcal(this, st) + " سعرة");
    }
    @Override protected void onPause() { super.onPause(); h.removeCallbacks(refresher); h.removeCallbacks(prayerTick); }
    @Override protected void onStop() { super.onStop(); if (!authBusy) leftAt = System.currentTimeMillis(); }
    @Override protected void onStart() {
        super.onStart();
        if (leftAt > 0 && unlockedAt > 0 && System.currentTimeMillis() - leftAt > 30000L && !authBusy) {
            unlockedAt = 0; leftAt = 0; show(screen);
        }
    }
}

