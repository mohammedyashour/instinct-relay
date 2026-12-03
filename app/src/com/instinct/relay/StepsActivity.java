package com.instinct.relay;

import android.content.pm.PackageManager;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

/** Daily steps screen: today's steps, distance and calories from the hardware step counter, plus the last 7 days. */
public class StepsActivity extends android.app.Activity {
    private LinearLayout body;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        ScrollView sv = new ScrollView(this);
        sv.setFillViewport(true);
        body = new LinearLayout(this);
        body.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 20);
        body.setPadding(p, Ui.dp(this, 48), p, p);
        sv.addView(body);
        setContentView(sv);
        if (Build.VERSION.SDK_INT >= 29 && !StepTracker.permitted(this))
            requestPermissions(new String[]{"android.permission.ACTIVITY_RECOGNITION"}, 7);
    }

    @Override protected void onResume() {
        super.onResume();
        StepTracker.sample(this, true);
        body.postDelayed(new Runnable() { @Override public void run() { render(); } }, 300);
    }

    @Override public void onRequestPermissionsResult(int code, String[] perms, int[] grants) {
        super.onRequestPermissionsResult(code, perms, grants);
        if (code == 7 && grants.length > 0 && grants[0] == PackageManager.PERMISSION_GRANTED) { StepTracker.sample(this, true); render(); }
        else if (code == 7) Toast.makeText(this, "بدون إذن تتبع النشاط ما بقدر أعد الخطوات", Toast.LENGTH_LONG).show();
    }

    private void render() {
        body.removeAllViews();
        body.addView(Ui.title(this, "الخطوات", 24, Ui.TEXT));

        if (!StepTracker.hasSensor(this)) {
            LinearLayout c = Ui.card(this);
            c.addView(Ui.title(this, "الجوال ما عنده حساس عدّ خطوات", 16, Ui.DANGER));
            c.addView(Ui.label(this, "الميزة بتعتمد على حساس الحركة المدمج بالجهاز، وهذا الجهاز ما بيوفره."));
            body.addView(c);
            return;
        }
        if (!StepTracker.permitted(this)) {
            LinearLayout c = Ui.card(this);
            c.addView(Ui.title(this, "بدنا إذن تتبع النشاط", 16, Ui.TEXT));
            c.addView(Ui.label(this, "عد الخطوات بيحتاج إذن «النشاط البدني». كل العد بيصير على جوالك، وما بيروح أي رقم لأي جهة."));
            TextView b = Ui.button(this, "السماح بتتبع النشاط", true);
            b.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                if (Build.VERSION.SDK_INT >= 29) requestPermissions(new String[]{"android.permission.ACTIVITY_RECOGNITION"}, 7);
            } });
            c.addView(b);
            body.addView(c);
            return;
        }

        long steps = StepTracker.todaySteps(this);
        LinearLayout c = Ui.card(this);
        TextView big = Ui.title(this, String.valueOf(steps), 44, Ui.PRIMARY);
        big.setGravity(Gravity.CENTER);
        c.addView(big);
        TextView cap = Ui.label(this, "خطوة اليوم");
        cap.setGravity(Gravity.CENTER);
        c.addView(cap);
        long m = StepTracker.meters(steps);
        String dist = m >= 1000 ? String.format(java.util.Locale.ENGLISH, "%.2f كم", m / 1000.0) : m + " متر";
        TextView stats = Ui.title(this, dist + "  ·  " + StepTracker.kcal(this, steps) + " سعرة", 17, Ui.TEXT);
        stats.setGravity(Gravity.CENTER);
        c.addView(stats);
        body.addView(c);

        org.json.JSONArray h = StepTracker.history(this);
        if (h.length() > 0) {
            body.addView(Ui.sectionTitle(this, "آخر ٧ أيام"));
            LinearLayout hc = Ui.card(this);
            for (int i = h.length() - 1; i >= 0; i--) {
                org.json.JSONObject o = h.optJSONObject(i);
                if (o == null) continue;
                long s = o.optLong("s");
                TextView row = Ui.label(this, o.optString("d") + "   —   " + s + " خطوة · " + StepTracker.meters(s) + " متر · " + StepTracker.kcal(this, s) + " سعرة");
                hc.addView(row);
            }
            body.addView(hc);
        }

        TextView note = Ui.label(this, "العداد بيشتغل من حساس الجوال حتى والتطبيق مسكر، وبتحدث الأرقام لما تفتح التطبيق أو فينكس شغال. المسافة والسعرات تقديرية (خطوة ~٧٠ سم، ~٠٫٠٤ سعرة للخطوة).");
        note.setTextColor(Ui.TEXT_DIM);
        body.addView(note);
    }
}
