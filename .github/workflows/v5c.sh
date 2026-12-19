set -e
P=com/glowup/app
mkdir -p app/src/main/java/$P

cat > app/src/main/java/$P/MainActivity.kt <<'EOF'
package com.glowup.app

import android.app.Activity
import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.ViewGroup
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout
import android.widget.Toast

object Config {
    const val URL = "https://glowupnow.base44.app"
    // Apps blocked during focus time. Add more package names here.
    val BLOCKED = setOf(
        "com.google.android.youtube",
        "com.instagram.android",
        "com.zhiliaoapp.musically",
        "com.facebook.katana",
        "com.snapchat.android",
        "com.twitter.android"
    )
}

object Auto {
    fun start(c: Context) {
        try {
            val i = Intent(c, FocusService::class.java)
            if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
        } catch (ex: Exception) {
        }
    }
}

class MainActivity : Activity() {
    private lateinit var web: WebView
    private lateinit var btn: Button

    // The website calls window.GlowUp.setSchedule(json) to send its focus blocks.
    inner class Bridge {
        @JavascriptInterface
        fun setSchedule(json: String) {
            Schedule.save(this@MainActivity, json)
            runOnUiThread { updateButton() }
            if (autoOn()) Auto.start(this@MainActivity)
        }

        @JavascriptInterface
        fun isApp(): Boolean = true
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 33) {
            requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 1)
        }
        val root = LinearLayout(this)
        root.orientation = LinearLayout.VERTICAL
        root.setBackgroundColor(Color.BLACK)

        web = WebView(this)
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.webViewClient = WebViewClient()
        web.webChromeClient = WebChromeClient()
        web.addJavascriptInterface(Bridge(), "GlowUp")
        web.loadUrl(Config.URL)
        root.addView(web, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        val sched = Button(this)
        sched.text = "Edit focus times"
        sched.setOnClickListener { startActivity(Intent(this, ScheduleActivity::class.java)) }
        root.addView(
            sched,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        )

        btn = Button(this)
        btn.setOnClickListener { onButtonClick() }
        root.addView(
            btn,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        )
        setContentView(root)
        if (autoOn()) Auto.start(this)
    }

    override fun onResume() {
        super.onResume()
        updateButton()
    }

    override fun onBackPressed() {
        if (web.canGoBack()) web.goBack() else super.onBackPressed()
    }

    private fun prefs() = getSharedPreferences("glow", Context.MODE_PRIVATE)

    private fun autoOn(): Boolean = prefs().getBoolean("auto", false)

    private fun updateButton() {
        if (autoOn()) {
            btn.text = "Auto focus ON (" + Schedule.count(this) + " focus blocks). Tap to turn off"
        } else {
            btn.text = "Turn on auto focus"
        }
    }

    private fun hasUsageAccess(): Boolean {
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = ops.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            android.os.Process.myUid(),
            packageName
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun onButtonClick() {
        if (autoOn()) {
            prefs().edit().putBoolean("auto", false).apply()
            stopService(Intent(this, FocusService::class.java))
            updateButton()
            return
        }
        if (!hasUsageAccess()) {
            Toast.makeText(this, "Find Glow Up in the list and turn on Usage access", Toast.LENGTH_LONG).show()
            startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
            return
        }
        if (!Settings.canDrawOverlays(this)) {
            Toast.makeText(this, "Allow Glow Up to display over other apps", Toast.LENGTH_LONG).show()
            startActivity(
                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + packageName))
            )
            return
        }
        prefs().edit().putBoolean("auto", true).apply()
        Auto.start(this)
        updateButton()
        Toast.makeText(this, "Auto focus is on. It follows your timetable.", Toast.LENGTH_LONG).show()
    }
}
EOF
