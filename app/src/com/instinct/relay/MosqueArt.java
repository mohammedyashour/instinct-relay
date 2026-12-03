package com.instinct.relay;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RadialGradient;
import android.graphics.RectF;
import android.graphics.Shader;
import android.view.View;

// Mosque night scene for the prayer card. Pure vector drawing on a 200x200 grid:
// glowing sky, big dome with small domes, one minaret with a crescent, warm windows.
public class MosqueArt extends View {
    public MosqueArt(Context c) {
        super(c);
        setContentDescription("رسمة مسجد");
    }

    private static Paint fill(int c) { Paint p = new Paint(Paint.ANTI_ALIAS_FLAG); p.setColor(c); p.setStyle(Paint.Style.FILL); return p; }

    @Override protected void onDraw(Canvas cv) {
        float s = getHeight() / 200f; // fill the height, keep the scene anchored to the ground line
        cv.translate((getWidth() - 200 * s) / 2f, getHeight() - 200 * s);
        cv.scale(s, s);
        final int SIL = Color.rgb(7, 42, 34);      // dark silhouette
        final int SIL2 = Color.rgb(10, 56, 45);    // lighter silhouette
        final int WARM = Color.rgb(255, 214, 130); // window glow
        // sky glow behind the dome
        Paint glow = new Paint(Paint.ANTI_ALIAS_FLAG);
        glow.setShader(new RadialGradient(100, 118, 95, Color.rgb(120, 220, 170), Color.argb(0, 120, 220, 170), Shader.TileMode.CLAMP));
        cv.drawRect(0, 0, 200, 200, glow);
        // light beam from the sky
        Paint beam = fill(0x18FFFFFF);
        Path b = new Path();
        b.moveTo(86, 0); b.lineTo(114, 0); b.lineTo(150, 200); b.lineTo(50, 200); b.close();
        cv.drawPath(b, beam);
        // back buildings
        cv.drawRoundRect(new RectF(118, 128, 168, 200), 6, 6, fill(SIL2));
        cv.drawRoundRect(new RectF(8, 140, 52, 200), 6, 6, fill(SIL2));
        // main building block
        cv.drawRoundRect(new RectF(52, 138, 148, 200), 8, 8, fill(SIL));
        // dome drum + main dome
        cv.drawRect(74, 120, 126, 142, fill(SIL));
        Path dome = new Path();
        dome.moveTo(76, 122);
        dome.cubicTo(76, 84, 124, 84, 124, 122);
        dome.close();
        cv.drawPath(dome, fill(SIL));
        cv.drawRect(98, 66, 102, 84, fill(SIL));
        cv.drawCircle(100, 62, 4, fill(WARM));
        // side domes
        Path d2 = new Path();
        d2.moveTo(56, 140); d2.cubicTo(56, 122, 74, 122, 74, 140); d2.close();
        cv.drawPath(d2, fill(SIL));
        Path d3 = new Path();
        d3.moveTo(126, 140); d3.cubicTo(126, 122, 144, 122, 144, 140); d3.close();
        cv.drawPath(d3, fill(SIL));
        // minaret
        cv.drawRect(20, 84, 36, 200, fill(SIL));
        cv.drawRoundRect(new RectF(16, 108, 40, 118), 3, 3, fill(SIL2)); // balcony
        cv.drawRect(24, 66, 32, 86, fill(SIL));
        Path cap = new Path();
        cap.moveTo(22, 66); cap.lineTo(34, 66); cap.lineTo(28, 50); cap.close();
        cv.drawPath(cap, fill(SIL));
        cv.drawCircle(28, 46, 2.5f, fill(WARM));
        // crescent over the minaret
        Paint cr = fill(WARM);
        cv.drawCircle(28, 34, 7, cr);
        Paint cut = new Paint(Paint.ANTI_ALIAS_FLAG); // punch a transparent bite so the card's sky shows through
        cut.setXfermode(new android.graphics.PorterDuffXfermode(android.graphics.PorterDuff.Mode.CLEAR));
        cv.drawCircle(30.5f, 31.5f, 6, cut);
        // warm arched windows
        for (int i = 0; i < 3; i++) {
            float x = 60 + i * 26;
            cv.drawRoundRect(new RectF(x, 152, x + 13, 178), 7, 7, fill(WARM));
        }
        cv.drawRoundRect(new RectF(134, 150, 146, 170), 7, 7, fill(WARM));
        cv.drawRoundRect(new RectF(22, 128, 32, 142), 5, 5, fill(WARM));
        // ground strip
        cv.drawRect(0, 196, 200, 200, fill(SIL));
    }
}
