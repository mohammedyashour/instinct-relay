package com.instinct.relay;

import android.app.Activity;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import java.util.ArrayList;

// The offline AI hub: tabs for the typed chat, the models (download / test / delete) and the mode (online or offline).
// The typed chat uses the offline model only: nothing is sent to the internet and it cannot run any action.
public class OfflineChatActivity extends Activity {
    private LinearLayout list; private ScrollView scroll; private EditText input; private TextView send, sub;
    private final ArrayList<String[]> hist = new ArrayList<String[]>();
    private boolean busy;
    private FrameLayout frame;
    private View chatV, modelsV, modeV;
    private final TextView[] tabs = new TextView[4];
    private View histV; private LinearLayout histList;
    private ChatStore.Conv cur = null;

    private static GradientDrawable bg(int color, int radiusDp, Activity a) {
        GradientDrawable g = new GradientDrawable(); g.setColor(color); g.setCornerRadius(Ui.dp(a, radiusDp)); return g;
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().setSoftInputMode(android.view.WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);
        // header
        LinearLayout head = new LinearLayout(this); head.setOrientation(LinearLayout.VERTICAL);
        head.setBackgroundColor(Ui.PRIMARY_DARK);
        head.setPadding(Ui.dp(this, 18), Ui.dp(this, 40), Ui.dp(this, 18), Ui.dp(this, 16));
        TextView t = new TextView(this); t.setText("فينكس بدون إنترنت"); t.setTextSize(22); t.setTextColor(Color.WHITE); t.setTypeface(null, android.graphics.Typeface.BOLD);
        head.addView(t);
        sub = new TextView(this); sub.setTextSize(13); sub.setTextColor(Color.rgb(200, 226, 210)); sub.setPadding(0, Ui.dp(this, 4), 0, 0);
        head.addView(sub);
        // tabs (pill style)
        LinearLayout bar = new LinearLayout(this); bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setBackground(bg(Color.argb(40, 255, 255, 255), 24, this));
        bar.setPadding(Ui.dp(this, 4), Ui.dp(this, 4), Ui.dp(this, 4), Ui.dp(this, 4));
        String[] names = {"المحادثة", "السجل", "النماذج", "الوضع"};
        for (int i = 0; i < 4; i++) {
            final int idx = i;
            TextView tv = new TextView(this); tv.setText(names[i]); tv.setTextSize(14); tv.setGravity(Gravity.CENTER);
            tv.setPadding(0, Ui.dp(this, 10), 0, Ui.dp(this, 10));
            tv.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { select(idx); } });
            tabs[i] = tv; bar.addView(tv, new LinearLayout.LayoutParams(0, -2, 1f));
        }
        LinearLayout.LayoutParams blp = new LinearLayout.LayoutParams(-1, -2); blp.setMargins(0, Ui.dp(this, 14), 0, 0);
        head.addView(bar, blp);
        root.addView(head);
        frame = new FrameLayout(this);
        root.addView(frame, new LinearLayout.LayoutParams(-1, 0, 1f));
        Ui.rtl(root);
        setContentView(root);

        chatV = buildChat(); histV = buildHist();
        ScrollView ms = new ScrollView(this); LinearLayout mc = new LinearLayout(this); mc.setOrientation(LinearLayout.VERTICAL);
        mc.setPadding(Ui.dp(this, 14), Ui.dp(this, 14), Ui.dp(this, 14), Ui.dp(this, 14)); mc.addView(OfflineAiUi.build(this, "models")); ms.addView(mc); modelsV = ms;
        ScrollView ds = new ScrollView(this); LinearLayout dc = new LinearLayout(this); dc.setOrientation(LinearLayout.VERTICAL);
        dc.setPadding(Ui.dp(this, 14), Ui.dp(this, 14), Ui.dp(this, 14), Ui.dp(this, 14)); dc.addView(OfflineAiUi.build(this, "mode")); ds.addView(dc); modeV = ds;
        select(getIntent().getIntExtra("tab", 0));
    }

    private void select(int i) {
        frame.removeAllViews();
        if (i == 1) fillHist();
        frame.addView(i == 0 ? chatV : i == 1 ? histV : i == 2 ? modelsV : modeV, new FrameLayout.LayoutParams(-1, -1));
        for (int k = 0; k < 4; k++) {
            tabs[k].setBackground(k == i ? bg(Color.WHITE, 20, this) : null);
            tabs[k].setTextColor(k == i ? Ui.PRIMARY_DARK : Color.WHITE);
            tabs[k].setTypeface(null, k == i ? android.graphics.Typeface.BOLD : android.graphics.Typeface.NORMAL);
        }
        updateSub();
    }

    private void updateSub() {
        String m = OfflineAi.byId(OfflineAi.chosenLlm(this)).label;
        sub.setText((OfflineAi.llmReady(this) ? "النموذج: " : "ما في نموذج منزّل: ") + m + "  •  كله على جوالك");
    }

    private View buildChat() {
        LinearLayout box = new LinearLayout(this); box.setOrientation(LinearLayout.VERTICAL);
        scroll = new ScrollView(this);
        list = new LinearLayout(this); list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 14), Ui.dp(this, 10), Ui.dp(this, 14), Ui.dp(this, 10));
        scroll.addView(list);
        box.addView(scroll, new LinearLayout.LayoutParams(-1, 0, 1f));
        LinearLayout row = new LinearLayout(this); row.setOrientation(LinearLayout.HORIZONTAL); row.setGravity(Gravity.CENTER_VERTICAL);
        row.setBackgroundColor(Color.WHITE);
        row.setPadding(Ui.dp(this, 12), Ui.dp(this, 8), Ui.dp(this, 12), Ui.dp(this, 10));
        input = new EditText(this);
        input.setHint("اكتب سؤالك"); input.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE);
        input.setMaxLines(4); input.setBackground(bg(Ui.SOFT, 22, this));
        input.setPadding(Ui.dp(this, 16), Ui.dp(this, 10), Ui.dp(this, 16), Ui.dp(this, 10));
        row.addView(input, new LinearLayout.LayoutParams(0, -2, 1f));
        send = new TextView(this); send.setText("إرسال"); send.setTextColor(Color.WHITE); send.setTextSize(15); send.setGravity(Gravity.CENTER);
        send.setBackground(bg(Ui.PRIMARY, 22, this));
        send.setPadding(Ui.dp(this, 20), Ui.dp(this, 11), Ui.dp(this, 20), Ui.dp(this, 11));
        LinearLayout.LayoutParams slp = new LinearLayout.LayoutParams(-2, -2); slp.setMargins(Ui.dp(this, 8), 0, 0, 0);
        row.addView(send, slp);
        TextView clr = new TextView(this); clr.setText("جديدة"); clr.setTextColor(Ui.TEXT_DIM); clr.setTextSize(13); clr.setPadding(Ui.dp(this, 10), 0, 0, 0);
        clr.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { newChat(); } });
        row.addView(clr);
        box.addView(row);
        Ui.rtl(box);
        send.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { go(); } });
        hello();
        return box;
    }

    private void hello() {
        bubble(OfflineAi.llmReady(this) ? "أهلاً، أنا فينكس بدون إنترنت. اسألني أي شي بسيط. جوابي نص فقط وممكن أغلط." : "ما في نموذج محادثة منزّل. افتح تبويب «النماذج» ونزّل واحد.", false);
    }

    private void bubble(String t, boolean me) {
        TextView v = new TextView(this);
        v.setText(t); v.setTextSize(16); v.setTextColor(me ? Color.WHITE : Ui.TEXT); v.setLineSpacing(0, 1.15f);
        GradientDrawable gd = new GradientDrawable(); gd.setColor(me ? Ui.PRIMARY : Color.WHITE); gd.setCornerRadius(Ui.dp(this, 20)); if (!me) gd.setStroke(1, Ui.BORDER);
        v.setBackground(gd);
        v.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 12));
        v.setTextIsSelectable(true); v.setMaxWidth(Ui.dp(this, 300));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-2, -2);
        lp.setMargins(0, Ui.dp(this, 5), 0, Ui.dp(this, 5));
        lp.gravity = me ? Gravity.START : Gravity.END;
        list.addView(v, lp);
        scroll.post(new Runnable() { @Override public void run() { scroll.fullScroll(View.FOCUS_DOWN); } });
    }

    private void go() {
        final String q = input.getText().toString().trim();
        if (q.length() == 0 || busy) return;
        busy = true; input.setText(""); bubble(q, true);
        final TextView wait = new TextView(this); wait.setText("عم يفكر..."); wait.setTextColor(Ui.TEXT_DIM); wait.setPadding(Ui.dp(this, 8), 0, Ui.dp(this, 8), 0); list.addView(wait);
        new Thread(new Runnable() { @Override public void run() {
            String a;
            try { a = OfflineAi.chat(OfflineChatActivity.this, new ArrayList<String[]>(hist), q); hist.add(new String[]{"user", q}); hist.add(new String[]{"assistant", a}); while (hist.size() > 10) hist.remove(0); store(q, a); }
            catch (Throwable t) { a = "ما اشتغل: " + String.valueOf(t.getMessage()); }
            final String ans = a;
            runOnUiThread(new Runnable() { @Override public void run() { list.removeView(wait); bubble(ans, false); busy = false; } });
        } }).start();
    }


    private void newChat() { cur = null; hist.clear(); list.removeAllViews(); hello(); }

    private synchronized void store(String q, String a) {
        if (cur == null) { cur = new ChatStore.Conv(); cur.id = ChatStore.newId(); cur.title = q.length() > 40 ? q.substring(0, 40) + "..." : q; }
        cur.msgs.add(new String[]{"user", q}); cur.msgs.add(new String[]{"assistant", a}); cur.ts = System.currentTimeMillis();
        ChatStore.save(this, cur);
    }

    private void open(ChatStore.Conv v) {
        cur = v; hist.clear(); list.removeAllViews();
        for (String[] m : v.msgs) bubble(m[1], m[0].equals("user"));
        int from = Math.max(0, v.msgs.size() - 10);
        for (int i = from; i < v.msgs.size(); i++) hist.add(v.msgs.get(i));
        select(0);
    }

    private View buildHist() {
        ScrollView sv = new ScrollView(this);
        histList = new LinearLayout(this); histList.setOrientation(LinearLayout.VERTICAL);
        histList.setPadding(Ui.dp(this, 14), Ui.dp(this, 14), Ui.dp(this, 14), Ui.dp(this, 14));
        sv.addView(histList);
        Ui.rtl(histList);
        return sv;
    }

    private void fillHist() {
        histList.removeAllViews();
        LinearLayout note = Ui.card(this);
        note.addView(Ui.label(this, "المحادثات بتنحفظ على جوالك بس، بمساحة التطبيق الخاصة. ما بتنرفع ولا بتتزامن ولا بتنبعت لأي مكان، والنسخ الاحتياطي لأندرويد مطفي للتطبيق. بتنمسح لما تمسحها أو تحذف التطبيق."));
        histList.addView(note);
        TextView nw = Ui.button(this, "محادثة جديدة", true);
        nw.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View v) { newChat(); select(0); } });
        histList.addView(nw);
        java.util.ArrayList<ChatStore.Conv> all = ChatStore.list(this);
        if (all.isEmpty()) histList.addView(Ui.label(this, "ما في محادثات محفوظة بعد."));
        for (final ChatStore.Conv v : all) {
            LinearLayout c = Ui.card(this);
            c.addView(Ui.title(this, v.title.length() == 0 ? "محادثة" : v.title, 16, Ui.PRIMARY_DARK));
            c.addView(Ui.label(this, new java.text.SimpleDateFormat("yyyy-MM-dd HH:mm", java.util.Locale.ENGLISH).format(new java.util.Date(v.ts)) + "  •  " + (v.msgs.size() / 2) + " رسائل"));
            TextView op = Ui.button(this, "فتح", true);
            op.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View x) { open(v); } });
            c.addView(op);
            TextView del = Ui.button(this, "حذف", false);
            del.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View x) { ChatStore.delete(OfflineChatActivity.this, v.id); if (cur != null && cur.id.equals(v.id)) cur = null; fillHist(); } });
            c.addView(del);
            histList.addView(c);
        }
        if (!all.isEmpty()) {
            TextView da = Ui.button(this, "حذف كل المحادثات", false);
            da.setOnClickListener(new View.OnClickListener() { @Override public void onClick(View x) { ChatStore.deleteAll(OfflineChatActivity.this); cur = null; fillHist(); } });
            histList.addView(da);
        }
        Ui.rtl(histList);
    }

    @Override protected void onResume() { super.onResume(); updateSub(); }
}
