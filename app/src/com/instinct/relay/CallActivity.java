package com.instinct.relay;

import android.app.Activity;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.WindowManager;

/** Invisible trampoline: opened by the app (overlay window or full-screen intent) and places the call from a foreground screen. */
public class CallActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 27) { setShowWhenLocked(true); setTurnScreenOn(true); }
        else getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED | WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
        SharedPreferences sp = getSharedPreferences("settings", MODE_PRIVATE);
        long now = System.currentTimeMillis();
        Uri uri = getIntent().getData();
        // the same call can arrive by two routes: act only once per attempt
        if (uri != null && now - sp.getLong("call_ack_ts", 0) > 15000L) {
            sp.edit().putLong("call_ack_ts", now).apply();
            boolean granted = Build.VERSION.SDK_INT < 23 || checkSelfPermission("android.permission.CALL_PHONE") == android.content.pm.PackageManager.PERMISSION_GRANTED;
            try { startActivity(new Intent(granted ? Intent.ACTION_CALL : Intent.ACTION_DIAL, uri)); } catch (Exception e) { android.util.Log.w("RelayCall", "call failed", e); android.widget.Toast.makeText(this, "تعذر فتح الاتصال", android.widget.Toast.LENGTH_LONG).show(); }
        }
        finish();
    }
}
