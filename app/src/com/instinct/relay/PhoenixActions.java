package com.instinct.relay;

import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.content.pm.ResolveInfo;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.view.WindowManager;

import org.json.JSONObject;

import java.util.List;

// Runs the actions the AI asks for, locally on the phone. Calls go through the system dialer (existing name matching).
// Messages are NEVER sent without a spoken or on-screen confirmation: SMS waits for "أرسل" or the Send button.
public class PhoenixActions {
    static class Pending { String name, number, text; long ts; }
    static class Result { String say; }
    static volatile Pending pending;

    static Result run(Context ctx, String raw) {
        Result r = new Result();
        r.say = raw;
        JSONObject o = null;
        int a = raw.indexOf('{'), b = raw.lastIndexOf('}');
        if (a >= 0 && b > a) { try { o = new JSONObject(raw.substring(a, b + 1)); } catch (Exception ignored) {} }
        if (o == null) { r.say = raw.replaceAll("[*#`>]+", ""); return r; }
        r.say = o.optString("say", "").trim();
        JSONObject act = o.optJSONObject("action");
        if (act == null) { if (r.say.length() == 0) r.say = raw; return r; }
        String type = act.optString("type", "");
        try {
            if ("call".equals(type)) {
                String nm = act.optString("name", "").trim();
                if (nm.length() > 0) {
                    String[] c = PollService.bestContact(ctx, nm);
                    if (c == null) { r.say = "ما لقيت جهة اتصال باسم " + nm; return r; }
                    PollService.callByName(ctx, nm);
                    r.say = "عم بتصل بـ " + c[0];
                } else if (act.optString("number", "").length() > 0) {
                    PollService.placeCall(ctx, act.optString("number", ""), "");
                    r.say = "عم بتصل";
                } else r.say = "مين بدك أتصل فيه؟";
            } else if ("alarm".equals(type)) {
                String t = act.optString("time", "").trim();
                PollService.setPhoneAlarm(ctx, t, act.optString("label", ""));
                r.say = "حطيت المنبه الساعة " + t;
            } else if ("open_app".equals(type)) {
                String[] app = findApp(ctx, act.optString("app", ""));
                if (app == null) { r.say = "ما لقيت تطبيق بهالاسم"; return r; }
                Intent li = ctx.getPackageManager().getLaunchIntentForPackage(app[0]);
                if (li == null) { r.say = "ما قدرت أفتح " + app[1]; return r; }
                startBest(ctx, li.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                r.say = "عم بفتح " + app[1];
            } else if ("whatsapp".equals(type)) {
                String num = resolveNumber(ctx, act);
                if (num == null) { r.say = "ما لقيت جهة الاتصال"; return r; }
                String digits = waDigits(num);
                String text = act.optString("text", "");
                Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse("https://wa.me/" + digits + (text.length() > 0 ? "?text=" + Uri.encode(text) : "")));
                try { ctx.getPackageManager().getPackageInfo("com.whatsapp", 0); i.setPackage("com.whatsapp"); } catch (Exception ignored) {}
                startBest(ctx, i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                r.say = "فتحت واتساب والرسالة جاهزة، اضغط إرسال بإيدك";
            } else if ("send_sms".equals(type)) {
                String text = act.optString("text", "").trim();
                if (text.length() == 0) { r.say = "شو بدك أكتب بالرسالة؟"; return r; }
                if (Build.VERSION.SDK_INT >= 23 && ctx.checkSelfPermission("android.permission.SEND_SMS") != PackageManager.PERMISSION_GRANTED) {
                    r.say = "ما عندي إذن الرسائل. افتح صفحة فينكس واضغط السماح بالرسائل";
                    return r;
                }
                String[] c = null;
                String nm = act.optString("name", "").trim();
                if (nm.length() > 0) c = PollService.bestContact(ctx, nm);
                else if (act.optString("number", "").length() > 0) c = new String[]{act.optString("number", ""), act.optString("number", "")};
                if (c == null) { r.say = "ما لقيت جهة الاتصال"; return r; }
                Pending p = new Pending();
                p.name = c[0]; p.number = c[1]; p.text = text; p.ts = System.currentTimeMillis();
                pending = p;
                r.say = "بدك أبعت لـ " + c[0] + " هالرسالة: " + text + ". قول أرسل أو إلغاء";
            }
        } catch (Throwable t) {
            r.say = "ما قدرت أنفذ الطلب";
        }
        if (r.say.length() == 0) r.say = "تمام";
        return r;
    }

    /** Reply to the spoken confirmation. Returns what to say, and whether the confirmation is still open. */
    static String confirm(Context ctx, String heard, boolean[] stillOpen) {
        Pending p = pending;
        stillOpen[0] = false;
        if (p == null) return "ما في شي لأرسله";
        if (System.currentTimeMillis() - p.ts > 3 * 60000L) { pending = null; return "انتهت المهلة، ما أرسلت شي"; }
        String t = " " + PollService.normAr(heard) + " ";
        String[] no = {"الغي", "الغاء", "الغيها", "لا", "لأ", "cancel", "no", "وقف", "بلاش", "stop", "لاء"};
        String[] yes = {"ارسل", "ارسلها", "ابعت", "ابعتها", "ابعتلو", "اه", "ايوه", "ايوا", "تمام", "نعم", "اكيد", "ok", "okay", "yes", "send", "اوكي"};
        for (String w : no) if (t.contains(" " + w + " ")) { pending = null; return "تمام، ما أرسلت"; }
        for (String w : yes) if (t.contains(" " + w + " ")) return send(ctx);
        stillOpen[0] = true;
        return "ما فهمت. قول أرسل أو إلغاء";
    }

    static String send(Context ctx) {
        Pending p = pending;
        pending = null;
        if (p == null) return "ما في شي لأرسله";
        try {
            android.telephony.SmsManager sm = Build.VERSION.SDK_INT >= 31 ? ctx.getSystemService(android.telephony.SmsManager.class) : android.telephony.SmsManager.getDefault();
            java.util.ArrayList<String> parts = sm.divideMessage(p.text);
            sm.sendMultipartTextMessage(p.number, null, parts, null, null);
            Store.log(ctx, "sms", "sent by voice confirm"); // no name, number or text is logged
            return "أرسلت الرسالة لـ " + p.name + " (سلّمتها للشبكة، ما بقدر أتأكد إنها وصلت)";
        } catch (Throwable t) {
            return "ما قدرت أرسل الرسالة";
        }
    }

    static String resolveNumber(Context ctx, JSONObject act) {
        String nm = act.optString("name", "").trim();
        if (nm.length() > 0) { String[] c = PollService.bestContact(ctx, nm); return c == null ? null : c[1]; }
        String n = act.optString("number", "").trim();
        return n.length() > 0 ? n : null;
    }

    // wa.me wants digits with the country code. A local number starting with 0 is assumed to be Palestinian (+972).
    static String waDigits(String num) {
        String d = num.replaceAll("[^0-9+]", "");
        if (d.startsWith("+")) return d.substring(1).replaceAll("[^0-9]", "");
        if (d.startsWith("00")) return d.substring(2);
        if (d.startsWith("0")) return "972" + d.substring(1);
        return d;
    }

    /** {packageName, label} of the installed app that best matches the spoken name (same script, or a sound-alike across scripts). */
    static String[] findApp(Context ctx, String name) {
        String q = PollService.normAr(name);
        if (q.length() < 2) return null;
        String[] toks = q.split(" ");
        PackageManager pm = ctx.getPackageManager();
        List<ResolveInfo> l = pm.queryIntentActivities(new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0);
        String[] best = null; int bs = 0;
        for (ResolveInfo ri : l) {
            String label = String.valueOf(ri.loadLabel(pm));
            String ln = PollService.normAr(label);
            int sc = ln.equals(q) ? 100 : (ln.contains(q) || q.contains(ln) && ln.length() > 2) ? 70 : PollService.skelTier(toks, label);
            if (sc > bs) { bs = sc; best = new String[]{ri.activityInfo.packageName, label}; }
        }
        return bs >= 25 ? best : null;
    }

    // starts an activity from the background with the 1 px overlay window trick (the app's "appear on top" permission), else plain start
    static void startBest(final Context ctx0, final Intent i) {
        final Context ctx = ctx0.getApplicationContext();
        final Handler mh = new Handler(Looper.getMainLooper());
        mh.post(new Runnable() { @Override public void run() {
            final View[] hold = new View[1];
            final WindowManager wm = (WindowManager) ctx.getSystemService(Context.WINDOW_SERVICE);
            try {
                if (ScreenModeService.canOverlay(ctx)) {
                    View v = new View(ctx);
                    WindowManager.LayoutParams lp = new WindowManager.LayoutParams(1, 1,
                        Build.VERSION.SDK_INT >= 26 ? WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY : WindowManager.LayoutParams.TYPE_PHONE,
                        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE, android.graphics.PixelFormat.TRANSLUCENT);
                    wm.addView(v, lp);
                    hold[0] = v;
                }
            } catch (Throwable ignored) {}
            mh.postDelayed(new Runnable() { @Override public void run() { try { ctx.startActivity(i); } catch (Throwable t) { PollService.cmdStatus(ctx, "فينكس: أندرويد منع فتح التطبيق من الخلفية"); } } }, hold[0] != null ? 200 : 0);
            mh.postDelayed(new Runnable() { @Override public void run() { try { if (hold[0] != null) wm.removeView(hold[0]); } catch (Throwable ignored) {} } }, 2500);
        } });
    }
}
