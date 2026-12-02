package com.instinct.relay;

import android.content.Context;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

public class Ui {
    public static final int PRIMARY = Color.rgb(14, 122, 95);
    public static final int PRIMARY_DARK = Color.rgb(9, 84, 66);
    public static final int ACCENT = Color.rgb(18, 185, 129);
    public static final int BG = Color.rgb(243, 246, 245);
    public static final int CARD = Color.WHITE;
    public static final int TEXT = Color.rgb(16, 35, 29);
    public static final int TEXT_DIM = Color.rgb(97, 117, 110);
    public static final int DANGER = Color.rgb(190, 60, 50);

    public static int dp(Context c, int v) {
        return (int) (v * c.getResources().getDisplayMetrics().density);
    }

    public static GradientDrawable rounded(int color, int radiusDp, Context c) {
        GradientDrawable g = new GradientDrawable();
        g.setColor(color);
        g.setCornerRadius(dp(c, radiusDp));
        return g;
    }

    public static LinearLayout card(Context c) {
        LinearLayout l = new LinearLayout(c);
        l.setOrientation(LinearLayout.VERTICAL);
        l.setBackground(rounded(CARD, 16, c));
        int p = dp(c, 16);
        l.setPadding(p, p, p, p);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, 0, 0, dp(c, 14));
        l.setLayoutParams(lp);
        l.setElevation(dp(c, 2));
        return l;
    }

    public static TextView title(Context c, String text, float sizeSp, int color) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(sizeSp);
        t.setTextColor(color);
        t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }

    public static TextView label(Context c, String text) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(14);
        t.setTextColor(TEXT_DIM);
        t.setPadding(0, 0, 0, dp(c, 6));
        return t;
    }

    public static TextView value(Context c, String text) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(15);
        t.setTextColor(TEXT);
        t.setPadding(0, 0, 0, dp(c, 10));
        return t;
    }

    public static TextView button(Context c, String text, boolean primary) {
        TextView b = new TextView(c);
        b.setText(text);
        b.setTextSize(15);
        b.setTypeface(Typeface.DEFAULT_BOLD);
        b.setGravity(android.view.Gravity.CENTER);
        int pv = dp(c, 13);
        b.setPadding(0, pv, 0, pv); b.setMinHeight(dp(c, 52)); b.setIncludeFontPadding(false);
        if (primary) {
            b.setTextColor(Color.WHITE);
            b.setBackground(rounded(PRIMARY, 12, c));
        } else {
            b.setTextColor(PRIMARY_DARK);
            GradientDrawable g = rounded(Color.WHITE, 12, c);
            g.setStroke(dp(c, 1), Color.rgb(200, 214, 209));
            b.setBackground(g);
        }
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, dp(c, 5), 0, dp(c, 5));
        b.setLayoutParams(lp);
        b.setClickable(true);
        b.setElevation(primary ? dp(c, 1) : 0);
        return b;
    }

    public static TextView option(Context c, String text) {
        TextView b = new TextView(c);
        b.setText(text);
        b.setTextSize(13);
        b.setGravity(android.view.Gravity.CENTER);
        int ph = dp(c, 10), pv = dp(c, 9);
        b.setPadding(ph, pv, ph, pv); b.setMinHeight(dp(c, 44)); b.setIncludeFontPadding(false);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.setMargins(dp(c, 3), dp(c, 3), dp(c, 3), dp(c, 3));
        b.setLayoutParams(lp);
        b.setClickable(true);
        styleOption(c, b, false);
        return b;
    }

    public static void styleOption(Context c, TextView b, boolean selected) {
        if (selected) {
            b.setTextColor(Color.WHITE);
            b.setTypeface(Typeface.DEFAULT_BOLD);
            b.setBackground(rounded(ACCENT, 10, c));
        } else {
            b.setTextColor(TEXT_DIM);
            b.setTypeface(Typeface.DEFAULT);
            GradientDrawable g = rounded(Color.rgb(240, 244, 242), 10, c);
            b.setBackground(g);
        }
    }

    public static void selectRow(Context c, LinearLayout row, int index) {
        for (int i = 0; i < row.getChildCount(); i++) {
            View v = row.getChildAt(i);
            if (v instanceof TextView) styleOption(c, (TextView) v, i == index);
        }
    }

    public static LinearLayout optionRow(Context c) {
        LinearLayout r = new LinearLayout(c);
        r.setOrientation(LinearLayout.HORIZONTAL);
        return r;
    }

    public static void rtl(View root) {
        root.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
    }
}
