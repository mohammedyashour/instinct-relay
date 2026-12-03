package com.instinct.relay;

import android.content.Context;

/**
 * Which kind of build this is, and whether the cloud features (relay polling, memory sync, uplink) may run.
 * Private build: the relay file, token and memory key were injected at build time (the user's own phone). Unchanged behavior.
 * Public build: nothing is injected, so every cloud feature stays off until this phone is linked to an account by pairing.
 * Local features (offline chat, prayer, steps, habits, ...) never depend on this.
 */
final class Account {
    private Account() {}

    /** True when this build carries the injected private relay values. */
    static boolean baked() { return !PollService.TOKEN.startsWith("YOUR_") && !PollService.RELAY_URL.contains("YOUR_"); }

    static boolean isPublic() { return !baked(); }

    /** Set by the pairing/account flow once the phone has its own mailbox (milestone M3). Never set by M1. */
    static boolean linked(Context c) { return c.getSharedPreferences("settings", Context.MODE_PRIVATE).getBoolean("acct_linked", false); }

    /** May this phone talk to the relay / memory sync / uplink at all? */
    static boolean cloudAllowed(Context c) { return baked() || linked(c); }
}
