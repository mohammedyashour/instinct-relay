package com.instinct.relay;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.text.InputType;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;
import com.google.android.material.appbar.MaterialToolbar;
import com.google.android.material.shape.MaterialShapeDrawable;
import com.google.android.material.shape.ShapeAppearanceModel;

// Settings and controls for "Hey Phoenix". Keys are typed here on the phone and kept only in this app's private settings.
public class PhoenixActivity extends Activity {
    private SharedPreferences s;
    private TextView statusLine;
    private boolean askAfterPerm;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        s = getSharedPreferences("settings", MODE_PRIVATE);
        PhoenixService.userOpened(this);
        if (getIntent().getBooleanExtra("auto", false)) {
            if (hasMic()) { startPhoenix(false); finish(); return; }
            requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 7);
        }
        if (getIntent().getBooleanExtra("ask", false)) {
            askAfterPerm = true;
            if (hasMic()) { startPhoenix(true); finish(); return; }
            requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 7);
        }
        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 16);
        root.setPadding(p, Ui.dp(this, 12), p, Ui.dp(this, 28));
        sv.addView(root);
        Ui.rtl(root);

        MaterialToolbar toolbar = new MaterialToolbar(this);
        toolbar.setTitle("نبض (المساعد الصوتي)");
        toolbar.setTitleTextColor(Ui.TEXT);
        toolbar.setTitleTextAppearance(this, com.google.android.material.R.style.TextAppearance_Material3_HeadlineSmall);
        toolbar.setBackgroundColor(Color.TRANSPARENT);
        toolbar.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        toolbar.setNavigationIcon(R.drawable.ic_arrow_back);
        toolbar.setNavigationContentDescription("رجوع");
        toolbar.setNavigationOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { finish(); } });
        root.addView(toolbar, new LinearLayout.LayoutParams(-1, Ui.dp(this, 56)));
        root.addView(Ui.label(this, "قول «هاي فينكس» وبعدها سؤالك، وبجاوبك بصوتي."));

        statusLine = Ui.value(this, "");
        LinearLayout st = Ui.card(this);
        st.addView(statusLine);
        root.addView(st);

        LinearLayout ctl = Ui.card(this);
        ctl.addView(Ui.title(this, "التشغيل", 17, Ui.PRIMARY_DARK));
        ctl.addView(Ui.label(this, "الاستماع الدائم بيستهلك بطارية وبيظهر مؤشر المايك طول ما هو شغال. أندرويد بيسمح يبدأ بس وانت فاتح التطبيق، فبعد إعادة تشغيل الجهاز لازم تفتح هالصفحة وتضغط تشغيل. الاستماع بيستعمل خدمة Google للتعرف على الصوت وبيحتاج إنترنت."));
        TextView on = Ui.button(this, "تشغيل الاستماع (هاي فينكس)", true);
        on.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { askAfterPerm = false; if (!hasMic()) requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 7); else startPhoenix(false); } });
        ctl.addView(on);
        TextView now = Ui.button(this, "اسأل الآن (بدون كلمة التنبيه)", false);
        now.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { askAfterPerm = true; if (!hasMic()) requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 7); else startPhoenix(true); } });
        ctl.addView(now);
        TextView sms = Ui.button(this, "السماح بإرسال الرسائل (SMS) بأمر صوتي", false);
        sms.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { requestPermissions(new String[]{"android.permission.READ_CONTACTS", "android.permission.CALL_PHONE"}, 9); } });
        ctl.addView(sms);
        ctl.addView(Ui.label(this, "بأوامر الصوت بقدر: أتصل بحدا (عبر تطبيق الهاتف الرسمي)، أحط منبه، أفتح تطبيق، أجهّز رسالة واتساب، أو أبعت SMS. للـ SMS بقرألك الرسالة وبسألك، وبعد ما تقول «أرسل» بفتحلك الرسالة جاهزة وإنت بتضغط إرسال."));
        modeStatus = Ui.label(this, "");
        modeStatus.setTextSize(15);
        ctl.addView(modeStatus);
        ctl.addView(Ui.label(this, "فينكس بيحوّل لحاله: أونلاين (Gemini) لما في إنترنت ومفتاح، وأوفلاين (الموديل المحلي) لما ينقطع أو يفشل الأونلاين. ما في شي تختاره."));
        updateModeStatus();
        TextView offChat = Ui.button(this, "محادثة نصية بدون إنترنت", false);
        offChat.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startActivity(new Intent(PhoenixActivity.this, OfflineChatActivity.class)); } });
        ctl.addView(offChat);
        TextView auto = Ui.button(this, "الاستماع الدائم لـ«هاي فينكس»: " + (s.getBoolean("ph_listen", false) ? "شغال" : "مطفي") + " (اضغط للتبديل)", false);
        auto.setOnClickListener(new View.OnClickListener() { @Override public void onClick(final View v) {
            if (s.getBoolean("ph_listen", false)) {
                s.edit().putBoolean("ph_listen", false).apply();
                if (PhoenixService.running) startService(new Intent(PhoenixActivity.this, PhoenixService.class).setAction(PhoenixService.ACT_STOP)); // switching it off really stops it
                ((TextView) v).setText("الاستماع الدائم لـ«هاي فينكس»: مطفي (اضغط للتبديل)");
                return;
            }
            new android.app.AlertDialog.Builder(PhoenixActivity.this).setTitle("الاستماع الدائم")
                .setMessage("لو شغّلته، المايك بيضل شغال وقت الاستماع لكلمة «هاي فينكس». التطبيق بيستخدم خدمة التعرف على الصوت اللي بجوالك (SpeechRecognizer)، وعلى أغلب الجوالات هي خدمة Google وممكن الصوت يروح لخوادم Google. بيستهلك بطارية. الأفضل تضل مطفية وتشغّل نبض بالضغط وقت الحاجة.")
                .setPositiveButton("شغّله", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w) {
                    s.edit().putBoolean("ph_listen", true).apply();
                    ((TextView) v).setText("الاستماع الدائم لـ«هاي فينكس»: شغال (اضغط للتبديل)");
                    PhoenixService.userOpened(PhoenixActivity.this);
                    if (hasMic()) startPhoenix(false);
                } }).setNegativeButton("إلغاء", null).show();
        } });
        ctl.addView(auto);
        TextView txt = Ui.button(this, "إظهار النص على الشاشة: " + (s.getBoolean("ph_text", false) ? "شغال" : "مطفي") + " (اضغط للتبديل)", false);
        txt.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            boolean n = !s.getBoolean("ph_text", false); s.edit().putBoolean("ph_text", n).apply();
            ((TextView) v).setText("إظهار النص على الشاشة: " + (n ? "شغال" : "مطفي") + " (اضغط للتبديل)");
        } });
        ctl.addView(txt);
        ctl.addView(Ui.label(this, "شغال: فينكس بيبدأ لحاله لما تفتح التطبيق، وبعد تشغيل الجهاز، وإذا أندرويد أوقفه. أندرويد 14 بيمنع المايك بالخلفية، فلو رفض بتجيك إشعار بضغطة وحدة."));
        TextView batt = Ui.button(this, "إعفاء من توفير البطارية (مهم عشان ما ينقتل)", false);
        batt.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { askBattery(); } });
        ctl.addView(batt);
        TextView off = Ui.button(this, "إيقاف الاستماع", false);
        off.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { startService(new Intent(PhoenixActivity.this, PhoenixService.class).setAction(PhoenixService.ACT_STOP)); refresh(); } });
        ctl.addView(off);
        ctl.addView(Ui.label(this, "بديل أضمن من الاستماع الدائم: زر «اسأل الآن» بالإشعار، أو أضف مربع «اسأل فينكس» من لوحة الإعدادات السريعة (اسحب من فوق، قلم التعديل)."));
        root.addView(ctl);

        LinearLayout ai = Ui.card(this);
        ai.addView(Ui.title(this, "الذكاء الاصطناعي والصوت", 17, Ui.PRIMARY_DARK));
        ai.addView(Ui.label(this, "مفتاح Gemini API (بتحصل عليه من Google AI Studio). بينحفظ على هالجهاز بس، وما بيروح لأي مكان غير Google. بيشغل الأجوبة وصوت Orus."));
        final EditText key = field(ai, "مفتاح Gemini", SecureStore.getKey(this, "gem_key"), true);
        ai.addView(Ui.label(this, "اختياري: مزود ثاني متوافق مع OpenAI للأجوبة بس (رابط، مفتاح، نموذج). اتركهم فاضيين لاستعمال Gemini."));
        final EditText base = field(ai, "رابط المزود (مثال https://api.openai.com/v1)", s.getString("ai_base", ""), false);
        final EditText akey = field(ai, "مفتاح المزود الثاني", SecureStore.getKey(this, "ai_key"), true);
        final EditText model = field(ai, "اسم النموذج (الافتراضي " + Phoenix.DEFAULT_MODEL + ")", s.getString("ai_model", ""), false);
        ai.addView(Ui.label(this, "نموذج الصوت لـ Orus (اتركه فاضي للتلقائي)"));
        final EditText tm = field(ai, "نموذج TTS", s.getString("gem_tts_model", ""), false);
        TextView save = Ui.button(this, "حفظ", true);
        save.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            SecureStore.putKey(SecureStore.putKey(s.edit(), "gem_key", key.getText().toString()), "ai_key", akey.getText().toString()).putString("ai_base", base.getText().toString().trim())
                .putString("ai_model", model.getText().toString().trim())
                .putString("gem_tts_model", tm.getText().toString().trim()).apply();
            PhoenixScreen.setError(null);
            Toast.makeText(PhoenixActivity.this, "انحفظ", Toast.LENGTH_SHORT).show();
        } });
        ai.addView(save);
        TextView tai = Ui.button(this, "تجربة الذكاء الاصطناعي والصوت", false);
        tai.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { testAi(); } });
        ai.addView(tai);
        TextView orus = Ui.button(this, "الصوت: " + (s.getBoolean("orus_on", true) ? "Orus (إذا في مفتاح)" : "صوت النظام فقط") + " (اضغط للتبديل)", false);
        orus.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            boolean n = !s.getBoolean("orus_on", true); s.edit().putBoolean("orus_on", n).apply();
            ((TextView) v).setText("الصوت: " + (n ? "Orus (إذا في مفتاح)" : "صوت النظام فقط") + " (اضغط للتبديل)");
        } });
        ai.addView(orus);
        ai.addView(Ui.label(this, "ملاحظة خصوصية: كلامك بينرسل لـ Google للتعرف على الصوت، ونص سؤالك بينرسل لمزود الذكاء الاصطناعي. ما في شي بينحفظ عندي."));
        root.addView(ai);
        setContentView(sv);
        refresh();
    }

    private EditText field(LinearLayout parent, String hint, String val, boolean secret) {
        EditText e = new EditText(this);
        e.setHint(hint);
        e.setText(val);
        e.setSingleLine(true);
        e.setTextSize(15);
        e.setTextColor(Ui.TEXT);
        e.setInputType(secret ? (InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD) : (InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_URI));
        MaterialShapeDrawable fieldBg = new MaterialShapeDrawable(
                ShapeAppearanceModel.builder().setAllCornerSizes(Ui.dp(this, 14)).build());
        fieldBg.setFillColor(android.content.res.ColorStateList.valueOf(Color.WHITE));
        fieldBg.setStroke(Ui.dp(this, 1), Ui.BORDER);
        e.setBackground(fieldBg);
        e.setPadding(Ui.dp(this, 14), Ui.dp(this, 12), Ui.dp(this, 14), Ui.dp(this, 12));
        e.setTextDirection(View.TEXT_DIRECTION_LTR);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2);
        lp.setMargins(0, 0, 0, Ui.dp(this, 10));
        parent.addView(e, lp);
        return e;
    }

    private void askBattery() {
        try {
            if (((android.os.PowerManager) getSystemService(POWER_SERVICE)).isIgnoringBatteryOptimizations(getPackageName())) { Toast.makeText(this, "الإعفاء مفعّل أصلاً", Toast.LENGTH_SHORT).show(); return; }
            startActivity(new Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, android.net.Uri.parse("package:" + getPackageName())));
        } catch (Exception e) { try { startActivity(new Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)); } catch (Exception ignored) {} }
    }

    private boolean hasMic() { return Build.VERSION.SDK_INT < 23 || checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED; }

    private void startPhoenix(boolean ask) {
        Intent i = new Intent(this, PhoenixService.class);
        if (ask) i.setAction(PhoenixService.ACT_ASK);
        try { if (Build.VERSION.SDK_INT >= 26) startForegroundService(i); else startService(i); } catch (Exception e) { Toast.makeText(this, "تعذر التشغيل: " + e.getClass().getSimpleName(), Toast.LENGTH_LONG).show(); }
        if (statusLine != null) statusLine.postDelayed(new Runnable() { @Override public void run() { refresh(); } }, 1200);
    }

    @Override public void onRequestPermissionsResult(int rc, String[] p, int[] g) {
        if (rc == 7 && g.length > 0 && g[0] == PackageManager.PERMISSION_GRANTED) {
            startPhoenix(askAfterPerm);
            if (getIntent().getBooleanExtra("ask", false)) finish();
        } else Toast.makeText(this, "بدون إذن المايك ما بقدر أسمعك", Toast.LENGTH_LONG).show();
    }

    private void testAi() {
        final Context c = getApplicationContext();
        s.edit().putString("ph_status", "جاري التجربة...").apply(); refresh();
        new Thread(new Runnable() { @Override public void run() {
            String ans;
            try { ans = Phoenix.ask(c, new java.util.ArrayList<String[]>(), "قول مرحبا بجملة وحدة قصيرة"); }
            catch (Throwable e) { s.edit().putString("ph_status", "فشل الذكاء الاصطناعي: " + String.valueOf(e.getMessage()).replaceAll("key=[^&\\s]+", "")).apply(); runOnUiThread(new Runnable() { @Override public void run() { refresh(); } }); return; }
            s.edit().putString("ph_status", "الذكاء الاصطناعي اشتغل: " + ans).apply();
            PollService.executeSay(c, ans);
            runOnUiThread(new Runnable() { @Override public void run() { refresh(); } });
        } }).start();
    }

    private void refresh() {
        if (statusLine == null) return;
        statusLine.setText("الحالة: " + (PhoenixService.running ? "الاستماع شغال" : "مطفي") + "\n" + s.getString("ph_status", "لا شيء بعد")
            + "\nآخر صوت: " + s.getString("speech_status", "لا شيء بعد")
            + (s.getString("gem_tts_ok", "").length() > 0 ? "\nنموذج الصوت الشغال: " + s.getString("gem_tts_ok", "") : ""));
    }

    private TextView modeStatus;
    private final android.os.Handler modeH = new android.os.Handler(android.os.Looper.getMainLooper());
    private final Runnable modeTick = new Runnable() { @Override public void run() { updateModeStatus(); modeH.postDelayed(this, 4000L); } };
    private void updateModeStatus() {
        if (modeStatus == null) return;
        String t;
        if (OfflineAi.offlineMode(this)) t = "الحالة الحالية: أوفلاين 🛡 (مثبّت من إعدادات الذكاء، ما بيطلع شي من الجوال)";
        else if (OfflineVoice.online(this) && Phoenix.key(this).length() >= 10) t = "الحالة الحالية: أونلاين ☁️ (Gemini)";
        else if (OfflineAi.ready(this)) t = "الحالة الحالية: أوفلاين 🛡 (تلقائي، " + (OfflineVoice.online(this) ? "ما في مفتاح Gemini" : "ما في إنترنت") + ")";
        else t = "الحالة الحالية: " + (OfflineVoice.online(this) ? "أونلاين بدون مفتاح Gemini" : "ما في إنترنت") + " ولا في نماذج أوفلاين منزّلة، نزّلها من نظام الذكاء";
        modeStatus.setText(t);
    }
    @Override protected void onPause() { super.onPause(); modeH.removeCallbacks(modeTick); }
    @Override protected void onResume() {
        super.onResume(); refresh(); modeH.removeCallbacks(modeTick); modeH.post(modeTick);
        if (!getIntent().getBooleanExtra("auto", false) && PhoenixService.wanted(this) && !PhoenixService.running) startPhoenix(false); // visible, so Android allows the microphone service
    }
}

