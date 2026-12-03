package com.instinct.relay;

import android.app.Activity;
import android.app.AlertDialog;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.StatFs;
import android.view.Gravity;
import android.view.View;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.io.File;

// Models page: tabs by model type (chat, voices, speech recognition, images). Downloads only on an explicit tap, size shown first,
// pinned SHA-256 check (in OfflineAi / OfflineVoice). Sizes and licenses are the real ones recorded for each model, never placeholders.
public class ModelsActivity extends Activity {
    private int tab = 0;
    private LinearLayout body, tabs, storage;
    private final Handler h = new Handler(Looper.getMainLooper());
    private final Runnable tick = new Runnable() { @Override public void run() {
        if (isFinishing()) return;
        if (OfflineAi.busyId.length() > 0 || OfflineVoice.busyId.length() > 0) refresh();
        h.postDelayed(this, 1000);
    } };

    private static String license(String id) {
        switch (id) {
            case "asr": return "Moonshine Community (غير تجاري)";
            case "llm05": case "llm15": case "smol360": case "nabra": return "Apache-2.0";
            case "gemma270": case "gemma1b": return "Gemma Terms";
            case "supertonic3": return "MIT";
            case "miro": return "CC BY-NC-ND 4.0";
            default: return "غير واضحة";
        }
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        sv.setFillViewport(true);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 16);
        // header
        LinearLayout head = new LinearLayout(this);
        head.setOrientation(LinearLayout.VERTICAL);
        GradientDrawable g = new GradientDrawable(GradientDrawable.Orientation.TL_BR, new int[]{Ui.PRIMARY_DARK, Ui.PRIMARY});
        g.setCornerRadii(new float[]{0, 0, 0, 0, Ui.dp(this, 28), Ui.dp(this, 28), Ui.dp(this, 28), Ui.dp(this, 28)});
        head.setBackground(g);
        head.setPadding(p, Ui.dp(this, 36), p, p);
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL); row.setGravity(Gravity.CENTER_VERTICAL);
        LinearLayout tt = new LinearLayout(this); tt.setOrientation(LinearLayout.VERTICAL);
        tt.addView(Ui.title(this, "النماذج", 24, Color.WHITE));
        TextView sub = Ui.label(this, "تنزيل عند الطلب. بعدها بتشتغل بدون إنترنت"); sub.setTextColor(Color.rgb(205, 232, 220)); tt.addView(sub);
        row.addView(tt, new LinearLayout.LayoutParams(0, -2, 1));
        TextView back = Ui.button(this, "رجوع", false);
        back.setLayoutParams(new LinearLayout.LayoutParams(Ui.dp(this, 90), -2));
        back.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { finish(); } });
        row.addView(back);
        head.addView(row);
        storage = new LinearLayout(this); storage.setOrientation(LinearLayout.VERTICAL);
        storage.setBackground(Ui.rounded(Color.argb(40, 255, 255, 255), 16, this));
        storage.setPadding(p, Ui.dp(this, 10), p, Ui.dp(this, 4));
        head.addView(storage);
        root.addView(head);
        HorizontalScrollView hs = new HorizontalScrollView(this);
        hs.setHorizontalScrollBarEnabled(false);
        tabs = new LinearLayout(this); tabs.setOrientation(LinearLayout.HORIZONTAL);
        tabs.setPadding(p, p, p, Ui.dp(this, 4));
        hs.addView(tabs);
        root.addView(hs);
        body = new LinearLayout(this); body.setOrientation(LinearLayout.VERTICAL); body.setPadding(p, Ui.dp(this, 8), p, p);
        root.addView(body);
        sv.addView(root);
        Ui.rtl(root);
        setContentView(sv);
        refresh();
    }
    @Override protected void onResume() { super.onResume(); h.postDelayed(tick, 1000); refresh(); }
    @Override protected void onPause() { super.onPause(); h.removeCallbacks(tick); }

    private static long size(File f) {
        if (f == null || !f.exists()) return 0;
        if (f.isFile()) return f.length();
        long s = 0; File[] k = f.listFiles(); if (k != null) for (File x : k) s += size(x); return s;
    }

    private int countOf(int t) { return t == 0 ? llms().length : t == 1 ? OfflineVoice.MODELS.length : t == 2 ? 1 : 0; }
    private OfflineAi.M[] llms() { java.util.ArrayList<OfflineAi.M> l = new java.util.ArrayList<>(); for (OfflineAi.M m : OfflineAi.MODELS) if (m.kind.equals("gguf")) l.add(m); return l.toArray(new OfflineAi.M[0]); }

    private void refresh() {
        final String[] names = {"المحادثة", "الأصوات", "التعرف على الكلام", "الصور والرؤية"};
        tabs.removeAllViews(); body.removeAllViews(); storage.removeAllViews();
        long used = size(OfflineAi.root(this)) + size(OfflineVoice.root(this));
        long free = new StatFs(getFilesDir().getAbsolutePath()).getAvailableBytes();
        storage.addView(tinted(String.format(java.util.Locale.US, "حجم النماذج على الجوال: %.1f ميغا · المساحة الفاضية: %.1f جيجا", used / 1e6, free / 1e9)));
        for (int i = 0; i < 4; i++) {
            final int ix = i;
            boolean on = i == tab;
            TextView c = new TextView(this);
            c.setText(names[i] + (i < 3 ? "  " + countOf(i) : ""));
            c.setTextSize(14); c.setGravity(Gravity.CENTER);
            c.setTextColor(on ? Color.WHITE : Ui.PRIMARY_DARK);
            c.setBackground(Ui.rounded(on ? Ui.PRIMARY : Color.WHITE, 22, this));
            c.setPadding(Ui.dp(this, 16), Ui.dp(this, 10), Ui.dp(this, 16), Ui.dp(this, 10));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-2, -2); lp.setMargins(Ui.dp(this, 4), 0, Ui.dp(this, 4), 0);
            c.setLayoutParams(lp);
            c.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { tab = ix; refresh(); } });
            tabs.addView(c);
        }
        if (tab == 0) for (OfflineAi.M m : llms()) body.addView(aiCard(m));
        else if (tab == 1) for (OfflineVoice.M m : OfflineVoice.MODELS) body.addView(voiceCard(m));
        else if (tab == 2) body.addView(aiCard(OfflineAi.byId("asr")));
        else {
            LinearLayout c = Ui.card(this); c.setGravity(Gravity.CENTER_HORIZONTAL);
            c.addView(Ui.title(this, "الصور والرؤية: قريباً", 18, Ui.PRIMARY_DARK));
            c.addView(Ui.label(this, "لما نضيف نماذج الصور بتظهر هون بنفس الطريقة: الحجم والترخيص والحالة، وبتنزل بس لما تطلب. حالياً ما في نماذج صور ولا شي بينزل."));
            body.addView(c);
        }
        LinearLayout note = Ui.card(this);
        note.addView(Ui.label(this, "التنزيل بيحتاج إنترنت مرة وحدة، وما بيبدأ إلا لما تضغط. أوضاع الأوفلاين ما بتتحول للأونلاين أبداً: إذا مسحت نموذج بتحتاج تنزله أو تختار غيره."));
        body.addView(note);
        Ui.rtl(body); Ui.rtl(tabs);
    }

    private TextView tinted(String t) { TextView v = Ui.label(this, t); v.setTextColor(Color.WHITE); return v; }

    private TextView tag(String t) {
        TextView v = new TextView(this); v.setText(t); v.setTextSize(12); v.setTextColor(Ui.PRIMARY_DARK);
        v.setBackground(Ui.rounded(Ui.SOFT, 12, this));
        v.setPadding(Ui.dp(this, 10), Ui.dp(this, 4), Ui.dp(this, 10), Ui.dp(this, 4));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-2, -2); lp.setMargins(Ui.dp(this, 4), 0, Ui.dp(this, 4), 0);
        v.setLayoutParams(lp);
        return v;
    }

    private LinearLayout card(String title, String desc, String lic, int mb, String status) {
        LinearLayout c = Ui.card(this);
        c.addView(Ui.title(this, title, 16, Ui.PRIMARY_DARK));
        c.addView(Ui.label(this, desc));
        HorizontalScrollView hs = new HorizontalScrollView(this); hs.setHorizontalScrollBarEnabled(false);
        LinearLayout t = new LinearLayout(this); t.setOrientation(LinearLayout.HORIZONTAL);
        t.addView(tag("~" + mb + " MB")); t.addView(tag("الترخيص: " + lic)); t.addView(tag(status));
        hs.addView(t); Ui.rtl(t); c.addView(hs);
        return c;
    }

    private void bar(LinearLayout c, int pct, String label) {
        android.widget.ProgressBar pb = new android.widget.ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal);
        pb.setMax(100); pb.setProgress(pct);
        pb.setProgressTintList(android.content.res.ColorStateList.valueOf(Ui.PRIMARY));
        c.addView(pb, new LinearLayout.LayoutParams(-1, Ui.dp(this, 10)));
        c.addView(Ui.label(this, label));
    }

    private void confirmDelete(String name, final Runnable doIt, String extra) {
        new AlertDialog.Builder(this).setTitle("حذف " + name + "؟")
            .setMessage("بينحذف من الجوال، وبتقدر تنزله من جديد لما بدك. " + extra)
            .setPositiveButton("حذف", new android.content.DialogInterface.OnClickListener() { @Override public void onClick(android.content.DialogInterface d, int w) { doIt.run(); refresh(); } })
            .setNegativeButton("إلغاء", null).show();
    }

    private LinearLayout aiCard(final OfflineAi.M m) {
        boolean inst = OfflineAi.installed(this, m);
        boolean busy = m.id.equals(OfflineAi.busyId);
        boolean llm = m.kind.equals("gguf");
        File part = new File(OfflineAi.root(this), OfflineAi.fileOf(this, m).getName() + ".part");
        boolean paused = !busy && !inst && llm && part.isFile() && part.length() > 0;
        boolean sel = llm && inst && m.id.equals(OfflineAi.chosenLlm(this));
        LinearLayout c = card(m.label, m.desc, license(m.id), m.mb, busy ? "ينزّل" : inst ? (sel ? "منزّل · مختار" : "منزّل") : paused ? "متوقف" : "غير منزّل");
        if (busy) bar(c, OfflineAi.progress, OfflineAi.progress == 0 && OfflineAi.note.length() > 0 ? OfflineAi.note : OfflineAi.progress + "٪ · ينزّل الآن");
        else if (paused) bar(c, (int) Math.min(99, part.length() * 100 / (m.mb * 1000000L)), "متوقف · بتقدر تكمل من وين وقف");
        LinearLayout acts = new LinearLayout(this); acts.setOrientation(LinearLayout.HORIZONTAL);
        TextView main;
        if (busy) {
            main = Ui.button(this, llm ? "إيقاف مؤقت" : "إلغاء التنزيل", false);
            main.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineAi.stopReq = true; } });
        } else if (!inst) {
            main = Ui.button(this, (paused ? "استكمال" : "تنزيل") + " (" + m.mb + " MB)", true);
            main.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                if (OfflineAi.busyId.length() > 0 || OfflineVoice.busyId.length() > 0) { Toast.makeText(ModelsActivity.this, "في تنزيل شغال، استنى يخلص", Toast.LENGTH_SHORT).show(); return; }
                if (!OfflineVoice.online(ModelsActivity.this)) { Toast.makeText(ModelsActivity.this, "ما في إنترنت للتنزيل", Toast.LENGTH_SHORT).show(); return; }
                OfflineAi.download(ModelsActivity.this, m.id); refresh(); } });
        } else if (llm && !sel) {
            main = Ui.button(this, "استخدام", false);
            main.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineAi.prefs(ModelsActivity.this).edit().putString("off_llm", m.id).apply(); refresh(); } });
        } else { main = Ui.button(this, llm ? "مفعّل حالياً" : "جاهز", false); main.setEnabled(false); }
        acts.addView(main, new LinearLayout.LayoutParams(0, -2, 1));
        if (inst || paused) {
            TextView del = Ui.button(this, "حذف", false); del.setTextColor(Ui.DANGER);
            del.setLayoutParams(new LinearLayout.LayoutParams(Ui.dp(this, 90), -2));
            del.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                if (OfflineAi.busyId.length() > 0) { Toast.makeText(ModelsActivity.this, "استنى التنزيل يخلص أو أوقفه", Toast.LENGTH_SHORT).show(); return; }
                confirmDelete(m.label, new Runnable() { @Override public void run() { OfflineAi.delete(ModelsActivity.this, m.id); } },
                    llm && m.id.equals(OfflineAi.chosenLlm(ModelsActivity.this)) ? "إذا في نموذج محادثة تاني منزّل بيصير هو المستخدم، وإذا لا بالأوفلاين ما بيرد (ما بيتحول للأونلاين)." : ""); } });
            acts.addView(del);
        }
        Ui.rtl(acts); c.addView(acts);
        return c;
    }

    private LinearLayout voiceCard(final OfflineVoice.M m) {
        boolean inst = OfflineVoice.installed(this, m);
        boolean busy = m.id.equals(OfflineVoice.busyId);
        boolean sel = inst && m.id.equals(OfflineVoice.selected(this));
        LinearLayout c = card(m.label, m.desc, license(m.id), m.mb, busy ? "ينزّل" : inst ? (sel ? "منزّل · مختار" : "منزّل") : "غير منزّل");
        if (busy) bar(c, OfflineVoice.progress, OfflineVoice.progress == 0 && OfflineVoice.note.length() > 0 ? OfflineVoice.note : OfflineVoice.progress + "٪ · ينزّل الآن");
        LinearLayout acts = new LinearLayout(this); acts.setOrientation(LinearLayout.HORIZONTAL);
        TextView main;
        if (busy) {
            main = Ui.button(this, "إلغاء التنزيل", false);
            main.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineVoice.stopReq = true; } });
        } else if (!inst) {
            main = Ui.button(this, "تنزيل (" + m.mb + " MB)", true);
            main.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                if (OfflineAi.busyId.length() > 0 || OfflineVoice.busyId.length() > 0) { Toast.makeText(ModelsActivity.this, "في تنزيل شغال، استنى يخلص", Toast.LENGTH_SHORT).show(); return; }
                if (!OfflineVoice.online(ModelsActivity.this)) { Toast.makeText(ModelsActivity.this, "ما في إنترنت للتنزيل", Toast.LENGTH_SHORT).show(); return; }
                OfflineVoice.download(ModelsActivity.this, m.id); refresh(); } });
        } else if (!sel) {
            main = Ui.button(this, "استخدام", false);
            main.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineVoice.select(ModelsActivity.this, m.id); refresh(); } });
        } else { main = Ui.button(this, "مفعّل حالياً", false); main.setEnabled(false); }
        acts.addView(main, new LinearLayout.LayoutParams(0, -2, 1));
        if (inst) {
            TextView test = Ui.button(this, "تجربة", false);
            test.setLayoutParams(new LinearLayout.LayoutParams(Ui.dp(this, 90), -2));
            test.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                Toast.makeText(ModelsActivity.this, "عم يجهّز الصوت... أول مرة بتأخذ ثواني", Toast.LENGTH_SHORT).show();
                OfflineVoice.speakWith(ModelsActivity.this, m.id, OfflineVoiceUi.SAMPLE, null, null); } });
            acts.addView(test);
            TextView del = Ui.button(this, "حذف", false); del.setTextColor(Ui.DANGER);
            del.setLayoutParams(new LinearLayout.LayoutParams(Ui.dp(this, 90), -2));
            del.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                if (OfflineVoice.busyId.length() > 0) { Toast.makeText(ModelsActivity.this, "استنى التنزيل يخلص أو الغيه", Toast.LENGTH_SHORT).show(); return; }
                confirmDelete(m.label, new Runnable() { @Override public void run() { OfflineVoice.delete(ModelsActivity.this, m.id); } },
                    m.id.equals(OfflineVoice.selected(ModelsActivity.this)) ? "هاد الصوت المختار: بعد الحذف لازم تختار صوت منزّل تاني، وبالأوفلاين ما بيحكي بصوت النظام ولا بصوت أونلاين." : ""); } });
            acts.addView(del);
        }
        Ui.rtl(acts); c.addView(acts);
        return c;
    }
}
