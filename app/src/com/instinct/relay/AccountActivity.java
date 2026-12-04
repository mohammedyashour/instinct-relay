package com.instinct.relay;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.KeyguardManager;
import android.content.ClipData;
import android.content.SharedPreferences;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.os.Bundle;
import android.view.View;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import com.google.zxing.BarcodeFormat;
import com.google.zxing.common.BitMatrix;
import com.google.zxing.qrcode.QRCodeWriter;

import org.json.JSONObject;

import java.util.Arrays;

/**
 * Account screen (public build): link this phone's assistant channel, show the link blob ONCE, revoke it, or delete everything on the server.
 * The account is the phone itself (its Keystore key); there is no password and no link to click.
 */
public class AccountActivity extends Activity {
    private static final int REQ_LOCK = 7402, REQ_AUTH = 7403, REQ_RECOVER = 7404;
    private TextView status;
    private String pendingAction; // "link" or "delete"

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().setFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE, android.view.WindowManager.LayoutParams.FLAG_SECURE);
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

        // hero card: title, explanation and live link status, with Fanak
        LinearLayout hero = Ui.heroCard(this);
        hero.setOrientation(LinearLayout.HORIZONTAL);
        hero.setGravity(android.view.Gravity.CENTER_VERTICAL);
        hero.setPadding(Ui.dp(this, 15), Ui.dp(this, 13), Ui.dp(this, 15), Ui.dp(this, 13));
        LinearLayout copy = new LinearLayout(this);
        copy.setOrientation(LinearLayout.VERTICAL);
        TextView heading = Ui.title(this, "تسجيل الدخول\nوالربط", 20, Color.WHITE);
        heading.setGravity(android.view.Gravity.RIGHT);
        heading.setLineSpacing(Ui.dp(this, 1), 1f);
        copy.addView(heading);
        TextView detail = new TextView(this);
        detail.setText("سجّل دخولك بحساب Google أو بالبريد وكلمة السر، واربط جوالك بمساعدك Instinct. الأوامر والردود بتنتقل مشفّرة، والخادم ما بيشوف محتواها.");
        detail.setGravity(android.view.Gravity.RIGHT);
        detail.setTextSize(11);
        detail.setTextColor(Color.rgb(220, 239, 228));
        detail.setLineSpacing(Ui.dp(this, 3), 1f);
        LinearLayout.LayoutParams dp = new LinearLayout.LayoutParams(-1, -2);
        dp.topMargin = Ui.dp(this, 5);
        copy.addView(detail, dp);
        status = new TextView(this);
        status.setTextSize(11);
        status.setTypeface(android.graphics.Typeface.DEFAULT_BOLD);
        status.setTextColor(Color.rgb(157, 205, 169));
        status.setBackground(Ui.rounded(Color.rgb(9, 60, 48), 14, this));
        status.setPadding(Ui.dp(this, 10), Ui.dp(this, 5), Ui.dp(this, 10), Ui.dp(this, 5));
        LinearLayout.LayoutParams stLp = new LinearLayout.LayoutParams(-2, -2);
        stLp.topMargin = Ui.dp(this, 8);
        copy.addView(status, stLp);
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

        if (!PairApi.enabled() || Account.baked()) {
            status.setText(Account.baked() ? "هاي النسخة الخاصة، مربوطة بطريقتها القديمة." : "الربط غير مفعّل.");
            return;
        }

        // card 1: linking
        root.addView(sectionTitle("الربط"));
        LinearLayout linkCard = Ui.card(this);
        linkCard.setPadding(Ui.dp(this, 16), Ui.dp(this, 14), Ui.dp(this, 16), Ui.dp(this, 14));
        TextView link = Ui.button(this, "ربط الحساب / إصدار رمز جديد", true);
        link.setMinHeight(Ui.dp(this, 48)); link.setMinimumHeight(Ui.dp(this, 48));
        link.setOnClickListener(v -> askLock("link"));
        linkCard.addView(link);
        TextView dc = Ui.button(this, "تأكد إن الأوامر بتوصل والتطبيق مسكّر", false);
        dc.setMinHeight(Ui.dp(this, 46)); dc.setMinimumHeight(Ui.dp(this, 46));
        LinearLayout.LayoutParams dcLp = new LinearLayout.LayoutParams(-1, -2);
        dcLp.topMargin = Ui.dp(this, 8);
        linkCard.addView(dc, dcLp);
        dc.setOnClickListener(v -> startActivity(new Intent(this, DeliveryCheckActivity.class)));
        root.addView(linkCard);

        // card 2: account
        root.addView(sectionTitle("الحساب"));
        LinearLayout acctCard = Ui.card(this);
        acctCard.setPadding(Ui.dp(this, 16), Ui.dp(this, 14), Ui.dp(this, 16), Ui.dp(this, 14));
        TextView rec = Ui.button(this, "استرجاع حسابي على هالجوال", false);
        rec.setMinHeight(Ui.dp(this, 46)); rec.setMinimumHeight(Ui.dp(this, 46));
        rec.setOnClickListener(v -> startActivityForResult(new Intent(this, AuthActivity.class).putExtra("mode", "recover"), REQ_RECOVER));
        acctCard.addView(rec);
        TextView so = Ui.button(this, "تسجيل الخروج من الحساب", false);
        so.setMinHeight(Ui.dp(this, 46)); so.setMinimumHeight(Ui.dp(this, 46));
        LinearLayout.LayoutParams soLp = new LinearLayout.LayoutParams(-1, -2);
        soLp.topMargin = Ui.dp(this, 8);
        acctCard.addView(so, soLp);
        so.setOnClickListener(v -> { try { if (FirebaseBoot.init(this)) com.google.firebase.auth.FirebaseAuth.getInstance().signOut(); } catch (Throwable ignored) { } toast("تم تسجيل الخروج. ربط المساعد بيضل شغال"); });
        root.addView(acctCard);

        // card 3: danger zone
        TextView dz = sectionTitle("منطقة الخطر");
        dz.setTextColor(Ui.DANGER);
        root.addView(dz);
        LinearLayout dangerCard = Ui.card(this);
        dangerCard.setPadding(Ui.dp(this, 16), Ui.dp(this, 14), Ui.dp(this, 16), Ui.dp(this, 14));
        TextView unlink = Ui.button(this, "فصل المساعد", false);
        unlink.setMinHeight(Ui.dp(this, 46)); unlink.setMinimumHeight(Ui.dp(this, 46));
        unlink.setTextColor(Ui.DANGER);
        unlink.setOnClickListener(v -> new AlertDialog.Builder(this).setMessage("فصل المساعد؟ بيتوقف عن إرسال الأوامر فوراً.")
                .setPositiveButton("فصل", (d, w) -> {
                    Mailbox.forgetLocal(this); // local first
                    bg(PairApi::revokeAssistantToken, r -> { toast(r.code < 300 ? "تم الفصل" : "فُصل على الهاتف، والخادم لم يؤكد"); refresh(); });
                }).setNegativeButton("إلغاء", null).show());
        dangerCard.addView(unlink);
        TextView del = Ui.button(this, "حذف كل بياناتي من الخادم", false);
        del.setMinHeight(Ui.dp(this, 46)); del.setMinimumHeight(Ui.dp(this, 46));
        del.setTextColor(Ui.DANGER);
        LinearLayout.LayoutParams delLp = new LinearLayout.LayoutParams(-1, -2);
        delLp.topMargin = Ui.dp(this, 8);
        dangerCard.addView(del, delLp);
        del.setOnClickListener(v -> new AlertDialog.Builder(this).setMessage("بيتم حذف كل شي عالخادم: الأجهزة المرتبطة، الأوامر، الردود والذاكرة. ما في رجعة.")
                .setPositiveButton("حذف", (d, w) -> askLock("delete")).setNegativeButton("إلغاء", null).show());
        root.addView(dangerCard);
                refresh();
    }

    private TextView sectionTitle(String t) {
        TextView v = Ui.title(this, t, 13, Ui.PRIMARY);
        v.setPadding(Ui.dp(this, 6), Ui.dp(this, 14), Ui.dp(this, 6), Ui.dp(this, 8));
        return v;
    }

    @Override protected void onResume() { super.onResume(); if (status != null) refresh(); }

    private void refresh() {
        status.setText(Account.linked(this) ? "الحالة: مربوط" : "الحالة: غير مربوط");
        SharedPreferences sp = getSharedPreferences("settings", MODE_PRIVATE);
        if (sp.getBoolean("acct_moved_notice", false)) {
            sp.edit().putBoolean("acct_moved_notice", false).apply();
            new AlertDialog.Builder(this).setMessage("تم فصل هذا الجوال لأن حسابك انتقل لجوال آخر. إذا مش إنت اللي عملت هيك، غيّر كلمة سر حسابك فوراً.").setPositiveButton("تم", null).show();
        }
    }

    private void askLock(String action) {
        KeyguardManager km = (KeyguardManager) getSystemService(KEYGUARD_SERVICE);
        if (!km.isDeviceSecure()) { toast("فعّل قفل الشاشة أولاً"); return; }
        Intent i = km.createConfirmDeviceCredentialIntent("تأكيد", "أكّد هويتك لإكمال العملية");
        if (i == null) return;
        pendingAction = action;
        startActivityForResult(i, REQ_LOCK);
    }

    @Override protected void onActivityResult(int req, int res, Intent data) {
        if (req == REQ_AUTH) { if (res == RESULT_OK) doLink(); else toast("الربط بيتطلب تسجيل دخول"); return; }
        if (req == REQ_RECOVER) { refresh(); toast(res == RESULT_OK ? "تم نقل حسابك لهالجوال. اضغط «ربط الحساب» لإصدار رمز جديد" : "لم يتم الاسترجاع"); return; }
        if (req != REQ_LOCK) { super.onActivityResult(req, res, data); return; }
        String a = pendingAction; pendingAction = null;
        if (res != RESULT_OK || a == null) { toast("لم يتم التأكيد"); return; }
        if ("link".equals(a)) doLink(); else if ("delete".equals(a)) doDelete();
    }

    private void doLink() {
        status.setText("جاري الربط...");
        bg(() -> {
            byte[] key = PairCrypto.rand(32);
            PairApi.Result r = PairApi.issueAssistantToken();
            if (r.code != 200 || r.json == null || r.json.optString("assistant_token").isEmpty()) return r;
            String token = r.json.getString("assistant_token");
            try {
                // new key every time: old frames and an old key are dead, counters restart
                PairChannel.forget(this, Mailbox.ASSISTANT);
                PairCrypto.saveDataKey(this, Mailbox.ASSISTANT, key);
                PairChannel.setSections(this, Mailbox.ASSISTANT, Arrays.asList("cmd", "reply", "mem"));
                getSharedPreferences("settings", MODE_PRIVATE).edit().putBoolean("acct_linked", true).commit();
            } catch (Throwable e) {
                Mailbox.forgetLocal(this);
                try { PairApi.revokeAssistantToken(); } catch (Throwable ignored) {}
                Arrays.fill(key, (byte) 0);
                return new PairApi.Result(-2, null);
            }
            JSONObject blob = new JSONObject().put("v", 1).put("server", PairApi.ORIGIN).put("phone_id", PairCrypto.phoneId()).put("token", token).put("key", PairCrypto.b64u(key));
            Arrays.fill(key, (byte) 0);
            return new PairApi.Result(200, blob);
        }, r -> {
            refresh();
            if (r.code == 200 && (isFinishing() || isDestroyed())) { PollService.kick(getApplicationContext()); toast("الربط تم بس الرمز ما انعرض لأنك طلعت من الشاشة. اضغط ربط مرة ثانية لرمز جديد"); return; }
            if (r.code == 403 && r.json != null && "account_required".equals(r.json.optString("error"))) { toast("سجّل دخول بحسابك أولاً"); startActivityForResult(new Intent(AccountActivity.this, AuthActivity.class), REQ_AUTH); return; }
            if (r.code == 401) toast("رفض الخادم الطلب. تأكد أن وقت الهاتف مضبوط تلقائياً");
            else if (r.code == -2) toast("تعذّر حفظ المفتاح على الهاتف، تم إلغاء الربط");
            else if (r.code == 200) { PollService.kick(AccountActivity.this); showBlobOnce("instinct-assistant1:" + PairCrypto.b64u(r.json.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8))); }
            else if (r.code != 599) toast("تعذّر الربط (" + r.code + ")");
        });
    }

    private void doDelete() {
        bg(PairApi::deleteAccount, r -> {
            if (r.code == 204 || r.code == 200) {
                Mailbox.forgetLocal(this); PairCrypto.dropAllDataKeys(this); PairChannel.forgetAll(this);
                toast("انحذفت كل بياناتك من الخادم");
            } else if (r.code != 599) toast("تعذّر الحذف (" + r.code + ")");
            refresh();
        });
    }

    /** The link blob (server, phone id, assistant token, data key) is shown here once and kept nowhere. */
    private void showBlobOnce(final String blob) {
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        int p = Ui.dp(this, 16);
        box.setPadding(p, p, p, 0);
        box.addView(Ui.label(this, "هاد الرمز بيظهر مرة وحدة بس. انسخه أو امسحه وسلّمه لمساعدك Instinct. انتبه: أي حدا معو هالرمز بيقدر يتصل من جوالك ويقرا جهات الاتصال ويغيّر إعدادات التطبيق، من غير ما يطلب موافقتك على الجوال. لا تبعته لحدا ما بتثق فيه."));
        try {
            BitMatrix m = new QRCodeWriter().encode(blob, BarcodeFormat.QR_CODE, 640, 640);
            Bitmap bmp = Bitmap.createBitmap(640, 640, Bitmap.Config.ARGB_8888);
            for (int x = 0; x < 640; x++) for (int y = 0; y < 640; y++) bmp.setPixel(x, y, m.get(x, y) ? Color.BLACK : Color.WHITE);
            ImageView iv = new ImageView(this);
            iv.setImageBitmap(bmp);
            box.addView(iv, new LinearLayout.LayoutParams(Ui.dp(this, 240), Ui.dp(this, 240)));
        } catch (Throwable ignored) {}
        AlertDialog dlg = new AlertDialog.Builder(this).setTitle("رمز ربط المساعد").setView(box).setCancelable(false)
                .setPositiveButton("نسخ", (d, w) -> {
                    ClipboardManager cm = (ClipboardManager) getSystemService(CLIPBOARD_SERVICE);
                    ClipData cd = ClipData.newPlainText("instinct-link", blob);
                    if (android.os.Build.VERSION.SDK_INT >= 33) {
                        android.os.PersistableBundle pb = new android.os.PersistableBundle();
                        pb.putBoolean("android.content.extra.IS_SENSITIVE", true);
                        cd.getDescription().setExtras(pb);
                    }
                    cm.setPrimaryClip(cd);
                    toast("تم النسخ. رح تنمسح الحافظة تلقائياً بعد دقيقة");
                    final ClipboardManager fcm = cm;
                    new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
                        try { ClipData cur = fcm.getPrimaryClip(); if (cur == null || cur.getItemCount() == 0 || cur.getItemAt(0).getText() == null || !blob.contentEquals(cur.getItemAt(0).getText())) return; if (android.os.Build.VERSION.SDK_INT >= 28) fcm.clearPrimaryClip(); else fcm.setPrimaryClip(ClipData.newPlainText("", "")); } catch (Throwable ignored) {}
                    }, 60000);
                })
                .setNeutralButton("مشاركة", null).setNegativeButton("تم", (dd, ww) -> {
                    android.content.SharedPreferences sp = getSharedPreferences("settings", MODE_PRIVATE);
                    if (!sp.getBoolean("delivery_check_shown", false)) { sp.edit().putBoolean("delivery_check_shown", true).apply(); startActivity(new Intent(this, DeliveryCheckActivity.class)); }
                }).create();
        dlg.getWindow().setFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE, android.view.WindowManager.LayoutParams.FLAG_SECURE);
        dlg.show();
        // share: stays open (the code is shown only once). Goes to the app the user picks; that app keeps it in its history.
        dlg.getButton(AlertDialog.BUTTON_NEUTRAL).setOnClickListener(v -> new AlertDialog.Builder(this)
                .setMessage("الرمز رح يروح للتطبيق اللي بتختاره (واتساب مثلاً) وبيضل بسجل المحادثة. أي حدا بيشوفه بيتحكم بجوالك. ابعته بس لمساعدك أو لحدا بتثق فيه، وامسح الرسالة بعدين.")
                .setPositiveButton("مشاركة", (d2, w2) -> {
                    android.content.Intent si = new android.content.Intent(android.content.Intent.ACTION_SEND).setType("text/plain").putExtra(android.content.Intent.EXTRA_TEXT, blob);
                    startActivity(android.content.Intent.createChooser(si, "مشاركة رمز الربط"));
                }).setNegativeButton("إلغاء", null).show());
    }

    private interface Job { PairApi.Result run() throws Exception; }
    private interface Done { void ok(PairApi.Result r); }
    private void bg(Job j, Done d) {
        new Thread(() -> {
            PairApi.Result r;
            try { r = j.run(); } catch (Throwable e) { r = new PairApi.Result(599, null); }
            final PairApi.Result rr = r;
            runOnUiThread(() -> { if (!isFinishing()) { if (rr.code == 599) toast("تعذّر الاتصال بالخادم"); d.ok(rr); } });
        }).start();
    }
    private void toast(String s) { Toast.makeText(this, s, Toast.LENGTH_LONG).show(); }
}
