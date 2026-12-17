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
    private var lastCheck = 0L

    private val tick = object : Runnable {
        override fun run() {
            val end = getSharedPreferences("glow", Context.MODE_PRIVATE).getLong("end", 0L)
            val now = System.currentTimeMillis()
            if (end <= now) {
                stopSelf()
                return
            }
            scan(now)
            handler.postDelayed(this, 1000)
        }
    }

    private fun scan(now: Long) {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val events = usm.queryEvents(lastCheck, now)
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
        lastCheck = now
        if (hit) {
            val i = Intent(this, BlockActivity::class.java)
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val channelId = "focus"
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder: Notification.Builder
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(channelId, "Focus mode", NotificationManager.IMPORTANCE_LOW)
            )
            builder = Notification.Builder(this, channelId)
        } else {
            builder = Notification.Builder(this)
        }
        val n = builder
            .setContentTitle("Glow Up: LOCK IN")
            .setContentText("Focus mode is on. Distracting apps are blocked.")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setOngoing(true)
            .build()
        startForeground(1, n)
        lastCheck = System.currentTimeMillis()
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

cat > app/src/main/java/$P/BlockActivity.kt <<'EOF'
package com.glowup.app

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class BlockActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val layout = LinearLayout(this)
        layout.orientation = LinearLayout.VERTICAL
        layout.gravity = Gravity.CENTER
        layout.setBackgroundColor(Color.BLACK)
        layout.setPadding(60, 60, 60, 60)

        val title = TextView(this)
        title.text = "LOCK IN"
        title.textSize = 42f
        title.setTextColor(Color.WHITE)
        title.gravity = Gravity.CENTER

        val sub = TextView(this)
        sub.text = "This app is blocked during focus time.\nGet back to your glow up."
        sub.textSize = 18f
        sub.setTextColor(Color.LTGRAY)
        sub.gravity = Gravity.CENTER
        sub.setPadding(0, 30, 0, 60)

        val btn = Button(this)
        btn.text = "Back to Glow Up"
        btn.setOnClickListener {
            startActivity(Intent(this, MainActivity::class.java))
            finish()
        }

        layout.addView(title)
        layout.addView(sub)
        layout.addView(btn)
        setContentView(layout)
    }

    override fun onBackPressed() {
        val home = Intent(Intent.ACTION_MAIN)
        home.addCategory(Intent.CATEGORY_HOME)
        home.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(home)
        finish()
    }
}
EOF
