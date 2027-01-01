import 'package:material_ui/material_ui.dart';

import '../app/responsive.dart';
import '../app/theme/app_colors.dart';
import '../app/theme/app_theme.dart';
import '../core/localization.dart';
import '../core/reports.dart';

/// Lets the user jump straight to a date, week, month, or year, including
/// periods in the past, depending on the active [period].
Future<DateTime?> pickReportAnchor(
  BuildContext context,
  ReportPeriod period,
  DateTime anchor,
) async {
  final now = DateTime.now();
  switch (period) {
    case ReportPeriod.daily:
    case ReportPeriod.weekly:
      final picked = await showDatePicker(
        context: context,
        initialDate: anchor.isAfter(now) ? now : anchor,
        firstDate: DateTime(2000),
        lastDate: DateTime(now.year, now.month, now.day),
        helpText: tr('Pilih tanggal laporan'),
      );
      if (picked == null) return null;
      return period == ReportPeriod.weekly
          ? shiftReportAnchor(ReportPeriod.weekly, picked, 0)
          : picked;
    case ReportPeriod.monthly:
      return showModalBottomSheet<DateTime>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        constraints: context.sheetConstraints,
        builder: (_) => MonthYearPicker(
          initial: anchor,
          lastYear: now.year,
          lastMonth: now.month,
        ),
      );
    case ReportPeriod.yearly:
      final picked = await showModalBottomSheet<int>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        constraints: context.sheetConstraints,
        builder: (_) => YearPicker(
          initialYear: anchor.year,
          lastYear: now.year,
        ),
      );
      if (picked == null) return null;
      return DateTime(picked, 1, 1);
  }
}

class MonthYearPicker extends StatefulWidget {
  const MonthYearPicker({
    super.key,
    required this.initial,
    required this.lastYear,
    required this.lastMonth,
  });

  final DateTime initial;
  final int lastYear;
  final int lastMonth;

  @override
  State<MonthYearPicker> createState() => _MonthYearPickerState();
}

class _MonthYearPickerState extends State<MonthYearPicker> {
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
            Text(tr('Pilih Bulan Laporan'), style: text.titleLarge),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _year > 2000
                      ? () => setState(() => _year -= 1)
                      : null,
                  tooltip: tr('Tahun sebelumnya'),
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
                  tooltip: tr('Tahun berikutnya'),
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
                  PickerTile(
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

class YearPicker extends StatelessWidget {
  const YearPicker({super.key, required this.initialYear, required this.lastYear});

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
            Text(tr('Pilih Tahun Laporan'), style: text.titleLarge),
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
                        child: PickerTile(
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

class PickerTile extends StatelessWidget {
  const PickerTile({
    super.key,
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
