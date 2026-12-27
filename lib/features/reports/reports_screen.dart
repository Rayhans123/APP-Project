import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/reports.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/cash_flow_chart.dart';
import '../../widgets/motion_widgets.dart';
import 'report_export_actions.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  ReportPeriod _period = ReportPeriod.monthly;
  DateTime _anchor = DateTime.now();

  void _shift(int delta) {
    setState(() => _anchor = shiftReportAnchor(_period, _anchor, delta));
  }

  void _selectPeriod(ReportPeriod period) {
    setState(() {
      _period = period;
      _anchor = DateTime.now();
    });
  }

  bool get _canGoForward {
    final next = reportRange(_period, shiftReportAnchor(_period, _anchor, 1));
    return next.start.isBefore(DateTime.now());
  }

  /// Lets the user jump straight to a date, month, or year depending on the
  /// active report period.
  Future<void> _pickAnchor() async {
    final now = DateTime.now();
    switch (_period) {
      case ReportPeriod.daily:
      case ReportPeriod.weekly:
        final picked = await showDatePicker(
          context: context,
          initialDate: _anchor.isAfter(now) ? now : _anchor,
          firstDate: DateTime(2000),
          lastDate: DateTime(now.year, now.month, now.day),
          helpText: 'Pilih tanggal laporan',
        );
        if (picked == null || !mounted) return;
        setState(() => _anchor = picked);
      case ReportPeriod.monthly:
        final picked = await showModalBottomSheet<DateTime>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          constraints: context.sheetConstraints,
          builder: (_) => _MonthYearPicker(
            initial: _anchor,
            lastYear: now.year,
            lastMonth: now.month,
          ),
        );
        if (picked == null || !mounted) return;
        setState(() => _anchor = picked);
      case ReportPeriod.yearly:
        final picked = await showModalBottomSheet<int>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          constraints: context.sheetConstraints,
          builder: (_) => _YearPicker(
            initialYear: _anchor.year,
            lastYear: now.year,
          ),
        );
        if (picked == null || !mounted) return;
        setState(() => _anchor = DateTime(picked, 1, 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = const EdgeInsets.fromLTRB(
      AppSpacing.page,
      AppSpacing.sm,
      AppSpacing.page,
      AppSpacing.xxxl,
    );
    final transactions = ref.watch(transactionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: SafeArea(
        child: transactions.when(
          loading: () => const AppLoading(),
          error: (error, _) => AppErrorState(message: '$error'),
          data: (items) {
            final report = buildReport(
              transactions: items,
              period: _period,
              anchor: _anchor,
              converter: ref.watch(amountConverterProvider),
            );
            final rangeLabel = reportRangeLabel(_period, report.range);
            return ListView(
              padding: padding,
              children: [
                _ReportToolbar(
                  period: _period,
                  rangeLabel: rangeLabel,
                  onSelectPeriod: _selectPeriod,
                  onPrevious: () => _shift(-1),
                  onNext: _canGoForward ? () => _shift(1) : null,
                  onPickDate: _pickAnchor,
                  onExportCsv: () => exportReportCsv(
                    context,
                    report: report,
                    transactions: items,
                    rangeLabel: rangeLabel,
                  ),
                  onExportPdf: () => exportReportPdf(
                    context,
                    report: report,
                    transactions: items,
                    rangeLabel: rangeLabel,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                const SectionHeader(title: 'Ringkasan'),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _NetCashCard(report: report)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: _SavingsRatioCard(report: report)),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _SummaryCard(report: report),
                const SizedBox(height: AppSpacing.xxl),
                const SectionHeader(title: 'Perbandingan Periode'),
                _ComparisonCard(report: report),
                const SizedBox(height: AppSpacing.md),
                _CategoryComparisonCard(report: report),
                const SizedBox(height: AppSpacing.xxl),
                const SectionHeader(title: 'Tren Pemasukan & Pengeluaran'),
                _TrendCard(report: report),
                const SizedBox(height: AppSpacing.xxl),
                const SectionHeader(title: 'Tren Pengeluaran per Kategori'),
                _CategoryTrendCard(report: report),
                const SizedBox(height: AppSpacing.xxl),
                const SectionHeader(title: 'Distribusi Pengeluaran'),
                _DistributionCard(report: report),
                const SizedBox(height: AppSpacing.md),
                _CategoryDetailCard(report: report),
                const SizedBox(height: AppSpacing.xxl),
                const SectionHeader(title: 'Perencanaan'),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.savings_outlined),
                        title: const Text('Anggaran'),
                        subtitle: const Text(
                          'Pantau batas pengeluaran per kategori',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/budgets'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.flag_outlined),
                        title: const Text('Target Tabungan'),
                        subtitle: const Text(
                          'Pantau progres dana yang dikumpulkan',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/savings-goals'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.repeat),
                        title: const Text('Transaksi Berulang'),
                        subtitle: const Text(
                          'Buat ulang transaksi rutin sesuai jadwal',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/recurring'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.query_stats),
                        title: const Text('Perkiraan Keuangan'),
                        subtitle: const Text(
                          'Estimasi saldo beberapa bulan ke depan',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/forecast'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ReportToolbar extends StatelessWidget {
  const _ReportToolbar({
    required this.period,
    required this.rangeLabel,
    required this.onSelectPeriod,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
    required this.onExportCsv,
    required this.onExportPdf,
  });

  final ReportPeriod period;
  final String rangeLabel;
  final ValueChanged<ReportPeriod> onSelectPeriod;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPickDate;
  final VoidCallback onExportCsv;
  final VoidCallback onExportPdf;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    return Column(
      children: [
        Row(
          children: [
            Flexible(
              child: PopupMenuButton<ReportPeriod>(
                tooltip: 'Pilih periode laporan',
                color: palette.surfaceElevated,
                onSelected: onSelectPeriod,
                itemBuilder: (context) => [
                  for (final option in ReportPeriod.values)
                    PopupMenuItem(value: option, child: Text(option.label)),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 16,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          '$rangeLabel · ${period.label}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(
                            color: palette.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: 18,
                        color: palette.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            PopupMenuButton<String>(
              tooltip: 'Ekspor laporan',
              color: palette.surfaceElevated,
              onSelected: (value) {
                if (value == 'pdf') onExportPdf();
                if (value == 'csv') onExportCsv();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'pdf',
                  child: ListTile(
                    leading: Icon(Icons.picture_as_pdf_outlined, size: 20),
                    title: Text('Ekspor PDF'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'csv',
                  child: ListTile(
                    leading: Icon(Icons.table_view_outlined, size: 20),
                    title: Text('Ekspor CSV'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.ios_share, size: 16, color: palette.primary),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'Ekspor',
                      style: text.labelLarge?.copyWith(color: palette.primary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            IconButton(
              onPressed: onPrevious,
              tooltip: 'Periode sebelumnya',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Tooltip(
                message: 'Pilih tanggal, bulan, atau tahun laporan',
                child: Semantics(
                  button: true,
                  label: 'Periode laporan: $rangeLabel. Ketuk untuk memilih tanggal',
                  child: InkWell(
                    onTap: onPickDate,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                        horizontal: AppSpacing.sm,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_month_outlined,
                            size: 16,
                            color: palette.primary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              rangeLabel,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.expand_more,
                            size: 16,
                            color: palette.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: onNext,
              tooltip: 'Periode berikutnya',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Ketuk tanggal untuk memilih hari, bulan, atau tahun. Berkas ekspor '
          'mengikuti periode dan filter yang dipilih; transfer antar-dompet '
          'tidak dihitung sebagai pemasukan atau pengeluaran.',
          style: text.bodySmall?.copyWith(color: palette.textDisabled),
        ),
      ],
    );
  }
}

class _MonthYearPicker extends StatefulWidget {
  const _MonthYearPicker({
    required this.initial,
    required this.lastYear,
    required this.lastMonth,
  });

  final DateTime initial;
  final int lastYear;
  final int lastMonth;

  @override
  State<_MonthYearPicker> createState() => _MonthYearPickerState();
}

class _MonthYearPickerState extends State<_MonthYearPicker> {
  static const _months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  late int _year = widget.initial.year.clamp(2000, widget.lastYear);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.xs,
          AppSpacing.page,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pilih Bulan Laporan', style: text.titleLarge),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _year > 2000
                      ? () => setState(() => _year -= 1)
                      : null,
                  tooltip: 'Tahun sebelumnya',
                  icon: const Icon(Icons.chevron_left),
                ),
                SizedBox(
                  width: 84,
                  child: Text(
                    '$_year',
                    textAlign: TextAlign.center,
                    style: text.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: _year < widget.lastYear
                      ? () => setState(() => _year += 1)
                      : null,
                  tooltip: 'Tahun berikutnya',
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 2.5,
              mainAxisSpacing: AppSpacing.sm,
              crossAxisSpacing: AppSpacing.sm,
              children: [
                for (var i = 0; i < _months.length; i++)
                  _PickerTile(
                    label: _months[i],
                    selected:
                        _year == widget.initial.year &&
                        i + 1 == widget.initial.month,
                    enabled: !(_year == widget.lastYear &&
                        i + 1 > widget.lastMonth),
                    onTap: () => Navigator.of(
                      context,
                    ).pop(DateTime(_year, i + 1, 1)),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Bulan setelah ${_months[widget.lastMonth - 1]} ${widget.lastYear} '
              'belum memiliki data.',
              style: text.bodySmall?.copyWith(color: palette.textDisabled),
            ),
          ],
        ),
      ),
    );
  }
}

class _YearPicker extends StatelessWidget {
  const _YearPicker({required this.initialYear, required this.lastYear});

  final int initialYear;
  final int lastYear;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final years = [for (var year = lastYear; year >= 2000; year--) year];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.xs,
          AppSpacing.page,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pilih Tahun Laporan', style: text.titleLarge),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 320,
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final year in years)
                      SizedBox(
                        width: 88,
                        child: _PickerTile(
                          label: '$year',
                          selected: year == initialYear,
                          enabled: true,
                          onTap: () => Navigator.of(context).pop(year),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Material(
      color: selected
          ? palette.primary.withValues(alpha: 0.16)
          : palette.surfaceElevated,
      borderRadius: BorderRadius.circular(AppRadius.input),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodyMedium?.copyWith(
              color: !enabled
                  ? palette.textDisabled
                  : selected
                  ? palette.primary
                  : palette.textPrimary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _NetCashCard extends StatelessWidget {
  const _NetCashCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final positive = report.net >= 0;
    final previousNet = report.previousIncome - report.previousExpense;
    final delta = _DeltaLabel.of(report.net, previousNet);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Arus Kas Bersih', style: text.bodySmall)),
              IdentityAvatar(
                icon: positive ? Icons.trending_up : Icons.trending_down,
                color: positive ? palette.income : palette.expense,
                size: 26,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RollingNumber(
              value: report.net.abs(),
              format: (value) => formatSignedAmount(value, isIncome: positive),
              style: text.titleLarge?.copyWith(
                color: positive ? palette.income : palette.expense,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (delta != null)
            AppPill(
              label: delta.label,
              color: delta.positive ? palette.income : palette.expense,
              icon: delta.positive ? Icons.arrow_upward : Icons.arrow_downward,
            )
          else
            Text(
              'Belum ada pembanding',
              style: text.bodySmall?.copyWith(color: palette.textDisabled),
            ),
        ],
      ),
    );
  }
}

class _SavingsRatioCard extends StatelessWidget {
  const _SavingsRatioCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final hasIncome = report.income > 0;
    final ratio = hasIncome ? report.net / report.income * 100 : 0.0;
    final (status, color) = switch (ratio) {
      >= 20 => ('Sehat', palette.income),
      > 0 => ('Cukup', palette.warning),
      _ => ('Perlu perhatian', palette.expense),
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Rasio Tabungan', style: text.bodySmall)),
              IdentityAvatar(
                icon: Icons.savings_outlined,
                color: palette.primary,
                size: 26,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              hasIncome
                  ? '${ratio.toStringAsFixed(1).replaceAll('.', ',')}%'
                  : '—',
              style: text.titleLarge?.copyWith(
                color: palette.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppPill(
            label: hasIncome ? status : 'Belum ada pemasukan',
            color: hasIncome ? color : palette.textSecondary,
          ),
        ],
      ),
    );
  }
}

/// Percentage change between two values, used for the metric cards.
class _DeltaLabel {
  const _DeltaLabel({required this.label, required this.positive});

  final String label;
  final bool positive;

  static _DeltaLabel? of(int current, int previous) {
    if (previous == 0) return null;
    final ratio = (current - previous) / previous * 100;
    if (ratio.round() == 0) {
      return const _DeltaLabel(label: 'Tetap', positive: true);
    }
    return _DeltaLabel(
      label: '${ratio.abs().round()}% vs lalu',
      positive: ratio > 0,
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SummaryRow(
            icon: Icons.south_west,
            color: palette.income,
            label: 'Total pemasukan',
            amount: report.income,
            amountColor: palette.income,
          ),
          const SizedBox(height: AppSpacing.md),
          _SummaryRow(
            icon: Icons.north_east,
            color: palette.expense,
            label: 'Total pengeluaran',
            amount: report.expense,
            amountColor: palette.expense,
          ),
          const Dividers(),
          _SummaryRow(
            icon: Icons.account_balance_wallet_outlined,
            color: palette.primary,
            label: 'Arus kas bersih',
            amount: report.net,
            amountColor: report.net < 0 ? palette.error : palette.primary,
            emphasize: true,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 14,
                color: palette.textDisabled,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '${report.transactionCount} transaksi pada periode ini',
                  maxLines: 2,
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

/// A divider with the vertical rhythm used between summary rows.
class Dividers extends StatelessWidget {
  const Dividers({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Divider(height: 1),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.amount,
    required this.amountColor,
    this.emphasize = false,
  });

  final IconData icon;
  final Color color;
  final String label;
  final int amount;
  final Color amountColor;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        IdentityAvatar(icon: icon, color: color, size: 28),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: emphasize ? text.titleMedium : text.bodyMedium,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: RollingNumber(
                value: amount,
                format: formatRupiah,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (emphasize ? text.titleLarge : text.titleMedium)
                    ?.copyWith(
                      color: amountColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        children: [
          _ComparisonRow(
            label: 'Pemasukan',
            current: report.income,
            previous: report.previousIncome,
            increaseIsGood: true,
          ),
          const SizedBox(height: AppSpacing.lg),
          _ComparisonRow(
            label: 'Pengeluaran',
            current: report.expense,
            previous: report.previousExpense,
            increaseIsGood: false,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(Icons.info_outline, size: 14, color: palette.textDisabled),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Dibandingkan dengan periode sebelumnya.',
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

/// Which categories spent more or less than in the previous period.
class _CategoryComparisonCard extends StatelessWidget {
  const _CategoryComparisonCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    final previous = {
      for (final item in report.previousExpenseByCategory)
        item.name: item.amount,
    };
    final rows = <({String name, int current, int previous})>[
      for (final item in report.expenseByCategory)
        (
          name: item.name,
          current: item.amount,
          previous: previous[item.name] ?? 0,
        ),
      for (final item in report.previousExpenseByCategory)
        if (!report.expenseByCategory.any((c) => c.name == item.name))
          (name: item.name, current: 0, previous: item.amount),
    ]..sort((a, b) => b.current.compareTo(a.current));

    if (rows.isEmpty) {
      return AppCard(
        border: true,
        child: Text(
          'Belum ada pengeluaran untuk dibandingkan.',
          style: text.bodyMedium,
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rows[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Sebelumnya ${formatRupiah(rows[i].previous)}',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      AmountText(amount: rows[i].current),
                      const SizedBox(height: 2),
                      _CategoryDelta(
                        current: rows[i].current,
                        previous: rows[i].previous,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryDelta extends StatelessWidget {
  const _CategoryDelta({required this.current, required this.previous});

  final int current;
  final int previous;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    if (previous == 0 && current == 0) {
      return Text('—', style: text.bodySmall);
    }
    if (previous == 0) {
      return AppPill(label: 'Baru', color: palette.warning);
    }

    final ratio = (current - previous) / previous;
    if (ratio == 0) {
      return Text('Tetap', style: text.bodySmall);
    }
    // More spending is bad news, less spending is good news.
    final up = ratio > 0;
    return AppPill(
      label: '${(ratio.abs() * 100).toStringAsFixed(0)}%',
      color: up ? palette.error : palette.income,
      icon: up ? Icons.arrow_upward : Icons.arrow_downward,
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.label,
    required this.current,
    required this.previous,
    required this.increaseIsGood,
  });

  final String label;
  final int current;
  final int previous;
  final bool increaseIsGood;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    IconData deltaIcon;
    Color deltaColor;
    final String deltaText;
    if (previous == 0 && current == 0) {
      deltaIcon = Icons.remove;
      deltaColor = palette.textDisabled;
      deltaText = 'Belum ada data';
    } else if (previous == 0) {
      deltaIcon = Icons.trending_up;
      deltaColor = increaseIsGood ? palette.income : palette.warning;
      deltaText = 'Baru';
    } else {
      final ratio = (current - previous) / previous;
      final positive = ratio >= 0;
      deltaIcon = positive ? Icons.arrow_upward : Icons.arrow_downward;
      deltaColor = positive
          ? (increaseIsGood ? palette.income : palette.error)
          : (increaseIsGood ? palette.error : palette.income);
      if (ratio == 0) {
        deltaIcon = Icons.remove;
        deltaColor = palette.textSecondary;
        deltaText = 'Tetap';
      } else {
        deltaText = '${(ratio.abs() * 100).toStringAsFixed(0)}%';
      }
    }

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: text.titleMedium),
              const SizedBox(height: 2),
              Text(
                'Sebelumnya ${formatRupiah(previous)}',
                style: text.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AmountText(amount: current, style: text.titleMedium),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(deltaIcon, size: 13, color: deltaColor),
                const SizedBox(width: 2),
                Text(
                  deltaText,
                  style: text.bodySmall?.copyWith(
                    color: deltaColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    if (!report.hasTrend) {
      return AppCard(
        border: true,
        child: AppEmptyState(
          icon: Icons.bar_chart,
          title: 'Belum ada data grafik',
          message: 'Grafik muncul setelah ada pemasukan atau pengeluaran pada periode ini atau sebelumnya.',
          compact: true,
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CashFlowLegend(),
          const SizedBox(height: AppSpacing.lg),
          CashFlowBarChart(slices: report.trend, height: 200),
        ],
      ),
    );
  }
}

class _DistributionCard extends StatelessWidget {
  const _DistributionCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    if (report.expenseByCategory.isEmpty) {
      return AppCard(
        border: true,
        child: AppEmptyState(
          icon: Icons.pie_chart_outline,
          title: 'Belum ada pengeluaran',
          message: 'Distribusi kategori muncul setelah ada pengeluaran.',
          compact: true,
        ),
      );
    }

    final entries = _categoryEntries(report, palette);
    final total = report.expense;
    final delta = _DeltaLabel.of(report.expense, report.previousExpense);

    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'TOTAL PENGELUARAN',
                  style: text.labelSmall?.copyWith(
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${report.expenseByCategory.length} kategori',
                style: text.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: 190,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Semantics(
                  label: 'Grafik donat komposisi pengeluaran per kategori',
                  child: RepaintBoundary(
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 3,
                        centerSpaceRadius: 62,
                        startDegreeOffset: -90,
                        sections: [
                          for (var i = 0; i < entries.length; i++)
                            PieChartSectionData(
                              value: entries[i].spend.amount.toDouble(),
                              color: entries[i].color,
                              radius: 18,
                              showTitle: false,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 104,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Nominal', style: text.bodySmall),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatRupiah(total),
                          style: text.titleMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (delta != null)
                        Text(
                          '${delta.positive ? '+' : '-'}${delta.label}',
                          style: text.labelSmall?.copyWith(
                            color: delta.positive
                                ? palette.income
                                : palette.expense,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              for (final entry in entries)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: entry.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(entry.spend.name, style: text.bodySmall),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryEntry {
  const _CategoryEntry({required this.spend, required this.color});

  final CategorySpend spend;
  final Color color;
}

List<_CategoryEntry> _categoryEntries(
  ReportSummary report,
  AppPalette palette,
) {
  final paletteEntries = report.expenseByCategory;
  final accentColors = [
    palette.primary,
    palette.income,
    palette.expense,
    palette.warning,
    palette.primaryHover,
    palette.textSecondary,
  ];
  final top = paletteEntries.take(5).toList();
  final rest = paletteEntries.skip(5).toList();
  final entries = <CategorySpend>[
    ...top,
    if (rest.isNotEmpty)
      CategorySpend(
        name: 'Lainnya',
        amount: rest.fold<int>(0, (sum, item) => sum + item.amount),
        count: rest.fold<int>(0, (sum, item) => sum + item.count),
      ),
  ];
  return [
    for (var i = 0; i < entries.length; i++)
      _CategoryEntry(
        spend: entries[i],
        color: entries[i].colorValue != null
            ? Color(entries[i].colorValue!)
            : accentColors[i % accentColors.length],
      ),
  ];
}

class _CategoryDetailCard extends StatelessWidget {
  const _CategoryDetailCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    if (report.expenseByCategory.isEmpty) {
      return const SizedBox.shrink();
    }

    final entries = _categoryEntries(report, palette);
    final total = report.expense;

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text('Rincian Pengeluaran', style: text.titleMedium),
                ),
                Text('Urut terbesar', style: text.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Row(
                children: [
                  IdentityAvatar(
                    icon: Icons.category_outlined,
                    color: entries[i].color,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entries[i].spend.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${total == 0 ? 0 : (entries[i].spend.amount / total * 100).round()}% '
                          'dari total · ${entries[i].spend.count} transaksi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: palette.textDisabled,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AmountText(amount: entries[i].spend.amount),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryTrendCard extends StatelessWidget {
  const _CategoryTrendCard({required this.report});

  final ReportSummary report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    if (report.categoryTrend.isEmpty) {
      return AppCard(
        border: true,
        child: AppEmptyState(
          icon: Icons.show_chart,
          title: 'Belum ada data',
          message: 'Tren per kategori muncul setelah ada pengeluaran.',
          compact: true,
        ),
      );
    }

    final accentColors = [
      palette.primary,
      palette.income,
      palette.expense,
      palette.warning,
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              for (var i = 0; i < report.categoryTrend.length; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: report.categoryTrend[i].colorValue != null
                            ? Color(report.categoryTrend[i].colorValue!)
                            : accentColors[i % accentColors.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(report.categoryTrend[i].name, style: text.bodySmall),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  for (var i = 0; i < report.categoryTrend.length; i++)
                    LineChartBarData(
                      spots: [
                        for (
                          var j = 0;
                          j < report.categoryTrend[i].amounts.length;
                          j++
                        )
                          FlSpot(
                            j.toDouble(),
                            report.categoryTrend[i].amounts[j].toDouble(),
                          ),
                      ],
                      isCurved: true,
                      color: report.categoryTrend[i].colorValue != null
                          ? Color(report.categoryTrend[i].colorValue!)
                          : accentColors[i % accentColors.length],
                      barWidth: 2,
                      dotData: const FlDotData(show: false),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
