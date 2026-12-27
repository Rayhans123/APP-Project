package com.example.keuangan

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
import android.view.View
import android.widget.RemoteViews

/// Home screen widget for Finora.
///
/// Flutter writes the cached values into SharedPreferences
/// (`FlutterSharedPreferences` with the `flutter.` prefix). The widget stays
/// useful while the app is closed: the balance toggle runs through a
/// broadcast receiver, and the quick-add buttons open the app straight on the
/// transaction form.
///
/// The layout adapts to the widget size and the design picked in Settings
/// (`ringkasan`, `grafik`, `minimal`).
class KeuanganWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_TOGGLE_BALANCE) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val hidden = prefs.getBoolean(KEY_HIDDEN, false)
            prefs.edit().putBoolean(KEY_HIDDEN, !hidden).apply()
            updateAll(context)
            return
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) updateWidget(context, appWidgetManager, id)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle
    ) {
        updateWidget(context, appWidgetManager, appWidgetId)
    }

    companion object {
        const val ACTION_TOGGLE_BALANCE = "com.example.keuangan.ACTION_TOGGLE_BALANCE"
        const val EXTRA_WIDGET_ACTION = "com.example.keuangan.WIDGET_ACTION"
        const val ACTION_QUICK_ADD_EXPENSE = "quick_add_expense"
        const val ACTION_QUICK_ADD_INCOME = "quick_add_income"

        private const val PREFS_NAME = "FlutterSharedPreferences"
        private const val KEY_HIDDEN = "flutter.widget_balance_hidden"
        private const val STYLE_RINGKASAN = "ringkasan"
        private const val STYLE_GRAFIK = "grafik"
        private const val STYLE_MINIMAL = "minimal"

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, KeuanganWidgetProvider::class.java)
            )
            for (id in ids) updateWidget(context, manager, id)
        }

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val style = prefs.getString("flutter.widget_style", STYLE_RINGKASAN) ?: STYLE_RINGKASAN
            val options = manager.getAppWidgetOptions(appWidgetId)
            val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
            val heightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 160)

            val layout = when {
                style == STYLE_MINIMAL || widthDp < 220 -> R.layout.keuangan_widget_small
                style == STYLE_GRAFIK && widthDp >= 240 && heightDp >= 130 ->
                    R.layout.keuangan_widget_chart
                heightDp >= 110 -> R.layout.keuangan_widget_medium
                else -> R.layout.keuangan_widget_small
            }

            val hidden = prefs.getBoolean(KEY_HIDDEN, false)
            val actual = prefs.getString("flutter.widget_balance_value", null)
                ?: prefs.getString("flutter.widget_balance_label", "Rp 0")
                ?: "Rp 0"
            val display = if (hidden) "••••••" else actual
            val summary = prefs.getString("flutter.widget_summary", "Belum ada data")
                ?: "Belum ada data"
            val todayIncome = prefs.getString("flutter.widget_today_income", "Rp 0") ?: "Rp 0"
            val todayExpense = prefs.getString("flutter.widget_today_expense", "Rp 0") ?: "Rp 0"
            val monthIncome = prefs.getString("flutter.widget_month_income", "Rp 0") ?: "Rp 0"
            val monthExpense = prefs.getString("flutter.widget_month_expense", "Rp 0") ?: "Rp 0"

            val views = RemoteViews(context.packageName, layout)
            views.setTextViewText(R.id.widget_balance, display)
            views.setImageViewResource(
                R.id.widget_toggle,
                if (hidden) R.drawable.ic_widget_eye else R.drawable.ic_widget_eye_off
            )
            views.setContentDescription(
                R.id.widget_toggle,
                if (hidden) "Tampilkan saldo" else "Sembunyikan saldo"
            )
            views.setOnClickPendingIntent(
                R.id.widget_toggle,
                broadcastIntent(context, ACTION_TOGGLE_BALANCE, 2001)
            )
            views.setOnClickPendingIntent(
                R.id.widget_root,
                activityIntent(context, null, 1000)
            )

            if (layout == R.layout.keuangan_widget_small) {
                views.setTextViewText(R.id.widget_subtitle, summary)
            } else {
                views.setTextViewText(R.id.widget_today_income, "Masuk $todayIncome")
                views.setTextViewText(R.id.widget_today_expense, "Keluar $todayExpense")
                views.setTextViewText(R.id.widget_month_income, "Masuk $monthIncome")
                views.setTextViewText(R.id.widget_month_expense, "Keluar $monthExpense")
                views.setOnClickPendingIntent(
                    R.id.widget_add_expense,
                    activityIntent(context, ACTION_QUICK_ADD_EXPENSE, 1002)
                )
                views.setOnClickPendingIntent(
                    R.id.widget_add_income,
                    activityIntent(context, ACTION_QUICK_ADD_INCOME, 1003)
                )
                if (layout == R.layout.keuangan_widget_medium) {
                    views.setTextViewText(R.id.widget_summary, summary)
                }
            }

            if (layout == R.layout.keuangan_widget_chart) {
                val income = (prefs.getString("flutter.widget_chart_income", "") ?: "")
                    .split(',').mapNotNull { it.trim().toIntOrNull() }
                val expense = (prefs.getString("flutter.widget_chart_expense", "") ?: "")
                    .split(',').mapNotNull { it.trim().toIntOrNull() }
                val bitmap = buildChartBitmap(income, expense)
                if (bitmap == null) {
                    views.setViewVisibility(R.id.widget_chart, View.GONE)
                    views.setViewVisibility(R.id.widget_chart_empty, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.widget_chart, View.VISIBLE)
                    views.setViewVisibility(R.id.widget_chart_empty, View.GONE)
                    views.setImageViewBitmap(R.id.widget_chart, bitmap)
                }
            }

            manager.updateAppWidget(appWidgetId, views)
        }

        private fun activityIntent(
            context: Context,
            action: String?,
            requestCode: Int
        ): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
                if (action != null) putExtra(EXTRA_WIDGET_ACTION, action)
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        private fun broadcastIntent(
            context: Context,
            action: String,
            requestCode: Int
        ): PendingIntent {
            val intent = Intent(context, KeuanganWidgetProvider::class.java).apply {
                this.action = action
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        /// Draws the last 7 days of income (blue) and expense (orange) as a
        /// small rounded bar chart. Returns null when there is no data.
        private fun buildChartBitmap(
            income: List<Int>,
            expense: List<Int>
        ): Bitmap? {
            val count = maxOf(income.size, expense.size)
            if (count == 0) return null
            val maxValue = maxOf(
                income.maxOrNull() ?: 0,
                expense.maxOrNull() ?: 0
            )
            if (maxValue <= 0) return null

            val width = 480
            val height = 140
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)

            // Baseline.
            paint.color = Color.parseColor("#2B3B52")
            paint.strokeWidth = 2f
            canvas.drawLine(0f, height - 1f, width.toFloat(), height - 1f, paint)

            val groupWidth = width.toFloat() / count
            val barWidth = groupWidth * 0.28f
            val gap = groupWidth * 0.06f
            val chartHeight = height - 8f

            for (i in 0 until count) {
                val baseX = i * groupWidth + groupWidth * 0.16f
                val incomeHeight = (income.getOrElse(i) { 0 }.toFloat() / maxValue) * chartHeight
                val expenseHeight = (expense.getOrElse(i) { 0 }.toFloat() / maxValue) * chartHeight

                if (incomeHeight > 0f) {
                    paint.color = Color.parseColor("#478BFA")
                    canvas.drawRoundRect(
                        RectF(baseX, height - incomeHeight, baseX + barWidth, height.toFloat()),
                        4f,
                        4f,
                        paint
                    )
                }
                if (expenseHeight > 0f) {
                    paint.color = Color.parseColor("#FF987F")
                    val x = baseX + barWidth + gap
                    canvas.drawRoundRect(
                        RectF(x, height - expenseHeight, x + barWidth, height.toFloat()),
                        4f,
                        4f,
                        paint
                    )
                }
            }
            return bitmap
        }
    }
}
