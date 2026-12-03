package com.goldprices.today

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The app asks for a widget redraw after writing fresh prices.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gold/widget").setMethodCallHandler { call, result ->
            if (call.method == "update") {
                val mgr = AppWidgetManager.getInstance(this)
                val ids = mgr.getAppWidgetIds(ComponentName(this, GoldWidgetProvider::class.java))
                GoldWidgetProvider.updateAll(this, mgr, ids)
                result.success(ids.size)
            } else {
                result.notImplemented()
            }
        }
    }
}
