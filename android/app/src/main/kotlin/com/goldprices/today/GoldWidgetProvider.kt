package com.goldprices.today

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home-screen widget: country, 21K and 24K gram price, change since the last close.
 * Data is written by the app (and its background worker) through home_widget.
 */
class GoldWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(id, buildViews(context, widgetData))
        }
    }

    override fun onEnabled(context: Context) {
        super.onEnabled(context)
        setInstalled(context, true)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        setInstalled(context, false)
    }

    companion object {
        /** Tells the Flutter side (shared_preferences) that the background refresh is needed. */
        fun setInstalled(context: Context, on: Boolean) {
            context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                .edit().putBoolean("flutter.widget_on", on).apply()
        }

        fun buildViews(context: Context, d: SharedPreferences): RemoteViews {
            val v = RemoteViews(context.packageName, R.layout.gold_widget)
            v.setTextViewText(R.id.w_country, d.getString("w_country", null) ?: context.getString(R.string.widget_name))
            v.setTextViewText(R.id.w_l1, d.getString("w_l1", null) ?: "21K")
            v.setTextViewText(R.id.w_v1, d.getString("w_v1", null) ?: context.getString(R.string.widget_open))
            v.setTextViewText(R.id.w_l2, d.getString("w_l2", null) ?: "24K")
            v.setTextViewText(R.id.w_v2, d.getString("w_v2", null) ?: "")
            v.setTextViewText(R.id.w_time, d.getString("w_time", null) ?: "")
            val change = d.getString("w_change", null) ?: ""
            v.setTextViewText(R.id.w_change, change)
            v.setViewVisibility(R.id.w_change, if (change.isEmpty()) View.GONE else View.VISIBLE)
            val color = when (d.getString("w_dir", "flat")) {
                "up" -> Color.parseColor("#1B6E35")
                "down" -> Color.parseColor("#A8231B")
                else -> Color.parseColor("#4A3A0A")
            }
            v.setTextColor(R.id.w_change, color)
            v.setOnClickPendingIntent(R.id.w_root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            return v
        }
    }
}
