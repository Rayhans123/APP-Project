import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../core/currencies.dart';
import '../../core/balance.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/reports.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/cash_flow_chart.dart';
import '../../widgets/motion_widgets.dart';
import '../../widgets/period_picker.dart';
import '../planning/savings_goal_form_sheet.dart';
import '../transactions/quick_add_sheet.dart';
import '../transactions/transaction_detail_sheet.dart';
import '../../core/localization.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final palette = context.palette;
    final balancesAsync = ref.watch(activeWalletBalancesProvider);
    final summary = ref.watch(currentMonthSummaryProvider);
    final previous = ref.watch(previousMonthSummaryProvider);
    final hidden = ref.watch(hideBalanceProvider);
    final walletHidden = ref.watch(hideWalletBalanceProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-quick-add',
        onPressed: () async {
          final saved = await showQuickAddSheet(context);
          if (saved && context.mounted) {
            showAppSnackBar(context, 'Transaksi dicatat.');
          }
        },
        icon: const Icon(Icons.bolt),
        label: Text(tr('Catat Cepat')),
      ),
      body: SafeArea(
        child: balancesAsync.when(
          loading: () => const AppLoading(),
          error: (error, _) => AppErrorState(message: '$error'),
          data: (balances) {
            final convert = ref.watch(amountConverterProvider);
            final total = computeTotalBalance(balances, convert);
            final activeWallets = balances
                .where((b) => !b.wallet.archived)
                .toList();
            final header = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Halo,'), style: text.headlineLarge),
                      const SizedBox(height: 2),
                      Text(
                        formatDate(DateTime.now()),
                        style: text.bodySmall?.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr('Pengaturan'),
                  onPressed: () => context.push('/settings'),
                  style: IconButton.styleFrom(
                    backgroundColor: palette.surface,
                    foregroundColor: palette.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.input),
                    ),
                  ),
                  icon: const Icon(Icons.settings_outlined, size: 20),
                ),
              ],
            );
            final walletsSection = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: tr('Dompet & Rekening'),
                  actionLabel: tr('Kelola'),
                  onAction: () => context.go('/wallets'),
                  trailing: IconButton(
                    onPressed: () =>
                        ref.read(hideWalletBalanceProvider.notifier).toggle(),
                    tooltip: walletHidden
                        ? 'Tampilkan saldo dompet'
                        : 'Sembunyikan saldo dompet',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      walletHidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: palette.textSecondary,
                      size: 20,
                    ),
                  ),
                ),
                if (activeWallets.isEmpty)
                  AppCard(
                    border: true,
                    child: AppEmptyState(
                      icon: Icons.account_balance_wallet_outlined,
                      title: tr('Belum ada dompet'),
                      message:
                          tr('Buat dompet pertama untuk mulai mencatat transaksi.'),
                      actionLabel: tr('Buat dompet'),
                      onAction: () => context.go('/wallets'),
                      compact: true,
                    ),
                  )
                else
                  SizedBox(
                    height: 128,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: activeWallets.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: AppSpacing.md),
                      itemBuilder: (context, index) => _WalletMiniCard(
                        balance: activeWallets[index],
                        hidden: walletHidden,
                        onTap: () => context.go('/wallets'),
                      ),
                    ),
                  ),
              ],
            );
            final recentSection = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: tr('Transaksi Terakhir'),
                  actionLabel: tr('Lihat semua'),
                  onAction: () => context.go('/transactions'),
                ),
                const _RecentTransactions(),
              ],
            );
            final primaryColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StaggeredItem(
                  index: 1,
                  child: _BalanceCard(
                    total: total,
                    walletCount: activeWallets.length,
                    hidden: hidden,
                    income: summary.income,
                    expense: summary.expense,
                    previousIncome: previous.income,
                    previousExpense: previous.expense,
                    onToggle: () =>
                        ref.read(hideBalanceProvider.notifier).toggle(),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                const StaggeredItem(index: 2, child: _QuickActions()),
                const SizedBox(height: AppSpacing.xxl),
                StaggeredItem(index: 3, child: walletsSection),
              ],
            );
            final secondaryColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const StaggeredItem(index: 3, child: _CashFlowCard()),
                const SizedBox(height: AppSpacing.xxl),
                StaggeredItem(index: 4, child: recentSection),
              ],
            );

            return LayoutBuilder(
              builder: (context, constraints) {
                // Laptops, PCs, and web: two columns side by side.
                final wide = constraints.maxWidth >= 900;
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    context.pagePadding,
                    AppSpacing.md,
                    context.pagePadding,
                    AppSpacing.xxxl,
                  ),
                  children: [
                    StaggeredItem(index: 0, child: header),
                    const SizedBox(height: AppSpacing.xl),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: primaryColumn),
                          const SizedBox(width: AppSpacing.xxl),
                          Expanded(child: secondaryColumn),
                        ],
                      )
                    else ...[
                      primaryColumn,
                      const SizedBox(height: AppSpacing.xxl),
                      secondaryColumn,
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Percentage change of [current] over [previous], or null when there is no
/// meaningful comparison to show.
String? deltaLabel(int current, int previous) {
  if (previous == 0) return current == 0 ? null : 'Baru';
  final ratio = (current - previous) / previous * 100;
  if (ratio.round() == 0) return 'Tetap';
  return '${ratio.abs().round()}%';
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.total,
    required this.walletCount,
    required this.hidden,
    required this.income,
    required this.expense,
    required this.previousIncome,
    required this.previousExpense,
    required this.onToggle,
  });

  final int total;
  final int walletCount;
  final bool hidden;
  final int income;
  final int expense;
  final int previousIncome;
  final int previousExpense;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final netChange = deltaLabel(
      income - expense,
      previousIncome - previousExpense,
    );
    final netPositive =
        (income - expense) >= (previousIncome - previousExpense);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.largeCard),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('Total Saldo'),
                  style: text.bodySmall?.copyWith(
                    color: palette.textSecondary,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                onPressed: onToggle,
                tooltip: hidden ? 'Tampilkan saldo' : 'Sembunyikan saldo',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: palette.textSecondary,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: hidden
                ? Text(
                    '$activeCurrencySymbol••••••',
                    style: text.displayLarge?.copyWith(
                      color: palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )
                : RollingNumber(
                    value: total,
                    format: formatRupiah,
                    style: text.displayLarge?.copyWith(
                      color: palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              if (netChange != null) ...[
                AppPill(
                  label: netChange,
                  color: netPositive ? palette.income : palette.expense,
                  icon: netPositive ? Icons.trending_up : Icons.trending_down,
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  netChange == null
                      ? '$walletCount dompet aktif'
                      : 'dibanding bulan lalu · $walletCount dompet',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: palette.textDisabled),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _BalanceSplit(
                  icon: Icons.south_west,
                  label: tr('Pemasukan'),
                  amount: income,
                  color: palette.income,
                  delta: deltaLabel(income, previousIncome),
                  hidden: hidden,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _BalanceSplit(
                  icon: Icons.north_east,
                  label: tr('Pengeluaran'),
                  amount: expense,
                  color: palette.expense,
                  delta: deltaLabel(expense, previousExpense),
                  hidden: hidden,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BalanceSplit extends StatelessWidget {
  const _BalanceSplit({
    required this.icon,
    required this.label,
    required this.amount,
    required this.color,
    required this.delta,
    required this.hidden,
  });

  final IconData icon;
  final String label;
  final int amount;
  final Color color;
  final String? delta;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: color),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: hidden
                      ? Text(
                          '$activeCurrencySymbol••••••',
                          style: text.titleMedium?.copyWith(
                            color: color,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        )
                      : RollingNumber(
                          value: amount,
                          format: formatRupiah,
                          style: text.titleMedium?.copyWith(
                            color: color,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                ),
              ),
              if (delta != null) ...[
                const SizedBox(width: AppSpacing.xs),
                AppPill(label: delta!, color: color),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Four shortcuts that wrap into two columns on narrow screens instead of
/// overflowing.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.md;
        final columns = constraints.maxWidth >= 560 ? 4 : 2;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              width: width,
              child: _QuickAction(
                label: tr('Pemasukan'),
                icon: Icons.south_west,
                color: palette.income,
                heroTag: 'quick-action-income',
                onTap: () => context.push('/transaction/new?kind=income'),
              ),
            ),
            SizedBox(
              width: width,
              child: _QuickAction(
                label: tr('Pengeluaran'),
                icon: Icons.north_east,
                color: palette.expense,
                heroTag: 'quick-action-expense',
                onTap: () => context.push('/transaction/new?kind=expense'),
              ),
            ),
            SizedBox(
              width: width,
              child: _QuickAction(
                label: tr('Transfer'),
                icon: Icons.swap_horiz,
                color: palette.primary,
                onTap: () => context.push('/transfer'),
              ),
            ),
            SizedBox(
              width: width,
              child: _QuickAction(
                label: tr('Nabung'),
                icon: Icons.savings_outlined,
                color: palette.warning,
                onTap: () async {
                  final saved = await showNabungSheet(context);
                  if (saved && context.mounted) {
                    showAppSnackBar(context, 'Dana tabungan ditambahkan.');
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.heroTag,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.sm,
      ),
      child: Column(
        children: [
          if (heroTag != null)
            Hero(
              tag: heroTag!,
              child: IdentityAvatar(icon: icon, color: color, size: 38),
            )
          else
            IdentityAvatar(icon: icon, color: color, size: 38),
          const SizedBox(height: AppSpacing.sm),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall?.copyWith(
              color: context.palette.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletMiniCard extends StatelessWidget {
  const _WalletMiniCard({
    required this.balance,
    required this.hidden,
    required this.onTap,
  });

  final WalletBalance balance;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final color = resolveIdentityColor(
      balance.wallet.colorValue,
      palette.primary,
    );
    return SizedBox(
      width: 196,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IdentityAvatar(
                  icon: resolveWalletIcon(
                    balance.wallet.iconKey,
                    balance.wallet.type.icon,
                  ),
                  color: color,
                  size: 32,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    balance.wallet.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium,
                  ),
                ),
              ],
            ),
            const Spacer(),
            hidden
                ? Text(
                    '$activeCurrencySymbol••••••',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge?.copyWith(
                      color: balance.balance < 0
                          ? palette.error
                          : palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )
                : RollingNumber(
                    value: balance.balance,
                    format: (value) =>
                        formatMoney(value, balance.wallet.currencyCode),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleLarge?.copyWith(
                      color: balance.balance < 0
                          ? palette.error
                          : palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
            const SizedBox(height: 2),
            AppPill(label: balance.wallet.type.label, color: color),
          ],
        ),
      ),
    );
  }
}

enum _TrendRange { weekly, monthly, yearly }

extension on _TrendRange {
  ReportPeriod get period => switch (this) {
    _TrendRange.weekly => ReportPeriod.weekly,
    _TrendRange.monthly => ReportPeriod.monthly,
    _TrendRange.yearly => ReportPeriod.yearly,
  };

  int get length => switch (this) {
    _TrendRange.weekly => 5,
    _TrendRange.monthly => 6,
    _TrendRange.yearly => 5,
  };
}

class _CashFlowCard extends ConsumerStatefulWidget {
  const _CashFlowCard();

  @override
  ConsumerState<_CashFlowCard> createState() => _CashFlowCardState();
}

class _CashFlowCardState extends ConsumerState<_CashFlowCard> {
  _TrendRange _range = _TrendRange.monthly;
  DateTime _anchor = DateTime.now();

  void _selectRange(_TrendRange range) {
    setState(() {
      _range = range;
      _anchor = DateTime.now();
    });
  }

  void _shift(int delta) {
    setState(() => _anchor = shiftReportAnchor(_range.period, _anchor, delta));
  }

  bool get _canGoForward {
    final next = reportRange(
      _range.period,
      shiftReportAnchor(_range.period, _anchor, 1),
    );
    return next.start.isBefore(DateTime.now());
  }

  Future<void> _pickAnchor() async {
    final picked = await pickReportAnchor(context, _range.period, _anchor);
    if (picked == null || !mounted) return;
    setState(() => _anchor = picked);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final transactions = ref.watch(transactionsProvider).value ?? const [];
    final period = _range.period;
    final slices = buildTrend(
      transactions: transactions,
      period: period,
      anchor: _anchor,
      length: _range.length,
      converter: ref.watch(amountConverterProvider),
    );
    final rangeLabel = reportRangeLabel(period, reportRange(period, _anchor));
    final hasData = slices.any((s) => s.income > 0 || s.expense > 0);
    final incomeTotal = slices.fold<int>(0, (sum, s) => sum + s.income);
    final expenseTotal = slices.fold<int>(0, (sum, s) => sum + s.expense);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Statistik Arus Kas'), style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(tr('Perbandingan masuk & keluar'), style: text.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _RangeToggle(range: _range, onChanged: _selectRange),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              IconButton(
                onPressed: () => _shift(-1),
                tooltip: tr('Periode sebelumnya'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Tooltip(
                  message: tr('Pilih periode grafik'),
                  child: Semantics(
                    button: true,
                    label: 'Periode grafik: $rangeLabel',
                    child: InkWell(
                      onTap: _pickAnchor,
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                          horizontal: AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_month_outlined,
                              size: 15,
                              color: palette.primary,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                rangeLabel,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodySmall?.copyWith(
                                  color: palette.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.expand_more,
                              size: 15,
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
                onPressed: _canGoForward ? () => _shift(1) : null,
                tooltip: tr('Periode berikutnya'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (!hasData)
            AppEmptyState(
              icon: Icons.bar_chart,
              title: tr('Belum ada data grafik'),
              message: tr('Grafik muncul setelah ada pemasukan atau pengeluaran.'),
              compact: true,
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _CashTotalBox(
                    label: tr('Pemasukan'),
                    amount: incomeTotal,
                    color: palette.income,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _CashTotalBox(
                    label: tr('Pengeluaran'),
                    amount: expenseTotal,
                    color: palette.expense,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            CashFlowBarChart(slices: slices, height: 150, showGrid: false),
            const SizedBox(height: AppSpacing.md),
            const CashFlowLegend(),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            tr(
              'Ketuk tanggal untuk melihat minggu, bulan, atau tahun lain, '
              'termasuk periode yang sudah lewat.',
            ),
            style: text.bodySmall?.copyWith(color: palette.textDisabled),
          ),
        ],
      ),
    );
  }
}

/// One side-by-side total above the cash flow chart.
class _CashTotalBox extends StatelessWidget {
  const _CashTotalBox({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final int amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(amount),
              style: text.titleMedium?.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.range, required this.onChanged});

  final _TrendRange range;
  final ValueChanged<_TrendRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    const labels = {
      _TrendRange.weekly: 'Minggu',
      _TrendRange.monthly: 'Bulan',
      _TrendRange.yearly: 'Tahun',
    };
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in _TrendRange.values)
            GestureDetector(
              onTap: () => onChanged(option),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: option == range
                      ? palette.primary.withValues(alpha: 0.18)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  labels[option]!,
                  style: text.labelSmall?.copyWith(
                    color: option == range
                        ? palette.primary
                        : palette.textSecondary,
                    fontWeight: option == range
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RecentTransactions extends ConsumerWidget {
  const _RecentTransactions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentTransactionsProvider);
    return recent.when(
      loading: () => const AppLoading(),
      error: (error, _) => AppErrorState(message: '$error'),
      data: (items) {
        if (items.isEmpty) {
          return AppCard(
            border: true,
            child: AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: tr('Belum ada transaksi'),
              message: tr('Transaksi terbaru akan muncul di sini.'),
              compact: true,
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
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                TransactionTile(
                  details: items[i],
                  onTagTap: (tag) => context.go(
                    '/transactions?tag=${Uri.encodeComponent(tag)}',
                  ),
                  onTap: () => showTransactionActionsSheet(
                    context,
                    ref,
                    items[i],
                    onTagTap: (tag) => context.go(
                      '/transactions?tag=${Uri.encodeComponent(tag)}',
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
