package com.instinct.relay;

import android.app.Activity;
import android.graphics.Color;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.util.ArrayList;

// Typed chat with the offline model. Text in, text out. Nothing is sent to the internet, and it cannot run any action.
public class OfflineChatActivity extends Activity {
    private LinearLayout list; private ScrollView scroll; private EditText input; private TextView send;
    private final ArrayList<String[]> hist = new ArrayList<String[]>();
    private boolean busy;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().setSoftInputMode(android.view.WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);
        int p = Ui.dp(this, 14);
        root.setPadding(p, Ui.dp(this, 36), p, p);
        TextView title = Ui.title(this, "محادثة نصية بدون إنترنت", 19, Ui.PRIMARY_DARK);
        root.addView(title);
        root.addView(Ui.label(this, "النموذج: " + OfflineAi.byId(OfflineAi.chosenLlm(this)).label + ". كله على جوالك، ما بيتبعت شي للإنترنت، والرد نص فقط. ممكن يغلط، خصوصاً بالعربي."));
        scroll = new ScrollView(this);
        list = new LinearLayout(this); list.setOrientation(LinearLayout.VERTICAL);
        scroll.addView(list);
        root.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1f));
        LinearLayout row = new LinearLayout(this); row.setOrientation(LinearLayout.HORIZONTAL);
        input = new EditText(this);
        input.setHint("اكتب سؤالك"); input.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        input.setMaxLines(4);
        row.addView(input, new LinearLayout.LayoutParams(0, -2, 1f));
        send = Ui.button(this, "إرسال", true);
        row.addView(send, new LinearLayout.LayoutParams(-2, -2));
        root.addView(row);
        Ui.rtl(root);
        setContentView(root);
        if (!OfflineAi.llmReady(this)) bubble("نزّل نموذج محادثة من الإعدادات > الصوت والمحادثة بدون إنترنت أول.", false);
        send.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { go(); } });
    }

    private void bubble(String t, boolean me) {
        TextView v = new TextView(this);
        v.setText(t); v.setTextSize(16); v.setTextColor(me ? Color.WHITE : Ui.TEXT);
        android.graphics.drawable.GradientDrawable gd = new android.graphics.drawable.GradientDrawable(); gd.setColor(me ? Ui.PRIMARY : Color.WHITE); gd.setCornerRadius(Ui.dp(this, 18)); gd.setStroke(1, Ui.BORDER); v.setBackground(gd);
        int p = Ui.dp(this, 12); v.setPadding(p, p, p, p);
        v.setTextIsSelectable(true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-2, -2);
        lp.setMargins(0, Ui.dp(this, 6), 0, Ui.dp(this, 6));
        lp.gravity = me ? Gravity.START : Gravity.END;
        list.addView(v, lp);
        scroll.post(new Runnable() { @Override public void run() { scroll.fullScroll(View.FOCUS_DOWN); } });
    }

    private void go() {
        final String q = input.getText().toString().trim();
        if (q.length() == 0 || busy) return;
        busy = true; input.setText(""); bubble(q, true);
        final TextView wait = new TextView(this); wait.setText("عم يفكر..."); wait.setTextColor(Ui.TEXT_DIM); list.addView(wait);
        new Thread(new Runnable() { @Override public void run() {
            String a; boolean ok = true;
            try { a = OfflineAi.chat(OfflineChatActivity.this, new ArrayList<String[]>(hist), q); hist.add(new String[]{"user", q}); hist.add(new String[]{"assistant", a}); while (hist.size() > 10) hist.remove(0); }
            catch (Throwable t) { ok = false; a = "ما اشتغل: " + String.valueOf(t.getMessage()); }
            final String ans = a;
            runOnUiThread(new Runnable() { @Override public void run() { list.removeView(wait); bubble(ans, false); busy = false; } });
        } }).start();
    }
}
