import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/motion_widgets.dart';
import 'transaction_detail_sheet.dart';
import '../../core/localization.dart';

enum _PeriodPreset { all, thisMonth, last7Days, custom }

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key, this.initialTag});

  /// Tag used as the first search query, for example after tapping a tag on
  /// another screen.
  final String? initialTag;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late final _searchController = TextEditingController(
    text: widget.initialTag ?? '',
  );
  Timer? _searchDebounce;
  late String _search = widget.initialTag ?? '';

  @override
  void didUpdateWidget(TransactionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tag = widget.initialTag;
    if (tag != null && tag != oldWidget.initialTag) {
      _searchDebounce?.cancel();
      _searchController.value = TextEditingValue(
        text: tag,
        selection: TextSelection.collapsed(offset: tag.length),
      );
      _search = tag;
    }
  }

  TransactionKind? _kind;
  int? _walletId;
  int? _categoryId;
  DateTime? _from;
  DateTime? _to;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Waits for typing to pause before querying the database again.
  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      if (_search.isNotEmpty) setState(() => _search = value);
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() => _search = value);
    });
  }

  int get _activeFilterCount {
    var count = 0;
    if (_walletId != null) count++;
    if (_categoryId != null) count++;
    if (_from != null || _to != null) count++;
    return count;
  }

  void _resetFilters() {
    setState(() {
      _walletId = null;
      _categoryId = null;
      _from = null;
      _to = null;
    });
  }

  /// Filters the list by a tag. The search field searches tags, so setting the
  /// text is enough.
  void _filterByTag(String tag) {
    _searchDebounce?.cancel();
    setState(() {
      _searchController.value = TextEditingValue(
        text: tag,
        selection: TextSelection.collapsed(offset: tag.length),
      );
      _search = tag;
    });
  }

  Future<void> _openFilterSheet() async {
    final result =
        await showModalBottomSheet<
          ({int? walletId, int? categoryId, DateTime? from, DateTime? to})
        >(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          constraints: context.sheetConstraints,
          builder: (sheetContext) => _FilterSheet(
            walletId: _walletId,
            categoryId: _categoryId,
            from: _from,
            to: _to,
          ),
        );
    if (result == null) return;
    setState(() {
      _walletId = result.walletId;
      _categoryId = result.categoryId;
      _from = result.from;
      _to = result.to;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final filter = TransactionFilter(
      kind: _kind,
      walletId: _walletId,
      categoryId: _categoryId,
      from: _from,
      to: _to,
      search: _search,
    );
    final transactions = filter.isEmpty
        ? ref.watch(transactionsProvider)
        : ref.watch(filteredTransactionsProvider(filter));

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Transaksi')),
        actions: [
          IconButton(
            tooltip: tr('Kelola kategori'),
            onPressed: () => context.push('/categories'),
            icon: const Icon(Icons.category_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-transactions',
        onPressed: () => context.push(
          '/transaction/new?kind=${_kind == TransactionKind.income ? 'income' : 'expense'}',
        ),
        icon: const Icon(Icons.add),
        label: Text(tr('Catat Transaksi')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.xs,
              AppSpacing.page,
              AppSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                _FilterButton(
                  count: _activeFilterCount,
                  onPressed: _openFilterSheet,
                ),
              ],
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              children: [
                _KindChip(
                  label: tr('Semua'),
                  selected: _kind == null,
                  onTap: () => setState(() => _kind = null),
                ),
                const SizedBox(width: AppSpacing.sm),
                _KindChip(
                  label: tr('Pemasukan'),
                  selected: _kind == TransactionKind.income,
                  onTap: () => setState(() => _kind = TransactionKind.income),
                ),
                const SizedBox(width: AppSpacing.sm),
                _KindChip(
                  label: tr('Pengeluaran'),
                  selected: _kind == TransactionKind.expense,
                  onTap: () => setState(() => _kind = TransactionKind.expense),
                ),
                const SizedBox(width: AppSpacing.sm),
                _KindChip(
                  label: tr('Dompet'),
                  selected: _walletId != null,
                  onTap: _openFilterSheet,
                ),
              ],
            ),
          ),
          if (_activeFilterCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.md,
                AppSpacing.page,
                0,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.filter_alt_outlined,
                    size: 16,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Filter aktif ($_activeFilterCount)',
                      style: text.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: _resetFilters,
                    child: Text(tr('Reset')),
                  ),
                ],
              ),
            ),
          Expanded(
            child: transactions.when(
              loading: () => const AppLoading(),
              error: (error, _) => AppErrorState(message: '$error'),
              data: (items) {
                if (items.isEmpty) {
                  final hasQuery = !filter.isEmpty;
                  return ListView(
                    padding: const EdgeInsets.only(top: AppSpacing.xxl),
                    children: [
                      AppEmptyState(
                        icon: hasQuery
                            ? Icons.search_off
                            : Icons.receipt_long_outlined,
                        title: hasQuery
                            ? 'Tidak ada transaksi yang cocok'
                            : 'Belum ada transaksi',
                        message: hasQuery
                            ? 'Coba ubah kata kunci atau filter yang digunakan.'
                            : 'Mulai catat pemasukan atau pengeluaran pertamamu.',
                        actionLabel: hasQuery
                            ? 'Reset filter'
                            : 'Tambah transaksi',
                        onAction: hasQuery
                            ? () {
                                _searchController.clear();
                                _resetFilters();
                                setState(() {});
                              }
                            : () =>
                                  context.push('/transaction/new?kind=expense'),
                      ),
                    ],
                  );
                }
                final groups = _groupByDay(items);
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.md,
                    AppSpacing.page,
                    96,
                  ),
                  itemCount: 1 + groups.length,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _ListSummaryCard(items: items),
                      );
                    }
                    final group = groups[index - 1];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _DayHeader(day: group.day, net: group.net),
                          AppCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            child: Column(
                              children: [
                                for (
                                  var i = 0;
                                  i < group.items.length;
                                  i++
                                ) ...[
                                  if (i > 0) const Divider(height: 1),
                                  TransactionTile(
                                    details: group.items[i],
                                    onTagTap: _filterByTag,
                                    onTap: () => showTransactionActionsSheet(
                                      context,
                                      ref,
                                      group.items[i],
                                      onTagTap: _filterByTag,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Items are newest first, so group them per day to build one card each.
  List<({DateTime day, List<TransactionDetails> items, int net})> _groupByDay(
    List<TransactionDetails> items,
  ) {
    DateTime? currentDay;
    final grouped =
        <({DateTime day, List<TransactionDetails> items, int net})>[];
    for (final item in items) {
      final date = item.entry.date;
      final day = DateTime(date.year, date.month, date.day);
      if (currentDay == null || day != currentDay) {
        currentDay = day;
        grouped.add((day: day, items: <TransactionDetails>[], net: 0));
      }
      final last = grouped.last;
      final delta = item.entry.kind == TransactionKind.income
          ? item.entry.amount
          : item.entry.kind == TransactionKind.expense
          ? -item.entry.amount
          : 0;
      last.items.add(item);
      grouped[grouped.length - 1] = (
        day: last.day,
        items: last.items,
        net: last.net + delta,
      );
    }
    return grouped;
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day, required this.net});

  final DateTime day;
  final int net;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final relative = formatRelativeDay(day);
    final showDate = relative == formatDate(day);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, AppSpacing.md, 0, AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    relative,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                if (!showDate) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      formatDate(day),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (net != 0) ...[
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                '${net > 0 ? '+' : '-'}${formatRupiah(net.abs())}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: net > 0 ? palette.income : palette.expense,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ListSummaryCard extends StatelessWidget {
  const _ListSummaryCard({required this.items});

  final List<TransactionDetails> items;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    var income = 0;
    var expense = 0;
    final months = <DateTime>{};
    for (final item in items) {
      final entry = item.entry;
      if (entry.kind == TransactionKind.income) income += entry.amount;
      if (entry.kind == TransactionKind.expense) expense += entry.amount;
      months.add(DateTime(entry.date.year, entry.date.month));
    }
    final label = months.length == 1
        ? formatMonthYear(months.first)
        : 'Ringkasan tampilan';

    Widget column(String title, int amount, Color color) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RollingNumber(
              value: amount,
              format: formatRupiah,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleLarge?.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: 16,
                color: palette.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(child: Text(label, style: text.titleMedium)),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: AppPill(
                  label: '${items.length} transaksi',
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: column('Pengeluaran', expense, palette.expense)),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: column('Pemasukan', income, palette.income)),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Badge(
      isLabelVisible: count > 0,
      label: Text('$count'),
      backgroundColor: palette.primary,
      child: IconButton.filledTonal(
        tooltip: tr('Filter transaksi'),
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: palette.surface,
          foregroundColor: palette.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.input),
          ),
          minimumSize: const Size(52, 52),
        ),
        icon: const Icon(Icons.tune),
      ),
    );
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      labelStyle: text.bodyMedium?.copyWith(
        color: selected ? palette.primary : palette.textSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
      selectedColor: palette.primary.withValues(alpha: 0.14),
      backgroundColor: palette.surface,
      side: BorderSide(color: selected ? palette.primary : palette.border),
      showCheckmark: false,
    );
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  const _FilterSheet({this.walletId, this.categoryId, this.from, this.to});

  final int? walletId;
  final int? categoryId;
  final DateTime? from;
  final DateTime? to;

  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late int? _walletId = widget.walletId;
  late int? _categoryId = widget.categoryId;
  late DateTime? _from = widget.from;
  late DateTime? _to = widget.to;
  late _PeriodPreset _preset = _detectPreset();

  _PeriodPreset _detectPreset() {
    final from = widget.from;
    final to = widget.to;
    if (from == null || to == null) return _PeriodPreset.all;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (from == DateTime(now.year, now.month, 1) && _isSameDay(to, today)) {
      return _PeriodPreset.thisMonth;
    }
    if (_isSameDay(to, today) && today.difference(from).inDays == 6) {
      return _PeriodPreset.last7Days;
    }
    return _PeriodPreset.custom;
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _selectPreset(_PeriodPreset preset) {
    final now = DateTime.now();
    setState(() {
      _preset = preset;
      switch (preset) {
        case _PeriodPreset.all:
          _from = null;
          _to = null;
        case _PeriodPreset.thisMonth:
          _from = DateTime(now.year, now.month, 1);
          _to = DateTime(now.year, now.month, now.day);
        case _PeriodPreset.last7Days:
          final today = DateTime(now.year, now.month, now.day);
          _from = today.subtract(const Duration(days: 6));
          _to = today;
        case _PeriodPreset.custom:
          break;
      }
    });
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: _from != null && _to != null
          ? DateTimeRange(start: _from!, end: _to!)
          : null,
    );
    if (picked != null) {
      setState(() {
        _preset = _PeriodPreset.custom;
        _from = picked.start;
        _to = picked.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final categories = (ref.watch(categoriesProvider).value ?? const [])
        .where((c) => !c.archived)
        .toList();
    final wallets = ref.watch(activeWalletsProvider).value ?? const [];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.xs,
          AppSpacing.page,
          AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr('Filter Transaksi'), style: text.titleLarge),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Periode'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  _presetChip('Semua', _PeriodPreset.all),
                  _presetChip('Bulan ini', _PeriodPreset.thisMonth),
                  _presetChip('7 hari', _PeriodPreset.last7Days),
                  _presetChip(
                    'Kustom',
                    _PeriodPreset.custom,
                    onTap: _pickRange,
                  ),
                ],
              ),
              if (_preset == _PeriodPreset.custom &&
                  _from != null &&
                  _to != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '${formatDate(_from!)} – ${formatDate(_to!)}',
                  style: text.bodySmall,
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Kategori'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: categories.any((c) => c.id == _categoryId)
                    ? _categoryId
                    : null,
                dropdownColor: palette.surfaceElevated,
                decoration: const InputDecoration(),
                hint: Text(tr('Semua kategori')),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(tr('Semua kategori')),
                  ),
                  ...categories.map(
                    (category) => DropdownMenuItem<int?>(
                      value: category.id,
                      child: Text(category.name),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => _categoryId = value),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Dompet'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int?>(
                isExpanded: true,
                initialValue: wallets.any((w) => w.id == _walletId)
                    ? _walletId
                    : null,
                dropdownColor: palette.surfaceElevated,
                decoration: const InputDecoration(),
                hint: Text(tr('Semua dompet')),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(tr('Semua dompet')),
                  ),
                  ...wallets.map(
                    (wallet) => DropdownMenuItem<int?>(
                      value: wallet.id,
                      child: Text(wallet.name),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => _walletId = value),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop((
                        walletId: null,
                        categoryId: null,
                        from: null,
                        to: null,
                      )),
                      child: Text(tr('Reset')),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop((
                        walletId: _walletId,
                        categoryId: _categoryId,
                        from: _from,
                        to: _to,
                      )),
                      child: Text(tr('Terapkan')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _presetChip(
    String label,
    _PeriodPreset preset, {
    VoidCallback? onTap,
  }) {
    final selected = _preset == preset;
    final palette = context.palette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: palette.primary.withValues(alpha: 0.14),
      side: BorderSide(color: selected ? palette.primary : palette.border),
      onSelected: (_) {
        if (onTap != null) {
          onTap();
        } else {
          _selectPreset(preset);
        }
      },
    );
  }
}
