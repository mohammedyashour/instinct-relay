package com.instinct.relay;

import android.content.Context;

// One place that decides which voice speaks: Gemini Orus first (needs a key and internet), then the offline voice the user chose
// (works without internet), then the system voice as the last resort.
public class Speech {
    static void say(final Context ctx0, final String text, final Runnable ok, final Runnable systemVoice) {
        final Context ctx = ctx0.getApplicationContext();
        final Runnable offline = new Runnable() { @Override public void run() {
            if (OfflineVoice.ready(ctx)) OfflineVoice.speak(ctx, text, ok, systemVoice);
            else systemVoice.run();
        } };
        if (Orus.enabled(ctx) && OfflineVoice.online(ctx)) Orus.speak(ctx, text, ok, offline);
        else offline.run();
    }
}
