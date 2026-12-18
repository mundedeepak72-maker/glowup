set -e
P=com/glowup/app
mkdir -p app/src/main/java/$P

cat > app/src/main/AndroidManifest.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.PACKAGE_USAGE_STATS"
        tools:ignore="ProtectedPermissions" />
    <uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />

    <application
        android:label="Glow Up"
        android:icon="@android:drawable/sym_def_app_icon"
        android:allowBackup="false"
        android:theme="@android:style/Theme.Material.NoActionBar">

        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>

        <activity
            android:name=".BlockActivity"
            android:exported="false"
            android:launchMode="singleTask"
            android:excludeFromRecents="true" />

        <service
            android:name=".FocusService"
            android:exported="false" />

        <receiver
            android:name=".BootReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
            </intent-filter>
        </receiver>
    </application>
</manifest>
EOF

cat > app/src/main/java/$P/Schedule.kt <<'EOF'
package com.glowup.app

import android.content.Context
import java.util.Calendar
import org.json.JSONArray

object Schedule {
    private fun prefs(c: Context) = c.getSharedPreferences("glow", Context.MODE_PRIVATE)

    private fun raw(c: Context): String = prefs(c).getString("schedule", "[]") ?: "[]"

    fun save(c: Context, json: String) {
        prefs(c).edit().putString("schedule", json).apply()
    }

    fun count(c: Context): Int {
        return try {
            JSONArray(raw(c)).length()
        } catch (ex: Exception) {
            0
        }
    }

    private fun parse(t: String): Int {
        val p = t.trim().split(":")
        if (p.size < 2) return -1
        val h = p[0].trim().toIntOrNull() ?: return -1
        val m = p[1].trim().take(2).toIntOrNull() ?: return -1
        return h * 60 + m
    }

    private fun hasDay(days: JSONArray?, d: Int): Boolean {
        if (days == null || days.length() == 0) return true
        for (i in 0 until days.length()) {
            if (days.optInt(i, -1) == d) return true
        }
        return false
    }

    // Days use 0 = Sunday ... 6 = Saturday. Times are 24-hour "HH:MM".
    fun inFocus(c: Context): Boolean {
        val arr = try {
            JSONArray(raw(c))
        } catch (ex: Exception) {
            return false
        }
        val cal = Calendar.getInstance()
        val d = cal.get(Calendar.DAY_OF_WEEK) - 1
        val prev = (d + 6) % 7
        val now = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val st = parse(o.optString("start"))
            val en = parse(o.optString("end"))
            if (st < 0 || en < 0 || st == en) continue
            val days = o.optJSONArray("days")
            if (st < en) {
                if (hasDay(days, d) && now >= st && now < en) return true
            } else {
                if (hasDay(days, d) && now >= st) return true
                if (hasDay(days, prev) && now < en) return true
            }
        }
        return false
    }
}
EOF

cat > app/src/main/java/$P/BootReceiver.kt <<'EOF'
package com.glowup.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val auto = context.getSharedPreferences("glow", Context.MODE_PRIVATE)
            .getBoolean("auto", false)
        if (auto && intent.action == Intent.ACTION_BOOT_COMPLETED) {
            Auto.start(context)
        }
    }
}
EOF
