package com.instinct.relay;

import android.content.Context;
import androidx.annotation.NonNull;
import androidx.work.Constraints;
import androidx.work.ExistingPeriodicWorkPolicy;
import androidx.work.NetworkType;
import androidx.work.PeriodicWorkRequest;
import androidx.work.WorkManager;
import androidx.work.Worker;
import androidx.work.WorkerParameters;
import java.util.concurrent.TimeUnit;

/** Public build, linked: fallback poll about every 15 min even when the service was killed (Android's minimum period). Also restarts the service. */
public class BgPollWorker extends Worker {
    public BgPollWorker(@NonNull Context c, @NonNull WorkerParameters p) { super(c, p); }

    @NonNull @Override public Result doWork() {
        Context c = getApplicationContext();
        try {
            if (!Account.isPublic() || !Account.cloudAllowed(c)) return Result.success();
            synchronized (Mailbox.class) { Mailbox.pollOnce(c, 0); }
        } catch (Throwable ignored) { }
        return Result.success();
    }

    static void ensure(Context c) {
        try {
            if (!Account.isPublic() || !Account.cloudAllowed(c)) { cancel(c); return; }
            PeriodicWorkRequest r = new PeriodicWorkRequest.Builder(BgPollWorker.class, 15, TimeUnit.MINUTES)
                    .setConstraints(new Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build()).build();
            WorkManager.getInstance(c).enqueueUniquePeriodicWork("bg-poll", ExistingPeriodicWorkPolicy.KEEP, r);
        } catch (Throwable ignored) { }
    }

    static void cancel(Context c) { try { WorkManager.getInstance(c).cancelUniqueWork("bg-poll"); } catch (Throwable ignored) { } }
}
