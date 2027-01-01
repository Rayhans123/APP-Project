import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/forecast.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

class ForecastScreen extends ConsumerWidget {
  const ForecastScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forecastAsync = ref.watch(forecastProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Perkiraan Keuangan'))),
      body: forecastAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (forecast) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            AppSpacing.xxxl,
          ),
          children: [
            _EstimateCard(forecast: forecast),
            const SizedBox(height: AppSpacing.xxl),
            if (!forecast.hasData)
              AppCard(
                border: true,
                child: AppEmptyState(
                  icon: Icons.query_stats,
                  title: tr('Estimasi belum tersedia'),
                  message:
                      'Catat pemasukan dan pengeluaran minimal satu bulan agar '
                      'perkiraan dapat dihitung.',
                  compact: true,
                ),
              )
            else ...[
              const SectionHeader(title: 'Asumsi perhitungan'),
              _AssumptionCard(forecast: forecast),
              const SizedBox(height: AppSpacing.xxl),
              const SectionHeader(title: 'Proyeksi Saldo'),
              _ChartCard(forecast: forecast),
            ],
            const SizedBox(height: AppSpacing.xxl),
            AppCard(
              border: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 18,
                    color: context.palette.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Angka proyeksi adalah estimasi sederhana, bukan saldo '
                      'aktual dan bukan janji. Hasil bisa berbeda bila pola '
                      'pemasukan atau pengeluaran berubah.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EstimateCard extends StatelessWidget {
  const _EstimateCard({required this.forecast});

  final ForecastSummary forecast;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final last = forecast.points.isEmpty ? null : forecast.points.last;

    return AppCard(
      color: palette.surfaceElevated,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Estimasi saldo ${forecast.points.length - 1} bulan ke depan',
                  style: text.bodyMedium,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: palette.warning.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
                child: Text(
                  'Estimasi',
                  style: text.labelSmall?.copyWith(
                    color: palette.warning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              last == null ? 'Rp 0' : formatRupiah(last.balance),
              style: text.displayLarge?.copyWith(
                color: last != null && last.balance < 0
                    ? palette.error
                    : palette.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            last == null
                ? 'Belum ada periode proyeksi.'
                : 'Proyeksi ${formatMonthYear(last.start)}',
            style: text.bodySmall,
          ),
          const Divider(height: AppSpacing.xxl),
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 16,
                color: palette.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text(tr('Saldo saat ini'), style: text.bodySmall)),
              AmountText(
                amount: forecast.currentBalance,
                style: text.titleMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AssumptionCard extends StatelessWidget {
  const _AssumptionCard({required this.forecast});

  final ForecastSummary forecast;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final net = forecast.monthlyNet;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Row(
            label: tr('Rata-rata pemasukan'),
            value: formatRupiah(forecast.averageIncome),
            color: palette.income,
          ),
          const SizedBox(height: AppSpacing.md),
          _Row(
            label: tr('Rata-rata pengeluaran'),
            value: formatRupiah(forecast.averageExpense),
            color: palette.expense,
          ),
          const Divider(height: AppSpacing.xxl),
          _Row(
            label: tr('Selisih rata-rata per bulan'),
            value: formatRupiah(net),
            color: net < 0 ? palette.error : palette.textPrimary,
            emphasize: true,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(
                Icons.date_range_outlined,
                size: 14,
                color: palette.textDisabled,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Dasar data: ${forecast.historyLabel} '
                  '(${forecast.historyTransactionCount} transaksi)',
                  style: text.bodySmall?.copyWith(color: palette.textDisabled),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    required this.color,
    this.emphasize = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: emphasize ? text.titleMedium : text.bodyMedium,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: (emphasize ? text.titleLarge : text.titleMedium)?.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.forecast});

  final ForecastSummary forecast;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final values = forecast.points.map((point) => point.balance).toList();
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final minValue = values.reduce((a, b) => a < b ? a : b);
    final padding = ((maxValue - minValue).abs() * 0.15)
        .clamp(1.0, double.infinity)
        .toDouble();
    final maxY = maxValue + padding;
    final minY = (minValue - padding).clamp(0, double.infinity).toDouble();

    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              _LegendDot(color: palette.primary, label: 'Saldo aktual'),
              const SizedBox(width: AppSpacing.lg),
              _LegendDot(color: palette.warning, label: 'Proyeksi'),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: 200,
            child: Semantics(
              label: tr('Grafik garis saldo aktual dan proyeksi saldo beberapa bulan ke depan'),
              child: LineChart(
                LineChartData(
                  minY: minY,
                  maxY: maxY,
                  minX: 0,
                  maxX: (forecast.points.length - 1).toDouble(),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: ((maxY - minY) / 3)
                        .clamp(1, double.infinity)
                        .toDouble(),
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: palette.divider, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final index = value.round();
                          if (index < 0 || index >= forecast.points.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.sm),
                            child: Text(
                              forecast.points[index].label,
                              style: text.bodySmall?.copyWith(
                                color: palette.textSecondary,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: const LineTouchData(enabled: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        FlSpot(0, forecast.points.first.balance.toDouble()),
                      ],
                      isCurved: false,
                      color: palette.primary,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                    ),
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < forecast.points.length; i++)
                          FlSpot(
                            i.toDouble(),
                            forecast.points[i].balance.toDouble(),
                          ),
                      ],
                      isCurved: false,
                      color: palette.warning,
                      barWidth: 2,
                      dashArray: const [6, 4],
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Garis putus-putus menunjukkan proyeksi, bukan saldo tercatat.',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: palette.textDisabled),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
