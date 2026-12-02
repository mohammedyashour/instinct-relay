package com.instinct.relay;

import android.content.Intent;
import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;

// Quick Settings tile "اسأل فينكس": opens a tiny screen that starts listening while the app is allowed to use the mic.
public class PhoenixTile extends TileService {
    @Override public void onStartListening() {
        Tile t = getQsTile();
        if (t != null) { t.setState(PhoenixService.running ? Tile.STATE_ACTIVE : Tile.STATE_INACTIVE); t.updateTile(); }
    }
    @Override public void onClick() {
        Intent i = new Intent(this, PhoenixActivity.class).putExtra("ask", true).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try {
            if (android.os.Build.VERSION.SDK_INT >= 34) startActivityAndCollapse(android.app.PendingIntent.getActivity(this, 5, i, android.app.PendingIntent.FLAG_IMMUTABLE | android.app.PendingIntent.FLAG_UPDATE_CURRENT));
            else startActivityAndCollapse(i);
        } catch (Exception ignored) {}
    }
}
