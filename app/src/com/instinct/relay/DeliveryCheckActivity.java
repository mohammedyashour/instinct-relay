package com.instinct.relay;

import android.app.Activity;
import android.content.ComponentName;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.PowerManager;
import android.provider.Settings;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

/** "Make sure commands arrive": the phone vendor often kills a closed app. Opens the right settings pages; changes nothing by itself. */
public class DeliveryCheckActivity extends Activity {
    private TextView batt;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        sv.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 16);
        root.setPadding(p, p * 2, p, p);
        sv.addView(root);
        setContentView(sv);
        root.addView(Ui.title(this, "تأكد إن الأوامر بتوصل", 22, Ui.TEXT));
        root.addView(Ui.label(this, "بعض الجوالات (شاومي، سامسونج، أوبو...) بتوقف التطبيقات المسكّرة لتوفير البطارية، فالأوامر بتتأخر أو ما بتوصل. هالخطوات بتخلّي الأندرويد يخلي التطبيق شغال. ما بنغيّر شي من عندنا، إنت بتقرر بالإعدادات."));
        batt = Ui.label(this, "");
        root.addView(batt);
        TextView bb = Ui.button(this, "1) استثناء التطبيق من توفير البطارية", true);
        bb.setOnClickListener(v -> askBattery());
        root.addView(bb);
        String mf = Build.MANUFACTURER == null ? "" : Build.MANUFACTURER.toLowerCase();
        if (mf.contains("xiaomi") || mf.contains("redmi") || mf.contains("poco")) {
            TextView ab = Ui.button(this, "2) البدء التلقائي (شاومي)", false);
            ab.setOnClickListener(v -> openXiaomi());
            root.addView(ab);
            root.addView(Ui.label(this, "إذا ما انفتحت الصفحة: الإعدادات > التطبيقات > إدارة التطبيقات > Instinct Relay > البدء التلقائي (شغّله) + توفير البطارية > بدون قيود. وبعدين افتح قائمة التطبيقات الأخيرة واقفل بطاقة التطبيق (قفل) عشان ما ينمسح."));
        } else if (mf.contains("samsung")) {
            TextView sb = Ui.button(this, "2) إعدادات بطارية التطبيق (سامسونج)", false);
            sb.setOnClickListener(v -> openBatterySettings());
            root.addView(sb);
            root.addView(Ui.label(this, "تأكد إن Instinct Relay مو ضمن «التطبيقات النائمة» (Sleeping apps) ولا «النائمة بعمق»، وإنه ضمن «التطبيقات اللي ما بتنام أبداً» (Never sleeping apps): الإعدادات > العناية بالجهاز > البطارية > حدود استخدام الخلفية."));
        } else {
            TextView ob = Ui.button(this, "2) إعدادات بطارية الجهاز", false);
            ob.setOnClickListener(v -> openBatterySettings());
            root.addView(ob);
            root.addView(Ui.label(this, "دور بإعدادات البطارية على خيار مثل «بدون قيود» أو «السماح بالنشاط بالخلفية» للتطبيق، وما تسحب التطبيق من قائمة التطبيقات الأخيرة لأن أندرويد بيعتبرها إيقاف إجباري."));
        }
        TextView done = Ui.button(this, "تم", false);
        done.setOnClickListener(v -> finish());
        root.addView(done);
        refresh();
    }

    @Override protected void onResume() { super.onResume(); refresh(); }

    private void refresh() {
        boolean ok = false;
        try { ok = Build.VERSION.SDK_INT < 23 || ((PowerManager) getSystemService(POWER_SERVICE)).isIgnoringBatteryOptimizations(getPackageName()); } catch (Throwable ignored) { }
        batt.setText(ok ? "استثناء البطارية: مفعّل ✓" : "استثناء البطارية: غير مفعّل");
    }

    private void askBattery() {
        try {
            startActivity(new Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + getPackageName())));
        } catch (Throwable e) { openBatterySettings(); }
    }

    private void openBatterySettings() {
        try { startActivity(new Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)); return; } catch (Throwable ignored) { }
        openAppInfo();
    }

    private void openXiaomi() {
        try {
            Intent i = new Intent().setComponent(new ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"));
            startActivity(i);
        } catch (Throwable e) { openAppInfo(); }
    }

    private void openAppInfo() {
        try { startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName()))); }
        catch (Throwable e) { Toast.makeText(this, "افتح إعدادات الجهاز يدوياً", Toast.LENGTH_LONG).show(); }
    }
}
