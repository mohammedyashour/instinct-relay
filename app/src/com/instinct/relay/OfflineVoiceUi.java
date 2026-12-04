package com.instinct.relay;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

// Settings card for the offline voices: download, choose, test and delete each model.
public class OfflineVoiceUi {
    static final String SAMPLE = "مرحباً، هذا اختبار الصوت بدون إنترنت. حان الآن موعد صلاة الفجر.";

    static View build(final Activity a) {
        final LinearLayout box = new LinearLayout(a);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setTag("offline");
        final Handler h = new Handler(Looper.getMainLooper());
        final Runnable[] tick = new Runnable[1];
        final Runnable fill = new Runnable() { @Override public void run() { fill(a, box); } };
        tick[0] = new Runnable() { @Override public void run() {
            if (!box.isAttachedToWindow()) return;
            if (OfflineVoice.busyId().length() > 0 || !OfflineVoice.note.equals(box.getTag(0x7f0a0001))) { box.setTag(0x7f0a0001, OfflineVoice.note); fill.run(); }
            h.postDelayed(tick[0], 1000);
        } };
        box.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() {
            @Override public void onViewAttachedToWindow(View v) { h.postDelayed(tick[0], 1000); }
            @Override public void onViewDetachedFromWindow(View v) { h.removeCallbacks(tick[0]); }
        });
        fill(a, box);
        return box;
    }

    private static void fill(final Activity a, final LinearLayout box) {
        box.removeAllViews();
        LinearLayout head = Ui.card(a);
        head.addView(Ui.title(a, "الأصوات المحلية (بدون إنترنت)", 17, Ui.PRIMARY_DARK));
        head.addView(Ui.label(a, "صوت Orus (Gemini) يبقى الأول لما في إنترنت ومفتاح. لما ينقطع الإنترنت أو يفشل Orus، بيحكي الصوت المحلي اللي بتختاره، وإذا ما في بيحكي صوت النظام. النماذج بتنزل مرة وحدة من GitHub وبتنحفظ على جهازك بس، والنص المنطوق ما بيطلع من الجوال. الجودة بالعربية متوسطة وما جربتها بأذني على جهازك، فجرّب كل صوت بزر التجربة."));
        if (!OfflineVoice.libOk()) head.addView(Ui.label(a, "تنبيه: مكتبة الصوت المحلي ما اشتغلت على هالجهاز (بتحتاج جهاز 64 بت)."));
        String st = OfflineVoice.note;
        if (st != null && st.length() > 0) head.addView(Ui.label(a, st));
        final int lv = OfflineVoice.clarityLevel(a);
        TextView cl = Ui.button(a, "وضوح الصوت: " + (lv == 0 ? "بدون" : lv == 1 ? "عادي" : "قوي") + " (اضغط للتبديل)", false);
        cl.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineVoice.setClarityLevel(a, (OfflineVoice.clarityLevel(a) + 1) % 3); fill(a, box); } });
        head.addView(cl);
        head.addView(Ui.label(a, "الأصوات المحلية الصغيرة فيها طاقة قليلة بالترددات العالية، وهاد سبب الصوت المغبش. هالخيار بيرفعها. جرّب «تجربة هالصوت» بكل مستوى، وإذا صار حاد أو فيه فحيح نزّل المستوى."));
        TextView mm = Ui.button(a, "إدارة النماذج (تبويبات)", true);
        mm.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { a.startActivity(new android.content.Intent(a, ModelsActivity.class)); } });
        head.addView(mm);
        box.addView(head);
        String sel = OfflineVoice.selected(a);
        for (final OfflineVoice.M m : OfflineVoice.MODELS) {
            LinearLayout c = Ui.card(a);
            boolean inst = OfflineVoice.installed(a, m);
            boolean busy = m.id.equals(OfflineVoice.busyId());
            c.addView(Ui.title(a, m.label + (m.id.equals(sel) && inst ? "  ✓ مختار" : ""), 16, Ui.PRIMARY_DARK));
            c.addView(Ui.label(a, m.desc + " (حوالي " + m.mb + " ميغا)"));
            if (busy) {
                c.addView(Ui.label(a, "عم ينزل ويفك الضغط... " + OfflineVoice.progress() + "٪ (لا تقفل الاتصال)"));
            } else if (!inst) {
                TextView dl = Ui.button(a, "تنزيل (" + m.mb + " ميغا)", true);
                dl.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                    if (OfflineVoice.busyId().length() > 0) { Toast.makeText(a, "في تنزيل شغال، استنى يخلص", Toast.LENGTH_SHORT).show(); return; }
                    if (!OfflineVoice.online(a)) { Toast.makeText(a, "ما في إنترنت للتنزيل", Toast.LENGTH_SHORT).show(); return; }
                    OfflineVoice.download(a, m.id); fill(a, box);
                } });
                c.addView(dl);
            } else {
                TextView test = Ui.button(a, "تجربة هالصوت", true);
                test.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                    Toast.makeText(a, "عم يجهّز الصوت... أول مرة بتأخذ ثواني", Toast.LENGTH_SHORT).show();
                    OfflineVoice.speakWith(a, m.id, SAMPLE, null, null);
                } });
                c.addView(test);
                if ("supertonic".equals(m.kind)) {
                    TextView vv = Ui.button(a, "الصوت رقم " + (OfflineVoice.supertonicVoice(a) + 1) + " من 10 (اضغط للتبديل)", false);
                    vv.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineVoice.setSupertonicVoice(a, OfflineVoice.supertonicVoice(a) + 1); fill(a, box); } });
                    c.addView(vv);
                }
                TextView pick = Ui.button(a, m.id.equals(sel) ? "هذا هو الصوت المختار" : "اختيار هالصوت", false);
                pick.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineVoice.select(a, m.id); fill(a, box); } });
                c.addView(pick);
                TextView del = Ui.button(a, "حذف النموذج", false);
                del.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineVoice.delete(a, m.id); fill(a, box); } });
                c.addView(del);
            }
            box.addView(c);
        }
        Ui.rtl(box);
    }
}
