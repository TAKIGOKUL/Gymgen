package app.gymgen

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.widget.LinearLayout
import android.widget.TextView

/** Shown when a GymGen widget is placed or reconfigured: pick its theme. */
class WidgetSetup : Activity() {
    override fun onCreate(saved: Bundle?) {
        super.onCreate(saved)
        val id = intent?.extras?.getInt(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
            ?: AppWidgetManager.INVALID_APPWIDGET_ID
        setResult(RESULT_CANCELED, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        if (id == AppWidgetManager.INVALID_APPWIDGET_ID) { finish(); return }
        val d = resources.displayMetrics.density
        fun px(v: Int) = (v * d).toInt()
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(px(20), px(20), px(20), px(20))
            background = GradientDrawable().apply { setColor(Color.parseColor("#141414")); cornerRadius = px(28).toFloat() }
        }
        root.addView(TextView(this).apply {
            text = "STYLE"; setTextColor(Color.parseColor("#8A8A8A")); textSize = 11f; letterSpacing = .12f
            typeface = android.graphics.Typeface.MONOSPACE
        })
        fun option(label: String, theme: String, bg: Int, fg: Int, stroke: Int) = TextView(this).apply {
            text = label; textSize = 18f; setTextColor(fg); gravity = Gravity.CENTER
            setPadding(0, px(22), 0, px(22))
            background = GradientDrawable().apply { setColor(bg); cornerRadius = px(20).toFloat(); setStroke(px(1), stroke) }
            layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = px(12) }
            setOnClickListener {
                GymWidget.setTheme(this@WidgetSetup, id, theme)
                GymWidget.refreshAll(applicationContext)
                setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
                finish()
            }
        }
        root.addView(option("● Dot", "dot", Color.BLACK, Color.WHITE, Color.parseColor("#D71921")))
        root.addView(option("● Green", "green", Color.parseColor("#009F05"), Color.WHITE, Color.parseColor("#C6FF3D")))
        setContentView(root)
    }
}
