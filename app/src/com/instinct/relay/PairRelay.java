package com.instinct.relay;

import android.content.Context;

import org.json.JSONObject;

import java.nio.charset.StandardCharsets;

/**
 * Handles one relay frame from a linked browser. Order matters and is the whole security model:
 * 1. PairChannel.open: device still linked, section on in the phone's own list, counter fresh, AES-GCM tag valid. Else drop.
 * 2. PairChannel.relayCommandAllowed: whitelist (ping, status). Anything else is dropped. There is no call or SMS path here at all.
 * 3. Only then is the command run, and the reply is sealed back with the next outgoing counter.
 * The phone socket that feeds this (wss .../relay/phone) is not connected in this version; linked browsers cannot send commands yet.
 */
final class PairRelay {
    private PairRelay() {}

    /** Returns a sealed reply frame, or null when the frame was dropped. */
    static String handle(Context c, String deviceId, String section, String frame) {
        byte[] pt = PairChannel.open(c, deviceId, section, frame);
        if (pt == null) return null;
        try {
            JSONObject j = new JSONObject(new String(pt, StandardCharsets.UTF_8));
            String cmd = j.optString("cmd", "");
            if (!"relay".equals(section) || !PairChannel.relayCommandAllowed(cmd)) return null;
            JSONObject out = new JSONObject();
            out.put("cmd", cmd).put("ok", true);
            if ("status".equals(cmd)) out.put("app", "2.84");
            return PairChannel.seal(c, deviceId, "relay", out.toString().getBytes(StandardCharsets.UTF_8));
        } catch (Throwable e) { return null; }
    }
}
