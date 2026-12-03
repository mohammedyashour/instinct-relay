package com.instinct.relay;

import java.util.Calendar;
import java.util.TimeZone;

public class Prayer {
    static final String[] CITY_NAMES = {"غزة", "نابلس", "القدس", "الخليل", "رام الله", "عمّان"};
    static final double[][] CITY = {{31.5017, 34.4668}, {32.2211, 35.2544}, {31.7683, 35.2137}, {31.5326, 35.0998}, {31.9038, 35.2034}, {31.9454, 35.9284}};
    static final String[] NAMES = {"الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء"};

    // Calculation methods: label, fajr angle, isha angle, AlAdhan API method id.
    // Default (index 0) is the Egyptian method, the closest to Palestinian Awqaf practice.
    static final String[] METHOD_NAMES = {"المصرية (الأقرب لغزة)", "رابطة العالم الإسلامي", "كراتشي", "أم القرى (العشاء بعد المغرب ٩٠ د)"};
    static final double[][] METHOD_ANGLES = {{19.5, 17.5}, {18, 17}, {18, 18}, {18.5, -1}}; // -1 = isha 90 min after maghrib
    static final int[] METHOD_API = {5, 3, 1, 4};
    static int method(android.content.Context c) {
        int i = c.getSharedPreferences("settings", 0).getInt("prayer_method", 0);
        return i >= 0 && i < METHOD_NAMES.length ? i : 0;
    }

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
    static double[] times(double lat, double lon, Calendar day) { return times(lat, lon, day, 18, 17); }

    static double[] times(double lat, double lon, Calendar day, double fajrAngle, double ishaAngle) {
        double tz = TimeZone.getDefault().getOffset(day.getTimeInMillis()) / 3600000.0;
        double jd = julian(day.get(Calendar.YEAR), day.get(Calendar.MONTH) + 1, day.get(Calendar.DAY_OF_MONTH)) - lon / 360.0;
        double adj = tz - lon / 15.0;
        double[] r = new double[6];
        r[0] = angleTime(jd, lat, fajrAngle, 5 / 24.0, true) + adj;
        r[1] = angleTime(jd, lat, 0.833, 6 / 24.0, true) + adj;
        r[2] = mid(jd, 0.5) + adj;
        r[3] = asr(jd, lat, 13 / 24.0) + adj;
        r[4] = angleTime(jd, lat, 0.833, 18 / 24.0, false) + adj;
        r[5] = ishaAngle < 0 ? r[4] + 1.5 : angleTime(jd, lat, ishaAngle, 18 / 24.0, false) + adj;
        return r;
    }

    /** Times for the current method. */
    static double[] times(android.content.Context c, double lat, double lon, Calendar day) {
        int m = method(c);
        return times(lat, lon, day, METHOD_ANGLES[m][0], METHOD_ANGLES[m][1]);
    }

    /** Night thirds from maghrib to next-day fajr. Returns {lastThirdStart, midnight}. */
    static double[] nightThirds(double maghrib, double fajrNext) {
        double night = fajrNext + 24 - maghrib;
        return new double[]{fixH(maghrib + night * 2.0 / 3.0), fixH(maghrib + night / 2.0)};
    }

    /** Index of the next prayer after hour h (0-24), or -1 when the day is done (next is tomorrow's fajr). */
    static int nextIndex(double[] t, double h) {
        for (int i = 0; i < t.length; i++) if (i != 1 && t[i] > h) return i; // shorooq is not a prayer
        return -1;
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
        int tot = (int) Math.floor(h * 60.0 + 0.5); int hh = tot / 60; int mm = tot % 60; // same rounding as fmt()
        c.set(Calendar.HOUR_OF_DAY, hh); c.set(Calendar.MINUTE, mm); // wall-clock fields, so a DST change inside the day cannot shift it by an hour
        return c.getTimeInMillis();
    }
}
