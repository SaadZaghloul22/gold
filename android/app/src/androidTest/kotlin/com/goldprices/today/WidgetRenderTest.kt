package com.goldprices.today

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.view.View
import android.widget.FrameLayout
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File

/** Inflates the home-screen widget with sample data and saves PNGs for review. */
@RunWith(AndroidJUnit4::class)
class WidgetRenderTest {
    private val cases = mapOf(
        "ar" to mapOf(
            "w_country" to "🇸🇦 السعودية", "w_time" to "10:42 ص", "w_l1" to "عيار 21", "w_v1" to "438.75 ريال",
            "w_l2" to "عيار 24", "w_v2" to "501.43 ريال", "w_change" to "+0.42%", "w_dir" to "up",
        ),
        "en" to mapOf(
            "w_country" to "🇦🇪 UAE", "w_time" to "10:42 AM", "w_l1" to "21K", "w_v1" to "429.71 AED",
            "w_l2" to "24K", "w_v2" to "491.10 AED", "w_change" to "−0.31%", "w_dir" to "down",
        ),
        "empty" to emptyMap(),
    )

    @Test
    fun rendersWidget() {
        val inst = InstrumentationRegistry.getInstrumentation()
        val ctx = inst.targetContext
        val dm = ctx.resources.displayMetrics
        inst.runOnMainSync {
            for ((name, data) in cases) {
                val prefs = ctx.getSharedPreferences("widget_test_$name", Context.MODE_PRIVATE)
                val e = prefs.edit().clear()
                data.forEach { (k, v) -> e.putString(k, v) }
                e.commit()
                val rv = GoldWidgetProvider.buildViews(ctx, prefs)
                val view = rv.apply(ctx, FrameLayout(ctx))
                if (name == "ar") view.layoutDirection = View.LAYOUT_DIRECTION_RTL
                val w = (300 * dm.density).toInt()
                val h = (150 * dm.density).toInt()
                view.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY))
                view.layout(0, 0, w, h)
                val pad = (16 * dm.density).toInt()
                val bmp = Bitmap.createBitmap(w + 2 * pad, h + 2 * pad, Bitmap.Config.ARGB_8888)
                val c = Canvas(bmp)
                c.drawColor(Color.parseColor("#2B3A4A"))
                c.translate(pad.toFloat(), pad.toFloat())
                view.draw(c)
                File(ctx.filesDir, "widget_$name.png").outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
            }
        }
        for (name in cases.keys) assertTrue(File(ctx.filesDir, "widget_$name.png").length() > 1000)
    }
}
