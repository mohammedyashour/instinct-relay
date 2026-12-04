package com.instinct.relay;

import android.app.Application;

public class App extends Application {
    public static final String WA = "https://wa.me/YOUR_ASSISTANT_WHATSAPP_NUMBER";

    @Override public void onCreate() {
        super.onCreate();
        CrashLog.install(this);
    }
}
