package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONObject;

import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;

// App -> Instinct channel. Posts the message to a Google Form the user owns (no login needed to submit).
// The form address is NOT in the source: Instinct sends it once over the relay ("config" command).
public class Uplink {
    interface Done { void result(boolean ok); }

    static SharedPreferences sp(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE); }

    static boolean configured(Context c) {
        return Account.cloudAllowed(c) && sp(c).getString("uplink_url", "").startsWith("https://docs.google.com/forms/")
                && sp(c).getString("uplink_entry", "").startsWith("entry.");
    }

    static void saveConfig(Context c, String url, String entry) {
        if (url == null || entry == null) return;
        if (!url.startsWith("https://docs.google.com/forms/") || !entry.matches("entry\\.\\d+")) return;
        sp(c).edit().putString("uplink_url", url).putString("uplink_entry", entry).apply();
    }

    /** Sends one message. source = "app" or "overlay". Calls back on a worker thread. */
    static void send(final Context c, final String text, final String source, final Done cb) {
        final String url = sp(c).getString("uplink_url", "");
        final String entry = sp(c).getString("uplink_entry", "");
        sp(c).edit().putLong("fast_until", System.currentTimeMillis() + 180000L).apply(); // poll fast for 3 min
        new Thread(new Runnable() { @Override public void run() {
            boolean ok = false;
            try {
                JSONObject o = new JSONObject();
                o.put("v", 1); o.put("id", "m" + System.currentTimeMillis()); o.put("src", source); o.put("text", text);
                String body = URLEncoder.encode(entry, "UTF-8") + "=" + URLEncoder.encode(o.toString(), "UTF-8");
                HttpURLConnection h = (HttpURLConnection) new URL(url).openConnection();
                h.setRequestMethod("POST");
                h.setDoOutput(true);
                h.setConnectTimeout(15000); h.setReadTimeout(15000);
                h.setRequestProperty("Content-Type", "application/x-www-form-urlencoded");
                OutputStream os = h.getOutputStream();
                os.write(body.getBytes("UTF-8"));
                os.close();
                int code = h.getResponseCode();
                ok = code >= 200 && code < 400;
                h.disconnect();
            } catch (Exception ignored) {}
            if (cb != null) cb.result(ok);
        } }).start();
    }

    /** Posts one raw JSON payload to the form (used for one-shot data like contacts). Blocking: call from a worker thread. */
    static boolean postRaw(Context c, JSONObject o) {
        try {
            String url = sp(c).getString("uplink_url", ""), entry = sp(c).getString("uplink_entry", "");
            String body = URLEncoder.encode(entry, "UTF-8") + "=" + URLEncoder.encode(o.toString(), "UTF-8");
            HttpURLConnection h = (HttpURLConnection) new URL(url).openConnection();
            h.setRequestMethod("POST");
            h.setDoOutput(true);
            h.setConnectTimeout(15000); h.setReadTimeout(30000);
            h.setRequestProperty("Content-Type", "application/x-www-form-urlencoded");
            OutputStream os = h.getOutputStream();
            os.write(body.getBytes("UTF-8"));
            os.close();
            int code = h.getResponseCode();
            h.disconnect();
            return code >= 200 && code < 400;
        } catch (Exception e) { return false; }
    }
}
