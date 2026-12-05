package com.instinct.relay;

import android.app.Activity;
import android.content.Context;
import android.graphics.Color;
import android.graphics.Typeface;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.GridLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Random;

/** Challenges that must be solved to stop the Fajr alarm: math, shake, phrase, steps, number sequence. Plain views, no permission. */
final class AlarmChallenge {
    private AlarmChallenge() {}
    private static final Random R = new Random();

    interface Done { void solved(); }

    static int lvl(String level) { return "hard".equals(level) ? 2 : "medium".equals(level) ? 1 : 0; }

    private static TextView text(Context c, String t, int sp, boolean bold) {
        TextView v = new TextView(c);
        v.setText(t); v.setTextSize(sp); v.setTextColor(Color.rgb(214, 249, 232)); v.setGravity(Gravity.CENTER);
        if (bold) v.setTypeface(Typeface.DEFAULT_BOLD);
        return v;
    }

    private static Button button(Context c, String t) {
        Button b = new Button(c);
        b.setText(t); b.setTextSize(18); b.setTypeface(Typeface.DEFAULT_BOLD); b.setTextColor(Color.rgb(7, 57, 48));
        b.setBackground(Ui.rounded(Color.WHITE, 24, c));
        return b;
    }

    static View build(final Activity a, String kind, String level, final Done done) {
        final int L = lvl(level);
        switch (kind) {
            case "math": return math(a, L, done);
            case "shake": return motion(a, "shake", L, done);
            case "steps": return motion(a, "steps", L, done);
            case "phrase": return phrase(a, L, done);
            case "sequence": return sequence(a, L, done);
            default: return null;
        }
    }

    /** A clearly visible input box (the plain EditText has an invisible underline on the dark alarm page). */
    private static void styleInput(final Activity a, final EditText in, String hint) {
        in.setHint(hint); in.setHintTextColor(Color.argb(150, 214, 249, 232));
        in.setBackground(Ui.rounded(0x33FFFFFF, 18, a));
        in.setPadding(Ui.dp(a, 14), Ui.dp(a, 12), Ui.dp(a, 14), Ui.dp(a, 12));
        in.setSingleLine(true);
        in.setFocusable(true); in.setFocusableInTouchMode(true);
    }

    /** Own on-screen number pad: works on the lock screen even where the phone's keyboard refuses to show. */
    private static View keypad(final Activity a, final EditText in) {
        GridLayout g = new GridLayout(a);
        g.setColumnCount(3);
        String[] keys = {"1", "2", "3", "4", "5", "6", "7", "8", "9", "-", "0", "⌫"};
        for (final String k : keys) {
            Button b = button(a, k);
            b.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                String t = in.getText().toString();
                if ("⌫".equals(k)) { if (t.length() > 0) t = t.substring(0, t.length() - 1); }
                else if ("-".equals(k)) { t = t.startsWith("-") ? t.substring(1) : "-" + t; }
                else if (t.length() < 6) t = t + k;
                in.setText(t); in.setSelection(t.length());
            } });
            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = Ui.dp(a, 84); lp.height = Ui.dp(a, 52); lp.setMargins(Ui.dp(a, 5), Ui.dp(a, 4), Ui.dp(a, 5), Ui.dp(a, 4));
            g.addView(b, lp);
        }
        return g;
    }

    // ---- math ----
    private static View math(final Activity a, final int L, final Done done) {
        final int total = 2 + L; // 2, 3 or 4 problems
        final LinearLayout box = new LinearLayout(a);
        box.setOrientation(LinearLayout.VERTICAL); box.setGravity(Gravity.CENTER);
        final TextView prog = text(a, "", 14, false), q = text(a, "", 34, true);
        final EditText in = new EditText(a);
        in.setInputType(InputType.TYPE_CLASS_NUMBER | InputType.TYPE_NUMBER_FLAG_SIGNED);
        in.setTextSize(28); in.setGravity(Gravity.CENTER); in.setTextColor(Color.WHITE); in.setLayoutDirection(View.LAYOUT_DIRECTION_LTR);
        styleInput(a, in, "اكتب الجواب هنا");
        in.setShowSoftInputOnFocus(false); // the number pad below is the keyboard
        final Button ok = button(a, "تأكيد");
        final int[] state = {0, 0}; // solved, answer
        final Runnable next = new Runnable() { @Override public void run() {
            int x, y, ans; String sym;
            if (L == 0) { x = 10 + R.nextInt(40); y = 10 + R.nextInt(40); ans = x + y; sym = "+"; }
            else if (L == 1) { x = 3 + R.nextInt(10); y = 3 + R.nextInt(10); ans = x * y; sym = "×"; }
            else { x = 12 + R.nextInt(18); y = 6 + R.nextInt(14); ans = x * y; sym = "×"; }
            state[1] = ans;
            q.setText(x + " " + sym + " " + y + " = ؟");
            prog.setText("حلّ " + total + " مسائل لإيقاف المنبه (" + state[0] + "/" + total + ")");
            in.setText("");
        } };
        ok.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            String t = in.getText().toString().trim();
            if (t.equals(String.valueOf(state[1]))) { state[0]++; if (state[0] >= total) { done.solved(); return; } }
            else q.setTextColor(Color.rgb(255, 160, 160));
            next.run();
            q.setTextColor(Color.rgb(214, 249, 232));
        } });
        box.addView(prog); box.addView(q); box.addView(in, new LinearLayout.LayoutParams(-1, -2)); box.addView(keypad(a, in)); box.addView(ok, new LinearLayout.LayoutParams(-1, Ui.dp(a, 60)));
        next.run();
        return box;
    }

    // ---- shake / steps ----
    private static View motion(final Activity a, final String kind, final int L, final Done done) {
        final SensorManager sm = (SensorManager) a.getSystemService(Context.SENSOR_SERVICE);
        Sensor det = "steps".equals(kind) && StepTracker.permitted(a) ? sm.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR) : null;
        final boolean steps = det != null;
        final int target = steps ? new int[]{20, 50, 100}[L] : new int[]{15, 30, 50}[L];
        final LinearLayout box = new LinearLayout(a);
        box.setOrientation(LinearLayout.VERTICAL); box.setGravity(Gravity.CENTER);
        final TextView title = text(a, steps ? "امشِ " + target + " خطوة لإيقاف المنبه" : "هزّ الجوال " + target + " مرة لإيقاف المنبه", 20, true);
        final TextView prog = text(a, "0 / " + target, 44, true);
        box.addView(title); box.addView(prog);
        if ("steps".equals(kind) && !steps) box.addView(text(a, "عدّاد الخطوات غير مفعّل، صار التحدي هزّ الجوال.", 13, false));
        final int[] n = {0};
        final long[] last = {0};
        final Sensor use = steps ? det : sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER);
        final SensorEventListener ls = new SensorEventListener() {
            @Override public void onSensorChanged(SensorEvent e) {
                if (steps) n[0]++;
                else {
                    double g = Math.sqrt(e.values[0] * e.values[0] + e.values[1] * e.values[1] + e.values[2] * e.values[2]) / 9.81;
                    long now = System.currentTimeMillis();
                    if (g > 2.4 && now - last[0] > 300) { last[0] = now; n[0]++; }
                }
                prog.setText(Math.min(n[0], target) + " / " + target);
                if (n[0] >= target) { sm.unregisterListener(this); done.solved(); }
            }
            @Override public void onAccuracyChanged(Sensor s, int acc) {}
        };
        if (use != null) {
            sm.registerListener(ls, use, steps ? SensorManager.SENSOR_DELAY_NORMAL : SensorManager.SENSOR_DELAY_GAME);
            box.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() {
                @Override public void onViewAttachedToWindow(View v) {}
                @Override public void onViewDetachedFromWindow(View v) { sm.unregisterListener(ls); }
            });
        } else box.addView(text(a, "الجوال بدون حسّاس حركة. استخدم الإيقاف الطارئ بعد 10 دقائق.", 13, false));
        return box;
    }

    // ---- phrase ----
    private static View phrase(final Activity a, int L, final Done done) {
        final String[] ph = {"الصلاة خير من النوم", "أصبحنا وأصبح الملك لله والحمد لله", "اللهم بك أصبحنا وبك أمسينا وبك نحيا وبك نموت وإليك النشور"};
        final String target = ph[L];
        final LinearLayout box = new LinearLayout(a);
        box.setOrientation(LinearLayout.VERTICAL); box.setGravity(Gravity.CENTER);
        box.addView(text(a, "اكتب العبارة التالية لإيقاف المنبه", 15, false));
        box.addView(text(a, target, 22, true));
        final EditText in = new EditText(a);
        in.setTextSize(20); in.setTextColor(Color.WHITE); in.setGravity(Gravity.CENTER);
        in.setInputType(InputType.TYPE_CLASS_TEXT);
        styleInput(a, in, "اكتب العبارة هنا");
        in.post(new Runnable() { @Override public void run() {
            try { in.requestFocus(); ((android.view.inputmethod.InputMethodManager) a.getSystemService(Context.INPUT_METHOD_SERVICE)).showSoftInput(in, 0); } catch (Throwable ignored) {}
        } });
        final Button ok = button(a, "تأكيد");
        ok.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            if (norm(in.getText().toString()).equals(norm(target))) done.solved(); else in.setError("غير مطابق، حاول مرة ثانية");
        } });
        box.addView(in, new LinearLayout.LayoutParams(-1, -2)); box.addView(ok, new LinearLayout.LayoutParams(-1, Ui.dp(a, 60)));
        return box;
    }

    private static String norm(String s) {
        return s.replaceAll("[\\u064B-\\u0652\\u0640]", "").replaceAll("[أإآ]", "ا").replaceAll("ى", "ي").replaceAll("ة", "ه").replaceAll("\\s+", " ").trim();
    }

    // ---- number sequence ----
    private static View sequence(final Activity a, int L, final Done done) {
        final int n = new int[]{6, 9, 12}[L];
        final LinearLayout box = new LinearLayout(a);
        box.setOrientation(LinearLayout.VERTICAL); box.setGravity(Gravity.CENTER);
        final TextView prog = text(a, "اضغط الأرقام بالترتيب من 1 إلى " + n, 18, true);
        box.addView(prog);
        final GridLayout g = new GridLayout(a);
        g.setColumnCount(3);
        final int[] want = {1};
        ArrayList<Integer> nums = new ArrayList<Integer>();
        for (int i = 1; i <= n; i++) nums.add(i);
        Collections.shuffle(nums);
        for (final int v : nums) {
            Button b = button(a, String.valueOf(v));
            b.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View x) {
                if (v == want[0]) { x.setEnabled(false); x.setAlpha(0.3f); want[0]++; prog.setText("التالي: " + Math.min(want[0], n)); if (want[0] > n) done.solved(); }
                else { want[0] = 1; prog.setText("غلط، ابدأ من 1"); for (int k = 0; k < g.getChildCount(); k++) { g.getChildAt(k).setEnabled(true); g.getChildAt(k).setAlpha(1f); } }
            } });
            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = Ui.dp(a, 84); lp.height = Ui.dp(a, 64); lp.setMargins(Ui.dp(a, 6), Ui.dp(a, 6), Ui.dp(a, 6), Ui.dp(a, 6));
            g.addView(b, lp);
        }
        box.addView(g);
        return box;
    }
}
