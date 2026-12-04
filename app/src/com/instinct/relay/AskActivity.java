package com.instinct.relay;

import android.app.Activity;
import android.app.KeyguardManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.media.projection.MediaProjectionManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.speech.RecognizerIntent;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.core.content.FileProvider;

import java.io.File;
import java.util.ArrayList;

// The "Ask anything" bar that slides over whatever app is open.
public class AskActivity extends Activity {
    private static final int REQ_VOICE = 1, REQ_AUTH = 2, REQ_CAPTURE = 3;
    private EditText input;
    private LinearLayout card;
    private TextView screenChip;
    private boolean withScreen = true;
    private boolean receiverOn = false;

    private final BroadcastReceiver shotReceiver = new BroadcastReceiver() {
        @Override public void onReceive(Context c, Intent i) {
            String p = i.getStringExtra("path");
            if (p == null) {
                Toast.makeText(AskActivity.this, "ما قدرت آخذ لقطة. جرب تاني أو اسأل بدون الشاشة.", Toast.LENGTH_LONG).show();
                card.setVisibility(View.VISIBLE);
                return;
            }
            sendWithImage(new File(p));
        }
    };

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setTheme(R.style.AskTheme);
        getWindow().setSoftInputMode(android.view.WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(0x66000000);
        root.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { finish(); } });
        card = new LinearLayout(this);
        card.setOrientation(LinearLayout.VERTICAL);
        android.graphics.drawable.GradientDrawable cardBg = Ui.rounded(0xFFFFFFFF, 28, this);
        cardBg.setStroke(Ui.dp(this, 1), Ui.BORDER);
        card.setBackground(cardBg);
        card.setElevation(Ui.dp(this, 18));
        card.setClipToPadding(false);
        int p = Ui.dp(this, 18);
        card.setPadding(p, Ui.dp(this, 12), p, p);
        card.setClickable(true);
        FrameLayout.LayoutParams clp = new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM);
        clp.setMargins(Ui.dp(this, 10), 0, Ui.dp(this, 10), Ui.dp(this, 14));
        root.addView(card, clp);

        View handle = new View(this);
        handle.setBackground(Ui.rounded(Ui.BORDER, 4, this));
        LinearLayout.LayoutParams hlp = new LinearLayout.LayoutParams(Ui.dp(this, 42), Ui.dp(this, 4));
        hlp.gravity = Gravity.CENTER_HORIZONTAL;
        hlp.bottomMargin = Ui.dp(this, 12);
        card.addView(handle, hlp);

        LinearLayout head = new LinearLayout(this);
        head.setOrientation(LinearLayout.HORIZONTAL);
        head.setGravity(Gravity.CENTER_VERTICAL);
        Mascot m = new Mascot(this);
        m.setClickable(false);
        head.addView(m, new LinearLayout.LayoutParams(Ui.dp(this, 44), Ui.dp(this, 44)));
        TextView t = Ui.title(this, "اسأل فنك", 19, Ui.PRIMARY_DARK);
        t.setPadding(Ui.dp(this, 10), 0, 0, 0);
        head.addView(t, new LinearLayout.LayoutParams(0, -2, 1f));
        TextView close = new TextView(this);
        close.setText("✕");
        close.setTextSize(15);
        close.setTextColor(Ui.TEXT_DIM);
        close.setGravity(Gravity.CENTER);
        close.setBackground(Ui.rounded(Ui.BG, 14, this));
        close.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { finish(); } });
        head.addView(close, new LinearLayout.LayoutParams(Ui.dp(this, 34), Ui.dp(this, 34)));
        card.addView(head);

        input = new EditText(this);
        input.setHint("اسأل أي شي");
        input.setTextSize(16);
        input.setTextColor(Ui.TEXT);
        input.setHintTextColor(Ui.TEXT_DIM);
        input.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        input.setMinLines(2);
        input.setGravity(Gravity.TOP | Gravity.START);
        input.setBackground(Ui.rounded(Ui.BG, 18, this));
        input.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        input.setPadding(p, Ui.dp(this, 12), p, Ui.dp(this, 12));
        LinearLayout.LayoutParams ilp = new LinearLayout.LayoutParams(-1, -2);
        ilp.setMargins(0, Ui.dp(this, 10), 0, Ui.dp(this, 8));
        card.addView(input, ilp);

        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        screenChip = new TextView(this);
        screenChip.setTextSize(13);
        screenChip.setGravity(Gravity.CENTER);
        screenChip.setPadding(Ui.dp(this, 14), Ui.dp(this, 10), Ui.dp(this, 14), Ui.dp(this, 10));
        screenChip.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { withScreen = !withScreen; paintChip(); } });
        row.addView(screenChip);
        View sp = new View(this);
        row.addView(sp, new LinearLayout.LayoutParams(0, 1, 1f));
        TextView mic = Ui.button(this, "صوت", false);
        Ui.btnIcon(mic, R.drawable.ic_mic);
        mic.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { voice(); } });
        row.addView(mic, new LinearLayout.LayoutParams(Ui.dp(this, 96), -2));
        TextView send = Ui.button(this, "إرسال", true);
        send.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { onSend(); } });
        LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(Ui.dp(this, 110), -2);
        slp.setMargins(Ui.dp(this, 8), 0, 0, 0);
        row.addView(send, slp);
        card.addView(row);

        TextView note = new TextView(this);
        note.setTextSize(11.5f);
        note.setTextColor(Ui.TEXT_DIM);
        note.setText("بدون الشاشة: الرد بيظهر هون وبمحادثة التطبيق. مع الشاشة: بتطلع نافذة النظام لتوافق على لقطة وحدة، وبعدها بيفتح واتساب بالصورة والسؤال وإنت بتضغط إرسال (الصورة لسا ما بتمر عبر المحادثة داخل التطبيق).");
        note.setPadding(0, Ui.dp(this, 8), 0, 0);
        card.addView(note);
        Ui.rtl(root);
        setContentView(root);
        paintChip();
        input.requestFocus();
        input.postDelayed(new Runnable() { @Override public void run() {
            InputMethodManager im = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
            if (im != null) im.showSoftInput(input, 0);
        } }, 250);
    }

    private void paintChip() {
        screenChip.setText(withScreen ? "مع الشاشة" : "بدون الشاشة");
        screenChip.setTextColor(withScreen ? 0xFFFFFFFF : Ui.PRIMARY_DARK);
        Ui.iconStart(screenChip, withScreen ? R.drawable.ic_check : R.drawable.ic_phone, withScreen ? 0xFFFFFFFF : Ui.PRIMARY_DARK, 16);
        screenChip.setBackground(Ui.rounded(withScreen ? Ui.PRIMARY : 0xFFEDF6F1, 20, this));
    }

    private void voice() {
        try {
            Intent i = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
            i.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
            i.putExtra(RecognizerIntent.EXTRA_LANGUAGE, "ar");
            i.putExtra(RecognizerIntent.EXTRA_PROMPT, "احكي سؤالك");
            startActivityForResult(i, REQ_VOICE);
        } catch (Exception e) {
            Toast.makeText(this, "الجهاز ما عنده خدمة إملاء صوتي. استعمل مايك لوحة المفاتيح.", Toast.LENGTH_LONG).show();
        }
    }

    private void onSend() {
        String q = input.getText().toString().trim();
        if (!withScreen) {
            if (q.isEmpty()) { Toast.makeText(this, "اكتب سؤالك أول", Toast.LENGTH_SHORT).show(); return; }
            if (Uplink.configured(this)) { askInApp(q); return; }
            try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(assistantWa() + "?text=" + Uri.encode(q)))); } catch (Exception ignored) {}
            finish();
            return;
        }
        // privacy lock on: ask for the device PIN / fingerprint before any screenshot is taken
        int mode = getSharedPreferences("settings", MODE_PRIVATE).getInt("lock_mode", 0);
        KeyguardManager km = (KeyguardManager) getSystemService(KEYGUARD_SERVICE);
        if (mode > 0 && km != null && km.isDeviceSecure()) {
            Intent a = km.createConfirmDeviceCredentialIntent("وضع الشاشة", "أكّد هويتك قبل لقطة الشاشة");
            if (a != null) { startActivityForResult(a, REQ_AUTH); return; }
        }
        startCapture();
    }

    // text-only question: goes through the relay, the reply is shown right here (and in the app chat, spoken if voice is on)
    private final android.os.Handler hd = new android.os.Handler();
    private long sentAt;
    private TextView replyView;
    private void askInApp(final String q) {
        sentAt = System.currentTimeMillis();
        Store.chat(this, false, q);
        InputMethodManager im = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
        if (im != null) im.hideSoftInputFromWindow(input.getWindowToken(), 0);
        input.setEnabled(false);
        replyView = new TextView(this);
        replyView.setTextSize(16);
        replyView.setTextColor(Ui.TEXT);
        replyView.setLineSpacing(Ui.dp(this, 3), 1f);
        replyView.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        replyView.setBackground(Ui.rounded(0xFFE6F5EE, 18, this));
        replyView.setPadding(Ui.dp(this, 14), Ui.dp(this, 12), Ui.dp(this, 14), Ui.dp(this, 12));
        replyView.setText("فنك عم يفكر... (ممكن ياخد من نص دقيقة لدقيقتين)");
        card.addView(replyView, 2);
        Uplink.send(this, q, "overlay", new Uplink.Done() { @Override public void result(final boolean ok) {
            if (!ok) hd.post(new Runnable() { @Override public void run() { replyView.setText("تنبيه: ما انبعتت الرسالة، تأكد من الإنترنت."); } });
        } });
        hd.postDelayed(new Runnable() { int n = 0; @Override public void run() {
            org.json.JSONArray a = Store.get(AskActivity.this, "chat");
            for (int i = a.length() - 1; i >= 0; i--) {
                org.json.JSONObject o = a.optJSONObject(i);
                if (o != null && o.optBoolean("in") && o.optLong("t") > sentAt && !o.optString("text").startsWith("تنبيه:")) { replyView.setText(o.optString("text")); return; }
            }
            if (++n < 90) hd.postDelayed(this, 2000L); else replyView.setText("لسا ما إجا رد. بيظهر بمحادثة التطبيق لما يوصل.");
        } }, 2000L);
    }

    private void startCapture() {
        MediaProjectionManager mpm = (MediaProjectionManager) getSystemService(Context.MEDIA_PROJECTION_SERVICE);
        InputMethodManager im = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
        if (im != null) im.hideSoftInputFromWindow(input.getWindowToken(), 0);
        card.setVisibility(View.INVISIBLE); // so the bar itself isn't in the screenshot
        ((View) card.getParent()).setBackgroundColor(0);
        startActivityForResult(mpm.createScreenCaptureIntent(), REQ_CAPTURE);
    }

    @Override protected void onActivityResult(int req, int res, Intent data) {
        super.onActivityResult(req, res, data);
        if (req == REQ_VOICE && res == RESULT_OK && data != null) {
            ArrayList<String> r = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
            if (r != null && !r.isEmpty()) {
                String cur = input.getText().toString();
                input.setText(cur.isEmpty() ? r.get(0) : cur + " " + r.get(0));
                input.setSelection(input.getText().length());
            }
        } else if (req == REQ_AUTH) {
            if (res == RESULT_OK) startCapture();
        } else if (req == REQ_CAPTURE) {
            if (res != RESULT_OK || data == null) {
                card.setVisibility(View.VISIBLE);
                ((View) card.getParent()).setBackgroundColor(0x66000000);
                return;
            }
            IntentFilter f = new IntentFilter(CaptureService.DONE);
            if (Build.VERSION.SDK_INT >= 33) registerReceiver(shotReceiver, f, Context.RECEIVER_NOT_EXPORTED);
            else registerReceiver(shotReceiver, f);
            receiverOn = true;
            Intent s = new Intent(this, CaptureService.class).putExtra("code", res).putExtra("data", data);
            startForegroundService(s);
        }
    }

    private void sendWithImage(File f) {
        String q = input.getText().toString().trim();
        try {
            Uri u = FileProvider.getUriForFile(this, "com.instinct.relay.files", f);
            String wa = assistantWa();
            String num = wa.substring(wa.lastIndexOf('/') + 1);
            Intent s = new Intent(Intent.ACTION_SEND);
            s.setType("image/png");
            s.putExtra(Intent.EXTRA_STREAM, u);
            s.putExtra(Intent.EXTRA_TEXT, q.isEmpty() ? "شو على الشاشة هاي؟" : q);
            s.putExtra("jid", num + "@s.whatsapp.net");
            s.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            s.setPackage("com.whatsapp");
            try { startActivity(s); }
            catch (Exception e) {
                s.setPackage(null); s.removeExtra("jid");
                startActivity(Intent.createChooser(s, "ابعت لـ فنك").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION));
            }
        } catch (Exception e) {
            Toast.makeText(this, "ما قدرت أجهز الصورة للإرسال", Toast.LENGTH_LONG).show();
        }
        finish();
    }

    private static String assistantWa() {
        try {
            Object v = Class.forName("com.instinct.relay.FlutterBridgeActivity").getField("WA").get(null);
            if (v instanceof String && !((String) v).isEmpty()) return (String) v;
        } catch (Throwable ignored) {}
        return App.WA;
    }

    @Override protected void onDestroy() {
        hd.removeCallbacksAndMessages(null);
        if (receiverOn) { try { unregisterReceiver(shotReceiver); } catch (Exception ignored) {} }
        super.onDestroy();
    }
}
