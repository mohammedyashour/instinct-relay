package com.instinct.relay;

import android.app.Application;

public class App extends Application {
    @Override public void onCreate() {
        super.onCreate();
        CrashLog.install(this);
        try { LocalMemory.migrate(this); LocalMemory.purgeExpired(this); } catch (Throwable ignored) { }
    }
}
