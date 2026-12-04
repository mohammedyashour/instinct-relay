package com.instinct.relay;

import android.app.Activity;
import android.app.DatePickerDialog;
import android.graphics.Color;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.DatePicker;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import org.json.JSONObject;

import java.util.Locale;

/** Account setup right after the intro pages: page 1 collects the personal data (name, birth date, country - saved encrypted on the
 *  phone and pinned into the local model memory), page 2 shows the link with Instinct and how pairing evolves later (per-user QR). */
public class SetupActivity extends Activity {
    private FrameLayout frame;
    private EditText name, country;
    private TextView birthBtn;
    private int by = -1, bm, bd;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);
        frame = new FrameLayout(this);
        root.addView(frame, new LinearLayout.LayoutParams(-1, -1));
        Ui.rtl(root);
        setContentView(root);
        showData();
    }

    private View wrap(LinearLayout col) {
        ScrollView sv = new ScrollView(this);
        col.setPadding(Ui.dp(this, 22), Ui.dp(this, 52), Ui.dp(this, 22), Ui.dp(this, 28));
        sv.addView(col);
        return sv;
    }

    private void showData() {
        final LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        col.addView(Ui.title(this, "إعداد حسابك", 26, Ui.TEXT));
        TextView s = Ui.label(this, "خطوة 1 من 2 — بياناتك. بتنحفظ مشفرة على جوالك بس، وبتساعد الذكاء المحلي يعرفك. كلها اختيارية.");
        s.setPadding(0, Ui.dp(this, 6), 0, Ui.dp(this, 14));
        col.addView(s);
        LinearLayout card = Ui.card(this);
        name = new EditText(this); name.setHint("الاسم"); name.setTextSize(16);
        name.setLayoutDirection(View.LAYOUT_DIRECTION_RTL); name.setGravity(Gravity.RIGHT);
        card.addView(name);
        birthBtn = Ui.button(this, "تاريخ الميلاد (اختياري)", false);
        birthBtn.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { pickDate(); } });
        card.addView(birthBtn);
        country = new EditText(this); country.setHint("الدولة"); country.setTextSize(16);
        country.setLayoutDirection(View.LAYOUT_DIRECTION_RTL); country.setGravity(Gravity.RIGHT);
        card.addView(country);
        col.addView(card);
        TextView next = Ui.button(this, "حفظ ومتابعة", true);
        next.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { if (saveProfile()) showLink(); } });
        LinearLayout.LayoutParams nlp = new LinearLayout.LayoutParams(-1, -2);
        nlp.topMargin = Ui.dp(this, 16);
        col.addView(next, nlp);
        TextView skip = Ui.button(this, "تخطي هلأ", false);
        skip.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { showLink(); } });
        col.addView(skip);
        frame.removeAllViews();
        frame.addView(wrap(col));
    }

    private void pickDate() {
        DatePickerDialog d = new DatePickerDialog(this, new DatePickerDialog.OnDateSetListener() {
            @Override public void onDateSet(DatePicker v, int yy, int mm, int dd) { by = yy; bm = mm + 1; bd = dd; birthBtn.setText(String.format(Locale.ENGLISH, "%04d-%02d-%02d", by, bm, bd)); }
        }, 2000, 0, 1);
        d.show();
    }

    private boolean saveProfile() {
        String n = name.getText().toString().trim().replace('\n', ' ');
        String c = country.getText().toString().trim().replace('\n', ' ');
        String bs = by > 0 ? String.format(Locale.ENGLISH, "%04d-%02d-%02d", by, bm, bd) : "";
        try {
            JSONObject o = new JSONObject().put("n", n).put("c", c).put("b", bs);
            Store.sp(this).edit().putString("profile", SecureStore.enc("profile", o.toString())).apply();
        } catch (Throwable e) { Toast.makeText(this, "تعذر التشفير على هالجهاز، ما انحفظ شي", Toast.LENGTH_LONG).show(); return false; }
        boolean ok = LocalMemory.putPinned(this, "profile_name", n.length() > 0 ? "اسم المستخدم: " + n : "");
        ok &= LocalMemory.putPinned(this, "profile_birth", bs.length() > 0 ? "تاريخ ميلاد المستخدم: " + bs : "");
        ok &= LocalMemory.putPinned(this, "profile_country", c.length() > 0 ? "دولة المستخدم: " + c : "");
        if (!ok) { Toast.makeText(this, "unreadable".equals(LocalMemory.lastFail) ? "الذاكرة المشفّرة غير مقروءة هلأ، جرّب لاحقاً" : "تعذر حفظ الذاكرة مشفّرة", Toast.LENGTH_LONG).show(); return false; }
        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("profile_done", true).apply();
        return true;
    }

    private void showLink() {
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        col.addView(Ui.title(this, "الربط مع إنستينكت", 26, Ui.TEXT));
        TextView s = Ui.label(this, "خطوة 2 من 2 — الربط.");
        s.setPadding(0, Ui.dp(this, 6), 0, Ui.dp(this, 14));
        col.addView(s);
        LinearLayout card = Ui.card(this);
        long ok = getSharedPreferences("relay", MODE_PRIVATE).getLong("last_ok", 0);
        String err = getSharedPreferences("relay", MODE_PRIVATE).getString("last_error", "");
        if (ok > 0) {
            String when = android.text.format.DateFormat.format("d/M HH:mm", new java.util.Date(ok)).toString();
            card.addView(Ui.title(this, "الجوال مربوط ✓", 18, Ui.PRIMARY_DARK));
            card.addView(Ui.label(this, "آخر اتصال ناجح: " + when + ". الأوامر والتذكيرات والمحادثة بتوصل عن طريق هالربط."));
        } else {
            card.addView(Ui.title(this, "لسا ما تم أول اتصال", 18, Ui.TEXT));
            card.addView(Ui.label(this, "التطبيق بيجرب يربط لحاله كل شوي. تأكد من الإنترنت ومن استثناء البطارية (بالإعدادات)، وما عليك شي تاني." + (err.length() > 0 ? "" : "")));
        }
        card.addView(Ui.label(this, "هلأ الربط مدمج بالتطبيق. لاحقاً بينضاف ربط شخصي بكود QR لكل مستخدم، ومعه المزامنة الثنائية للذاكرة. كل بياناتك بتضل على جوالك."));
        col.addView(card);
        TextView start = Ui.button(this, "ابدأ", true);
        start.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { finish(); } });
        LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(-1, -2);
        slp.topMargin = Ui.dp(this, 16);
        col.addView(start, slp);
        frame.removeAllViews();
        frame.addView(wrap(col));
    }
}
