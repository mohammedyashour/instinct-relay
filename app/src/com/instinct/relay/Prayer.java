package com.instinct.relay;

import java.util.Calendar;
import java.util.TimeZone;

public class Prayer {
    static final String[] CITY_NAMES = {"غزة", "نابلس", "القدس", "الخليل", "رام الله", "عمّان"};
    static final double[][] CITY = {{31.5017, 34.4668}, {32.2211, 35.2544}, {31.7683, 35.2137}, {31.5326, 35.0998}, {31.9038, 35.2034}, {31.9454, 35.9284}};
    static final String[] NAMES = {"الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء"};

    private static double rad(double d) { return Math.toRadians(d); }
    private static double fixA(double a) { return a - 360 * Math.floor(a / 360); }
    private static double fixH(double a) { return a - 24 * Math.floor(a / 24); }

    private static double julian(int y, int m, int d) {
        if (m <= 2) { y -= 1; m += 12; }
        double a = Math.floor(y / 100.0);
        double b = 2 - a + Math.floor(a / 4);
        return Math.floor(365.25 * (y + 4716)) + Math.floor(30.6001 * (m + 1)) + d + b - 1524.5;
    }

    private static double[] sun(double jd) {
        double D = jd - 2451545.0;
        double g = fixA(357.529 + 0.98560028 * D);
        double q = fixA(280.459 + 0.98564736 * D);
        double L = fixA(q + 1.915 * Math.sin(rad(g)) + 0.020 * Math.sin(rad(2 * g)));
        double e = 23.439 - 0.00000036 * D;
        double ra = fixH(Math.toDegrees(Math.atan2(Math.cos(rad(e)) * Math.sin(rad(L)), Math.cos(rad(L)))) / 15);
        double eqt = q / 15 - ra;
        double decl = Math.toDegrees(Math.asin(Math.sin(rad(e)) * Math.sin(rad(L))));
        return new double[]{decl, eqt};
    }

    private static double mid(double jd, double t) { return fixH(12 - sun(jd + t)[1]); }

    private static double angleTime(double jd, double lat, double angle, double t, boolean ccw) {
        double decl = sun(jd + t)[0];
        double noon = mid(jd, t);
        double v = (-Math.sin(rad(angle)) - Math.sin(rad(decl)) * Math.sin(rad(lat))) / (Math.cos(rad(decl)) * Math.cos(rad(lat)));
        v = Math.max(-1, Math.min(1, v));
        double tt = Math.toDegrees(Math.acos(v)) / 15;
        return noon + (ccw ? -tt : tt);
    }

    private static double asr(double jd, double lat, double t) {
        double decl = sun(jd + t)[0];
        double x = 1 + Math.tan(rad(Math.abs(lat - decl)));
        double angle = -Math.toDegrees(Math.atan(1 / x));
        return angleTime(jd, lat, angle, t, false);
    }

    /** fajr, sunrise, dhuhr, asr, maghrib, isha as local hours */
    static double[] times(double lat, double lon, Calendar day) {
        double tz = TimeZone.getDefault().getOffset(day.getTimeInMillis()) / 3600000.0;
        double jd = julian(day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH)) - lon / 360.0;
        double adj = tz - lon / 15.0;
        double[] r = new double[6];
        r[0] = angleTime(jd, lat, 18, 5 / 24.0, true) + adj;
        r[1] = angleTime(jd, lat, 0.833, 6 / 24.0, true) + adj;
        r[2] = mid(jd, 0.5) + adj;
        r[3] = asr(jd, lat, 13 / 24.0) + adj;
        r[4] = angleTime(jd, lat, 0.833, 18 / 24.0, false) + adj;
        r[5] = angleTime(jd, lat, 17, 18 / 24.0, false) + adj;
        return r;
    }

    static String fmt(double h) {
        h = fixH(h + 0.5 / 60);
        int hh = (int) h;
        int mm = (int) Math.floor((h - hh) * 60);
        return String.format(java.util.Locale.ENGLISH, "%02d:%02d", hh, mm);
    }

    static long toMillis(Calendar day, double h) {
        Calendar c = (Calendar) day.clone();
        c.set(Calendar.HOUR_OF_DAY, 0); c.set(Calendar.MINUTE, 0); c.set(Calendar.SECOND, 0); c.set(Calendar.MILLISECOND, 0);
        return c.getTimeInMillis() + (long) (h * 3600000.0);
    }
}
