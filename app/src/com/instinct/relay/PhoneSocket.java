package com.instinct.relay;

import android.content.Context;
import android.os.Handler;
import android.os.HandlerThread;

import okhttp3.OkHttpClient;
import okhttp3.Request;
import okhttp3.Response;
import okhttp3.WebSocket;
import okhttp3.WebSocketListener;

import java.util.concurrent.TimeUnit;

/**
 * Public build, linked: one idle WebSocket to /relay/phone. The server sends the text "!cmd:N" when a command is waiting
 * (the Durable Object hibernates while idle). The nudge carries no data: we fetch and decrypt through Mailbox as usual,
 * so a forged or odd nudge can at worst cause one extra poll. Reconnects with backoff. Never active in the private build.
 */
final class PhoneSocket {
    private static final Object LOCK = new Object();
    private static HandlerThread thread;
    private static Handler h;
    private static WebSocket ws;
    private static Context app;
    private static long backoff = 15000L;
    private static boolean wanted;
    private static final OkHttpClient CLIENT = new OkHttpClient.Builder()
            .pingInterval(240, TimeUnit.SECONDS).readTimeout(0, TimeUnit.MILLISECONDS).connectTimeout(15, TimeUnit.SECONDS).build();

    static void start(Context c) {
        synchronized (LOCK) {
            if (!Account.isPublic() || !Account.cloudAllowed(c)) return;
            app = c.getApplicationContext();
            wanted = true;
            if (thread == null) { thread = new HandlerThread("phone-socket"); thread.start(); h = new Handler(thread.getLooper()); }
            if (ws == null) h.post(PhoneSocket::connect);
        }
    }

    static void stop() {
        synchronized (LOCK) {
            wanted = false;
            if (ws != null) { try { ws.close(1000, "bye"); } catch (Throwable ignored) {} ws = null; }
            if (h != null) h.removeCallbacksAndMessages(null);
        }
    }

    private static void connect() {
        synchronized (LOCK) {
            if (!wanted || ws != null || !Account.cloudAllowed(app)) return;
            try {
                String[] sg = PairApi.signedHeaders("GET", "/relay/phone");
                Request rq = new Request.Builder().url(PairApi.wsUrl()).header("x-phone-pub", sg[0]).header("x-ts", sg[1]).header("x-sig", sg[2]).build();
                ws = CLIENT.newWebSocket(rq, new WebSocketListener() {
                    @Override public void onOpen(WebSocket w, Response r) { synchronized (LOCK) { backoff = 15000L; } poke(); }
                    @Override public void onMessage(WebSocket w, String t) { if (t != null && t.startsWith("!cmd:")) poke(); }
                    @Override public void onClosed(WebSocket w, int code, String why) { dropped(w); }
                    @Override public void onFailure(WebSocket w, Throwable e, Response r) { dropped(w); }
                });
            } catch (Throwable e) { ws = null; schedule(); }
        }
    }

    private static void dropped(WebSocket w) {
        synchronized (LOCK) { if (ws == w) ws = null; schedule(); }
    }

    private static void schedule() {
        if (!wanted || h == null) return;
        long d = backoff; backoff = Math.min(backoff * 2, 600000L);
        h.postDelayed(PhoneSocket::connect, d);
    }

    /** Fetch what is waiting. Serialized with the periodic poll so counters and `after` never race. */
    private static long lastPoke;
    private static void poke() {
        if (h == null) return;
        synchronized (LOCK) { long n = System.currentTimeMillis(); if (n - lastPoke < 5000L) return; lastPoke = n; } // battery guard: at most one nudge-poll per 5 s (the 5-min poll is the backstop)
        h.post(() -> { try { synchronized (Mailbox.class) { Mailbox.pollOnce(app, 0); } } catch (Throwable ignored) {} });
    }
}
