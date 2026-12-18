package app.gymgen

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar

/**
 * Home-screen widgets. The Flutter side writes a JSON snapshot to its
 * SharedPreferences ("flutter.gymgen.widget") and asks for a redraw; the
 * widgets only read it, so they work with the app closed and need no network.
 */
abstract class GymWidget : AppWidgetProvider() {
    /** Layout for a theme: "dot" (Nothing black + red) or "green". */
    abstract fun layout(theme: String): Int
    abstract fun fill(ctx: Context, v: RemoteViews, snap: JSONObject?, theme: String)

    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        val snap = snapshot(ctx)
        for (id in ids) {
            val theme = themeOf(ctx, id)
            val v = RemoteViews(ctx.packageName, layout(theme))
            fill(ctx, v, snap, theme)
            v.setOnClickPendingIntent(R.id.root, openApp(ctx))
            mgr.updateAppWidget(id, v)
        }
    }

    override fun onDeleted(ctx: Context, ids: IntArray) {
        val e = ctx.getSharedPreferences(THEMES, Context.MODE_PRIVATE).edit()
        for (id in ids) e.remove("t$id")
        e.apply()
    }

    companion object {
        const val THEMES = "gymgen_widget_themes"
        private val all = listOf(StreakWidget::class.java, QuoteWidget::class.java, CrowdWidget::class.java, DayWidget::class.java)

        fun themeOf(ctx: Context, id: Int): String =
            ctx.getSharedPreferences(THEMES, Context.MODE_PRIVATE).getString("t$id", "dot") ?: "dot"

        fun setTheme(ctx: Context, id: Int, theme: String) =
            ctx.getSharedPreferences(THEMES, Context.MODE_PRIVATE).edit().putString("t$id", theme).apply()

        fun snapshot(ctx: Context): JSONObject? = try {
            ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .getString("flutter.gymgen.widget", null)?.let { JSONObject(it) }
        } catch (e: Exception) { null }

        fun openApp(ctx: Context): PendingIntent {
            val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: Intent(ctx, MainActivity::class.java)
            i.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            return PendingIntent.getActivity(ctx, 7, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        }

        /** Redraws every placed GymGen widget. */
        fun refreshAll(ctx: Context) {
            val mgr = AppWidgetManager.getInstance(ctx)
            for (cls in all) {
                val ids = mgr.getAppWidgetIds(ComponentName(ctx, cls))
                if (ids.isEmpty()) continue
                val w = cls.getDeclaredConstructor().newInstance()
                w.onUpdate(ctx, mgr, ids)
            }
        }
    }
}

/** Week streak: big number, a dot per day (filled = came, ring = planned), and "2 of 3". */
class StreakWidget : GymWidget() {
    override fun layout(theme: String) = if (theme == "green") R.layout.widget_streak_green else R.layout.widget_streak_nothing

    override fun fill(ctx: Context, v: RemoteViews, snap: JSONObject?, theme: String) {
        val green = theme == "green"
        val on = if (green) Color.parseColor("#C6FF3D") else Color.parseColor("#F2F2F2")
        val plan = if (green) Color.WHITE else Color.parseColor("#D71921")
        val off = if (green) Color.parseColor("#7FB582") else Color.parseColor("#4A4A4A")
        if (snap == null || !snap.optBoolean("signedIn")) {
            v.setTextViewText(R.id.streak_num, "0")
            v.setTextViewText(R.id.week_note, if (snap?.optString("role").isNullOrEmpty()) "Open GymGen" else "Members only")
            return
        }
        v.setTextViewText(R.id.streak_num, snap.optInt("weeks").toString())
        val days = snap.optJSONArray("days")
        val dots = SpannableStringBuilder()
        for (i in 0 until 7) {
            val d = days?.optInt(i) ?: 0
            val start = dots.length
            dots.append(if (d == 1) "●" else if (d == 2) "◉" else "○")
            dots.setSpan(ForegroundColorSpan(if (d == 1) on else if (d == 2) plan else off), start, dots.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        v.setTextViewText(R.id.week_dots, dots)
        val done = snap.optInt("done"); val goal = snap.optInt("goal")
        v.setTextViewText(R.id.week_note, if (goal > 0) "$done of $goal this week" else "weeks in a row")
    }
}

/** Quote of the day: the app stores two weeks of quotes, the widget picks today's. */
class QuoteWidget : GymWidget() {
    override fun layout(theme: String) = if (theme == "green") R.layout.widget_quote_green else R.layout.widget_quote_nothing

    override fun fill(ctx: Context, v: RemoteViews, snap: JSONObject?, theme: String) {
        val list = snap?.optJSONArray("quotes") ?: return
        if (list.length() == 0) return
        val day = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
        val q = list.optJSONObject(day % list.length()) ?: return
        v.setTextViewText(R.id.quote_text, "“${q.optString("t")}”")
        v.setTextViewText(R.id.quote_author, "— ${q.optString("a").uppercase()}")
    }
}

/**
 * Away-Time style: a track across the day with blocks, hour ticks and a "now"
 * cursor, a muted label and one big number. Shown only to the role it is for.
 */
abstract class TrackWidget(private val role: String) : GymWidget() {
    override fun layout(theme: String) = R.layout.widget_track

    /** Block intensities 0..1 across the day, from [from] to [to] minutes. */
    abstract fun blocks(snap: JSONObject): List<Pair<Int, Float>>
    abstract fun label(snap: JSONObject): String
    abstract fun number(snap: JSONObject): String
    open val from = 5 * 60
    open val to = 23 * 60

    override fun fill(ctx: Context, v: RemoteViews, snap: JSONObject?, theme: String) {
        val green = theme == "green"
        val accent = if (green) Color.parseColor("#C6FF3D") else Color.parseColor("#D71921")
        v.setInt(R.id.root, "setBackgroundResource", if (green) R.drawable.widget_bg_green else R.drawable.widget_bg_nothing)
        v.setTextColor(R.id.track_star, accent)
        if (snap == null || snap.optString("role") != role) {
            v.setTextViewText(R.id.track_label, if (role == "owner") "Owners only" else "Members only")
            v.setTextViewText(R.id.track_num, "Sign in")
            v.setImageViewBitmap(R.id.track, draw(emptyList(), accent, green))
            return
        }
        v.setTextViewText(R.id.track_label, label(snap))
        v.setTextViewText(R.id.track_num, number(snap))
        v.setImageViewBitmap(R.id.track, draw(blocks(snap), accent, green))
    }

    private fun draw(bl: List<Pair<Int, Float>>, accent: Int, green: Boolean): Bitmap {
        val w = 800; val h = 220
        val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(b)
        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        val barH = 90f
        p.color = if (green) Color.parseColor("#33FFFFFF") else Color.parseColor("#2A2A2A")
        c.drawRoundRect(RectF(0f, 0f, w.toFloat(), barH), 24f, 24f, p)
        val span = (to - from).toFloat()
        fun x(min: Int) = ((min - from) / span).coerceIn(0f, 1f) * w
        p.color = if (green) Color.WHITE else accent
        for ((m, a) in bl) {
            p.alpha = (80 + 175 * a.coerceIn(0f, 1f)).toInt()
            c.drawRect(x(m) + 1, 8f, x(m + 30) - 3, barH - 8, p)
        }
        p.alpha = 255
        p.color = Color.parseColor("#666666")
        for (hr in (from / 60)..(to / 60) step 3) c.drawRect(x(hr * 60) - 1, barH + 14, x(hr * 60) + 1, barH + 30, p)
        val now = java.util.Calendar.getInstance().let { it.get(java.util.Calendar.HOUR_OF_DAY) * 60 + it.get(java.util.Calendar.MINUTE) }
        if (now in from..to) {
            p.color = Color.WHITE
            c.drawRect(x(now) - 2, barH + 14, x(now) + 2, h.toFloat(), p)
        }
        return b
    }
}

/** Member: how busy the gym usually is on this weekday, and who is in now. */
class CrowdWidget : TrackWidget("member") {
    override fun blocks(snap: JSONObject): List<Pair<Int, Float>> {
        val hrs = snap.optJSONObject("crowd")?.optJSONArray("hours") ?: return emptyList()
        val max = (0 until hrs.length()).maxOf { hrs.optInt(it) }.coerceAtLeast(1)
        return (0 until hrs.length()).filter { hrs.optInt(it) > 0 }.flatMap {
            val a = hrs.optInt(it).toFloat() / max
            listOf(it * 60 to a, it * 60 + 30 to a)
        }
    }
    override fun label(snap: JSONObject) = "At the gym now"
    override fun number(snap: JSONObject): String {
        val n = snap.optJSONObject("crowd")?.optInt("now") ?: 0
        return if (n == 1) "1 person" else "$n people"
    }
}

/** Owner: a block per check-in today, the count, and who is inside. */
class DayWidget : TrackWidget("owner") {
    override fun blocks(snap: JSONObject): List<Pair<Int, Float>> {
        val m = snap.optJSONObject("day")?.optJSONArray("mins") ?: return emptyList()
        val per = HashMap<Int, Int>()
        for (i in 0 until m.length()) { val slot = m.optInt(i) / 30 * 30; per[slot] = (per[slot] ?: 0) + 1 }
        val max = (per.values.maxOrNull() ?: 1).toFloat()
        return per.map { it.key to it.value / max }
    }
    override fun label(snap: JSONObject): String {
        val inside = snap.optJSONObject("day")?.optInt("inside") ?: 0
        return "Check-ins today · $inside inside"
    }
    override fun number(snap: JSONObject) = (snap.optJSONObject("day")?.optJSONArray("mins")?.length() ?: 0).toString()
}
