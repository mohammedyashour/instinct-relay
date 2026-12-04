package com.instinct.relay;

import android.app.Activity;
import android.app.DatePickerDialog;
import android.graphics.Color;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.widget.ArrayAdapter;
import android.widget.AutoCompleteTextView;
import android.widget.DatePicker;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;
import org.json.JSONObject;

import java.util.Calendar;
import java.util.Locale;

/** First-run profile (name, birth date, country), also reachable from the Memory page. Stored encrypted on the phone (SecureStore) and added to the local memory
 *  as pinned items so the offline assistant knows them. Nothing is sent anywhere: the memory sync is pull-only for now. Every field is optional. */
public class ProfileActivity extends Activity {
    static final String[] COUNTRIES = {"فلسطين", "الأردن", "مصر", "السعودية", "الإمارات", "الكويت", "قطر", "البحرين", "عُمان", "اليمن", "العراق", "سوريا", "لبنان",
        "السودان", "ليبيا", "تونس", "الجزائر", "المغرب", "موريتانيا", "الصومال", "تركيا", "ألمانيا", "فرنسا", "بريطانيا", "الولايات المتحدة", "كندا"};
    private EditText name; private AutoCompleteTextView country; private TextView birthBtn;
    private int by = 0, bm = 0, bd = 0;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        ScrollView sv = new ScrollView(this); sv.setBackgroundColor(Ui.BG);
        LinearLayout root = new LinearLayout(this); root.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 20);
        root.setPadding(p, Ui.dp(this, 48), p, p);
        root.addView(Ui.title(this, "عرّفني عليك", 24, Ui.PRIMARY_DARK));
        root.addView(Ui.label(this, "كل الحقول اختيارية. بتنحفظ على جوالك مشفّرة (مفتاح الجهاز)، وبتنضاف لذاكرة الجوال عشان المساعد الأوفلاين يعرفك. ما بتنرسل لأي مكان: مزامنة الذاكرة حالياً سحب فقط من إنستينكت."));
        LinearLayout card = Ui.card(this);
        card.addView(Ui.label(this, "الاسم"));
        name = new EditText(this); name.setSingleLine(true); name.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PERSON_NAME); name.setTextSize(16);
        name.setFilters(new android.text.InputFilter[]{new android.text.InputFilter.LengthFilter(60)});
        card.addView(name);
        card.addView(Ui.label(this, "تاريخ الميلاد"));
        birthBtn = Ui.button(this, "اختر التاريخ", false);
        birthBtn.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { pickDate(); } });
        card.addView(birthBtn);
        card.addView(Ui.label(this, "الدولة"));
        country = new AutoCompleteTextView(this); country.setSingleLine(true); country.setTextSize(16); country.setThreshold(1);
        country.setAdapter(new ArrayAdapter<String>(this, android.R.layout.simple_dropdown_item_1line, COUNTRIES));
        country.setFilters(new android.text.InputFilter[]{new android.text.InputFilter.LengthFilter(40)});
        card.addView(country);
        root.addView(card);
        TextView save = Ui.button(this, "حفظ", true);
        save.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { save(); } });
        root.addView(save);
        TextView skip = Ui.button(this, "تخطي", false);
        skip.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("profile_done", true).apply(); finish(); } });
        root.addView(skip);
        sv.addView(root); Ui.rtl(root); setContentView(sv);
        try { // prefill when editing
            String raw = Store.sp(this).getString("profile", "");
            if (raw.length() > 0) {
                JSONObject o = new JSONObject(SecureStore.dec("profile", raw));
                name.setText(o.optString("n")); country.setText(o.optString("c"));
                String bd0 = o.optString("b");
                if (bd0.matches("\\d{4}-\\d{2}-\\d{2}")) { by = Integer.parseInt(bd0.substring(0, 4)); bm = Integer.parseInt(bd0.substring(5, 7)); bd = Integer.parseInt(bd0.substring(8)); birthBtn.setText(bd0); }
            }
        } catch (Throwable ignored) { }
    }

    private void pickDate() {
        Calendar c = Calendar.getInstance();
        int y = by > 0 ? by : 2000, m = by > 0 ? bm - 1 : 0, d = by > 0 ? bd : 1;
        DatePickerDialog dlg = new DatePickerDialog(this, android.R.style.Theme_Material_Light_Dialog_Alert, new DatePickerDialog.OnDateSetListener() {
            @Override public void onDateSet(DatePicker v, int yy, int mm, int dd) { by = yy; bm = mm + 1; bd = dd; birthBtn.setText(String.format(Locale.ENGLISH, "%04d-%02d-%02d", by, bm, bd)); }
        }, y, m, d);
        dlg.getDatePicker().setMaxDate(c.getTimeInMillis());
        Calendar min = Calendar.getInstance(); min.set(1900, 0, 1); dlg.getDatePicker().setMinDate(min.getTimeInMillis());
        dlg.show();
    }

    private void save() {
        String n = name.getText().toString().trim().replace('\n', ' ');
        String c = country.getText().toString().trim().replace('\n', ' ');
        String bs = by > 0 ? String.format(Locale.ENGLISH, "%04d-%02d-%02d", by, bm, bd) : "";
        try {
            JSONObject o = new JSONObject().put("n", n).put("c", c).put("b", bs);
            Store.sp(this).edit().putString("profile", SecureStore.enc("profile", o.toString())).apply();
        } catch (Throwable e) { Toast.makeText(this, "تعذر التشفير على هالجهاز، ما انحفظ شي", Toast.LENGTH_LONG).show(); return; }
        boolean ok = LocalMemory.putPinned(this, "profile_name", n.length() > 0 ? "اسم المستخدم: " + n : "");
        ok &= LocalMemory.putPinned(this, "profile_birth", bs.length() > 0 ? "تاريخ ميلاد المستخدم: " + bs : "");
        ok &= LocalMemory.putPinned(this, "profile_country", c.length() > 0 ? "دولة المستخدم: " + c : "");
        if (!ok) { Toast.makeText(this, LocalMemory.lastFail.equals("unreadable") ? "الذاكرة المشفّرة غير مقروءة هلأ، جرّب لاحقاً" : "تعذر حفظ الذاكرة مشفّرة", Toast.LENGTH_LONG).show(); return; }
        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("profile_done", true).apply();
        Toast.makeText(this, "انحفظ على جوالك", Toast.LENGTH_SHORT).show();
        finish();
    }
}
