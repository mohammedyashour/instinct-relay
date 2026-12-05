package com.instinct.relay;

import android.content.Context;
import org.json.JSONObject;

/**
 * Per-command receipt. Status only (delivered, executed, failed) plus a short reason code; never the command text.
 * Kept locally (last 100, shown in the command log) and sent back to the assistant over the existing sealed reply channel
 * (AES-GCM, "reply|p2a"), so the server only ever sees ciphertext. Off unless the account is linked.
 */
final class Receipt {
    private Receipt() {}

    /** status: delivered | executed | failed. reason: short code or "". id: the command id from the assistant, or "" if it sent none. */
    static void record(final Context c, final String id, final String type, final String status, final String reason) {
        try {
            JSONObject o = new JSONObject();
            o.put("id", id).put("cmd", type).put("status", status).put("reason", reason).put("t", System.currentTimeMillis());
            Store.add(c, "receipts", o, 100);
        } catch (Exception ignored) {}
        if (!Account.linked(c) || "delivered".equals(status)) return; // "delivered" stays local: one final receipt per command keeps the 200-reply queue from filling
        new Thread(new Runnable() { @Override public void run() {
            try {
                JSONObject r = new JSONObject().put("type", "receipt").put("id", id).put("cmd", type).put("status", status).put("reason", reason)
                        .put("ts", System.currentTimeMillis() / 1000L);
                Mailbox.sendReply(c, r);
            } catch (Throwable ignored) {}
        } }, "receipt").start();
    }
}
