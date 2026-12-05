package com.instinct.relay;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Fires the adhan / Fajr alarm, handles the notification Stop button, and re-plans the next days every time. */
public class AdhanReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) {
        String a = i.getAction();
        if (a == null) return;
        if (Adhan.ACT_STOP.equals(a)) { PollService.stopAll(); Adhan.stop(c); return; }
        if (!Adhan.ACT_FIRE.equals(a)) return;
        String kind = i.getStringExtra("kind");
        int idx = i.getIntExtra("idx", 0);
        long at = i.getLongExtra("at", 0);
        // a very late delivery (more than 10 minutes, e.g. phone was off) is dropped instead of ringing at a wrong time
        if (at > 0 && System.currentTimeMillis() - at > 10 * 60000L) { Adhan.scheduleAll(c); return; }
        try {
            if ("fajr".equals(kind)) Adhan.fajrAlarm(c); else if ("pre".equals(kind) || "after".equals(kind)) Adhan.rhythm(c, kind, idx); else Adhan.playAdhan(c, idx);
        } finally { Adhan.scheduleAll(c); }
    }
}
