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
    private TextView verifyBtn;
    private boolean recover;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        recover = "recover".equals(getIntent().getStringExtra("mode"));
        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        sv.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 16);
        root.setPadding(p, p * 2, p, p);
        sv.addView(root);
        setContentView(sv);
        root.addView(Ui.title(this, recover ? "استرجاع حسابي" : "تسجيل الدخول", 22, Ui.TEXT));
        root.addView(Ui.label(this, recover
                ? "سجّل دخول بنفس الحساب عشان ننقل ربط المساعد لهالجوال. الجوال القديم بينفصل. بيانات الذاكرة المشفّرة ما بتنتقل."
                : "حسابك بيتخزّن عنا بالإيميل ومعرّف الحساب بس. الخدمة بتشتغل عبر Firebase تبع Google."));
        status = Ui.label(this, "");
        if (!FirebaseBoot.init(this)) {
            status.setText("تسجيل الدخول غير مفعّل بهالنسخة.");
            root.addView(status);
            return;
        }
        TextView g = Ui.button(this, "الدخول بحساب Google", true);
        g.setOnClickListener(v -> googleSignIn());
        root.addView(g);
        root.addView(Ui.label(this, "أو بالإيميل:"));
        email = Ui.searchField(this, "الإيميل");
        email.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS);
        root.addView(email);
        pass = Ui.searchField(this, "كلمة السر (6 أحرف على الأقل)");
        pass.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        root.addView(pass);
        TextView in = Ui.button(this, "دخول", false);
        in.setOnClickListener(v -> emailSignIn());
        root.addView(in);
        TextView up = Ui.button(this, "إنشاء حساب جديد", false);
        up.setOnClickListener(v -> emailSignUp());
        root.addView(up);
        TextView fg = Ui.button(this, "نسيت كلمة السر", false);
        fg.setOnClickListener(v -> resetPassword());
        root.addView(fg);
        verifyBtn = Ui.button(this, "فعّلت الإيميل، تابع", false);
        verifyBtn.setVisibility(View.GONE);
        verifyBtn.setOnClickListener(v -> afterSignIn(true));
        root.addView(verifyBtn);
        root.addView(status);
        FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
        if (u != null) status.setText("مسجّل دخول: " + u.getEmail());
    }

    private void say(String s) { runOnUiThread(() -> status.setText(s)); }

    private void googleSignIn() {
        final String wc = FirebaseBoot.webClientId(this);
        if (wc.isEmpty()) { say("دخول Google غير جاهز بعد بهالنسخة."); return; }
        say("جاري فتح حسابات Google...");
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
                                if (t.isSuccessful()) afterSignIn(false); else say("تعذّر الدخول بـGoogle.");
                            });
                        } else say("نوع الحساب غير مدعوم.");
                    } catch (Throwable e) { say("تعذّر الدخول بـGoogle."); }
                }
                @Override public void onError(GetCredentialException e) { say("تم إلغاء الدخول أو تعذّر الوصول لحسابات Google."); }
            });
        } catch (Throwable e) { say("تعذّر فتح Google. تأكد من خدمات Google بالجوال."); }
    }

    private boolean fieldsOk() {
        String e = email.getText().toString().trim(), p = pass.getText().toString();
        if (!e.contains("@") || p.length() < 6) { say("اكتب إيميل صحيح وكلمة سر 6 أحرف على الأقل."); return false; }
        return true;
    }

    private void emailSignIn() {
        if (!fieldsOk()) return;
        say("جاري الدخول...");
        FirebaseAuth.getInstance().signInWithEmailAndPassword(email.getText().toString().trim(), pass.getText().toString())
                .addOnCompleteListener(t -> { if (t.isSuccessful()) afterSignIn(false); else say("الإيميل أو كلمة السر غلط."); });
    }

    private void emailSignUp() {
        if (!fieldsOk()) return;
        say("جاري إنشاء الحساب...");
        FirebaseAuth.getInstance().createUserWithEmailAndPassword(email.getText().toString().trim(), pass.getText().toString())
                .addOnCompleteListener(t -> {
                    if (!t.isSuccessful()) { say("تعذّر إنشاء الحساب. ممكن الإيميل مستخدم أو كلمة السر ضعيفة."); return; }
                    FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
                    if (u != null) u.sendEmailVerification();
                    say("بعتنا رابط تفعيل لإيميلك. افتحه وبعدين اضغط «فعّلت الإيميل، تابع».");
                    runOnUiThread(() -> verifyBtn.setVisibility(View.VISIBLE));
                });
    }

    private void resetPassword() {
        String e = email.getText().toString().trim();
        if (!e.contains("@")) { say("اكتب إيميلك أولاً."); return; }
        FirebaseAuth.getInstance().sendPasswordResetEmail(e).addOnCompleteListener(t -> say("إذا الإيميل مسجّل بنبعتلك رابط تغيير كلمة السر."));
    }

    /** reload=true re-reads the user (after the email link was opened). Then bind (or recover) on the server with a fresh ID token. */
    private void afterSignIn(boolean reload) {
        final FirebaseUser u = FirebaseAuth.getInstance().getCurrentUser();
        if (u == null) { say("سجّل دخول أولاً."); return; }
        say("جاري التحقق...");
        u.reload().addOnCompleteListener(rt -> {
            FirebaseUser u2 = FirebaseAuth.getInstance().getCurrentUser();
            if (u2 == null) { say("سجّل دخول أولاً."); return; }
            boolean pw = false;
            for (com.google.firebase.auth.UserInfo ui : u2.getProviderData()) if ("password".equals(ui.getProviderId())) pw = true;
            if (pw && !u2.isEmailVerified()) {
                u2.sendEmailVerification();
                say("لازم تفعّل إيميلك أولاً. بعتنالك رابط جديد.");
                runOnUiThread(() -> { if (verifyBtn != null) verifyBtn.setVisibility(View.VISIBLE); });
                return;
            }
            u2.getIdToken(true).addOnCompleteListener(tt -> {
                if (!tt.isSuccessful() || tt.getResult() == null || tt.getResult().getToken() == null) { say("تعذّر الحصول على إذن الدخول."); return; }
                final String tok = tt.getResult().getToken();
                new Thread(() -> {
                    try {
                        PairApi.Result r = recover ? PairApi.recover(tok) : PairApi.bind(tok);
                        if (r.code == 200 || r.code == 204) {
                            getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("acct_bound", true).apply();
                            runOnUiThread(() -> { setResult(RESULT_OK); finish(); });
                        } else if (r.code == 409) say("وصلت الحد الأقصى من الأجهزة لهالحساب (5). افصل جهاز قبل ما تضيف هاد.");
                        else if (r.code == 403) say("الإيميل لسا مو مفعّل.");
                        else if (r.code == 401) say("رفض الخادم الدخول. تأكد من وقت الجوال وجرّب مرة ثانية.");
                        else say("تعذّر الربط بالحساب (" + r.code + ").");
                    } catch (Throwable e) { say("تعذّر الاتصال بالخادم."); }
                }, "acct-bind").start();
            });
        });
    }
}
