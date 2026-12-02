package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONObject;

public class Store {
    static SharedPreferences sp(Context c) { return c.getSharedPreferences("data", Context.MODE_PRIVATE); }

    static synchronized JSONArray get(Context c, String k) {
        try { return new JSONArray(sp(c).getString(k, "[]")); } catch (Exception e) { return new JSONArray(); }
    }

    static synchronized void put(Context c, String k, JSONArray a) {
        sp(c).edit().putString(k, a.toString()).apply();
    }

    static synchronized void add(Context c, String k, JSONObject o, int cap) {
        JSONArray a = get(c, k);
        a.put(o);
        JSONArray n = new JSONArray();
        for (int i = Math.max(0, a.length() - cap); i < a.length(); i++) n.put(a.opt(i));
        put(c, k, n);
    }

    static void chat(Context c, boolean incoming, String text) {
        try {
            JSONObject o = new JSONObject();
            o.put("in", incoming); o.put("text", text); o.put("t", System.currentTimeMillis());
            add(c, "chat", o, 100);
        } catch (Exception ignored) {}
    }

    static void log(Context c, String type, String info) {
        try {
            JSONObject o = new JSONObject();
            o.put("type", type); o.put("info", info); o.put("t", System.currentTimeMillis());
            add(c, "log", o, 100);
        } catch (Exception ignored) {}
    }
}
