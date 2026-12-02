package com.instinct.relay;

import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.os.Build;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.EditText;
import android.widget.TextView;

import com.google.android.material.button.MaterialButton;
import com.google.android.material.shape.MaterialShapeDrawable;
import com.google.android.material.shape.ShapeAppearanceModel;

public class Ui {
    public static final int PRIMARY = Color.rgb(14, 122, 95);
    public static final int PRIMARY_DARK = Color.rgb(8, 78, 61);
    public static final int ACCENT = Color.rgb(18, 185, 129);
    public static final int BG = Color.rgb(244, 248, 245);
    public static final int CARD = Color.WHITE;
    public static final int TEXT = Color.rgb(20, 37, 31);
    public static final int TEXT_DIM = Color.rgb(91, 111, 103);
    public static final int DANGER = Color.rgb(181, 55, 49);
    public static final int BORDER = Color.rgb(223, 233, 227);
    public static final int SOFT = Color.rgb(235, 245, 239);

    /** vector icon drawable tinted to a color, sized in dp */
    public static android.graphics.drawable.Drawable icon(Context c, int res, int color, int sizeDp) {
        android.graphics.drawable.Drawable d = c.getResources().getDrawable(res, c.getTheme()).mutate();
        d.setTint(color);
        d.setBounds(0, 0, dp(c, sizeDp), dp(c, sizeDp));
        return d;
    }

    /** icon at the start of a text view (works for buttons, chips and labels) */
    public static void iconStart(TextView t, int res, int color, int sizeDp) {
        t.setCompoundDrawablesRelative(icon(t.getContext(), res, color, sizeDp), null, null, null);
        t.setCompoundDrawablePadding(dp(t.getContext(), 8));
    }

    /** MaterialButton icon (start of text) */
    public static void btnIcon(TextView b, int res) {
        if (b instanceof MaterialButton) {
            MaterialButton m = (MaterialButton) b;
            m.setIconResource(res);
            m.setIconSize(dp(b.getContext(), 20));
            m.setIconPadding(dp(b.getContext(), 8));
            m.setIconGravity(MaterialButton.ICON_GRAVITY_TEXT_START);
            m.setIconTint(b.getTextColors());
        }
    }

    public static android.widget.ImageView iconView(Context c, int res, int color, int sizeDp) {
        android.widget.ImageView v = new android.widget.ImageView(c);
        v.setImageDrawable(icon(c, res, color, sizeDp));
        v.setLayoutParams(new LinearLayout.LayoutParams(dp(c, sizeDp), dp(c, sizeDp)));
        return v;
    }

    public static int dp(Context c, int v) {
        return (int) (v * c.getResources().getDisplayMetrics().density + 0.5f);
    }

    public static GradientDrawable rounded(int color, int radiusDp, Context c) {
        GradientDrawable g = new GradientDrawable();
        g.setColor(color);
        g.setCornerRadius(dp(c, radiusDp));
        return g;
    }

    private static MaterialShapeDrawable surface(Context c, int color, int radius, int stroke) {
        ShapeAppearanceModel shape = ShapeAppearanceModel.builder()
                .setAllCornerSizes(dp(c, radius)).build();
        MaterialShapeDrawable drawable = new MaterialShapeDrawable(shape);
        drawable.setFillColor(ColorStateList.valueOf(color));
        if (stroke > 0) drawable.setStroke(dp(c, 1), stroke);
        drawable.setElevation(dp(c, 2));
        drawable.initializeElevationOverlay(c);
        return drawable;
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
        l.setBackground(surface(c, CARD, 22, BORDER));
        int p = dp(c, 18);
        l.setPadding(p, p, p, p);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, 0, 0, dp(c, 14));
        l.setLayoutParams(lp);
        l.setElevation(dp(c, 2));
        l.setClipToPadding(false);
        return l;
    }

    public static EditText searchField(Context c, String hint) {
        EditText e = new EditText(c);
        e.setSingleLine(true);
        e.setTextSize(14);
        e.setHint(hint);
        e.setGravity(Gravity.RIGHT | Gravity.CENTER_VERTICAL);
        e.setLayoutDirection(View.LAYOUT_DIRECTION_RTL);
        e.setTextColor(TEXT);
        e.setHintTextColor(TEXT_DIM);
        e.setPadding(dp(c, 16), dp(c, 11), dp(c, 16), dp(c, 11));
        ShapeAppearanceModel shape = ShapeAppearanceModel.builder().setAllCornerSizes(dp(c, 16)).build();
        MaterialShapeDrawable bg = new MaterialShapeDrawable(shape);
        bg.setFillColor(ColorStateList.valueOf(Color.WHITE));
        bg.setStroke(dp(c, 1), BORDER);
        e.setBackground(bg);
        e.setMinHeight(dp(c, 50));
        e.setElevation(dp(c, 1));
        return e;
    }

    public static TextView title(Context c, String text, float sizeSp, int color) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(sizeSp);
        t.setTextColor(color);
        t.setTypeface(Typeface.create("sans-serif", Typeface.BOLD));
        t.setLineSpacing(dp(c, 3), 1f);
        t.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        t.setIncludeFontPadding(true);
        return t;
    }

    public static TextView label(Context c, String text) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(14);
        t.setTextColor(TEXT_DIM);
        t.setLineSpacing(dp(c, 4), 1f);
        t.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        t.setPadding(0, 0, 0, dp(c, 9));
        return t;
    }

    public static TextView value(Context c, String text) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(15);
        t.setTextColor(TEXT);
        t.setLineSpacing(dp(c, 4), 1f);
        t.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        t.setPadding(0, 0, 0, dp(c, 11));
        return t;
    }

    public static TextView button(Context c, String text, boolean primary) {
        MaterialButton b = new MaterialButton(c);
        b.setText(text);
        b.setTextSize(14);
        b.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        b.setAllCaps(false);
        b.setGravity(Gravity.CENTER);
        b.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        b.setCornerRadius(dp(c, 16));
        b.setInsetTop(0);
        b.setInsetBottom(0);
        b.setMinHeight(dp(c, 54));
        b.setMinimumHeight(dp(c, 52));
        b.setPadding(dp(c, 16), dp(c, 12), dp(c, 16), dp(c, 12));
        b.setBackgroundTintList(ColorStateList.valueOf(primary ? PRIMARY : Color.rgb(237, 246, 241)));
        if (!primary) b.setStrokeColor(ColorStateList.valueOf(BORDER));
        b.setTextColor(primary ? Color.WHITE : PRIMARY_DARK);
        b.setRippleColor(ColorStateList.valueOf(Color.rgb(190, 226, 211)));
        b.setElevation(primary ? dp(c, 2) : 0);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, dp(c, 5), 0, dp(c, 5));
        b.setLayoutParams(lp);
        b.setClickable(true);
        b.setFocusable(true);
        b.setContentDescription(text);
        return b;
    }

    public static TextView option(Context c, String text) {
        TextView b = new TextView(c);
        b.setText(text);
        b.setTextSize(13);
        b.setGravity(Gravity.CENTER);
        b.setTextDirection(View.TEXT_DIRECTION_FIRST_STRONG);
        int ph = dp(c, 10), pv = dp(c, 10);
        b.setPadding(ph, pv, ph, pv);
        b.setMinHeight(dp(c, 46));
        b.setIncludeFontPadding(true);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.setMargins(dp(c, 3), dp(c, 3), dp(c, 3), dp(c, 3));
        b.setLayoutParams(lp);
        b.setClickable(true);
        b.setFocusable(true);
        styleOption(c, b, false);
        ripple(b, Color.rgb(190, 226, 211));
        return b;
    }

    public static void styleOption(Context c, TextView b, boolean selected) {
        if (selected) {
            b.setTextColor(Color.WHITE);
            b.setTypeface(Typeface.DEFAULT_BOLD);
            b.setBackground(surface(c, PRIMARY, 13, 0));
        } else {
            b.setTextColor(TEXT_DIM);
            b.setTypeface(Typeface.DEFAULT);
            b.setBackground(surface(c, Color.rgb(247, 250, 248), 13, BORDER));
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

