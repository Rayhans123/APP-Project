import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/currencies.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/investments.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

class InvestmentsScreen extends ConsumerWidget {
  const InvestmentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final investmentsAsync = ref.watch(allInvestmentsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Investasi'))),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-investments',
        onPressed: () => _showForm(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Tambah')),
      ),
      body: investmentsAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (items) {
          final active = items.where((i) => !i.archived).toList();
          final archived = items.where((i) => i.archived).toList();
          final summary = summarizeInvestments(
            active,
            converter: ref.watch(amountConverterProvider),
          );

          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.only(top: AppSpacing.xxxl),
              children: [
                AppEmptyState(
                  icon: Icons.trending_up,
                  title: tr('Belum ada investasi'),
                  message:
                      'Catat saham, reksa dana, emas, atau aset lain untuk '
                      'melihat nilai dan keuntungannya.',
                  actionLabel: tr('Tambah investasi'),
                  onAction: () => _showForm(context),
                ),
              ],
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              96,
            ),
            children: [
              _InvestmentSummaryCard(summary: summary),
              const SizedBox(height: AppSpacing.lg),
              if (active.isEmpty)
                AppCard(
                  border: true,
                  child: AppEmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: tr('Tidak ada investasi aktif'),
                    message: tr('Tambahkan aset baru atau pulihkan arsip.'),
                    compact: true,
                  ),
                )
              else
                for (final item in active)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _InvestmentCard(
                      item: InvestmentProgress(item),
                      onEdit: () => _showForm(context, investment: item),
                      onArchive: () => _archive(context, ref, item),
                    ),
                  ),
              if (archived.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                SectionHeader(title: 'Diarsipkan (${archived.length})'),
                for (final item in archived)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Opacity(
                      opacity: 0.65,
                      child: _InvestmentCard(
                        item: InvestmentProgress(item),
                        onEdit: () => _showForm(context, investment: item),
                        onArchive: () => _restore(context, ref, item),
                        restoreLabel: true,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                border: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Keuntungan dihitung dari nilai sekarang dikurangi '
                        'modal. Nilai dalam mata uang utama '
                        '($activeCurrencyCode).',
                        style: text.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showForm(BuildContext context, {Investment? investment}) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: context.sheetConstraints,
      builder: (_) => _InvestmentFormSheet(investment: investment),
    );
  }

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref,
    Investment investment,
  ) async {
    await ref.read(databaseProvider).setInvestmentArchived(investment.id, true);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Investasi diarsipkan.');
  }

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    Investment investment,
  ) async {
    await ref
        .read(databaseProvider)
        .setInvestmentArchived(investment.id, false);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Investasi dipulihkan.');
  }
}

class _InvestmentSummaryCard extends StatelessWidget {
  const _InvestmentSummaryCard({required this.summary});

  final InvestmentSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final gainColor = summary.isGain ? palette.income : palette.expense;
    final sign = summary.isGain ? '+' : '-';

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
          Text(tr('Nilai Portofolio'), style: text.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(summary.totalValue),
              style: text.displayLarge?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              AppPill(
                label:
                    '$sign${summary.returnPercent.abs()}%',
                color: gainColor,
                icon: summary.isGain
                    ? Icons.trending_up
                    : Icons.trending_down,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  '$sign${formatRupiah(summary.gain.abs())} dari modal '
                  '${formatRupiah(summary.totalInvested)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InvestmentCard extends StatelessWidget {
  const _InvestmentCard({
    required this.item,
    required this.onEdit,
    required this.onArchive,
    this.restoreLabel = false,
  });

  final InvestmentProgress item;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final bool restoreLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final investment = item.investment;
    final accent = item.isGain ? palette.income : palette.expense;

    return AppCard(
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IdentityAvatar(
                icon: investment.type.icon,
                color: palette.primary,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      investment.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    AppPill(
                      label: investment.type.label,
                      color: palette.primary,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: tr('Opsi investasi'),
                icon: Icon(Icons.more_vert, color: palette.textSecondary),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'archive') onArchive();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.edit_outlined, size: 20),
                      title: Text(tr('Edit')),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: 'archive',
                    child: ListTile(
                      leading: Icon(
                        restoreLabel
                            ? Icons.unarchive_outlined
                            : Icons.archive_outlined,
                        size: 20,
                      ),
                      title: Text(restoreLabel ? 'Pulihkan' : 'Arsipkan'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Nilai sekarang'), style: text.bodySmall),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatMoney(item.currentValue, item.investment.currencyCode),
                        style: text.titleLarge?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(tr('Modal'), style: text.bodySmall),
                  const SizedBox(height: 2),
                  Text(formatMoney(item.invested, item.investment.currencyCode), style: text.bodyMedium),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                item.isGain ? Icons.trending_up : Icons.trending_down,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '${item.isGain ? '+' : '-'}${formatMoney(item.gain.abs(), item.investment.currencyCode)} '
                '(${item.isGain ? '+' : '-'}${item.returnPercent.abs()}%)',
                style: text.bodySmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (investment.note.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              investment.note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: palette.textDisabled),
            ),
          ],
        ],
      ),
    );
  }
}

class _InvestmentFormSheet extends ConsumerStatefulWidget {
  const _InvestmentFormSheet({this.investment});

  final Investment? investment;

  @override
  ConsumerState<_InvestmentFormSheet> createState() =>
      _InvestmentFormSheetState();
}

class _InvestmentFormSheetState extends ConsumerState<_InvestmentFormSheet> {
  late final _nameController = TextEditingController(
    text: widget.investment?.name ?? '',
  );
  late final _investedController = TextEditingController(
    text: widget.investment == null
        ? ''
        : formatAmountInput(widget.investment!.investedAmount),
  );
  late final _valueController = TextEditingController(
    text: widget.investment == null
        ? ''
        : formatAmountInput(widget.investment!.currentValue),
  );
  late final _noteController = TextEditingController(
    text: widget.investment?.note ?? '',
  );
  late InvestmentType _type = widget.investment?.type ?? InvestmentType.stock;
  late String _currencyCode =
      widget.investment?.currencyCode ?? ref.read(primaryCurrencyProvider);
  String? _nameError;
  String? _investedError;
  String? _valueError;
  bool _saving = false;

  bool get _isEditing => widget.investment != null;

  @override
  void dispose() {
    _nameController.dispose();
    _investedController.dispose();
    _valueController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final invested = parseAmount(_investedController.text);
    final value = parseAmount(_valueController.text);
    setState(() {
      _nameError = name.isEmpty ? 'Nama wajib diisi.' : null;
      _investedError = invested > 0 ? null : 'Modal harus lebih dari nol.';
      _valueError = value >= 0 ? null : 'Nilai tidak boleh negatif.';
    });
    if (_nameError != null || _investedError != null || _valueError != null) {
      return;
    }

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      if (_isEditing) {
        await db.updateInvestment(
          widget.investment!.copyWith(
            name: name,
            type: _type,
            investedAmount: invested,
            currentValue: value,
            currencyCode: _currencyCode,
            note: _noteController.text.trim(),
          ),
        );
      } else {
        await db.createInvestment(
          InvestmentsCompanion.insert(
            name: name,
            type: _type,
            investedAmount: invested,
            currentValue: value,
            currencyCode: Value(_currencyCode),
            note: Value(_noteController.text.trim()),
          ),
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Investasi diperbarui.' : 'Investasi ditambahkan.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan investasi.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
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
              Text(
                _isEditing ? 'Edit Investasi' : 'Tambah Investasi',
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Nama investasi'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _nameController,
                maxLength: 80,
                decoration: InputDecoration(
                  hintText: tr('Contoh: Reksa Dana Pasar Uang'),
                  errorText: _nameError,
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Jenis investasi'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final type in InvestmentType.values)
                    ChoiceChip(
                      selected: _type == type,
                      showCheckmark: false,
                      avatar: Icon(type.icon, size: 18),
                      label: Text(type.label),
                      onSelected: (_) => setState(() => _type = type),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Modal awal'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _investedController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: currencyInfo(_currencyCode).symbol,
                  errorText: _investedError,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Nilai sekarang'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _valueController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: currencyInfo(_currencyCode).symbol,
                  errorText: _valueError,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              CurrencyDropdown(
                value: _currencyCode,
                onChanged: (code) => setState(() => _currencyCode = code),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Catatan (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _noteController,
                maxLines: 2,
                maxLength: 200,
                decoration: const InputDecoration(counterText: ''),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Menyimpan…' : 'Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
