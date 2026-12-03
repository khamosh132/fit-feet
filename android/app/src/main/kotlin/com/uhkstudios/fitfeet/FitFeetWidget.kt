package com.uhkstudios.fitfeet

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import java.text.NumberFormat

/** Home-screen widget: today's steps, goal bar, calories and streak. */
class FitFeetWidget : AppWidgetProvider() {

    companion object {
        private const val PREFS = "fitfeet_widget"

        fun save(context: Context, data: Map<String, Any?>) {
            val e = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            e.putInt("steps", (data["steps"] as? Number)?.toInt() ?: 0)
            e.putInt("goal", (data["goal"] as? Number)?.toInt() ?: 10000)
            e.putInt("kcal", (data["kcal"] as? Number)?.toInt() ?: 0)
            e.putInt("streak", (data["streak"] as? Number)?.toInt() ?: 0)
            e.putBoolean("showKcal", data["showKcal"] as? Boolean ?: true)
            e.putBoolean("showStreak", data["showStreak"] as? Boolean ?: true)
            e.apply()
            val mgr = AppWidgetManager.getInstance(context)
            val ids = mgr.getAppWidgetIds(ComponentName(context, FitFeetWidget::class.java))
            for (id in ids) render(context, mgr, id)
        }

        fun render(context: Context, mgr: AppWidgetManager, id: Int) {
            val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val steps = p.getInt("steps", 0)
            val goal = p.getInt("goal", 10000).coerceAtLeast(1)
            val kcal = p.getInt("kcal", 0)
            val streak = p.getInt("streak", 0)
            val fmt = NumberFormat.getIntegerInstance()

            val v = RemoteViews(context.packageName, R.layout.fitfeet_widget)
            v.setTextViewText(R.id.w_steps, fmt.format(steps))
            v.setTextViewText(R.id.w_goal, "/ " + fmt.format(goal) + " STEPS")
            v.setProgressBar(R.id.w_bar, 1000, ((steps.toLong() * 1000) / goal).toInt().coerceIn(0, 1000), false)
            val pct = ((steps.toLong() * 100) / goal).toInt()
            v.setTextViewText(R.id.w_pct, if (pct >= 100) "CRUSHED" else "$pct%")
            v.setTextViewText(R.id.w_kcal, fmt.format(kcal) + " KCAL")
            v.setTextViewText(R.id.w_streak, "$streak DAY STREAK")
            v.setViewVisibility(R.id.w_kcal, if (p.getBoolean("showKcal", true)) View.VISIBLE else View.GONE)
            v.setViewVisibility(R.id.w_streak, if (p.getBoolean("showStreak", true)) View.VISIBLE else View.GONE)

            val open = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pi = PendingIntent.getActivity(
                context, 0, open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            v.setOnClickPendingIntent(R.id.w_root, pi)
            mgr.updateAppWidget(id, v)
        }
    }

    override fun onUpdate(context: Context, mgr: AppWidgetManager, ids: IntArray) {
        for (id in ids) render(context, mgr, id)
    }
}
