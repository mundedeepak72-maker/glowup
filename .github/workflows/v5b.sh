set -e
P=com/glowup/app
mkdir -p app/src/main/java/$P

cat > app/src/main/java/$P/ScheduleActivity.kt <<'EOF'
package com.glowup.app

import android.app.Activity
import android.app.AlertDialog
import android.app.TimePickerDialog
import android.graphics.Color
import android.os.Bundle
import android.view.ViewGroup
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import org.json.JSONArray
import org.json.JSONObject

class ScheduleActivity : Activity() {
    private lateinit var list: LinearLayout

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val root = LinearLayout(this)
        root.orientation = LinearLayout.VERTICAL
        root.setBackgroundColor(Color.BLACK)
        root.setPadding(40, 40, 40, 40)

        val title = TextView(this)
        title.text = "Focus times"
        title.textSize = 28f
        title.setTextColor(Color.WHITE)
        root.addView(title)

        val hint = TextView(this)
        hint.text = "YouTube, Instagram and other distracting apps are blocked during these times. Tap a block to delete it."
        hint.setTextColor(Color.LTGRAY)
        hint.setPadding(0, 10, 0, 20)
        root.addView(hint)

        val add = Button(this)
        add.text = "Add focus block"
        add.setOnClickListener { addBlock() }
        root.addView(add)

        val scroll = ScrollView(this)
        list = LinearLayout(this)
        list.orientation = LinearLayout.VERTICAL
        scroll.addView(list)
        root.addView(scroll, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        setContentView(root)
        refresh()
    }

    private fun refresh() {
        list.removeAllViews()
        val arr = Schedule.mine(this)
        if (arr.length() == 0) {
            val t = TextView(this)
            t.text = "No focus blocks yet."
            t.setTextColor(Color.GRAY)
            t.setPadding(0, 30, 0, 0)
            list.addView(t)
        }
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            val b = Button(this)
            b.text = Schedule.describe(o)
            b.setAllCaps(false)
            b.setOnClickListener { confirmDelete(i) }
            list.addView(b)
        }
    }

    private fun confirmDelete(index: Int) {
        AlertDialog.Builder(this)
            .setTitle("Delete this focus block?")
            .setPositiveButton("Delete") { _, _ ->
                val old = Schedule.mine(this)
                val fresh = JSONArray()
                for (i in 0 until old.length()) {
                    if (i != index) fresh.put(old.get(i))
                }
                Schedule.saveMine(this, fresh)
                refresh()
            }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun addBlock() {
        val names = arrayOf("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")
        val checked = booleanArrayOf(false, true, true, true, true, true, false)
        AlertDialog.Builder(this)
            .setTitle("Which days?")
            .setMultiChoiceItems(names, checked) { _, which, isChecked -> checked[which] = isChecked }
            .setPositiveButton("Next") { _, _ -> pickStart(checked) }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun pickStart(checked: BooleanArray) {
        if (!checked.contains(true)) {
            Toast.makeText(this, "Pick at least one day", Toast.LENGTH_LONG).show()
            return
        }
        Toast.makeText(this, "Pick the START time", Toast.LENGTH_SHORT).show()
        TimePickerDialog(this, { _, h, m -> pickEnd(checked, h * 60 + m) }, 9, 0, true).show()
    }

    private fun pickEnd(checked: BooleanArray, start: Int) {
        Toast.makeText(this, "Pick the END time", Toast.LENGTH_SHORT).show()
        TimePickerDialog(this, { _, h, m -> saveBlock(checked, start, h * 60 + m) }, 11, 0, true).show()
    }

    private fun saveBlock(checked: BooleanArray, st: Int, en: Int) {
        if (st == en) {
            Toast.makeText(this, "Start and end can't be the same", Toast.LENGTH_LONG).show()
            return
        }
        val days = JSONArray()
        for (i in 0 until 7) {
            if (checked[i]) days.put(i)
        }
        val o = JSONObject()
        o.put("days", days)
        o.put("start", fmt(st))
        o.put("end", fmt(en))
        val arr = Schedule.mine(this)
        arr.put(o)
        Schedule.saveMine(this, arr)
        refresh()
    }

    private fun fmt(m: Int): String {
        val h = m / 60
        val mm = m % 60
        return (if (h < 10) "0" else "") + h + ":" + (if (mm < 10) "0" else "") + mm
    }
}
EOF
