package com.instinct.relay;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

// Settings card: how Phoenix talks (Gemini online or fully offline) and the offline models (download, test, delete).
public class OfflineAiUi {
    static View build(final Activity a) { return build(a, "all"); }

    static View build(final Activity a, final String part) {
        final LinearLayout box = new LinearLayout(a);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setTag("offline"); box.setTag(0x7f0a0003, part);
        final Handler h = new Handler(Looper.getMainLooper());
        final Runnable[] tick = new Runnable[1];
        tick[0] = new Runnable() { @Override public void run() {
            if (!box.isAttachedToWindow()) return;
            if (OfflineAi.busyId().length() > 0 || !OfflineAi.note.equals(box.getTag(0x7f0a0002))) { box.setTag(0x7f0a0002, OfflineAi.note); fill(a, box); }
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
        String part = String.valueOf(box.getTag(0x7f0a0003));
        boolean showHead = !part.equals("models"), showModels = !part.equals("mode");
        final boolean off = OfflineAi.offlineMode(a);
        LinearLayout head = Ui.card(a);
        head.addView(Ui.title(a, "محادثة فينكس: أونلاين أو أوفلاين", 17, Ui.PRIMARY_DARK));
        head.addView(Ui.label(a, "اختيار واحد صريح، وما في تحويل تلقائي بينهم:\n• أونلاين (Gemini): كلامك المكتوب ونص سؤالك بيتبعت لـ Google لما تسأل فينكس، ومفتاحك بتكتبه بصفحة فينكس وبيضل على جوالك بس.\n• أوفلاين: فهم الكلام والرد والنطق كلها على الجوال، ما بيتبعت شي للإنترنت. الرد نص فقط، ما بينفذ مكالمات ولا رسائل ولا منبهات.\nإذا فشل الأونلاين، فينكس بيحكي إنه فشل وما بيحوّل لأي مكان ثاني."));
        head.addView(Ui.label(a, "الوضع الحالي: " + (off ? "أوفلاين (ما في إرسال لـ Google من فينكس)" : "أونلاين (Gemini)")));
        TextView on = Ui.button(a, "أونلاين (Gemini)" + (off ? "" : "  ✓"), !off);
        on.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineAi.setMode(a, "online"); fill(a, box); } });
        head.addView(on);
        TextView of = Ui.button(a, "أوفلاين" + (off ? "  ✓" : ""), off);
        of.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
            if (!OfflineAi.ready(a)) Toast.makeText(a, "نزّل نموذج الكلام ونموذج المحادثة تحت أول", Toast.LENGTH_LONG).show();
            OfflineAi.setMode(a, "offline"); fill(a, box); } });
        head.addView(of);
        head.addView(Ui.label(a, "بالأوفلاين فينكس بيسمع دايماً بدون إنترنت: كل جملة بتنفهم على الجوال، وإذا ما بدأت بـ «هاي فينكس» بتنرمي وما بتنحفظ ولا بتنبعت. هالسماع المستمر بيستهلك بطارية ومعالج (الجوال ممكن يسخن)، ودقة التقاط «هاي فينكس» غير مجرّبة. تقدر كمان تضغط زر فينكس بالإشعار ليسمعك فوراً. الأوفلاين بحاجة معالج 64 بت حديث وذاكرة كافية."));
        if (!OfflineAi.cpuOk()) head.addView(Ui.label(a, "تنبيه: هالمعالج ما بيدعم تشغيل نموذج المحادثة المحلي."));
        final TextView ao = Ui.button(a, "تحويل تلقائي للأوفلاين لما ينقطع الإنترنت: " + (OfflineAi.prefs(a).getBoolean("ph_autooff", true) ? "شغال" : "مطفي"), false);
        ao.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineAi.prefs(a).edit().putBoolean("ph_autooff", !OfflineAi.prefs(a).getBoolean("ph_autooff", true)).apply(); fill(a, box); } });
        head.addView(ao);
        head.addView(Ui.label(a, "لما يكون الأونلاين مختار وما في إنترنت، فينكس بيستخدم نماذج الأوفلاين تلقائياً (إذا كانت منزّلة)، ما بيروح للإنترنت أبداً. لما يرجع الإنترنت بيرجع للأونلاين."));
        final TextView bi = Ui.button(a, "المقاطعة: فينكس بيسكت لما تبدأ تحكي: " + (OfflineAi.bargeInOn(a) ? "شغال" : "مطفي"), false);
        bi.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineAi.prefs(a).edit().putBoolean("ph_bargein", !OfflineAi.bargeInOn(a)).apply(); fill(a, box); } });
        head.addView(bi);
        head.addView(Ui.label(a, "المقاطعة بتشتغل بالأوفلاين فقط. ممكن فينكس يسمع صوته هو ويقطع حاله، خصوصاً بسماعة الجهاز وصوت عالي: السماعة (الأذن) أو صوت واطي أحسن، وإذا صار هيك طفّي المقاطعة."));
        TextView chat = Ui.button(a, "فتح محادثة نصية بدون إنترنت", true);
        chat.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { a.startActivity(new android.content.Intent(a, OfflineChatActivity.class)); } });
        TextView mm = Ui.button(a, "إدارة النماذج (تبويبات)", true);
        mm.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { a.startActivity(new android.content.Intent(a, ModelsActivity.class)); } });
        head.addView(mm);
        if (!part.equals("mode")) head.addView(chat);
        String st = OfflineAi.note;
        if (st != null && st.length() > 0) head.addView(Ui.label(a, st));
        if (showHead) box.addView(head);
        else if (OfflineAi.note != null && OfflineAi.note.length() > 0) { LinearLayout nc = Ui.card(a); nc.addView(Ui.label(a, OfflineAi.note)); box.addView(nc); }
        if (!showModels) { Ui.rtl(box); return; }
        String sel = OfflineAi.chosenLlm(a);
        for (final OfflineAi.M m : OfflineAi.MODELS) {
            LinearLayout c = Ui.card(a);
            boolean inst = OfflineAi.installed(a, m);
            boolean busy = m.id.equals(OfflineAi.busyId());
            boolean isLlm = m.kind.equals("gguf");
            c.addView(Ui.title(a, m.label + (isLlm && m.id.equals(sel) && inst ? "  ✓ مختار" : ""), 16, Ui.PRIMARY_DARK));
            c.addView(Ui.label(a, m.desc + " (حوالي " + m.mb + " ميغا)"));
            if (busy) {
                c.addView(Ui.label(a, "عم ينزل... " + OfflineAi.progress() + "٪ (لا تقفل الاتصال)"));
            } else if (!inst) {
                TextView dl = Ui.button(a, "تنزيل (" + m.mb + " ميغا)", true);
                dl.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) {
                    if (OfflineAi.busyId().length() > 0) { Toast.makeText(a, "في تنزيل شغال، استنى يخلص", Toast.LENGTH_SHORT).show(); return; }
                    if (!OfflineVoice.online(a)) { Toast.makeText(a, "ما في إنترنت للتنزيل", Toast.LENGTH_SHORT).show(); return; }
                    OfflineAi.download(a, m.id); fill(a, box);
                } });
                c.addView(dl);
            } else {
                TextView test = Ui.button(a, isLlm ? "تجربة: اسألو «شو عاصمة الأردن؟»" : "تجربة: احكي جملة", true);
                test.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { test(a, m, box); } });
                c.addView(test);
                if (isLlm) {
                    TextView pick = Ui.button(a, m.id.equals(sel) ? "هذا هو المختار" : "اختيار هالنموذج", false);
                    pick.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineAi.prefs(a).edit().putString("off_llm", m.id).apply(); fill(a, box); } });
                    c.addView(pick);
                }
                TextView del = Ui.button(a, "حذف النموذج", false);
                del.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { OfflineAi.delete(a, m.id); fill(a, box); } });
                c.addView(del);
            }
            box.addView(c);
        }
        Ui.rtl(box);
    }

    private static void test(final Activity a, final OfflineAi.M m, final LinearLayout box) {
        Toast.makeText(a, m.kind.equals("gguf") ? "عم يشغّل النموذج... أول مرة بتأخذ شوي" : "احكي بعد ما يخلص التحميل (8 ثواني كحد أقصى)", Toast.LENGTH_LONG).show();
        new Thread(new Runnable() { @Override public void run() {
            String res;
            try {
                if (m.kind.equals("gguf")) {
                    long t = System.currentTimeMillis();
                    String r = OfflineAi.chat(a, new java.util.ArrayList<String[]>(), "شو عاصمة الأردن؟", m.id);
                    res = "الرد (" + (System.currentTimeMillis() - t) / 1000 + " ث): " + r;
                } else {
                    if (a.checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) != android.content.pm.PackageManager.PERMISSION_GRANTED) throw new Exception("اسمح بالمايك من صفحة فينكس");
                    float[] pcm = OfflineAi.record(a, null);
                    if (pcm == null) throw new Exception("ما سمعت كلام");
                    long t = System.currentTimeMillis();
                    String r = OfflineAi.transcribe(a, pcm);
                    res = "سمعت (" + (System.currentTimeMillis() - t) / 1000 + " ث): " + (r.length() == 0 ? "ما فهمت شي" : r);
                }
            } catch (Throwable e) { res = "فشلت التجربة: " + String.valueOf(e.getMessage()) + (e instanceof UnsatisfiedLinkError ? " (مكتبة)" : ""); }
            OfflineAi.note = res;
        } }).start();
    }
}
