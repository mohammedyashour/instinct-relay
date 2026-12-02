package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioTrack;
import android.util.Base64;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

// Speaks with the "Orus" Gemini TTS voice when the user has typed a Gemini key in the Phoenix settings page.
// The key lives only in this app's private settings on the phone. If anything fails the caller falls back to the system voice.
public class Orus {
    static final String[] MODELS = {"gemini-3.8-flash-tts", "gemini-3.1-flash-tts-preview", "gemini-2.5-flash-preview-tts"};

    static volatile boolean halted;
    static volatile AudioTrack curTrack;
    static void stop() { halted = true; AudioTrack t = curTrack; if (t != null) { try { t.stop(); } catch (Exception ignored) {} } }

    static String key(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE).getString("gem_key", "").trim(); }

    static boolean enabled(Context c) {
        SharedPreferences s = c.getSharedPreferences("settings", Context.MODE_PRIVATE);
        return s.getBoolean("orus_on", true) && key(c).length() > 10;
    }

    /** Runs on its own thread. ok runs after playback finished, fail runs if Orus could not be played (caller then uses the system voice). */
    static void speak(final Context ctx0, final String text, final Runnable ok, final Runnable fail) {
        final Context ctx = ctx0.getApplicationContext();
        new Thread(new Runnable() {
            @Override public void run() {
                String err = "";
                halted = false;
                try {
                    SharedPreferences s = ctx.getSharedPreferences("settings", Context.MODE_PRIVATE);
                    String custom = s.getString("gem_tts_model", "").trim();
                    java.util.ArrayList<String> models = new java.util.ArrayList<String>();
                    if (custom.length() > 0) models.add(custom);
                    for (String m : MODELS) if (!models.contains(m)) models.add(m);
                    byte[] pcm = null; int rate = 24000;
                    for (String m : models) {
                        try {
                            Object[] r = fetch(ctx, m, text);
                            pcm = (byte[]) r[0]; rate = (Integer) r[1];
                            if (pcm != null && pcm.length > 1000) { s.edit().putString("gem_tts_ok", m).apply(); break; }
                        } catch (Exception e) { err = m + ": " + e.getMessage(); pcm = null; }
                    }
                    if (pcm == null || pcm.length < 1000) throw new Exception(err.length() > 0 ? err : "no audio");
                    play(pcm, rate);
                    PollService.speechStatus(ctx, "نُطق بصوت Orus");
                    if (ok != null) ok.run();
                } catch (Throwable e) {
                    PollService.speechStatus(ctx, "تعذر صوت Orus، استخدمت صوت النظام (" + String.valueOf(e.getMessage()).replaceAll("key=[^&\\s]+", "") + ")");
                    if (fail != null) fail.run();
                }
            }
        }).start();
    }

    // returns {pcm bytes, sample rate}
    private static Object[] fetch(Context ctx, String model, String text) throws Exception {
        JSONObject voice = new JSONObject().put("voiceName", "Orus");
        JSONObject gen = new JSONObject()
            .put("responseModalities", new JSONArray().put("AUDIO"))
            .put("speechConfig", new JSONObject().put("voiceConfig", new JSONObject().put("prebuiltVoiceConfig", voice)));
        JSONObject body = new JSONObject()
            .put("contents", new JSONArray().put(new JSONObject().put("parts", new JSONArray().put(new JSONObject().put("text", text)))))
            .put("generationConfig", gen);
        HttpURLConnection c = (HttpURLConnection) new URL("https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent").openConnection();
        c.setRequestMethod("POST");
        c.setConnectTimeout(15000); c.setReadTimeout(40000);
        c.setDoOutput(true);
        c.setRequestProperty("Content-Type", "application/json");
        c.setRequestProperty("x-goog-api-key", key(ctx));
        c.getOutputStream().write(body.toString().getBytes("UTF-8"));
        int code = c.getResponseCode();
        InputStream in = code >= 200 && code < 300 ? c.getInputStream() : c.getErrorStream();
        ByteArrayOutputStream bo = new ByteArrayOutputStream();
        byte[] b = new byte[8192]; int n;
        while (in != null && (n = in.read(b)) > 0) bo.write(b, 0, n);
        String resp = bo.toString("UTF-8");
        if (code < 200 || code >= 300) {
            String msg = resp;
            try { msg = new JSONObject(resp).getJSONObject("error").optString("message", resp); } catch (Exception ignored) {}
            throw new Exception("HTTP " + code + " " + (msg.length() > 120 ? msg.substring(0, 120) : msg));
        }
        JSONArray parts = new JSONObject(resp).getJSONArray("candidates").getJSONObject(0).getJSONObject("content").getJSONArray("parts");
        for (int i = 0; i < parts.length(); i++) {
            JSONObject inl = parts.getJSONObject(i).optJSONObject("inlineData");
            if (inl == null) continue;
            byte[] raw = Base64.decode(inl.getString("data"), Base64.DEFAULT);
            int rate = 24000;
            java.util.regex.Matcher m = java.util.regex.Pattern.compile("rate=(\\d+)").matcher(inl.optString("mimeType", ""));
            if (m.find()) rate = Integer.parseInt(m.group(1));
            if (raw.length > 44 && raw[0] == 'R' && raw[1] == 'I' && raw[2] == 'F' && raw[3] == 'F') { // WAV container: find the data chunk
                int p = 12;
                while (p + 8 < raw.length) {
                    int sz = (raw[p + 4] & 255) | (raw[p + 5] & 255) << 8 | (raw[p + 6] & 255) << 16 | (raw[p + 7] & 255) << 24;
                    if (raw[p] == 'f' && raw[p + 1] == 'm' && raw[p + 2] == 't') rate = (raw[p + 12] & 255) | (raw[p + 13] & 255) << 8 | (raw[p + 14] & 255) << 16;
                    if (raw[p] == 'd' && raw[p + 1] == 'a' && raw[p + 2] == 't' && raw[p + 3] == 'a') {
                        int len = Math.min(raw.length - (p + 8), sz < 0 ? Integer.MAX_VALUE : sz);
                        byte[] out = new byte[len]; System.arraycopy(raw, p + 8, out, 0, len);
                        return new Object[]{out, rate};
                    }
                    p += 8 + Math.max(sz, 0);
                }
                throw new Exception("bad wav");
            }
            return new Object[]{raw, rate};
        }
        throw new Exception("no audio part");
    }

    private static void play(byte[] pcm, int rate) throws Exception {
        AudioTrack t = new AudioTrack.Builder()
            .setAudioAttributes(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
            .setAudioFormat(new AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(rate).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
            .setBufferSizeInBytes(pcm.length).setTransferMode(AudioTrack.MODE_STATIC).build();
        try {
            curTrack = t;
            t.write(pcm, 0, pcm.length);
            int frames = pcm.length / 2;
            t.play();
            long end = System.currentTimeMillis() + frames * 1000L / rate + 3000L;
            while (!halted && t.getPlaybackHeadPosition() < frames - 200 && System.currentTimeMillis() < end) Thread.sleep(60);
            Thread.sleep(150);
        } finally { curTrack = null; try { t.stop(); } catch (Exception ignored) {} t.release(); }
    }
}
