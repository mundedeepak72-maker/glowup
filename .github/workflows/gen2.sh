set -e
P=com/glowup/app
mkdir -p app/src/main/java/$P

cat > app/src/main/java/$P/MainActivity.kt <<'EOF'
package com.glowup.app

import android.app.Activity
import android.app.AlertDialog
import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.ViewGroup
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.LinearLayout
import android.widget.Toast

object Config {
    const val URL = "https://glowupnow.base44.app"
    // Apps blocked during focus mode. Add more package names here.
    val BLOCKED = setOf(
        "com.google.android.youtube",
        "com.instagram.android",
        "com.zhiliaoapp.musically",
        "com.facebook.katana",
        "com.snapchat.android",
        "com.twitter.android"
    )
}

class MainActivity : Activity() {
    private lateinit var web: WebView
    private lateinit var focusBtn: Button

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
        web.loadUrl(Config.URL)
        root.addView(web, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        focusBtn = Button(this)
        focusBtn.setOnClickListener { onFocusClick() }
        root.addView(
            focusBtn,
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
            )
        )
        setContentView(root)
    }

    override fun onResume() {
        super.onResume()
        updateButton()
    }

    override fun onBackPressed() {
        if (web.canGoBack()) web.goBack() else super.onBackPressed()
    }

    private fun prefs() = getSharedPreferences("glow", Context.MODE_PRIVATE)

    private fun active(): Boolean = prefs().getLong("end", 0L) > System.currentTimeMillis()

    private fun updateButton() {
        focusBtn.text = if (active()) "Stop focus mode" else "Start focus mode"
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

    private fun onFocusClick() {
        if (active()) {
            stopFocus()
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
        val labels = arrayOf("25 minutes", "45 minutes", "60 minutes", "120 minutes")
        val mins = intArrayOf(25, 45, 60, 120)
        AlertDialog.Builder(this)
            .setTitle("Lock in for how long?")
            .setItems(labels) { _, i -> startFocus(mins[i]) }
            .show()
    }

    private fun startFocus(minutes: Int) {
        prefs().edit().putLong("end", System.currentTimeMillis() + minutes * 60_000L).apply()
        val i = Intent(this, FocusService::class.java)
        if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
        updateButton()
    }

    private fun stopFocus() {
        prefs().edit().putLong("end", 0L).apply()
        stopService(Intent(this, FocusService::class.java))
        updateButton()
    }
}
EOF
