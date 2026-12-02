package com.instinct.relay;

import android.content.Context;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.content.res.ColorStateList;
import android.os.Build;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

public class Ui {
    public static final int PRIMARY = Color.rgb(14, 122, 95);
    public static final int PRIMARY_DARK = Color.rgb(8, 78, 61);
    public static final int ACCENT = Color.rgb(20, 166, 119);
    public static final int BG = Color.rgb(246, 249, 247);
    public static final int CARD = Color.WHITE;
    public static final int TEXT = Color.rgb(20, 37, 31);
    public static final int TEXT_DIM = Color.rgb(91, 111, 103);
    public static final int DANGER = Color.rgb(181, 55, 49);
    public static final int BORDER = Color.rgb(225, 234, 229);

    public static int dp(Context c, int v) {
        return (int) (v * c.getResources().getDisplayMetrics().density + 0.5f);
    }

    public static GradientDrawable rounded(int color, int radiusDp, Context c) {
        GradientDrawable g = new GradientDrawable();
        g.setColor(color);
        g.setCornerRadius(dp(c, radiusDp));
        return g;
    }

    private static void ripple(View v, int color) {
        if (Build.VERSION.SDK_INT >= 21) {
            android.graphics.drawable.Drawable base = v.getBackground();
            android.graphics.drawable.Drawable mask = rounded(Color.WHITE, 14, v.getContext());
            v.setBackground(new RippleDrawable(ColorStateList.valueOf(color), base, mask));
        }
    }

    public static LinearLayout card(Context c) {
        LinearLayout l = new LinearLayout(c);
        l.setOrientation(LinearLayout.VERTICAL);
        GradientDrawable surface = rounded(CARD, 20, c);
        surface.setStroke(dp(c, 1), BORDER);
        l.setBackground(surface);
        int p = dp(c, 18);
        l.setPadding(p, p, p, p);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, 0, 0, dp(c, 14));
        l.setLayoutParams(lp);
        l.setElevation(dp(c, 1));
        l.setClipToPadding(false);
        return l;
    }

    public static TextView title(Context c, String text, float sizeSp, int color) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(sizeSp);
        t.setTextColor(color);
        t.setTypeface(Typeface.DEFAULT_BOLD);
        t.setLineSpacing(dp(c, 2), 1f);
        t.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        t.setIncludeFontPadding(true);
        return t;
    }

    public static TextView label(Context c, String text) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(14);
        t.setTextColor(TEXT_DIM);
        t.setLineSpacing(dp(c, 3), 1f);
        t.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        t.setPadding(0, 0, 0, dp(c, 8));
        return t;
    }

    public static TextView value(Context c, String text) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(15);
        t.setTextColor(TEXT);
        t.setLineSpacing(dp(c, 3), 1f);
        t.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        t.setPadding(0, 0, 0, dp(c, 10));
        return t;
    }

    public static TextView button(Context c, String text, boolean primary) {
        TextView b = new TextView(c);
        b.setText(text);
        b.setTextSize(15);
        b.setTypeface(Typeface.DEFAULT_BOLD);
        b.setGravity(Gravity.CENTER);
        b.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        int pv = dp(c, 13);
        b.setPadding(dp(c, 12), pv, dp(c, 12), pv);
        b.setMinHeight(dp(c, 52));
        b.setMinimumHeight(dp(c, 48));
        b.setIncludeFontPadding(true);
        if (primary) {
            b.setTextColor(Color.WHITE);
            b.setBackground(rounded(PRIMARY, 15, c));
        } else {
            b.setTextColor(PRIMARY_DARK);
            GradientDrawable g = rounded(Color.WHITE, 15, c);
            g.setStroke(dp(c, 1), BORDER);
            b.setBackground(g);
        }
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, dp(c, 5), 0, dp(c, 5));
        b.setLayoutParams(lp);
        b.setClickable(true);
        b.setFocusable(true);
        b.setContentDescription(text);
        b.setElevation(primary ? dp(c, 1) : 0);
        ripple(b, Color.rgb(190, 226, 211));
        return b;
    }

    public static TextView option(Context c, String text) {
        TextView b = new TextView(c);
        b.setText(text);
        b.setTextSize(13);
        b.setGravity(Gravity.CENTER);
        b.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        int ph = dp(c, 10), pv = dp(c, 9);
        b.setPadding(ph, pv, ph, pv);
        b.setMinHeight(dp(c, 46));
        b.setIncludeFontPadding(true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.setMargins(dp(c, 3), dp(c, 3), dp(c, 3), dp(c, 3));
        b.setLayoutParams(lp);
        b.setClickable(true);
        b.setFocusable(true);
        styleOption(c, b, false);
        return b;
    }

    public static void styleOption(Context c, TextView b, boolean selected) {
        if (selected) {
            b.setTextColor(Color.WHITE);
            b.setTypeface(Typeface.DEFAULT_BOLD);
            b.setBackground(rounded(ACCENT, 12, c));
        } else {
            b.setTextColor(TEXT_DIM);
            b.setTypeface(Typeface.DEFAULT);
            GradientDrawable g = rounded(Color.rgb(243, 247, 244), 12, c);
            g.setStroke(dp(c, 1), BORDER);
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
