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
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.widget.RemoteViews

/// Home screen widgets for Finora.
///
/// Four widget types are offered in the launcher picker:
/// - Catat Cepat: quick entry buttons and daily/monthly summary.
/// - Grafik Arus Kas: balance with daily and monthly cash flow charts.
/// - Saldo Minimal: total balance, wallet list, and income/expense buttons.
/// - Histori: income/expense buttons plus recent transactions.
///
/// Flutter writes cached values into SharedPreferences
/// (`FlutterSharedPreferences`, keys prefixed `flutter.`). Every widget
/// adapts to its cell size: the default is 2 cells wide by 1 cell high.
abstract class BaseKeuanganWidgetProvider : AppWidgetProvider() {
    protected abstract fun resolveStyle(context: Context): String

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == WidgetRenderer.ACTION_TOGGLE_BALANCE) {
            WidgetRenderer.toggleBalance(context)
            return
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val style = resolveStyle(context)
        for (id in appWidgetIds) {
            WidgetRenderer.updateWidget(context, appWidgetManager, id, style)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle
    ) {
        WidgetRenderer.updateWidget(
            context,
            appWidgetManager,
            appWidgetId,
            resolveStyle(context)
        )
    }
}

/// Widget 1: quick entry buttons plus daily/monthly summary.
class KeuanganWidgetProvider : BaseKeuanganWidgetProvider() {
    override fun resolveStyle(context: Context): String = WidgetRenderer.STYLE_RINGKASAN
}

/// Widget 2: balance with daily and monthly cash flow charts.
class KeuanganWidgetChartProvider : BaseKeuanganWidgetProvider() {
    override fun resolveStyle(context: Context): String = WidgetRenderer.STYLE_GRAFIK
}

/// Widget 3: total balance with wallet list and income/expense buttons.
class KeuanganWidgetMinimalProvider : BaseKeuanganWidgetProvider() {
    override fun resolveStyle(context: Context): String = WidgetRenderer.STYLE_MINIMAL
}

/// Widget 4: income/expense buttons plus recent transaction history.
class KeuanganWidgetHistoryProvider : BaseKeuanganWidgetProvider() {
    override fun resolveStyle(context: Context): String = WidgetRenderer.STYLE_RIWAYAT
}

object WidgetRenderer {
    const val ACTION_TOGGLE_BALANCE = "com.example.keuangan.ACTION_TOGGLE_BALANCE"
    const val EXTRA_WIDGET_ACTION = "com.example.keuangan.WIDGET_ACTION"
    const val ACTION_QUICK_ADD_EXPENSE = "quick_add_expense"
    const val ACTION_QUICK_ADD_INCOME = "quick_add_income"
    const val ACTION_QUICK_ADD_PHOTO = "quick_add_photo"
    const val ACTION_QUICK_ADD_CAMERA = "quick_add_camera"

    const val STYLE_RINGKASAN = "ringkasan"
    const val STYLE_GRAFIK = "grafik"
    const val STYLE_MINIMAL = "minimal"
    const val STYLE_RIWAYAT = "riwayat"

    private const val PREFS_NAME = "FlutterSharedPreferences"
    private const val KEY_HIDDEN = "flutter.widget_balance_hidden"
    private const val RECORD_SEP = "\u001E"
    private const val FIELD_SEP = "\u001F"

    private val providers = listOf(
        KeuanganWidgetProvider::class.java to STYLE_RINGKASAN,
        KeuanganWidgetChartProvider::class.java to STYLE_GRAFIK,
        KeuanganWidgetMinimalProvider::class.java to STYLE_MINIMAL,
        KeuanganWidgetHistoryProvider::class.java to STYLE_RIWAYAT
    )

    fun providerClassFor(style: String?): Class<*> = when (style) {
        STYLE_GRAFIK -> KeuanganWidgetChartProvider::class.java
        STYLE_MINIMAL -> KeuanganWidgetMinimalProvider::class.java
        STYLE_RIWAYAT -> KeuanganWidgetHistoryProvider::class.java
        else -> KeuanganWidgetProvider::class.java
    }

    fun toggleBalance(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val hidden = prefs.getBoolean(KEY_HIDDEN, false)
        prefs.edit().putBoolean(KEY_HIDDEN, !hidden).apply()
        updateAll(context)
    }

    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for ((provider, fixedStyle) in providers) {
            val ids = manager.getAppWidgetIds(ComponentName(context, provider))
            for (id in ids) updateWidget(context, manager, id, fixedStyle)
        }
    }

    /// Approximate number of home screen cells for a size in dp. Android uses
    /// 70dp per cell minus 30dp of padding for the minimum size.
    private fun cells(dp: Int): Int = ((dp + 30) / 70).coerceAtLeast(1)

    fun updateWidget(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        style: String
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val options = manager.getAppWidgetOptions(appWidgetId)
        val heightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 40)
        val cellsH = cells(heightDp)

        val layout = when (style) {
            STYLE_MINIMAL -> if (cellsH <= 1) {
                R.layout.keuangan_widget_minimal_horizontal
            } else {
                R.layout.keuangan_widget_minimal_vertical
            }
            STYLE_GRAFIK -> when {
                cellsH <= 1 -> R.layout.keuangan_widget_grafik_compact
                cellsH == 2 -> R.layout.keuangan_widget_grafik_medium
                else -> R.layout.keuangan_widget_grafik_full
            }
            STYLE_RIWAYAT -> when {
                cellsH <= 1 -> R.layout.keuangan_widget_riwayat_compact
                cellsH == 2 -> R.layout.keuangan_widget_riwayat_medium
                else -> R.layout.keuangan_widget_riwayat_full
            }
            else -> when {
                cellsH <= 1 -> R.layout.keuangan_widget_catat_actions
                cellsH == 2 -> R.layout.keuangan_widget_catat_daily
                else -> R.layout.keuangan_widget_catat_full
            }
        }

        val hidden = prefs.getBoolean(KEY_HIDDEN, false)
        val fullBalance = prefs.getString("flutter.widget_balance_value", null)
            ?: prefs.getString("flutter.widget_balance_label", "Rp 0")
            ?: "Rp 0"
        val compactBalance = prefs.getString("flutter.widget_balance_compact", null)
            ?: fullBalance
        val todayIncome = prefs.getString("flutter.widget_today_income", "Rp 0") ?: "Rp 0"
        val todayExpense = prefs.getString("flutter.widget_today_expense", "Rp 0") ?: "Rp 0"
        val monthIncome = prefs.getString("flutter.widget_month_income", "Rp 0") ?: "Rp 0"
        val monthExpense = prefs.getString("flutter.widget_month_expense", "Rp 0") ?: "Rp 0"
        val todayIncomeCompact =
            prefs.getString("flutter.widget_today_income_compact", null) ?: todayIncome
        val todayExpenseCompact =
            prefs.getString("flutter.widget_today_expense_compact", null) ?: todayExpense
        val monthIncomeCompact =
            prefs.getString("flutter.widget_month_income_compact", null) ?: monthIncome
        val monthExpenseCompact =
            prefs.getString("flutter.widget_month_expense_compact", null) ?: monthExpense
        val balanceText = if (hidden) "••••••" else fullBalance
        val compactText = if (hidden) "••••••" else compactBalance
        val compactBalanceLayouts = setOf(
            R.layout.keuangan_widget_catat_actions,
            R.layout.keuangan_widget_grafik_compact,
            R.layout.keuangan_widget_minimal_horizontal
        )

        val views = RemoteViews(context.packageName, layout)
        views.setOnClickPendingIntent(
            R.id.widget_root,
            activityIntent(context, null, 1000)
        )
        views.setTextViewText(
            R.id.widget_balance,
            if (layout in compactBalanceLayouts) compactText else balanceText
        )
        views.setImageViewResource(
            R.id.widget_toggle,
            if (hidden) R.drawable.ic_widget_eye else R.drawable.ic_widget_eye_off
        )
        views.setContentDescription(
            R.id.widget_toggle,
            context.getString(
                if (hidden) R.string.widget_toggle_show else R.string.widget_toggle_hide
            )
        )
        views.setOnClickPendingIntent(
            R.id.widget_toggle,
            broadcastToggleIntent(context)
        )

        val dayTotal = context.getString(
            R.string.widget_chart_day_total,
            prefs.getString("flutter.widget_chart_day_income_total", "Rp0") ?: "Rp0",
            prefs.getString("flutter.widget_chart_day_expense_total", "Rp0") ?: "Rp0"
        )
        val monthTotal = context.getString(
            R.string.widget_chart_month_total,
            prefs.getString("flutter.widget_chart_month_income_total", "Rp0") ?: "Rp0",
            prefs.getString("flutter.widget_chart_month_expense_total", "Rp0") ?: "Rp0"
        )

        when (layout) {
            R.layout.keuangan_widget_catat_actions -> {
                bindQuickButtons(context, views, includeAttachments = true)
            }
            R.layout.keuangan_widget_catat_daily -> {
                views.setTextViewText(R.id.widget_today_income, "+$todayIncomeCompact")
                views.setTextViewText(R.id.widget_today_expense, "-$todayExpenseCompact")
                bindQuickButtons(context, views, includeAttachments = true)
            }
            R.layout.keuangan_widget_catat_full -> {
                views.setTextViewText(R.id.widget_today_income, "+$todayIncomeCompact")
                views.setTextViewText(R.id.widget_today_expense, "-$todayExpenseCompact")
                views.setTextViewText(R.id.widget_month_income, "+$monthIncomeCompact")
                views.setTextViewText(R.id.widget_month_expense, "-$monthExpenseCompact")
                bindQuickButtons(context, views, includeAttachments = true)
            }
            R.layout.keuangan_widget_grafik_compact -> {
                views.setTextViewText(R.id.widget_chart_day_total, dayTotal)
                views.setTextViewText(
                    R.id.widget_chart_note,
                    context.getString(R.string.widget_chart_note)
                )
                views.setImageViewBitmap(R.id.widget_chart_day, chartBitmap(prefs, false))
                bindQuickButtons(context, views, includeAttachments = false)
            }
            R.layout.keuangan_widget_grafik_medium -> {
                views.setTextViewText(R.id.widget_chart_day_total, dayTotal)
                views.setTextViewText(R.id.widget_chart_month_total, monthTotal)
                views.setTextViewText(
                    R.id.widget_chart_note,
                    context.getString(R.string.widget_chart_note)
                )
                views.setImageViewBitmap(R.id.widget_chart_day, chartBitmap(prefs, false))
                views.setImageViewBitmap(R.id.widget_chart_month, chartBitmap(prefs, true))
                bindQuickButtons(context, views, includeAttachments = false)
            }
            R.layout.keuangan_widget_grafik_full -> {
                views.setTextViewText(R.id.widget_chart_day_total, dayTotal)
                views.setTextViewText(R.id.widget_chart_month_total, monthTotal)
                views.setTextViewText(
                    R.id.widget_chart_note,
                    context.getString(R.string.widget_chart_note)
                )
                views.setImageViewBitmap(R.id.widget_chart_day, chartBitmap(prefs, false))
                views.setImageViewBitmap(R.id.widget_chart_month, chartBitmap(prefs, true))
                bindQuickButtons(context, views, includeAttachments = false)
            }
            R.layout.keuangan_widget_minimal_vertical -> {
                bindWallets(views, prefs, hidden)
                bindQuickButtons(context, views, includeAttachments = false)
            }
            R.layout.keuangan_widget_riwayat_compact,
            R.layout.keuangan_widget_riwayat_medium,
            R.layout.keuangan_widget_riwayat_full -> {
                bindHistory(context, views, prefs, layout)
                bindQuickButtons(context, views, includeAttachments = false)
            }
            else -> {
                bindQuickButtons(context, views, includeAttachments = false)
            }
        }

        manager.updateAppWidget(appWidgetId, views)
    }

    private fun parseRows(raw: String?): List<List<String>> =
        (raw ?: "")
            .split(RECORD_SEP)
            .filter { it.isNotEmpty() }
            .map { it.split(FIELD_SEP) }

    /// Shows up to two wallets under the total balance. Hidden balance
    /// replaces each amount with dots.
    private fun bindWallets(
        views: RemoteViews,
        prefs: android.content.SharedPreferences,
        hidden: Boolean
    ) {
        val wallets = parseRows(prefs.getString("flutter.widget_wallets", ""))
        val rowIds = intArrayOf(
            R.id.widget_wallet_row_1,
            R.id.widget_wallet_row_2
        )
        val nameIds = intArrayOf(
            R.id.widget_wallet_name_1,
            R.id.widget_wallet_name_2
        )
        val amountIds = intArrayOf(
            R.id.widget_wallet_amount_1,
            R.id.widget_wallet_amount_2
        )
        for (i in rowIds.indices) {
            val wallet = wallets.getOrNull(i)
            if (wallet == null) {
                views.setViewVisibility(rowIds[i], android.view.View.GONE)
            } else {
                views.setViewVisibility(rowIds[i], android.view.View.VISIBLE)
                views.setTextViewText(nameIds[i], wallet.getOrElse(0) { "" })
                views.setTextViewText(
                    amountIds[i],
                    if (hidden) "••••••" else wallet.getOrElse(1) { "" }
                )
            }
        }
    }

    /// Binds the recent transactions list. The layout decides how many rows
    /// are visible: 1 (compact), 2 (medium), or 4 (full).
    private fun bindHistory(
        context: Context,
        views: RemoteViews,
        prefs: android.content.SharedPreferences,
        layout: Int
    ) {
        val rows = parseRows(prefs.getString("flutter.widget_history", ""))
        val maxRows = when (layout) {
            R.layout.keuangan_widget_riwayat_full -> 4
            R.layout.keuangan_widget_riwayat_medium -> 2
            else -> 1
        }
        val itemIds = intArrayOf(
            R.id.widget_history_item_1,
            R.id.widget_history_item_2,
            R.id.widget_history_item_3,
            R.id.widget_history_item_4
        )
        val titleIds = intArrayOf(
            R.id.widget_history_title_1,
            R.id.widget_history_title_2,
            R.id.widget_history_title_3,
            R.id.widget_history_title_4
        )
        val subtitleIds = intArrayOf(
            R.id.widget_history_subtitle_1,
            R.id.widget_history_subtitle_2,
            R.id.widget_history_subtitle_3,
            R.id.widget_history_subtitle_4
        )
        val amountIds = intArrayOf(
            R.id.widget_history_amount_1,
            R.id.widget_history_amount_2,
            R.id.widget_history_amount_3,
            R.id.widget_history_amount_4
        )
        if (rows.isEmpty()) {
            views.setTextViewText(
                titleIds[0],
                context.getString(R.string.widget_history_empty)
            )
            views.setTextViewText(subtitleIds[0], "")
            views.setTextViewText(amountIds[0], "")
            for (i in 1 until maxRows) {
                views.setViewVisibility(itemIds[i], android.view.View.GONE)
            }
            return
        }
        for (i in 0 until maxRows) {
            val row = rows.getOrNull(i)
            if (row == null) {
                views.setViewVisibility(itemIds[i], android.view.View.GONE)
            } else {
                views.setViewVisibility(itemIds[i], android.view.View.VISIBLE)
                views.setTextViewText(titleIds[i], row.getOrElse(0) { "" })
                views.setTextViewText(subtitleIds[i], row.getOrElse(1) { "" })
                views.setTextViewText(amountIds[i], row.getOrElse(2) { "" })
                val color = when (row.getOrElse(3) { "expense" }) {
                    "income" -> "#7FF0C3"
                    "transfer" -> "#DCE7F7"
                    else -> "#FFB3A3"
                }
                views.setTextColor(amountIds[i], Color.parseColor(color))
            }
        }
    }

    private fun bindQuickButtons(
        context: Context,
        views: RemoteViews,
        includeAttachments: Boolean
    ) {
        views.setOnClickPendingIntent(
            R.id.widget_add_expense,
            activityIntent(context, ACTION_QUICK_ADD_EXPENSE, 1002)
        )
        views.setOnClickPendingIntent(
            R.id.widget_add_income,
            activityIntent(context, ACTION_QUICK_ADD_INCOME, 1003)
        )
        if (includeAttachments) {
            views.setOnClickPendingIntent(
                R.id.widget_add_photo,
                activityIntent(context, ACTION_QUICK_ADD_PHOTO, 1004)
            )
            views.setOnClickPendingIntent(
                R.id.widget_add_camera,
                activityIntent(context, ACTION_QUICK_ADD_CAMERA, 1005)
            )
        }
    }

    private fun listFromPrefs(
        prefs: android.content.SharedPreferences,
        key: String
    ): List<Int> = (prefs.getString(key, "") ?: "")
        .split(',')
        .mapNotNull { it.trim().toIntOrNull() }

    private fun chartBitmap(
        prefs: android.content.SharedPreferences,
        monthly: Boolean
    ): Bitmap {
        val incomeKey = if (monthly) "flutter.widget_chart_month_income"
        else "flutter.widget_chart_income"
        val expenseKey = if (monthly) "flutter.widget_chart_month_expense"
        else "flutter.widget_chart_expense"
        return buildChartBitmap(
            listFromPrefs(prefs, incomeKey),
            listFromPrefs(prefs, expenseKey)
        )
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

    private fun broadcastToggleIntent(context: Context): PendingIntent {
        val intent = Intent(context, KeuanganWidgetProvider::class.java).apply {
            this.action = ACTION_TOGGLE_BALANCE
        }
        return PendingIntent.getBroadcast(
            context,
            2001,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    /// Draws income (green) and expense (coral) bars with soft gradients
    /// and subtle grid lines. Always returns a bitmap so the chart area never
    /// shows a large empty gap.
    private fun buildChartBitmap(
        income: List<Int>,
        expense: List<Int>
    ): Bitmap {
        val count = maxOf(income.size, expense.size, 1)
        val maxValue = maxOf(
            income.maxOrNull() ?: 0,
            expense.maxOrNull() ?: 0
        )

        val width = 480
        val height = 160
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)

        paint.color = Color.parseColor("#22FFFFFF")
        paint.strokeWidth = 2f
        for (i in 1..2) {
            val y = height * (i / 3f)
            canvas.drawLine(0f, y, width.toFloat(), y, paint)
        }
        paint.color = Color.parseColor("#3A5475")
        canvas.drawLine(0f, height - 1f, width.toFloat(), height - 1f, paint)
        if (maxValue <= 0) return bitmap

        val groupWidth = width.toFloat() / count
        val barWidth = groupWidth * 0.28f
        val gap = groupWidth * 0.06f
        val chartHeight = height - 10f

        for (i in 0 until count) {
            val baseX = i * groupWidth + groupWidth * 0.16f
            val incomeHeight = (income.getOrElse(i) { 0 }.toFloat() / maxValue) * chartHeight
            val expenseHeight = (expense.getOrElse(i) { 0 }.toFloat() / maxValue) * chartHeight

            if (incomeHeight > 0f) {
                val top = height - incomeHeight
                paint.shader = LinearGradient(
                    0f,
                    top,
                    0f,
                    height.toFloat(),
                    Color.parseColor("#4EE0AE"),
                    Color.parseColor("#1F9A70"),
                    Shader.TileMode.CLAMP
                )
                canvas.drawRoundRect(
                    RectF(baseX, top, baseX + barWidth, height.toFloat()),
                    5f,
                    5f,
                    paint
                )
            }
            if (expenseHeight > 0f) {
                val top = height - expenseHeight
                val x = baseX + barWidth + gap
                paint.shader = LinearGradient(
                    0f,
                    top,
                    0f,
                    height.toFloat(),
                    Color.parseColor("#FF9C85"),
                    Color.parseColor("#C9604D"),
                    Shader.TileMode.CLAMP
                )
                canvas.drawRoundRect(
                    RectF(x, top, x + barWidth, height.toFloat()),
                    5f,
                    5f,
                    paint
                )
            }
        }
        paint.shader = null
        return bitmap
    }
}
