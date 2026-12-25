package com.instinct.relay;

import org.json.JSONArray;
import org.json.JSONObject;

/** Payload validation smoke test; does not use a device or test Android's storage picker. */
public final class ProgressBackupTest {
    public static void main(String[] args) throws Exception {
        JSONObject example = new JSONObject()
                .put("quran.last_ayah.v1", "112:2")
                .put("quran.resume.v1", "112:3:mishary-alafasy")
                .put("quran.wird.target", 4)
                .put("quran.wird.pages", true)
                .put("quran.wird.day", "2026-12-25")
                .put("quran.wird.marked_pages", new JSONArray("[\"1\",\"604\"]"))
                .put("relay_tasbih_v1", new JSONArray("[\"0\",\"33\",\"1\",\"14\",\"0\",\"9\",\"123\"]"));
        ProgressBackup.validate(new JSONObject(example.toString()));
        rejects(new JSONObject().put("firebase.token", "example"));
        rejects(new JSONObject().put("quran.resume.v1", "115:3:mishary-alafasy"));
        rejects(new JSONObject().put("quran.wird.pages", true).put("quran.wird.target", 605));
        rejects(new JSONObject().put("quran.wird.marked_pages", new JSONArray("[\"0\"]")));
        rejects(new JSONObject().put("relay_tasbih_v1", new JSONArray("[\"0\",\"33\"]")));

        JSONArray restored = Backup.restoredReminders(new JSONArray()
                .put(reminder(7, 50, "old"))
                .put(reminder(7, 50, "old"))
                .put(reminder(0, 150, "first zero-ID"))
                .put(reminder(0, 150, "second zero-ID")), 100);
        if (restored.length() != 3 || !restored.getJSONObject(0).getBoolean("done")
                || restored.getJSONObject(1).getBoolean("done")
                || restored.getJSONObject(2).getBoolean("done")) {
            throw new AssertionError("Reminder restore replayed a past alarm or lost a distinct reminder");
        }
        System.out.println("7 backup payload and reminder checks passed");
    }

    private static JSONObject reminder(int id, long due, String text) throws Exception {
        return new JSONObject().put("id", id).put("due", due).put("text", text)
                .put("mode", "alarm").put("done", false);
    }

    private static void rejects(JSONObject fixture) throws Exception {
        try { ProgressBackup.validate(fixture); }
        catch (IllegalArgumentException expected) { return; }
        throw new AssertionError("Expected invalid progress payload to be rejected");
    }
}
