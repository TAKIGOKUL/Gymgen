package app.gymgen

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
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
    abstract val layout: Int

    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        val snap = snapshot(ctx)
        for (id in ids) {
            val v = RemoteViews(ctx.packageName, layout)
            fill(ctx, v, snap)
            v.setOnClickPendingIntent(R.id.root, openApp(ctx))
            mgr.updateAppWidget(id, v)
        }
    }

    abstract fun fill(ctx: Context, v: RemoteViews, snap: JSONObject?)

    companion object {
        private val all = listOf(StreakNothingWidget::class.java, StreakGreenWidget::class.java, QuoteNothingWidget::class.java, QuoteGreenWidget::class.java)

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
abstract class StreakWidget(private val on: Int, private val plan: Int, private val off: Int) : GymWidget() {
    override fun fill(ctx: Context, v: RemoteViews, snap: JSONObject?) {
        if (snap == null || !snap.optBoolean("signedIn")) {
            v.setTextViewText(R.id.streak_num, "0")
            v.setTextViewText(R.id.week_note, "Open GymGen")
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

class StreakNothingWidget : StreakWidget(Color.parseColor("#F2F2F2"), Color.parseColor("#D71921"), Color.parseColor("#4A4A4A")) {
    override val layout = R.layout.widget_streak_nothing
}

class StreakGreenWidget : StreakWidget(Color.parseColor("#C6FF3D"), Color.WHITE, Color.parseColor("#7FB582")) {
    override val layout = R.layout.widget_streak_green
}

/** Quote of the day: the app stores two weeks of quotes, the widget picks today's. */
abstract class QuoteWidget : GymWidget() {
    override fun fill(ctx: Context, v: RemoteViews, snap: JSONObject?) {
        val list = snap?.optJSONArray("quotes") ?: return
        if (list.length() == 0) return
        val day = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
        val q = list.optJSONObject(day % list.length()) ?: return
        v.setTextViewText(R.id.quote_text, "“${q.optString("t")}”")
        v.setTextViewText(R.id.quote_author, "— ${q.optString("a").uppercase()}")
    }
}

class QuoteNothingWidget : QuoteWidget() {
    override val layout = R.layout.widget_quote_nothing
}

class QuoteGreenWidget : QuoteWidget() {
    override val layout = R.layout.widget_quote_green
}
