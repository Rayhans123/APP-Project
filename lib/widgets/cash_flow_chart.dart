import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme/app_colors.dart';
import '../app/theme/app_theme.dart';
import '../core/format.dart';
import '../core/reports.dart';
import '../core/localization.dart';

/// Grouped bar chart comparing income and expense for each period bucket.
///
/// Slices without any movement still render so the x-axis stays stable, which
/// matches the "Statistik Arus Kas" and report trend cards.
class CashFlowBarChart extends StatelessWidget {
  const CashFlowBarChart({
    super.key,
    required this.slices,
    this.height = 170,
    this.barWidth = 9,
    this.showGrid = true,
  });

  final List<ReportSlice> slices;
  final double height;
  final double barWidth;
  final bool showGrid;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    final maxValue = slices.fold<int>(
      0,
      (max, slice) =>
          [max, slice.income, slice.expense].reduce((a, b) => a > b ? a : b),
    );
    final maxY = maxValue <= 0 ? 1.0 : maxValue * 1.25;

    return RepaintBoundary(
      child: SizedBox(
        height: height,
        child: Semantics(
          label: tr('Grafik batang pemasukan dan pengeluaran'),
          child: BarChart(
            BarChartData(
              maxY: maxY,
              minY: 0,
              alignment: BarChartAlignment.spaceAround,
              barGroups: [
                for (var index = 0; index < slices.length; index++)
                  BarChartGroupData(
                    x: index,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: slices[index].income.toDouble(),
                        width: barWidth,
                        color: palette.income,
                        borderRadius: BorderRadius.circular(barWidth / 2),
                      ),
                      BarChartRodData(
                        toY: slices[index].expense.toDouble(),
                        width: barWidth,
                        color: palette.expense,
                        borderRadius: BorderRadius.circular(barWidth / 2),
                      ),
                    ],
                  ),
              ],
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
                    reservedSize: 26,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= slices.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          slices[index].label,
                          style: text.bodySmall?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              gridData: FlGridData(
                show: showGrid,
                drawVerticalLine: false,
                horizontalInterval: maxY / 3,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: palette.divider, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => palette.surfaceElevated,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final slice = slices[group.x];
                    final isIncome = rodIndex == 0;
                    return BarTooltipItem(
                      '${slice.label}\n'
                      '${isIncome ? 'Pemasukan' : 'Pengeluaran'}: '
                      '${formatRupiah(isIncome ? slice.income : slice.expense)}',
                      text.bodySmall!.copyWith(
                        color: isIncome ? palette.income : palette.expense,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact legend for [CashFlowBarChart].
class CashFlowLegend extends StatelessWidget {
  const CashFlowLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    Widget item(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: text.bodySmall),
      ],
    );
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: [
        item(palette.income, 'Pemasukan'),
        item(palette.expense, 'Pengeluaran'),
      ],
    );
  }
}
