package com.mrsmith404.devmodetoggle;

import android.app.Activity;
import android.content.ContentResolver;
import android.content.Intent;
import android.graphics.Color;
import android.os.Bundle;
import android.provider.Settings;
import android.view.Gravity;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

/** Privileged TV utility to toggle Developer Options and ADB safely. */
public class MainActivity extends Activity {
    private TextView statusView;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setGravity(Gravity.CENTER);
        root.setBackgroundColor(Color.parseColor("#101216"));
        root.setPadding(96, 64, 96, 64);

        TextView title = new TextView(this);
        title.setText("Developer Options & ADB");
        title.setTextColor(Color.WHITE);
        title.setTextSize(26);
        title.setGravity(Gravity.CENTER);
        root.addView(title);

        statusView = new TextView(this);
        statusView.setTextColor(Color.parseColor("#9AA0A6"));
        statusView.setTextSize(17);
        statusView.setGravity(Gravity.CENTER);
        statusView.setPadding(0, 20, 0, 36);
        root.addView(statusView);

        Button enableBtn = makeButton("Enable Developer Mode + ADB (5555)", Color.parseColor("#1A73E8"));
        enableBtn.setOnClickListener(v -> setDevAndAdb(true));
        root.addView(enableBtn);

        Button disableBtn = makeButton("Disable ADB + Developer Mode", Color.parseColor("#3C4043"));
        disableBtn.setOnClickListener(v -> setDevAndAdb(false));
        root.addView(disableBtn);

        Button openBtn = makeButton("Open Developer Settings", Color.parseColor("#282B30"));
        openBtn.setOnClickListener(v -> {
            try {
                startActivity(new Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS));
            } catch (Exception e) {
                Toast.makeText(this, "Enable Developer Mode first", Toast.LENGTH_SHORT).show();
            }
        });
        root.addView(openBtn);

        setContentView(root);
        enableBtn.requestFocus();
        refreshStatus();
    }

    private Button makeButton(String label, int bg) {
        Button b = new Button(this);
        b.setText(label);
        b.setTextColor(Color.WHITE);
        b.setTextSize(16);
        b.setBackgroundColor(bg);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(620, LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.setMargins(0, 12, 0, 12);
        b.setLayoutParams(lp);
        b.setFocusable(true);
        return b;
    }

    private void setDevAndAdb(boolean enabled) {
        try {
            ContentResolver cr = getContentResolver();
            int val = enabled ? 1 : 0;
            Settings.Global.putInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, val);
            Settings.Global.putInt(cr, Settings.Global.ADB_ENABLED, val);
            Toast.makeText(this, enabled ? "Developer Mode & ADB ON" : "Developer Mode & ADB OFF", Toast.LENGTH_SHORT).show();
        } catch (SecurityException se) {
            Toast.makeText(this, "Missing WRITE_SECURE_SETTINGS privilege", Toast.LENGTH_LONG).show();
        }
        refreshStatus();
    }

    private void refreshStatus() {
        ContentResolver cr = getContentResolver();
        int dev = Settings.Global.getInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0);
        int adb = Settings.Global.getInt(cr, Settings.Global.ADB_ENABLED, 0);
        statusView.setText("Developer Mode: " + (dev == 1 ? "ON" : "OFF") + "   |   ADB: " + (adb == 1 ? "ON (TCP 5555)" : "OFF"));
    }
}
