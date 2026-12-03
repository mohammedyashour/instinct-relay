package com.instinct.relay;

import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;

/** Receives the data-only wake-up. Content is never trusted: the real command is fetched, decrypted and checked through Mailbox. */
public class PushService extends FirebaseMessagingService {
    @Override public void onNewToken(String token) { try { Push.register(getApplicationContext(), token); } catch (Throwable ignored) { } }

    @Override public void onMessageReceived(RemoteMessage m) {
        try {
            if (!Account.isPublic() || !Account.cloudAllowed(this)) return;
            if (!"cmd_nudge".equals(m.getData().get("type"))) return;
            synchronized (Mailbox.class) { Mailbox.pollOnce(getApplicationContext(), 0); }
            PollService.kick(getApplicationContext(), false); // keep the service and socket up for follow-ups
        } catch (Throwable ignored) { }
    }
}
