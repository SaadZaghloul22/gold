package com.goldprices.today

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews

/**
 * Home-screen widget: country, 21K and 24K gram price, change since the last close.
 * The app (and its background worker) writes the texts to shared preferences under
 * "flutter.w_*"; the widget redraws on request from the app and every 30 minutes.
 */
class GoldWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context, appWidgetManager, appWidgetIds)
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        prefs(context).edit().putBoolean("flutter.widget_on", true).apply()
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        prefs(context).edit().putBoolean("flutter.widget_on", false).apply()
    }

    companion object {
        fun prefs(context: Context): SharedPreferences =
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

        fun updateAll(context: Context, mgr: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val views = buildViews(context, prefs(context))
            for (id in ids) mgr.updateAppWidget(id, views)
        }

        /** Builds the widget from [d], which holds keys "flutter.w_*" (or plain "w_*" in tests). */
        fun buildViews(context: Context, d: SharedPreferences): RemoteViews {
            fun get(k: String): String? = d.getString("flutter.$k", null) ?: d.getString(k, null)
            val v = RemoteViews(context.packageName, R.layout.gold_widget)
            v.setTextViewText(R.id.w_country, get("w_country") ?: context.getString(R.string.widget_name))
            v.setTextViewText(R.id.w_l1, get("w_l1") ?: "21K")
            v.setTextViewText(R.id.w_v1, get("w_v1") ?: context.getString(R.string.widget_open))
            v.setTextViewText(R.id.w_l2, get("w_l2") ?: "24K")
            v.setTextViewText(R.id.w_v2, get("w_v2") ?: "")
            v.setTextViewText(R.id.w_time, get("w_time") ?: "")
            val change = get("w_change") ?: ""
            v.setTextViewText(R.id.w_change, change)
            v.setViewVisibility(R.id.w_change, if (change.isEmpty()) View.GONE else View.VISIBLE)
            val color = when (get("w_dir")) {
                "up" -> Color.parseColor("#1B6E35")
                "down" -> Color.parseColor("#A8231B")
                else -> Color.parseColor("#4A3A0A")
            }
            v.setTextColor(R.id.w_change, color)
            val open = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pi = PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            v.setOnClickPendingIntent(R.id.w_root, pi)
            return v
        }
    }
}
