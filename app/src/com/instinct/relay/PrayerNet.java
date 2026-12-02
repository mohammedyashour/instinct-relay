package com.instinct.relay;

import android.content.Context;
import org.json.JSONObject;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.text.SimpleDateFormat;
import java.util.Calendar;
import java.util.Locale;

// OPTIONAL online enrichment for the prayer page (AlAdhan API, free, no key).
// Used ONLY when the user turned on "تحسين المواقيت بالإنترنت" in prayer settings.
// Never gates anything: on any failure the caller falls back to local computation.
// Cache: one file per (city, day, method), kept for its own day + the next, so
// overnight notifications survive going offline. No personal data is ever sent:
// the request carries only coordinates, a date and a method id.
public class PrayerNet {
    static double r2(double v) { return Math.round(v * 100.0) / 100.0; }
    static boolean enabled(Context c) { return c.getSharedPreferences("settings", 0).getBoolean("prayer_online", false); }
    static void setEnabled(Context c, boolean v) { c.getSharedPreferences("settings", 0).edit().putBoolean("prayer_online", v).apply(); }

    // One cache file per (month, city, method): M-yyyy_lat_lon_method.json, per the v2.42 spec.
    private static File monthFile(Context c, double lat, double lon, String month, int apiMethod) {
        return new File(c.getFilesDir(), "prayer_cache/" + month + "_" + r2(lat) + "_" + r2(lon) + "_" + apiMethod + ".json");
    }

    /** Returns the API data object for one day (from the month cache, fetched if needed), or null. Never throws. */
    static JSONObject day(Context c, double lat, double lon, Calendar cal) {
        try {
            String month = new SimpleDateFormat("M-yyyy", Locale.US).format(cal.getTime());
            String dayKey = new SimpleDateFormat("dd-MM-yyyy", Locale.US).format(cal.getTime());
            int api = Prayer.METHOD_API[Prayer.method(c)];
            File f = monthFile(c, lat, lon, month, api);
            if (!f.exists()) {
                if (!enabled(c) || !OfflineVoice.online(c)) return null;
                if (!fetchMonth(c, lat, lon, cal, api, f)) return null;
            }
            org.json.JSONArray days;
            try {
                java.io.ByteArrayOutputStream bo = new java.io.ByteArrayOutputStream();
                FileInputStream in = new FileInputStream(f); byte[] bb = new byte[8192]; int n; while ((n = in.read(bb)) > 0) bo.write(bb, 0, n); in.close();
                days = new JSONObject(bo.toString("UTF-8")).getJSONArray("data");
            } catch (Throwable bad) { f.delete(); return null; } // a broken month file is removed so it can be fetched again
            for (int i = 0; i < days.length(); i++) {
                JSONObject d = days.getJSONObject(i);
                if (dayKey.equals(d.getJSONObject("date").getString("gregorian") != null
                        ? d.getJSONObject("date").getJSONObject("gregorian").getString("date") : "")) return d;
            }
            return null;
        } catch (Throwable t) { return null; }
    }

    private static boolean fetchMonth(Context c, double lat, double lon, Calendar cal, int api, File f) {
        try {
            String url = "https://api.aladhan.com/v1/calendar/" + new SimpleDateFormat("yyyy/M", Locale.US).format(cal.getTime())
                    + "?latitude=" + r2(lat) + "&longitude=" + r2(lon) + "&method=" + api;
            HttpURLConnection con = (HttpURLConnection) new URL(url).openConnection();
            con.setConnectTimeout(10000); con.setReadTimeout(15000);
            if (con.getResponseCode() != 200) return false;
            InputStream is = con.getInputStream();
            java.io.ByteArrayOutputStream buf = new java.io.ByteArrayOutputStream();
            byte[] tmp = new byte[8192]; int r;
            while ((r = is.read(tmp)) > 0) { buf.write(tmp, 0, r); if (buf.size() > 512 * 1024) { is.close(); return false; } }
            is.close();
            JSONObject root = new JSONObject(new String(buf.toByteArray(), "UTF-8"));
            if (root.optInt("code") != 200) return false;
            f.getParentFile().mkdirs();
            File tf = new File(f.getPath() + ".tmp");
            FileOutputStream out = new FileOutputStream(tf);
            out.write(buf.toByteArray()); out.close();
            if (!tf.renameTo(f)) { tf.delete(); return false; }
            prune(c);
            // From day 25 also cache next month so month flips never gap.
            if (cal.get(Calendar.DAY_OF_MONTH) >= 25) {
                Calendar next = (Calendar) cal.clone(); next.set(Calendar.DAY_OF_MONTH, 1); next.add(Calendar.MONTH, 1); // day 1: the next month never prefetches again
                File nf = monthFile(c, lat, lon, new SimpleDateFormat("M-yyyy", Locale.US).format(next.getTime()), api);
                if (!nf.exists()) fetchMonth(c, lat, lon, next, api, nf);
            }
            return true;
        } catch (Throwable t) { return false; }
    }

    // Keep current + previous + next month files only.
    private static void prune(Context c) {
        try { File[] ot = new File(c.getFilesDir(), "prayer_cache").listFiles(); if (ot != null) for (File x : ot) if (x.getName().endsWith(".tmp")) x.delete(); } catch (Throwable ignored) {}
        try {
            File[] fs = new File(c.getFilesDir(), "prayer_cache").listFiles();
            if (fs == null) return;
            java.util.HashSet<String> keep = new java.util.HashSet<String>();
            Calendar cal = Calendar.getInstance();
            for (int i = -1; i <= 1; i++) {
                Calendar x = (Calendar) cal.clone(); x.add(Calendar.MONTH, i);
                keep.add(new SimpleDateFormat("M-yyyy", Locale.US).format(x.getTime()));
            }
            for (File f : fs) {
                boolean k = false;
                for (String m : keep) if (f.getName().startsWith(m + "_")) { k = true; break; }
                if (!k) f.delete();
            }
        } catch (Throwable ignored) {}
    }

    /** "HH:mm" from an API timings object, or null. */
    static String hhmm(JSONObject data, String key) {
        try {
            String v = data.getJSONObject("timings").getString(key);
            int sp = v.indexOf(' ');
            return sp > 0 ? v.substring(0, sp) : v;
        } catch (Throwable t) { return null; }
    }

    /** Arabic Hijri line like "23 جُمادى الآخرة 1448", or null. */
    static String hijri(JSONObject data) {
        try {
            JSONObject h = data.getJSONObject("date").getJSONObject("hijri");
            return h.getString("day") + " " + h.getJSONObject("month").getString("ar") + " " + h.getString("year");
        } catch (Throwable t) { return null; }
    }
}
