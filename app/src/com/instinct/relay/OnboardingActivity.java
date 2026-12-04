package com.instinct.relay;

import android.app.Activity;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

/** First-run intro: 5 short pages, shown once (flag onboarding_done). Skip and finish both set the flag. */
public class OnboardingActivity extends Activity {
    private static final String[] TITLES = {"مرحبا فيك", "أوامر من Instinct", "نبض: المساعد الصوتي", "الأذونات بصراحة", "جاهز نبدأ"};
    private static final String[][] BODY = {
        {"Instinct Relay هو تطبيقك الشخصي. بيربط جوالك مع مساعدك Instinct، وبيجمع عاداتك ومواقيت الصلاة والتذكيرات وفنك بمكان واحد.",
         "التطبيق إلك لحالك: الإعدادات والعادات والمحادثات المحلية بتضل على جوالك."},
        {"التطبيق بيفحص كل فترة ملف أوامر على رابط Drive خاص، وبينفذ اللي بيوصله: منبه، نطق صوتي، تذكير، أو اتصال.",
         "بتتصل مباشرة عبر تطبيق الاتصال تبع النظام. التطبيق ما بيرسل رسائل SMS."},
        {"نبض (هاي فينكس) مساعد صوتي: أونلاين عن طريق Gemini بمفتاحك إنت، أو أوفلاين بنماذج بتنزلها بنفسك من الإعدادات.",
         "المايك ما بيشتغل إلا لما إنت تشغّل نبض بالضغط. الاستماع الدائم لـ«هاي فينكس» مطفي افتراضياً وخيار اختياري، وإذا شغّلته التطبيق بيستخدم خدمة التعرف على الصوت بالجوال (SpeechRecognizer) وعلى أغلب الجوالات هي خدمة Google فممكن الصوت يروح لخوادمها. وضع الأوفلاين ما بيرجع للإنترنت لحاله أبداً. الأوفلاين بيستهلك بطارية ومعالج، ودقة التقاط «هاي فينكس» لسا غير مجرّبة بكل الجوالات."},
        {"كل إذن بيتطلب لسبب، وبتقدر ترفض أي واحد:\n• المايك: بس لما تشغّل نبض.\n• الاتصال وجهات الاتصال: للبحث عن الاسم داخل جوالك، والأسماء ما بتطلع منه.\n• الظهور فوق التطبيقات: للفقاعة العائمة.\n• استثناء البطارية: عشان الخدمة ما تتوقف.\n• الإشعارات وشاشة المنبه.",
         "صراحة عن الخصوصية: التطبيق بيتصل بالإنترنت لجلب الأوامر ولإرسال الرسائل اللي إنت بتبعتها للمساعد. مفتاح تشفير الذاكرة مدمج داخل التطبيق نفسه (تمويه مش حماية قوية)، ومفاتيح الـAPI محفوظة بإعدادات التطبيق بدون تشفير إضافي. رابط Drive لازم يضل خاص."},
        {"رح نمرّ على الأذونات وحدة وحدة، وبتقدر تتخطى أي وحدة وترجعلها لاحقاً.",
         "بتقدر تعيد هالجولة أي وقت من الرئيسية أو الإعدادات > النظام."}};

    private int page = 0;
    private FrameLayout holder;
    private LinearLayout dots;
    private TextView next, skip;
    private float downX, downY;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Account.isPublic()) { // the public build has no pre-set relay link: say what is true
            BODY[4] = new String[]{BODY[4][0], "بعد الجولة بنعرض عليك ربط المساعد. بتقدر تتخطاه وتستخدم الميزات المحلية، وترجع تربطه من الإعدادات. وبتقدر تعيد الجولة من الإعدادات > النظام."};
            BODY[3] = new String[]{BODY[3][0], "صراحة عن الخصوصية: قبل ما تربط حسابك التطبيق ما بيتصل بأي خادم تبعنا. بعد الربط بيتصل بصندوق بريد على خادم مجاني، والرسائل والذاكرة بتتشفّر على جوالك بمفتاح بيتولّد عندك وما بينحفظ عالخادم، فالخادم ما بيقدر يقراها. مفاتيح الـAPI اللي بتحطها محفوظة بإعدادات التطبيق على جوالك. وفي الوضع الأونلاين النص والمحادثة الأخيرة والمرفقات بتروح لـGemini. وللوصول الفوري والتطبيق مسكّر بنستخدم إشعارات Google (FCM): جوالك بيسجّل رمز إشعار عند Google وعند الخادم، والإشعار فاضي من المحتوى. ولربط المساعد بتسجّل دخول بحساب Google أو بإيميل وكلمة سر عبر Firebase (Google): بنخزّن عالخادم الإيميل ومعرّف الحساب بس، وكلمة السر بتضل عند Firebase. وبتقدر تفك الربط وتمسح بياناتك من الخادم أي وقت."};
            BODY[1] = new String[]{"بعد ما تربط حسابك (بمسح رمز QR) بيقدر مساعدك يبعتلك أوامر: منبه، نطق، اتصال.",
                    "قبل الربط التطبيق ما بيتصل بأي خادم لجلب الأوامر. بتقدر تستخدم كل الميزات المحلية بدون ربط. الاتصال بيتم عبر تطبيق الاتصال تبع النظام، والتطبيق ما بيرسل رسائل SMS."};
        }
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);
        holder = new FrameLayout(this);
        root.addView(holder, new LinearLayout.LayoutParams(-1, 0, 1f));
        dots = new LinearLayout(this);
        dots.setGravity(Gravity.CENTER);
        dots.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        root.addView(dots, new LinearLayout.LayoutParams(-1, Ui.dp(this, 22)));
        next = new TextView(this);
        next.setGravity(Gravity.CENTER);
        next.setTextColor(Color.WHITE);
        next.setTextSize(16);
        next.setTypeface(Typeface.DEFAULT_BOLD);
        GradientDrawable g = new GradientDrawable(GradientDrawable.Orientation.TL_BR, new int[]{Ui.PRIMARY_DARK, Ui.PRIMARY});
        g.setCornerRadius(Ui.dp(this, 18));
        next.setBackground(g);
        next.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { go(1); } });
        LinearLayout.LayoutParams nl = new LinearLayout.LayoutParams(-1, Ui.dp(this, 56));
        nl.setMargins(Ui.dp(this, 22), Ui.dp(this, 6), Ui.dp(this, 22), 0);
        root.addView(next, nl);
        skip = new TextView(this);
        skip.setText("تخطي");
        skip.setGravity(Gravity.CENTER);
        skip.setTextSize(14);
        skip.setTextColor(Ui.TEXT_DIM);
        skip.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { finishIntro(); } });
        root.addView(skip, new LinearLayout.LayoutParams(-1, Ui.dp(this, 48)));
        setContentView(root);
        Ui.rtl(root);
        render();
    }

    @Override public boolean dispatchTouchEvent(MotionEvent e) {
        if (e.getAction() == MotionEvent.ACTION_DOWN) { downX = e.getX(); downY = e.getY(); }
        if (e.getAction() == MotionEvent.ACTION_UP) {
            float dx = e.getX() - downX;
            float dy = e.getY() - downY;
            if (Math.abs(dx) > Ui.dp(this, 90) && Math.abs(dx) > 2 * Math.abs(dy)) { go(dx < 0 ? -1 : 1); } // RTL: swipe right-to-left goes forward
        }
        return super.dispatchTouchEvent(e);
    }

    private void go(int dir) {
        // dir +1 = forward
        if (dir > 0 && page == TITLES.length - 1) { finishIntro(); return; }
        int np = Math.max(0, Math.min(TITLES.length - 1, page + dir));
        if (np == page) return;
        page = np;
        render();
    }

    private void finishIntro() {
        getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("onboarding_done", true).putBoolean("intro_seen", true).apply();
        if (!getIntent().getBooleanExtra("replay", false) && !getSharedPreferences("settings", MODE_PRIVATE).getBoolean("profile_done", false)) startActivity(new android.content.Intent(this, SetupActivity.class));
        // public build, first run: offer the account link once, right after the intro (back or skip leaves everything local-only)
        android.content.SharedPreferences st = getSharedPreferences("settings", MODE_PRIVATE);
        if (Account.isPublic() && !Account.linked(this) && !getIntent().getBooleanExtra("replay", false) && !st.getBoolean("acct_prompted", false)) {
            st.edit().putBoolean("acct_prompted", true).apply();
            startActivity(new android.content.Intent(this, AccountActivity.class));
        }
        finish();
    }

    @Override public void onBackPressed() {
        if (page > 0) { go(-1); return; }
        finishIntro();
    }

    private void render() {
        holder.removeAllViews();
        ScrollView sv = new ScrollView(this);
        sv.setVerticalScrollBarEnabled(false);
        LinearLayout col = new LinearLayout(this);
        col.setOrientation(LinearLayout.VERTICAL);
        FrameLayout hero = new FrameLayout(this);
        float r = Ui.dp(this, 34);
        GradientDrawable hg = new GradientDrawable(GradientDrawable.Orientation.TL_BR, new int[]{Ui.PRIMARY_DARK, Ui.PRIMARY});
        hg.setCornerRadii(new float[]{0, 0, 0, 0, r, r, r, r});
        hero.setBackground(hg);
        Mascot fox = new Mascot(this);
        fox.set(0, Math.max(1, Mascot.levelOf(Points.total(this))));
        fox.setClickable(false);
        hero.addView(fox, new FrameLayout.LayoutParams(Ui.dp(this, 110), Ui.dp(this, 110), Gravity.CENTER));
        TextView counter = new TextView(this);
        counter.setText((page + 1) + " / " + TITLES.length);
        counter.setTextColor(Color.rgb(195, 229, 211));
        counter.setTextSize(12);
        FrameLayout.LayoutParams cl = new FrameLayout.LayoutParams(-2, -2, Gravity.TOP | Gravity.END);
        cl.setMargins(Ui.dp(this, 20), Ui.dp(this, 36), Ui.dp(this, 20), 0);
        hero.addView(counter, cl);
        col.addView(hero, new LinearLayout.LayoutParams(-1, Ui.dp(this, 226)));
        TextView h1 = Ui.title(this, TITLES[page], 24, Ui.TEXT);
        h1.setGravity(Gravity.RIGHT);
        LinearLayout.LayoutParams hl = new LinearLayout.LayoutParams(-1, -2);
        hl.setMargins(Ui.dp(this, 24), Ui.dp(this, 24), Ui.dp(this, 24), Ui.dp(this, 10));
        col.addView(h1, hl);
        for (String para : BODY[page]) {
            LinearLayout card = Ui.card(this);
            ((LinearLayout.LayoutParams) card.getLayoutParams()).setMargins(Ui.dp(this, 20), 0, Ui.dp(this, 20), Ui.dp(this, 12));
            TextView t = new TextView(this);
            t.setText(para);
            t.setTextSize(14);
            t.setLineSpacing(Ui.dp(this, 4), 1f);
            t.setTextColor(Ui.TEXT);
            t.setGravity(Gravity.RIGHT);
            card.addView(t);
            col.addView(card);
        }
        sv.addView(col);
        holder.addView(sv, new FrameLayout.LayoutParams(-1, -1));
        dots.removeAllViews();
        for (int i = 0; i < TITLES.length; i++) {
            View d = new View(this);
            d.setBackground(Ui.rounded(i == page ? Ui.PRIMARY : Color.rgb(200, 212, 204), 4, this));
            LinearLayout.LayoutParams dl = new LinearLayout.LayoutParams(Ui.dp(this, i == page ? 22 : 7), Ui.dp(this, 7));
            dl.setMargins(Ui.dp(this, 3), 0, Ui.dp(this, 3), 0);
            dots.addView(d, dl);
        }
        next.setText(page == TITLES.length - 1 ? "ابدأ" : "التالي");
        skip.setVisibility(page == TITLES.length - 1 ? View.INVISIBLE : View.VISIBLE);
    }
}
