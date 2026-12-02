package com.instinct.relay;

import android.content.Context;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.ByteArrayOutputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Comparator;

// Offline chat history. One small file per conversation in the app's private storage (filesDir/chats).
// Stored on this phone only: the app has backup turned off, nothing here is synced, uploaded, logged or sent.
public class ChatStore {
    static final class Conv { String id, title; long ts; ArrayList<String[]> msgs = new ArrayList<String[]>(); }

    static File dir(Context c) { File d = new File(c.getApplicationContext().getFilesDir(), "chats"); d.mkdirs(); return d; }

    static final java.util.concurrent.atomic.AtomicInteger SEQ = new java.util.concurrent.atomic.AtomicInteger();
    static String newId() { return "c" + System.currentTimeMillis() + String.format(java.util.Locale.ENGLISH, "%03d", SEQ.getAndIncrement() % 1000); }

    static synchronized boolean save(Context c, Conv v) {
        try {
            JSONArray a = new JSONArray();
            for (String[] m : v.msgs) a.put(new JSONArray().put(m[0]).put(m[1]));
            JSONObject o = new JSONObject().put("id", v.id).put("title", v.title).put("ts", v.ts).put("msgs", a);
            File f = new File(dir(c), v.id + ".json");
            File tmp = new File(dir(c), v.id + ".json.tmp");
            FileOutputStream fo = new FileOutputStream(tmp);
            fo.write(o.toString().getBytes("UTF-8")); fo.getFD().sync(); fo.close();
            if (!tmp.renameTo(f)) { tmp.delete(); return false; }
            return true;
        } catch (Throwable t) { return false; }
    }

    static synchronized Conv load(Context c, String id) {
        try {
            if (!id.matches("c[0-9]+")) return null;
            File f = new File(dir(c), id + ".json");
            FileInputStream in = new FileInputStream(f);
            ByteArrayOutputStream bo = new ByteArrayOutputStream();
            byte[] b = new byte[8192]; int n; while ((n = in.read(b)) > 0) bo.write(b, 0, n);
            in.close();
            JSONObject o = new JSONObject(bo.toString("UTF-8"));
            Conv v = new Conv(); v.id = o.getString("id"); v.title = o.optString("title", ""); v.ts = o.optLong("ts", 0);
            JSONArray a = o.getJSONArray("msgs");
            for (int i = 0; i < a.length(); i++) { try { v.msgs.add(new String[]{a.getJSONArray(i).getString(0), a.getJSONArray(i).getString(1)}); } catch (Throwable skip) { /* one bad entry never drops the chat */ } }
            return v;
        } catch (Throwable t) { return null; }
    }

    static synchronized ArrayList<Conv> list(Context c) {
        ArrayList<Conv> out = new ArrayList<Conv>();
        File[] fs = dir(c).listFiles();
        if (fs == null) return out;
        for (File f : fs) { if (f.getName().endsWith(".tmp") && System.currentTimeMillis() - f.lastModified() > 60000L) { f.delete(); continue; } if (!f.getName().endsWith(".json")) continue; Conv v = load(c, f.getName().replace(".json", "")); if (v != null) out.add(v); }
        java.util.Collections.sort(out, new Comparator<Conv>() { @Override public int compare(Conv x, Conv y) { return x.ts < y.ts ? 1 : x.ts > y.ts ? -1 : 0; } });
        return out;
    }

    static synchronized void delete(Context c, String id) { if (id.matches("c[0-9]+")) new File(dir(c), id + ".json").delete(); }

    static synchronized void deleteAll(Context c) {
        File[] fs = dir(c).listFiles();
        if (fs != null) for (File f : fs) f.delete();
    }
}
