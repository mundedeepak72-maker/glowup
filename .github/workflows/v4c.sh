set -e
P=com/glowup/app
mkdir -p app/src/main/java/$P

cat > app/src/main/java/$P/FocusService.kt <<'EOF'
package com.glowup.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

class FocusService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val channel = "focus"
    private var lastCheck = 0L
    private var lastFocus = false

    private val tick = object : Runnable {
        override fun run() {
            val auto = getSharedPreferences("glow", Context.MODE_PRIVATE).getBoolean("auto", false)
            if (!auto) {
                stopSelf()
                return
            }
            val now = System.currentTimeMillis()
            val focus = Schedule.inFocus(this@FocusService)
            var hit = false
            if (focus) {
                if (!lastFocus) {
                    // Focus time just started: block if a distracting app is already open.
                    val cur = currentForeground(now)
                    if (cur != null && Config.BLOCKED.contains(cur)) hit = true
                } else if (scan(lastCheck, now)) {
                    hit = true
                }
            }
            if (focus != lastFocus) {
                lastFocus = focus
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.notify(1, buildNotif(focus))
            }
            lastCheck = now
            if (hit) {
                val i = Intent(this@FocusService, BlockActivity::class.java)
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(i)
            }
            handler.postDelayed(this, 1000)
        }
    }

    private fun scan(from: Long, to: Long): Boolean {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val events = usm.queryEvents(from, to)
        val e = UsageEvents.Event()
        var hit = false
        while (events.hasNextEvent()) {
            events.getNextEvent(e)
            if (e.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND &&
                Config.BLOCKED.contains(e.packageName)
            ) {
                hit = true
            }
        }
        return hit
    }

    private fun currentForeground(now: Long): String? {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val events = usm.queryEvents(now - 3600000L, now)
        val e = UsageEvents.Event()
        var cur: String? = null
        while (events.hasNextEvent()) {
            events.getNextEvent(e)
            if (e.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) {
                cur = e.packageName
            } else if (e.eventType == UsageEvents.Event.MOVE_TO_BACKGROUND && e.packageName == cur) {
                cur = null
            }
        }
        return cur
    }

    private fun buildNotif(focus: Boolean): Notification {
        val b = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, channel)
        } else {
            Notification.Builder(this)
        }
        return b
            .setContentTitle(if (focus) "LOCK IN: focus time" else "Glow Up: watching your timetable")
            .setContentText(
                if (focus) "Distracting apps are blocked right now."
                else "Focus mode starts automatically with your schedule."
            )
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setOngoing(true)
            .build()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(channel, "Focus mode", NotificationManager.IMPORTANCE_LOW)
            )
        }
        startForeground(1, buildNotif(false))
        lastCheck = System.currentTimeMillis()
        lastFocus = false
        handler.removeCallbacks(tick)
        handler.post(tick)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
EOF
