package com.instinct.relay;

import android.content.Context;
import android.content.SharedPreferences;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.List;

// The AI call for "Hey Phoenix". OpenAI-compatible chat endpoint (Gemini's compatible endpoint by default).
// The key is typed by the user into the app on the phone and stays in the app's private settings.
public class Phoenix {
    static final String DEFAULT_BASE = "https://generativelanguage.googleapis.com/v1beta/openai";
    static final String DEFAULT_MODEL = "gemini-3.5-flash";
    static final String SYSTEM = "أنت فينكس، مساعد صوتي ذكي وودود بيحكي مع صاحبه بالعربية الشامية البسيطة. "
        + "جوابك بينقال بصوت عالي، خليه واضح ومباشر، بالعادة من جملة لأربع جمل، وإذا السؤال بده شرح أطول جاوب كامل بدون ما تقطع، بدون قوائم ولا رموز ولا markdown ولا إيموجي. "
        + "إذا سألك بالإنجليزي جاوب بالإنجليزي. إذا ما بتعرف قول إنك ما بتعرف.\n"
        + "إذا طلب المستخدم بوضوح تنفيذ شي على جواله، رد بـ JSON فقط، بدون أي نص قبله أو بعده، بهالشكل: {\"say\":\"جملة قصيرة\",\"action\":{...}} وأنواع الـ action: "
        + "{\"type\":\"call\",\"name\":\"الاسم زي ما قاله\"} ، {\"type\":\"alarm\",\"time\":\"HH:MM بنظام 24 ساعة\",\"label\":\"\"} ، "
        + "{\"type\":\"send_sms\",\"name\":\"الاسم\",\"text\":\"نص الرسالة زي ما قاله بالضبط\"} ، {\"type\":\"whatsapp\",\"name\":\"الاسم\",\"text\":\"النص\"} ، {\"type\":\"open_app\",\"app\":\"اسم التطبيق\"}. "
        + "للأسئلة العادية رد نص عادي بدون JSON. ما تضيف action إلا إذا طلب التنفيذ صراحة. نص الرسالة لازم يكون كلام المستخدم نفسه بدون تغيير المعنى. "
        + "بحقل say لا تحكي إنك خلصت (مثل أرسلت)، قول عم أو بدي.";

    static String key(Context c) {
        String k = SecureStore.getKey(c, "ai_key");
        return k.length() > 0 ? k : SecureStore.getKey(c, "gem_key");
    }

    static String base(Context c) {
        String b = c.getSharedPreferences("settings", Context.MODE_PRIVATE).getString("ai_base", "").trim();
        if (b.length() == 0) b = DEFAULT_BASE;
        while (b.endsWith("/")) b = b.substring(0, b.length() - 1);
        return b;
    }

    static String model(Context c) {
        String m = c.getSharedPreferences("settings", Context.MODE_PRIVATE).getString("ai_model", "").trim();
        return m.length() > 0 ? m : DEFAULT_MODEL;
    }

    /** Blocking. history = list of {"user"/"assistant", text}. Throws with a short readable reason. */
    static String ask(Context c, List<String[]> history, String userText) throws Exception {
        String k = key(c);
        if (k.length() < 10) {
            // No key of his own: the free daily credits (our server, Gemini key stays there), only if he turned them on.
            if (!Credits.optedIn(c)) throw new Exception("ما في مفتاح AI. ادخله في صفحة فينكس أو فعّل الرصيد المجاني من الإعدادات");
            String sys = SYSTEM + "\nالوقت الحالي عند المستخدم: " + new java.text.SimpleDateFormat("EEEE yyyy-MM-dd HH:mm", java.util.Locale.ENGLISH).format(new java.util.Date());
            String t = Credits.chat(c, sys, history, userText);
            return t.contains("{") ? t : t.replaceAll("[*#`_>]+", "");
        }
        JSONArray msgs = new JSONArray().put(new JSONObject().put("role", "system").put("content", SYSTEM + "\nالوقت الحالي عند المستخدم: " + new java.text.SimpleDateFormat("EEEE yyyy-MM-dd HH:mm", java.util.Locale.ENGLISH).format(new java.util.Date()) + "."));
        for (String[] h : history) msgs.put(new JSONObject().put("role", h[0]).put("content", h[1]));
        msgs.put(new JSONObject().put("role", "user").put("content", userText));
        JSONObject body = new JSONObject().put("model", model(c)).put("messages", msgs).put("max_tokens", 400);
        HttpURLConnection h = (HttpURLConnection) new URL(base(c) + "/chat/completions").openConnection();
        h.setRequestMethod("POST");
        h.setConnectTimeout(15000); h.setReadTimeout(40000);
        h.setDoOutput(true);
        h.setRequestProperty("Content-Type", "application/json");
        h.setRequestProperty("Authorization", "Bearer " + k);
        h.getOutputStream().write(body.toString().getBytes("UTF-8"));
        int code = h.getResponseCode();
        InputStream in = code >= 200 && code < 300 ? h.getInputStream() : h.getErrorStream();
        ByteArrayOutputStream bo = new ByteArrayOutputStream();
        byte[] b = new byte[8192]; int n;
        while (in != null && (n = in.read(b)) > 0) bo.write(b, 0, n);
        String resp = bo.toString("UTF-8");
        if (code < 200 || code >= 300) {
            String msg = resp;
            try { Object j = new JSONTokenerHelper().parse(resp); msg = j == null ? resp : j.toString(); } catch (Exception ignored) {}
            throw new Exception("HTTP " + code + " " + (msg.length() > 140 ? msg.substring(0, 140) : msg));
        }
        String out = new JSONObject(resp).getJSONArray("choices").getJSONObject(0).getJSONObject("message").optString("content", "").trim();
        if (out.length() == 0) throw new Exception("جواب فاضي");
        return out.contains("{") ? out : out.replaceAll("[*#`_>]+", "");
    }

    // pulls error.message out of an error body when it is JSON (object or array)
    private static class JSONTokenerHelper {
        Object parse(String s) throws Exception {
            s = s.trim();
            JSONObject o = s.startsWith("[") ? new JSONArray(s).getJSONObject(0) : new JSONObject(s);
            JSONObject e = o.optJSONObject("error");
            return e != null ? e.optString("message", s) : s;
        }
    }
}
