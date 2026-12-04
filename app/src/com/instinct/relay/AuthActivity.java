package com.instinct.relay;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.text.InputType;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.credentials.CredentialManager;
import androidx.credentials.CredentialManagerCallback;
import androidx.credentials.CustomCredential;
import androidx.credentials.GetCredentialRequest;
import androidx.credentials.GetCredentialResponse;
import androidx.credentials.exceptions.GetCredentialException;

import com.google.android.libraries.identity.googleid.GetGoogleIdOption;
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential;
import com.google.firebase.auth.AuthCredential;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.auth.FirebaseUser;
import com.google.firebase.auth.GoogleAuthProvider;

/**
 * Sign in (Google or email + password), then bind this phone to the account on the server.
 * Extra "mode": "bind" (default) or "recover" (move the account to this phone; the old phone is disconnected).
 * Only the Firebase ID token goes to our server (it holds uid + email). RESULT_OK means the server accepted the binding.
 */
public class AuthActivity extends Activity {
    private TextView status;
    private EditText email, pass;
    private TextView showPwRef;
    private TextView verifyBtn;
    private boolean recover;

    private android.widget.ProgressBar progress;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().setFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE, android.view.WindowManager.LayoutParams.FLAG_SECURE);
        recover = "recover".equals(getIntent().getStringExtra("mode"));
        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        sv.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 18);
        root.setPadding(p, Ui.dp(this, 20), p, p);
        sv.addView(root);
        setContentView(sv);

        // brand, same as the v2.91 home header
        TextView brand = new TextView(this);
        brand.setText("●  INSTINCT  /  RELAY");
        brand.setTextSize(9);
        brand.setLetterSpacing(0.08f);
        brand.setTypeface(android.graphics.Typeface.create("sans-serif-medium", android.graphics.Typeface.NORMAL));
        brand.setTextColor(Ui.PRIMARY);
        LinearLayout.LayoutParams brandLp = new LinearLayout.LayoutParams(-1, -2);
        brandLp.bottomMargin = Ui.dp(this, 10);
        root.addView(brand, brandLp);

        // hero card with Fanak, same style as home
        LinearLayout hero = Ui.heroCard(this);
        hero.setOrientation(LinearLayout.HORIZONTAL);
        hero.setGravity(android.view.Gravity.CENTER_VERTICAL);
        hero.setPadding(Ui.dp(this, 15), Ui.dp(this, 13), Ui.dp(this, 15), Ui.dp(this, 13));
        LinearLayout copy = new LinearLayout(this);
        copy.setOrientation(LinearLayout.VERTICAL);
        TextView eyebrow = new TextView(this);
        eyebrow.setText("✦  حسابك عند Instinct");
        eyebrow.setTextSize(11);
        eyebrow.setTextColor(android.graphics.Color.rgb(157, 205, 169));
        eyebrow.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        eyebrow.setBackground(Ui.rounded(android.graphics.Color.rgb(9, 60, 48), 14, this));
        eyebrow.setPadding(Ui.dp(this, 10), Ui.dp(this, 5), Ui.dp(this, 10), Ui.dp(this, 5));
        copy.addView(eyebrow, new LinearLayout.LayoutParams(-2, -2));
        TextView heading = Ui.title(this, recover ? "استرجاع حسابي" : "تسجيل الدخول\nوالربط", 20, android.graphics.Color.WHITE);
        heading.setGravity(android.view.Gravity.RIGHT);
        heading.setLineSpacing(Ui.dp(this, 1), 1f);
        LinearLayout.LayoutParams hp = new LinearLayout.LayoutParams(-1, -2);
        hp.topMargin = Ui.dp(this, 6);
        copy.addView(heading, hp);
        TextView detail = new TextView(this);
        detail.setText(recover
                ? "سجّل دخول بنفس الحساب عشان ننقل ربط المساعد لهالجوال. الجوال القديم بينفصل، وبيانات الذاكرة المشفّرة ما بتنتقل."
                : "حسابك بيتخزّن عنا بالإيميل ومعرّف الحساب بس. الخدمة بتشتغل عبر Firebase تبع Google.");
        detail.setGravity(android.view.Gravity.RIGHT);
        detail.setTextSize(11);
        detail.setTextColor(android.graphics.Color.rgb(220, 239, 228));
        detail.setLineSpacing(Ui.dp(this, 3), 1f);
        LinearLayout.LayoutParams dp = new LinearLayout.LayoutParams(-1, -2);
        dp.topMargin = Ui.dp(this, 5);
        copy.addView(detail, dp);
        hero.addView(copy, new LinearLayout.LayoutParams(0, -2, 1f));
        Mascot fox = new Mascot(this);
        fox.set(0, 1);
        fox.setHero(true);
        LinearLayout.LayoutParams foxLp = new LinearLayout.LayoutParams(Ui.dp(this, 82), Ui.dp(this, 98));
        foxLp.setMargins(Ui.dp(this, 8), 0, 0, 0);
        hero.addView(fox, foxLp);
        LinearLayout.LayoutParams heroLp = new LinearLayout.LayoutParams(-1, -2);
        heroLp.bottomMargin = Ui.dp(this, 14);
        root.addView(hero, heroLp);

        if (!FirebaseBoot.init(this)) {
            status = banner();
            root.addView(status);
            say("تسجيل الدخول غير مفعّل بهالنسخة.", ERR);
            return;
        }

        // form card
        LinearLayout card = Ui.card(this);
        card.setPadding(Ui.dp(this, 16), Ui.dp(this, 16), Ui.dp(this, 16), Ui.dp(this, 16));

        // Google button: white, bordered, G badge
        LinearLayout g = new LinearLayout(this);
        g.setOrientation(LinearLayout.HORIZONTAL);
        g.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        g.setGravity(android.view.Gravity.CENTER_VERTICAL);
        android.graphics.drawable.GradientDrawable gbg = Ui.rounded(android.graphics.Color.WHITE, 16, this);
        gbg.setStroke(Ui.dp(this, 1), Ui.BORDER);
        g.setBackground(gbg);
        g.setMinimumHeight(Ui.dp(this, 50));
        g.setPadding(Ui.dp(this, 12), 0, Ui.dp(this, 12), 0);
        TextView gtxt = Ui.title(this, "الدخول بحساب Google", 14, Ui.TEXT);
        gtxt.setGravity(android.view.Gravity.CENTER);
        g.addView(gtxt, new LinearLayout.LayoutParams(0, -2, 1f));
        TextView gic = new TextView(this);
        gic.setText("G");
        gic.setTextSize(15);
        gic.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        gic.setTextColor(android.graphics.Color.rgb(66, 133, 244));
        gic.setGravity(android.view.Gravity.CENTER);
        android.graphics.drawable.GradientDrawable gicBg = Ui.rounded(android.graphics.Color.rgb(238, 243, 254), 14, this);
        gic.setBackground(gicBg);
        g.addView(gic, new LinearLayout.LayoutParams(Ui.dp(this, 28), Ui.dp(this, 28)));
        g.setClickable(true);
        g.setFocusable(true);
        g.setForeground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(android.graphics.Color.rgb(220, 240, 229)), null, null));
        g.setOnClickListener(v -> googleSignIn());
        card.addView(g);

        // divider
        LinearLayout div = new LinearLayout(this);
        div.setOrientation(LinearLayout.HORIZONTAL);
        div.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        div.setGravity(android.view.Gravity.CENTER_VERTICAL);
        LinearLayout.LayoutParams divLp = new LinearLayout.LayoutParams(-1, -2);
        divLp.topMargin = Ui.dp(this, 14);
        divLp.bottomMargin = Ui.dp(this, 12);
        View l1 = new View(this); l1.setBackgroundColor(Ui.BORDER);
        View l2 = new View(this); l2.setBackgroundColor(Ui.BORDER);
        TextView or = new TextView(this);
        or.setText("أو بالإيميل");
        or.setTextSize(11);
        or.setTextColor(Ui.TEXT_DIM);
        or.setPadding(Ui.dp(this, 8), 0, Ui.dp(this, 8), 0);
        div.addView(l1, new LinearLayout.LayoutParams(0, Ui.dp(this, 1), 1f));
        div.addView(or);
        div.addView(l2, new LinearLayout.LayoutParams(0, Ui.dp(this, 1), 1f));
        card.addView(div, divLp);

        email = field("الإيميل", InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS);
        card.addView(email);
        LinearLayout.LayoutParams passLp = new LinearLayout.LayoutParams(-1, -2);
        passLp.topMargin = Ui.dp(this, 10);
        android.widget.FrameLayout passWrap = new android.widget.FrameLayout(this);
        pass = field("كلمة السر (6 أحرف على الأقل)", InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        passWrap.addView(pass, new android.widget.FrameLayout.LayoutParams(-1, -2));
        pass.setPaddingRelative(Ui.dp(this, 14), 0, Ui.dp(this, 58), 0);
        final TextView showPw = new TextView(this);
        showPw.setText("إظهار");
        showPw.setTextSize(12);
        showPw.setTextColor(Ui.PRIMARY_DARK);
        showPw.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        showPw.setPadding(Ui.dp(this, 12), 0, Ui.dp(this, 12), 0);
        android.widget.FrameLayout.LayoutParams spLp = new android.widget.FrameLayout.LayoutParams(-2, -1, android.view.Gravity.LEFT | android.view.Gravity.CENTER_VERTICAL);
        passWrap.addView(showPw, spLp);
        showPwRef = showPw;
        showPw.setOnClickListener(v -> {
            boolean visible = (pass.getInputType() & InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD) == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD;
            pass.setInputType(visible ? (InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD) : (InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD));
            pass.setTypeface(android.graphics.Typeface.DEFAULT); // toggling inputType can switch the field to monospace
            pass.setSelection(pass.getText().length());
            showPw.setText(visible ? "إظهار" : "إخفاء");
        });
        card.addView(passWrap, passLp);

        TextView in = Ui.button(this, "دخول", true);
        in.setMinHeight(Ui.dp(this, 48)); in.setMinimumHeight(Ui.dp(this, 48));
        LinearLayout.LayoutParams inLp = new LinearLayout.LayoutParams(-1, -2);
        inLp.topMargin = Ui.dp(this, 14);
        card.addView(in, inLp);
        in.setOnClickListener(v -> emailSignIn());

        LinearLayout links = new LinearLayout(this);
        links.setOrientation(LinearLayout.HORIZONTAL);
        links.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        LinearLayout.LayoutParams linksLp = new LinearLayout.LayoutParams(-1, -2);
        linksLp.topMargin = Ui.dp(this, 10);
        TextView up = new TextView(this);
        up.setText("إنشاء حساب جديد");
        up.setTextSize(13);
        up.setTextColor(Ui.PRIMARY_DARK);
        up.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        up.setGravity(android.view.Gravity.RIGHT);
        up.setPadding(0, Ui.dp(this, 8), 0, Ui.dp(this, 8));
        up.setOnClickListener(v -> emailSignUp());
        links.addView(up, new LinearLayout.LayoutParams(0, -2, 1f));
        TextView fg = new TextView(this);
        fg.setText("نسيت كلمة السر");
        fg.setTextSize(12);
        fg.setTextColor(Ui.TEXT_DIM);
        fg.setPadding(0, Ui.dp(this, 8), 0, Ui.dp(this, 8));
        fg.setOnClickListener(v -> resetPassword());
        links.addView(fg);
        card.addView(links, linksLp);

        verifyBtn = Ui.button(this, "فعّلت الإيميل، تابع", true);
        verifyBtn.setVisibility(View.GONE);
        verifyBtn.setOnClickListener(v -> afterSignIn(true));
        LinearLayout.LayoutParams vbLp = new LinearLayout.LayoutParams(-1, -2);
        vbLp.topMargin = Ui.dp(this, 8);
        card.addView(verifyBtn, vbLp);

        root.addView(card);

        // status banner + loading spinner
        LinearLayout stRow = new LinearLayout(this);
        stRow.setOrientation(LinearLayout.HORIZONTAL);
        stRow.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        stRow.setGravity(android.view.Gravity.CENTER_VERTICAL);
        LinearLayout.LayoutParams stLp = new LinearLayout.LayoutParams(-1, -2);
        stLp.topMargin = Ui.dp(this, 12);
        status = banner();
        stRow.addView(status, new LinearLayout.LayoutParams(0, -2, 1f));
        progress = new android.widget.ProgressBar(this);
        progress.setIndeterminate(true);
        progress.setVisibility(View.GONE);
        stRow.addView(progress, new LinearLayout.LayoutParams(Ui.dp(this, 28), Ui.dp(this, 28)));
        root.addView(stRow, stLp);

        FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
        if (u != null) say("مسجّل دخول: " + u.getEmail(), OK);
    }

    private EditText field(String hint, int inputType) {
        EditText e = Ui.searchField(this, hint);
        e.setInputType(inputType);
        android.graphics.drawable.GradientDrawable bgd = Ui.rounded(android.graphics.Color.WHITE, 16, this);
        bgd.setStroke(Ui.dp(this, 1), Ui.BORDER);
        e.setBackground(bgd);
        e.setPadding(Ui.dp(this, 14), 0, Ui.dp(this, 14), 0);
        e.setMinHeight(Ui.dp(this, 50));
        e.setTextSize(14);
        return e;
    }

    private TextView banner() {
        TextView t = new TextView(this);
        t.setTextSize(12.5f);
        t.setGravity(android.view.Gravity.RIGHT);
        t.setLineSpacing(Ui.dp(this, 2), 1f);
        t.setPadding(Ui.dp(this, 12), Ui.dp(this, 10), Ui.dp(this, 12), Ui.dp(this, 10));
        t.setVisibility(View.GONE);
        return t;
    }

    @Override protected void onPause() {
        super.onPause();
        hidePassword();
    }

    @Override protected void onStop() {
        super.onStop();
        hidePassword();
    }

    private void hidePassword() {
        if (pass != null && (pass.getInputType() & InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD) == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD) {
            pass.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
            pass.setTypeface(android.graphics.Typeface.DEFAULT);
            if (showPwRef != null) showPwRef.setText("إظهار");
        }
    }

    private static final int INFO = 0, OK = 1, ERR = 2, BUSY = 3;

    private void say(String s) { say(s, INFO); }

    private void say(String s, int kind) {
        runOnUiThread(() -> {
            if (status == null) return;
            if (s == null || s.isEmpty()) { status.setVisibility(View.GONE); if (progress != null) progress.setVisibility(View.GONE); return; }
            status.setText(s);
            status.setVisibility(View.VISIBLE);
            status.setTextColor(kind == ERR ? Ui.DANGER : (kind == OK ? Ui.PRIMARY_DARK : Ui.TEXT));
            status.setBackground(Ui.rounded(kind == ERR ? android.graphics.Color.rgb(250, 235, 233) : (kind == OK ? Ui.SOFT : android.graphics.Color.rgb(238, 242, 240)), 14, this));
            if (progress != null) progress.setVisibility(kind == BUSY ? View.VISIBLE : View.GONE);
        });
    }

    private void googleSignIn() {
        final String wc = FirebaseBoot.webClientId(this);
        if (wc.isEmpty()) { say("دخول Google غير جاهز بعد بهالنسخة.", ERR); return; }
        say("جاري فتح حسابات Google...", BUSY);
        try {
            GetGoogleIdOption opt = new GetGoogleIdOption.Builder().setFilterByAuthorizedAccounts(false).setServerClientId(wc).build();
            GetCredentialRequest req = new GetCredentialRequest.Builder().addCredentialOption(opt).build();
            CredentialManager.create(this).getCredentialAsync(this, req, null, getMainExecutor(), new CredentialManagerCallback<GetCredentialResponse, GetCredentialException>() {
                @Override public void onResult(GetCredentialResponse r) {
                    try {
                        if (r.getCredential() instanceof CustomCredential && GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL.equals(r.getCredential().getType())) {
                            GoogleIdTokenCredential gc = GoogleIdTokenCredential.createFrom(((CustomCredential) r.getCredential()).getData());
                            AuthCredential ac = GoogleAuthProvider.getCredential(gc.getIdToken(), null);
                            FirebaseAuth.getInstance().signInWithCredential(ac).addOnCompleteListener(t -> {
                                if (t.isSuccessful()) afterSignIn(false); else say("تعذّر الدخول بـGoogle.", ERR);
                            });
                        } else say("نوع الحساب غير مدعوم.", ERR);
                    } catch (Throwable e) { say("تعذّر الدخول بـGoogle.", ERR); }
                }
                @Override public void onError(GetCredentialException e) { say("تم إلغاء الدخول أو تعذّر الوصول لحسابات Google.", ERR); }
            });
        } catch (Throwable e) { say("تعذّر فتح Google. تأكد من خدمات Google بالجوال.", ERR); }
    }

    private boolean fieldsOk() {
        String e = email.getText().toString().trim(), p = pass.getText().toString();
        if (!e.contains("@") || p.length() < 6) { say("اكتب إيميل صحيح وكلمة سر 6 أحرف على الأقل.", ERR); return false; }
        return true;
    }

    private void emailSignIn() {
        if (!fieldsOk()) return;
        say("جاري الدخول...", BUSY);
        FirebaseAuth.getInstance().signInWithEmailAndPassword(email.getText().toString().trim(), pass.getText().toString())
                .addOnCompleteListener(t -> { if (t.isSuccessful()) afterSignIn(false); else say("الإيميل أو كلمة السر غلط.", ERR); });
    }

    private void emailSignUp() {
        if (!fieldsOk()) return;
        say("جاري إنشاء الحساب...", BUSY);
        FirebaseAuth.getInstance().createUserWithEmailAndPassword(email.getText().toString().trim(), pass.getText().toString())
                .addOnCompleteListener(t -> {
                    if (!t.isSuccessful()) { say("تعذّر إنشاء الحساب. ممكن الإيميل مستخدم أو كلمة السر ضعيفة.", ERR); return; }
                    FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
                    if (u != null) u.sendEmailVerification();
                    say("بعتنا رابط تفعيل لإيميلك. افتحه وبعدين اضغط «فعّلت الإيميل، تابع».", OK);
                    runOnUiThread(() -> verifyBtn.setVisibility(View.VISIBLE));
                });
    }

    private void resetPassword() {
        String e = email.getText().toString().trim();
        if (!e.contains("@")) { say("اكتب إيميلك أولاً.", ERR); return; }
        FirebaseAuth.getInstance().sendPasswordResetEmail(e).addOnCompleteListener(t -> say("إذا الإيميل مسجّل بنبعتلك رابط تغيير كلمة السر.", OK));
    }

    /** reload=true re-reads the user (after the email link was opened). Then bind (or recover) on the server with a fresh ID token. */
    private void afterSignIn(boolean reload) {
        final FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
        if (u == null) { say("سجّل دخول أولاً.", ERR); return; }
        say("جاري التحقق...", BUSY);
        u.reload().addOnCompleteListener(rt -> {
            FirebaseUser u2 = FirebaseAuth.getInstance().getCurrentUser();
            if (u2 == null) { say("سجّل دخول أولاً.", ERR); return; }
            boolean pw = false;
            for (com.google.firebase.auth.UserInfo ui : u2.getProviderData()) if ("password".equals(ui.getProviderId())) pw = true;
            if (pw && !u2.isEmailVerified()) {
                u2.sendEmailVerification();
                say("لازم تفعّل إيميلك أولاً. بعتنالك رابط جديد.", ERR);
                runOnUiThread(() -> { if (verifyBtn != null) verifyBtn.setVisibility(View.VISIBLE); });
                return;
            }
            u2.getIdToken(true).addOnCompleteListener(tt -> {
                if (!tt.isSuccessful() || tt.getResult() == null || tt.getResult().getToken() == null) { say("تعذّر الحصول على إذن الدخول.", ERR); return; }
                final String tok = tt.getResult().getToken();
                new Thread(() -> {
                    try {
                        PairApi.Result r = recover ? PairApi.recover(tok) : PairApi.bind(tok);
                        if (r.code == 200 || r.code == 204) {
                            getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("acct_bound", true).apply();
                            runOnUiThread(() -> { setResult(RESULT_OK); finish(); });
                        } else if (r.code == 409) say("وصلت الحد الأقصى من الأجهزة لهالحساب (5). افصل جهاز قبل ما تضيف هاد.", ERR);
                        else if (r.code == 403) say("الإيميل لسا مو مفعّل.", ERR);
                        else if (r.code == 401) say("رفض الخادم الدخول. تأكد من وقت الجوال وجرّب مرة ثانية.", ERR);
                        else say("تعذّر الربط بالحساب (" + r.code + ").", ERR);
                    } catch (Throwable e) { say("تعذّر الاتصال بالخادم.", ERR); }
                }, "acct-bind").start();
            });
        });
    }
}
