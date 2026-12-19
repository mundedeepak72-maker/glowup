set -e
P=com/glowup/app
mkdir -p app/src/main/java/$P

cat > app/src/main/java/$P/Schedule.kt <<'EOF'
package com.glowup.app

import android.content.Context
import java.util.Calendar
import org.json.JSONArray
import org.json.JSONObject

object Schedule {
    private fun prefs(c: Context) = c.getSharedPreferences("glow", Context.MODE_PRIVATE)

    private fun raw(c: Context, key: String): String = prefs(c).getString(key, "[]") ?: "[]"

    // "schedule" is sent by the website, "mine" is made inside the app.
    fun save(c: Context, json: String) {
        prefs(c).edit().putString("schedule", json).apply()
    }

    fun mine(c: Context): JSONArray {
        return try {
            JSONArray(raw(c, "mine"))
        } catch (ex: Exception) {
            JSONArray()
        }
    }

    fun saveMine(c: Context, arr: JSONArray) {
        prefs(c).edit().putString("mine", arr.toString()).apply()
    }

    fun count(c: Context): Int {
        var n = mine(c).length()
        try {
            n += JSONArray(raw(c, "schedule")).length()
        } catch (ex: Exception) {
        }
        return n
    }

    fun describe(o: JSONObject): String {
        val names = arrayOf("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")
        val days = o.optJSONArray("days")
        var s = ""
        if (days == null || days.length() == 0) {
            s = "Every day"
        } else {
            for (i in 0 until days.length()) {
                val d = days.optInt(i, -1)
                if (d in 0..6) s += names[d] + " "
            }
        }
        return s.trim() + "   " + o.optString("start") + " - " + o.optString("end")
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

    private fun check(arr: JSONArray, d: Int, prev: Int, now: Int): Boolean {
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

    // Days use 0 = Sunday ... 6 = Saturday. Times are 24-hour "HH:MM".
    fun inFocus(c: Context): Boolean {
        val cal = Calendar.getInstance()
        val d = cal.get(Calendar.DAY_OF_WEEK) - 1
        val prev = (d + 6) % 7
        val now = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val web = try {
            JSONArray(raw(c, "schedule"))
        } catch (ex: Exception) {
            JSONArray()
        }
        return check(mine(c), d, prev, now) || check(web, d, prev, now)
    }
}
EOF
