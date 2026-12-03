package com.instinct.relay;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.KeyguardManager;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;

import com.google.zxing.integration.android.IntentIntegrator;
import com.google.zxing.integration.android.IntentResult;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

/**
 * Link the website by scanning its QR (or typing the short code), approve it on the phone, and manage linked browsers.
 * Switched off until PairApi.ORIGIN is set (after QA + deploy). No version ships with it reachable before that.
 */
public class LinkDeviceActivity extends Activity {
    private static final int REQ_CONFIRM = 7301;
    private LinearLayout list;
    private TextView status;

    // state of the pairing being approved
    private String pSid, pBrowserPub, pName;
    private byte[] pBrowserRaw;
    private List<String> pSections;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        // a pairing screen never shows in recents or screenshots
        getWindow().setFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE, android.view.WindowManager.LayoutParams.FLAG_SECURE);
        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        sv.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int p = Ui.dp(this, 16);
        root.setPadding(p, p * 2, p, p);
        sv.addView(root);
        setContentView(sv);

        root.addView(Ui.title(this, "ربط المتصفح", 22, Ui.TEXT));
        TextView hint = Ui.label(this, "افتح صفحة الربط في المتصفح، ثم امسح الرمز بالكاميرا. لن يتم ربط أي شيء قبل ما تضغط موافقة وتؤكد القفل.");
        root.addView(hint);
        status = Ui.label(this, "");
        root.addView(status);

        if (!PairApi.enabled()) {
            status.setText("الربط غير مفعّل في هذا الإصدار.");
            return;
        }
        TextView scan = Ui.button(this, "مسح رمز QR", true);
        scan.setOnClickListener(v -> new IntentIntegrator(this).setDesiredBarcodeFormats(IntentIntegrator.QR_CODE)
                .setBeepEnabled(false).setOrientationLocked(false).setPrompt("وجّه الكاميرا إلى الرمز في المتصفح").initiateScan());
        root.addView(scan);
        TextView manual = Ui.button(this, "إدخال الرمز يدوياً", false);
        manual.setOnClickListener(v -> askManualCode());
        root.addView(manual);

        root.addView(Ui.sectionTitle(this, "الأجهزة المرتبطة"));
        list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        root.addView(list);
        TextView all = Ui.button(this, "فصل كل الأجهزة", false);
        all.setOnClickListener(v -> new AlertDialog.Builder(this).setMessage("فصل كل المتصفحات المرتبطة؟")
                .setPositiveButton("فصل الكل", (d, w) -> {
                    PairCrypto.dropAllDataKeys(this); PairChannel.forgetAll(this); // local first: this phone stops trusting every browser right now
                    bg(PairApi::revokeAll, r -> { toast(r.code < 300 ? "تم الفصل" : "فُصلت الأجهزة على هذا الهاتف، لكن الخادم لم يؤكد. افتح هذه الشاشة عند توفر الاتصال وأعد المحاولة"); loadDevices(); });
                })
                .setNegativeButton("إلغاء", null).show());
        root.addView(all);
        loadDevices();
    }

    // ---------- scan / manual ----------
    @Override protected void onActivityResult(int req, int res, Intent data) {
        if (req == REQ_CONFIRM) {
            if (res == RESULT_OK) doApprove(); else { toast("لم يتم التأكيد، لم يُربط شيء"); clearPending(); }
            return;
        }
        IntentResult r = IntentIntegrator.parseActivityResult(req, res, data);
        if (r == null || r.getContents() == null) { super.onActivityResult(req, res, data); return; }
        handleQr(r.getContents());
    }

    private void handleQr(String content) {
        try {
            Uri u = Uri.parse(content);
            if (!"instinctpair".equals(u.getScheme()) || !"v1".equals(u.getAuthority())) { toast("هذا ليس رمز ربط من التطبيق"); return; }
            String s = u.getQueryParameter("s"), sid = u.getQueryParameter("sid"), k = u.getQueryParameter("k");
            // hard origin allowlist: refuse any QR that points anywhere else
            if (s == null || !s.equalsIgnoreCase(PairApi.ORIGIN)) { toast("رمز من خادم غير معروف، تم رفضه"); return; }
            beginApproval(sid, k, null);
        } catch (Exception e) { toast("رمز غير صالح"); }
    }

    private void askManualCode() {
        EditText et = new EditText(this);
        et.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS);
        et.setHint("الرمز (8 أحرف)");
        new AlertDialog.Builder(this).setTitle("رمز الربط").setView(et)
                .setPositiveButton("متابعة", (d, w) -> {
                    String code = et.getText().toString().trim();
                    if (!code.matches("[A-Za-z2-9]{8}")) { toast("الرمز غير صحيح"); return; }
                    bg(() -> PairApi.resolve(code), r -> {
                        if (r.code != 200 || r.json == null) { toast("الرمز غير صحيح أو منتهي"); return; }
                        try { beginApproval(r.json.getString("sid"), r.json.getString("browser_pub"), r.json.optJSONArray("requested_sections")); }
                        catch (Exception e) { toast("رد غير صالح من الخادم"); }
                    });
                }).setNegativeButton("إلغاء", null).show();
    }

    // ---------- approve dialog ----------
    private void beginApproval(String sid, String browserPub, JSONArray requested) {
        try {
            if (sid == null || !sid.matches("[A-Za-z0-9_-]{22}")) throw new IllegalArgumentException();
            byte[] raw = browserPub == null ? null : PairCrypto.unb64u(browserPub);
            if (raw == null || raw.length != 65 || raw[0] != 4) throw new IllegalArgumentException();
            KeyguardManager km = (KeyguardManager) getSystemService(KEYGUARD_SERVICE);
            if (!km.isDeviceSecure()) { toast("فعّل قفل الشاشة أولاً (بصمة أو رمز) قبل ربط أي جهاز"); return; }
            pSid = sid; pBrowserPub = browserPub; pBrowserRaw = raw;
            String code = PairCrypto.verifyCode(raw, PairCrypto.phonePub());

            LinearLayout box = new LinearLayout(this);
            box.setOrientation(LinearLayout.VERTICAL);
            box.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
            int p = Ui.dp(this, 20);
            box.setPadding(p, p / 2, p, 0);
            box.addView(Ui.label(this, "الخادم: " + PairApi.ORIGIN.replace("https://", "")));
            TextView t = Ui.label(this, "رمز التحقق، لازم يكون نفس الأرقام اللي ظاهرة في المتصفح:");
            box.addView(t);
            TextView big = Ui.title(this, code.substring(0, 4) + " " + code.substring(4), 32, Ui.PRIMARY);
            big.setGravity(Gravity.CENTER);
            box.addView(big);
            EditText name = new EditText(this);
            name.setHint("اسم الجهاز"); name.setText("المتصفح"); name.setSingleLine(true); name.setInputType(InputType.TYPE_CLASS_TEXT);
            box.addView(name);
            box.addView(Ui.label(this, "ماذا يُسمح للمتصفح؟ (الحالة والاتصال دائماً مفعّلان. المكالمات والرسائل لا تُرسل من المتصفح أبداً)"));
            CheckBox cChat = new CheckBox(this); cChat.setText("المحادثة");
            CheckBox cHealth = new CheckBox(this); cHealth.setText("الصحة (بيانات حساسة)");
            CheckBox cMem = new CheckBox(this); cMem.setText("الذاكرة (بيانات حساسة)");
            box.addView(cChat); box.addView(cHealth); box.addView(cMem);
            new AlertDialog.Builder(this).setTitle("ربط متصفح جديد").setView(box)
                    .setPositiveButton("موافقة", (d, w) -> {
                        String n = name.getText().toString().replaceAll("[\\p{Cntrl}\\r\\n]+", " ").trim();
                        if (n.isEmpty()) n = "المتصفح";
                        if (n.length() > 64) n = n.substring(0, 64);
                        pName = n;
                        pSections = new ArrayList<>();
                        pSections.add("relay");
                        if (cChat.isChecked()) pSections.add("chat");
                        if (cHealth.isChecked()) pSections.add("health");
                        if (cMem.isChecked()) pSections.add("memory");
                        confirmLock();
                    })
                    .setNegativeButton("رفض", (d, w) -> clearPending())
                    .setOnCancelListener(d -> clearPending()).show();
        } catch (Exception e) { toast("رمز ربط غير صالح"); clearPending(); }
    }

    /** The user must unlock the phone (fingerprint / PIN) right before approving. */
    private void confirmLock() {
        KeyguardManager km = (KeyguardManager) getSystemService(KEYGUARD_SERVICE);
        Intent i = km.createConfirmDeviceCredentialIntent("تأكيد ربط المتصفح", "أكّد هويتك لربط هذا المتصفح");
        if (i == null) { toast("لا يوجد قفل شاشة"); clearPending(); return; }
        startActivityForResult(i, REQ_CONFIRM);
    }

    private void doApprove() {
        final String sid = pSid, bpub = pBrowserPub, name = pName; final byte[] braw = pBrowserRaw; final List<String> secs = pSections;
        if (sid == null || braw == null || secs == null) { toast("انقطعت العملية، ابدأ الربط من جديد"); return; }
        status.setText("جاري الربط...");
        bg(() -> {
            byte[] dataKey = PairCrypto.rand(32);
            String wrapped = PairCrypto.wrap(braw, sid, dataKey);
            PairApi.Result r = PairApi.approve(sid, bpub, wrapped, name, secs);
            if (r.code == 200 && r.json != null && r.json.optBoolean("ok")) {
                String did = r.json.getString("device_id");
                try { PairCrypto.saveDataKey(this, did, dataKey); PairChannel.setSections(this, did, secs); }
                catch (Throwable e) { // the server linked a browser but this phone has no key for it: undo it right away
                    PairCrypto.dropDataKey(this, did); PairChannel.forget(this, did);
                    try { PairApi.revoke(did); } catch (Throwable ignored) {}
                    java.util.Arrays.fill(dataKey, (byte) 0);
                    return new PairApi.Result(-2, null);
                }
            }
            java.util.Arrays.fill(dataKey, (byte) 0);
            return r;
        }, r -> {
            clearPending();
            status.setText("");
            if (r.code == 599) return; // bg() already told the user the server was unreachable
            if (r.code == 200) lastApprovalMs = System.currentTimeMillis();
            if (r.code == -2) toast("تعذّر حفظ المفتاح على الهاتف، تم إلغاء الربط");
            else if (r.code == 401) toast(CLOCK_MSG);
            else if (r.code == 200) { toast("تم الربط، اطابق الأرقام في المتصفح وأكّد"); loadDevices(); }
            else if (r.code == 404) toast("فشل الربط: الرمز انتهى أو تمت الموافقة عليه من جهاز آخر");
            else toast("تعذّر الربط (" + r.code + ")");
        });
    }

    private long lastApprovalMs = 0;
    private static final String CLOCK_MSG = "رفض الخادم الطلب. تأكد أن وقت الهاتف مضبوط تلقائياً ثم جرّب من جديد";
    private void clearPending() { pSid = null; pBrowserPub = null; pBrowserRaw = null; pName = null; pSections = null; }

    // ---------- linked devices ----------
    private void loadDevices() {
        if (list == null) return;
        bg(PairApi::devices, r -> {
            list.removeAllViews();
            if (r.code == 401) { list.addView(Ui.label(this, CLOCK_MSG)); return; }
            if (r.code != 200 || r.json == null) { list.addView(Ui.label(this, "تعذّر تحميل الأجهزة")); addLocalOnly(); return; }
            JSONArray a = r.json.optJSONArray("devices");
            // a browser this phone still holds a key for, but the server no longer lists: it was cancelled or signed out on the site
            java.util.Set<String> onServer = new java.util.HashSet<>();
            if (a != null) for (int i = 0; i < a.length(); i++) { JSONObject o = a.optJSONObject(i); if (o != null) onServer.add(o.optString("id")); }
            int cancelled = 0;
            boolean listValid = a != null; // never purge unless the server really sent a devices array
            boolean justApproved = System.currentTimeMillis() - lastApprovalMs < 15000; // the list may predate a fresh approval
            if (listValid && !justApproved) for (String lid : PairChannel.localIds(this)) if (!onServer.contains(lid)) { PairCrypto.dropDataKey(this, lid); PairChannel.forget(this, lid); cancelled++; }
            if (cancelled > 0) toast(cancelled == 1 ? "تم إلغاء ربط متصفح، أُزيل من الهاتف" : "تم إلغاء ربط " + cancelled + " متصفحات، أُزيلت من الهاتف");
            if (a == null || a.length() == 0) { list.addView(Ui.label(this, "لا توجد أجهزة مرتبطة")); return; }
            for (int i = 0; i < a.length(); i++) list.addView(deviceRow(a.optJSONObject(i)));
        });
    }

    /** Server unreachable: still let the user remove a browser from this phone. */
    private void addLocalOnly() {
        for (String id : PairChannel.localIds(this)) {
            TextView b = Ui.button(this, "إزالة جهاز مرتبط من هذا الهاتف فقط (" + id.substring(0, Math.min(6, id.length())) + ")", false);
            b.setOnClickListener(v -> { PairCrypto.dropDataKey(this, id); PairChannel.forget(this, id); toast("أُزيل من الهاتف، افصله من الخادم عند توفر الاتصال"); loadDevices(); });
            list.addView(b);
        }
    }

    private View deviceRow(JSONObject d) {
        final String id = d.optString("id");
        LinearLayout row = Ui.card(this);
        row.addView(Ui.title(this, d.optString("name", "متصفح"), 16, Ui.TEXT));
        String seen = d.isNull("last_seen") ? "لم يتصل بعد" : "آخر اتصال: " + d.optString("last_seen");
        row.addView(Ui.label(this, seen + "\nينتهي: " + d.optString("expires_at")));
        final List<String> cur = new ArrayList<>();
        JSONArray sa = d.optJSONArray("sections");
        if (sa != null) for (int i = 0; i < sa.length(); i++) cur.add(sa.optString(i));
        String[][] opts = {{"chat", "المحادثة"}, {"health", "الصحة"}, {"memory", "الذاكرة"}};
        for (String[] o : opts) {
            Switch sw = new Switch(this);
            sw.setText(o[1]);
            sw.setChecked(cur.contains(o[0]));
            sw.setOnCheckedChangeListener((v, on) -> {
                if (!v.isPressed()) return;
                List<String> next = new ArrayList<>(cur);
                next.remove(o[0]); if (on) next.add(o[0]);
                if (!next.contains("relay")) next.add(0, "relay");
                if (!on) PairChannel.setSections(this, id, next); // turning something OFF applies on the phone first
                bg(() -> { PairApi.Result r = PairApi.setSections(id, next); if (r.code == 200 && on) PairChannel.setSections(this, id, next); return r; }, r -> { toast(r.code == 200 ? "تم الحفظ" : "تعذّر الحفظ مع الخادم" + (on ? "" : " (أُغلق محلياً على الهاتف)")); loadDevices(); });
            });
            row.addView(sw);
        }
        TextView rev = Ui.button(this, "فصل هذا الجهاز", false);
        rev.setOnClickListener(v -> { PairCrypto.dropDataKey(this, id); PairChannel.forget(this, id); // local first
            bg(() -> PairApi.revoke(id), r -> { toast(r.code < 300 ? "تم الفصل" : "فُصل محلياً على الهاتف، لكن الخادم لم يؤكد"); loadDevices(); }); });
        row.addView(rev);
        return row;
    }

    // ---------- helpers ----------
    private interface Job { PairApi.Result run() throws Exception; }
    private interface Done { void ok(PairApi.Result r); }
    private void bg(Job j, Done d) {
        new Thread(() -> {
            PairApi.Result r;
            try { r = j.run(); } catch (Throwable e) { r = new PairApi.Result(599, null); } // 599 = could not reach the server
            final PairApi.Result rr = r;
            runOnUiThread(() -> { if (!isFinishing()) { if (rr.code == 599) toast("تعذّر الاتصال بالخادم"); d.ok(rr); } });
        }).start();
    }
    private void toast(String s) { Toast.makeText(this, s, Toast.LENGTH_LONG).show(); }
}
