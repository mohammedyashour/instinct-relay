package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONObject;
import java.time.LocalDate;
import java.util.Iterator;
import java.util.Map;

/** Version 2 payload fields. Only local progress may enter this section, never account settings. */
final class ProgressBackup {
    private ProgressBackup() {}
    private static final String FILE = "FlutterSharedPreferences";
    private static final String PREFIX = "flutter.";
    // shared_preferences_android's documented JSON string-list representation. Do not deserialize legacy Java objects.
    private static final String LIST = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!";
    private static final String POS = "quran.last_ayah.v1", RESUME = "quran.resume.v1";
    private static final String FAVORITES = "quran.favorite_surahs.v1", TASBIH = "relay_tasbih_v1";
    private static final String TARGET = "quran.wird.target", PAGES = "quran.wird.pages", DAY = "quran.wird.day";
    private static final String AYAH = "quran.wird.ayahs", MARKED = "quran.wird.marked_pages";
    private static final String[] KEYS = {POS, RESUME, FAVORITES, TASBIH, TARGET, PAGES, DAY, AYAH, MARKED};

    static JSONObject snapshot(Context c) throws Exception {
        Map<String, ?> prefs = c.getSharedPreferences(FILE, Context.MODE_PRIVATE).getAll();
        JSONObject result = new JSONObject();
        for (String key : KEYS) {
            Object value = prefs.get(PREFIX + key);
            if (isList(key) && value != null) {
                require(value instanceof String && ((String) value).startsWith(LIST));
                result.put(key, new JSONArray(((String) value).substring(LIST.length())));
            } else if (value != null) result.put(key, value);
        }
        validate(result);
        return result;
    }

    static void apply(Context c, JSONObject progress) throws Exception {
        validate(progress);
        SharedPreferences.Editor editor = c.getSharedPreferences(FILE, Context.MODE_PRIVATE).edit();
        for (String key : KEYS) {
            String pref = PREFIX + key;
            Object value = progress.opt(key);
            if (value == null) editor.remove(pref);
            else if (isList(key)) editor.putString(pref, LIST + value.toString());
            else if (TARGET.equals(key)) editor.putLong(pref, ((Number) value).longValue());
            else if (PAGES.equals(key)) editor.putBoolean(pref, (Boolean) value);
            else editor.putString(pref, (String) value);
        }
        if (!editor.commit()) throw new IllegalStateException("Progress save failed");
    }

    static void validate(JSONObject progress) throws Exception {
        for (Iterator<String> it = progress.keys(); it.hasNext();) {
            String key = it.next();
            Object value = progress.opt(key);
            switch (key) {
                case POS: require(value instanceof String && position((String) value, false)); break;
                case RESUME: require(value instanceof String && position((String) value, true)); break;
                case DAY:
                    require(value instanceof String && ((String) value).matches("[0-9]{4}-[0-9]{1,2}-[0-9]{1,2}"));
                    String[] date = ((String) value).split("-");
                    LocalDate.of(Integer.parseInt(date[0]), Integer.parseInt(date[1]), Integer.parseInt(date[2]));
                    break;
                case TARGET:
                    require(value instanceof Integer || value instanceof Long);
                    long n = ((Number) value).longValue();
                    require(n >= 1 && n <= (progress.optBoolean(PAGES, false) ? 604 : 6236));
                    break;
                case PAGES: require(value instanceof Boolean); break;
                case FAVORITES: case TASBIH: case AYAH: case MARKED:
                    require(value instanceof JSONArray);
                    JSONArray list = (JSONArray) value;
                    int max = FAVORITES.equals(key) ? 114 : TASBIH.equals(key) ? 7 : MARKED.equals(key) ? 604 : 6236;
                    require(list.length() <= max && (!TASBIH.equals(key) || list.length() == 7));
                    for (int i = 0; i < list.length(); i++) {
                        Object item = list.opt(i);
                        require(item instanceof String);
                        String text = (String) item;
                        if (AYAH.equals(key)) require(position(text, false));
                        else if (FAVORITES.equals(key)) require(bounded(text, 1, 114));
                        else if (MARKED.equals(key)) require(bounded(text, 1, 604));
                        else if (i == 0) require(bounded(text, 0, 3));
                        else if (i == 1) require("33".equals(text) || "99".equals(text) || "100".equals(text));
                        else if (i == 2) require("0".equals(text) || "1".equals(text));
                        else require(bounded(text, 0, Long.MAX_VALUE));
                    }
                    break;
                default: throw new IllegalArgumentException("Unknown progress field");
            }
        }
    }

    private static boolean isList(String key) {
        return FAVORITES.equals(key) || TASBIH.equals(key) || AYAH.equals(key) || MARKED.equals(key);
    }
    private static boolean position(String text, boolean reciter) {
        if (text.length() > 40) return false;
        String[] parts = text.split(":", -1);
        return parts.length == (reciter ? 3 : 2)
                && bounded(parts[0], 1, 114) && bounded(parts[1], 1, 286)
                && (!reciter || parts[2].matches("|mishary-alafasy|abdulbasit-abdulsamad|mahmoud-husary|muhammad-minshawi"));
    }
    private static boolean bounded(String text, long min, long max) {
        if (!text.matches("[0-9]{1,19}")) return false;
        try { long value = Long.parseLong(text); return value >= min && value <= max; }
        catch (NumberFormatException malformed) { return false; }
    }
    private static void require(boolean ok) {
        if (!ok) throw new IllegalArgumentException("Invalid progress data");
    }
}
