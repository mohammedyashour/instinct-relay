package com.instinct.relay;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RectF;
import android.view.View;

// "Fanak" the fennec fox. Pure vector drawing on a 200x200 grid. Moods: 0 happy, 1 cheering, 2 sad, 3 sleepy.
public class Mascot extends View {
    static final int HAPPY = 0, CHEER = 1, SAD = 2, SLEEPY = 3;
    private int mood = 0, level = 1;
    private boolean hero = false;
    public Mascot(Context c) {
        super(c);
        setFocusable(true);
        setClickable(true);
        setContentDescription("فنك، شخصية التطبيق المرافقة");
    }
    void set(int mood, int level) {
        this.mood = mood;
        this.level = level;
        String[] moods = {"مبسوط", "متحمس", "زعلان", "نعسان"};
        setContentDescription("فنك، " + moods[Math.max(0, Math.min(3, mood))] + "، المستوى " + level);
        invalidate();
    }

    static final int[] TH = {0, 100, 250, 500, 900, 1500};
    static final String[] LEVEL_NAMES = {"فنك صغير", "فنك بالكوفية", "فنك رياضي", "فنك بطل", "فنك الفارس", "أمير الصحرا"};
    static final String[] UNLOCK = {"البداية", "كوفية", "رباط راس أخضر", "ميدالية", "عباءة حمرا", "تاج ذهبي"};

    void setHero(boolean h) { hero = h; invalidate(); }

    static int levelOf(int pts) { int l = 1; for (int i = 1; i < TH.length; i++) if (pts >= TH[i]) l = i + 1; return l; }

    private static Paint fill(int c) { Paint p = new Paint(Paint.ANTI_ALIAS_FLAG); p.setColor(c); p.setStyle(Paint.Style.FILL); return p; }
    private static Paint line(int c, float w) { Paint p = new Paint(Paint.ANTI_ALIAS_FLAG); p.setColor(c); p.setStyle(Paint.Style.STROKE); p.setStrokeWidth(w); p.setStrokeCap(Paint.Cap.ROUND); return p; }
    private static Path poly(float... v) { Path p = new Path(); p.moveTo(v[0], v[1]); for (int i = 2; i < v.length; i += 2) p.lineTo(v[i], v[i + 1]); p.close(); return p; }

    @Override protected void onDraw(Canvas cv) {
        float s = Math.min(getWidth(), getHeight()) / 200f;
        cv.translate((getWidth() - 200 * s) / 2f, 0);
        cv.scale(s, s);
        draw(cv, mood, level, hero);
    }

    static void draw(Canvas cv, int mood, int level) { draw(cv, mood, level, false); }

    static void draw(Canvas cv, int mood, int level, boolean hero) {
        final int OR = Color.rgb(232, 140, 60), DK = Color.rgb(196, 100, 34), CR = Color.rgb(253, 235, 208), PK = Color.rgb(240, 170, 160), EY = Color.rgb(40, 30, 30);
        final int GOLD = Color.rgb(240, 190, 40);
        // cape (behind)
        if (level >= 5) cv.drawPath(poly(72, 118, 128, 118, 150, 188, 50, 188), fill(Color.rgb(190, 60, 50)));
        // tail
        cv.drawOval(new RectF(128, 112, 192, 172), fill(OR));
        cv.drawOval(new RectF(168, 140, 194, 170), fill(CR));
        // body
        cv.drawOval(new RectF(65, 112, 135, 192), fill(OR));
        cv.drawOval(new RectF(80, 128, 120, 186), fill(CR));
        cv.drawOval(new RectF(70, 180, 96, 196), fill(DK));
        cv.drawOval(new RectF(104, 180, 130, 196), fill(DK));
        // hero look (home screen): teal hoodie + a thumbs-up arm, like the design mascot
        if (hero) {
            final int HOOD = Color.rgb(14, 94, 78), HOOD_D = Color.rgb(9, 66, 55);
            cv.save();
            cv.rotate(-38, 66, 132);
            cv.drawRoundRect(new RectF(44, 120, 84, 140), 9, 9, fill(HOOD));
            cv.drawCircle(46, 130, 10, fill(OR));
            cv.drawRoundRect(new RectF(40, 112, 52, 126), 5, 5, fill(OR)); // thumb
            cv.restore();
            Paint spark = line(Color.rgb(255, 240, 200), 3f);
            cv.drawLine(24, 100, 16, 92, spark);
            cv.drawLine(34, 92, 30, 82, spark);
            cv.drawRoundRect(new RectF(60, 118, 140, 156), 16, 16, fill(HOOD));
            cv.drawOval(new RectF(72, 108, 128, 132), fill(HOOD_D));
            cv.drawLine(90, 134, 87, 150, line(Color.WHITE, 3f));
            cv.drawLine(110, 134, 113, 150, line(Color.WHITE, 3f));
            cv.drawRoundRect(new RectF(84, 158, 116, 176), 8, 8, fill(HOOD_D));
        }
        // ears
        cv.drawPath(poly(48, 74, 58, 6, 96, 52), fill(OR));
        cv.drawPath(poly(152, 74, 142, 6, 104, 52), fill(OR));
        cv.drawPath(poly(58, 62, 62, 24, 84, 54), fill(PK));
        cv.drawPath(poly(142, 62, 138, 24, 116, 54), fill(PK));
        // head + face
        cv.drawOval(new RectF(35, 40, 165, 136), fill(OR));
        cv.drawOval(new RectF(55, 84, 145, 136), fill(CR));
        // accessories behind face details
        if (level >= 3) { RectF r = new RectF(46, 50, 154, 62); cv.drawRoundRect(r, 6, 6, fill(Color.rgb(14, 122, 95))); cv.drawCircle(100, 56, 4, fill(Color.WHITE)); }
        if (level >= 6) cv.drawPath(poly(78, 46, 78, 20, 90, 33, 100, 14, 110, 33, 122, 20, 122, 46), fill(GOLD));
        // eyes
        Paint ey = fill(EY), st = line(EY, 4);
        float[] ex = {72, 128};
        for (int i = 0; i < 2; i++) {
            float x = ex[i];
            if (mood == CHEER) cv.drawArc(new RectF(x - 11, 76, x + 11, 96), 200, 140, false, st);
            else if (mood == SLEEPY) cv.drawArc(new RectF(x - 11, 74, x + 11, 94), 20, 140, false, st);
            else { cv.drawCircle(x, 82, mood == SAD ? 8 : 9, ey); cv.drawCircle(x + 3, 79, 3, fill(Color.WHITE)); }
        }
        if (mood == SAD) {
            cv.drawLine(58, 74, 84, 66, st); cv.drawLine(142, 74, 116, 66, st);
            cv.drawOval(new RectF(64, 92, 72, 104), fill(Color.rgb(120, 190, 235)));
        }
        // nose
        cv.drawOval(new RectF(94, 96, 106, 104), ey);
        // mouth
        Paint ms = line(EY, 3.5f);
        if (mood == HAPPY) cv.drawArc(new RectF(88, 100, 112, 120), 20, 140, false, ms);
        else if (mood == CHEER) { cv.drawArc(new RectF(84, 102, 116, 130), 0, 180, true, fill(Color.rgb(170, 50, 50))); cv.drawOval(new RectF(93, 116, 107, 127), fill(PK)); }
        else if (mood == SAD) cv.drawArc(new RectF(88, 112, 112, 128), 200, 140, false, ms);
        else cv.drawOval(new RectF(96, 108, 104, 116), line(EY, 3f));
        // keffiyeh
        if (level >= 2) {
            cv.drawRoundRect(new RectF(60, 128, 140, 148), 9, 9, fill(Color.WHITE));
            Paint k = fill(Color.BLACK);
            for (int i = 0; i < 8; i++) for (int j = 0; j < 2; j++) if ((i + j) % 2 == 0) cv.drawRect(64 + i * 9.5f, 131 + j * 8, 64 + i * 9.5f + 6, 131 + j * 8 + 6, k);
            cv.drawPath(poly(112, 144, 132, 144, 138, 172, 118, 168), fill(Color.WHITE));
            cv.drawLine(116, 152, 132, 154, line(Color.BLACK, 3));
            cv.drawLine(118, 162, 134, 164, line(Color.BLACK, 3));
        }
        // medal
        if (level >= 4) {
            cv.drawLine(92, 148, 100, 162, line(Color.rgb(190, 60, 50), 4)); cv.drawLine(108, 148, 100, 162, line(Color.rgb(190, 60, 50), 4));
            cv.drawCircle(100, 168, 10, fill(GOLD)); cv.drawCircle(100, 168, 5, fill(Color.rgb(255, 225, 120)));
        }
    }

    static String say(int mood, int salt) {
        String[][] L = {
            {"يا هلا يا بطل، شو الأخبار؟", "جاهز لإنجاز اليوم؟", "أنا معك خطوة بخطوة."},
            {"ما شاء الله عليك! كمّل هيك!", "يا سلام! نقطة وراها نقطة!", "فخور فيك يا بطل!"},
            {"ما تزعل، بنبدأ من جديد اليوم.", "السلسلة بتنبني تاني، أنا معك.", "عادي، يوم صعب. بكرا أحسن."},
            {"زززز... تأخرنا السهرة، تصبح على خير.", "عيوني تعبانة... ريّح شوي.", "نام بكير بتصحى نشيط للفجر."}
        };
        String[] a = L[mood];
        return a[Math.abs(salt) % a.length];
    }
}
