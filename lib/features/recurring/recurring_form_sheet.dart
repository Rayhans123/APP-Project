import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/recurring.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

Future<void> showRecurringFormSheet(
  BuildContext context, {
  RecurringTransaction? rule,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (_) => _RecurringFormSheet(rule: rule),
  );
}

class _RecurringFormSheet extends ConsumerStatefulWidget {
  const _RecurringFormSheet({this.rule});

  final RecurringTransaction? rule;

  @override
  ConsumerState<_RecurringFormSheet> createState() =>
      _RecurringFormSheetState();
}

class _RecurringFormSheetState extends ConsumerState<_RecurringFormSheet> {
  late final _amountController = TextEditingController(
    text: widget.rule == null ? '' : formatAmountInput(widget.rule!.amount),
  );
  late final _noteController = TextEditingController(
    text: widget.rule?.note ?? '',
  );
  late TransactionKind _kind = widget.rule?.kind ?? TransactionKind.expense;
  late int? _categoryId = widget.rule?.categoryId;
  late int? _walletId = widget.rule?.walletId;
  late RecurrenceFrequency _frequency =
      widget.rule?.frequency ?? RecurrenceFrequency.monthly;
  late DateTime _startDate = widget.rule?.startDate ?? DateTime.now();
  late DateTime? _endDate = widget.rule?.endDate;

  String? _amountError;
  String? _categoryError;
  String? _walletError;
  String? _dateError;
  bool _saving = false;

  bool get _isEditing => widget.rule != null;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool end}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: end ? (_endDate ?? _startDate) : _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (end) {
        _endDate = picked;
      } else {
        _startDate = picked;
      }
    });
  }

  Future<void> _save() async {
    final amount = parseAmount(_amountController.text);
    setState(() {
      _amountError = amount <= 0 ? 'Nominal harus lebih dari nol.' : null;
      _categoryError = _categoryId == null ? 'Pilih kategori.' : null;
      _walletError = _walletId == null ? 'Pilih dompet.' : null;
      _dateError = _endDate != null && _endDate!.isBefore(_startDate)
          ? 'Tanggal akhir tidak boleh sebelum tanggal mulai.'
          : null;
    });
    if (_amountError != null ||
        _categoryError != null ||
        _walletError != null ||
        _dateError != null) {
      return;
    }

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      if (_isEditing) {
        final current = widget.rule!;
        await db.updateRecurring(
          current.copyWith(
            kind: _kind,
            amount: amount,
            walletId: _walletId,
            categoryId: Value(_categoryId),
            note: _noteController.text.trim(),
            frequency: _frequency,
            startDate: _startDate,
            nextDueDate: current.nextDueDate.isBefore(_startDate)
                ? _startDate
                : current.nextDueDate,
            endDate: Value(_endDate),
          ),
        );
      } else {
        await db.createRecurring(
          RecurringTransactionsCompanion.insert(
            kind: _kind,
            amount: amount,
            walletId: _walletId!,
            categoryId: Value(_categoryId),
            note: Value(_noteController.text.trim()),
            frequency: _frequency,
            startDate: _startDate,
            nextDueDate: _startDate,
            endDate: Value(_endDate),
          ),
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Jadwal diperbarui.' : 'Jadwal berulang dibuat.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan jadwal.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final categories = (ref.watch(categoriesProvider).value ?? const [])
        .where(
          (category) =>
              category.kind == _kind &&
              (!category.archived || category.id == _categoryId),
        )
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
              Text(
                _isEditing ? 'Edit Jadwal Berulang' : 'Jadwal Berulang Baru',
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Jenis transaksi'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final kind in const [
                    TransactionKind.income,
                    TransactionKind.expense,
                  ])
                    ChoiceChip(
                      label: Text(kind.label),
                      selected: _kind == kind,
                      showCheckmark: false,
                      selectedColor: palette.primary.withValues(alpha: 0.14),
                      side: BorderSide(
                        color: _kind == kind ? palette.primary : palette.border,
                      ),
                      onSelected: (_) => setState(() {
                        _kind = kind;
                        _categoryId = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Nominal'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: 'Rp ',
                  errorText: _amountError,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Kategori'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: categories.any((c) => c.id == _categoryId)
                    ? _categoryId
                    : null,
                dropdownColor: palette.surfaceElevated,
                decoration: InputDecoration(
                  hintText: tr('Pilih kategori'),
                  errorText: _categoryError,
                  prefixIcon: Icon(
                    resolveCategoryIcon(
                      categories
                          .where((c) => c.id == _categoryId)
                          .firstOrNull
                          ?.iconKey,
                    ),
                    color: palette.textSecondary,
                  ),
                ),
                items: [
                  for (final category in categories)
                    DropdownMenuItem<int>(
                      value: category.id,
                      child: Text(category.name),
                    ),
                ],
                onChanged: (value) => setState(() => _categoryId = value),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Dompet'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: wallets.any((w) => w.id == _walletId)
                    ? _walletId
                    : null,
                dropdownColor: palette.surfaceElevated,
                decoration: InputDecoration(
                  hintText: tr('Pilih dompet'),
                  errorText: _walletError,
                  prefixIcon: Icon(
                    wallets
                            .where((w) => w.id == _walletId)
                            .firstOrNull
                            ?.type
                            .icon ??
                        Icons.account_balance_wallet_outlined,
                    color: palette.textSecondary,
                  ),
                ),
                items: [
                  for (final wallet in wallets)
                    DropdownMenuItem<int>(
                      value: wallet.id,
                      child: Text(wallet.name),
                    ),
                ],
                onChanged: (value) => setState(() => _walletId = value),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Frekuensi'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: RecurrenceFrequency.values.map((frequency) {
                  final selected = _frequency == frequency;
                  return ChoiceChip(
                    label: Text(frequency.label),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: palette.primary.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: selected ? palette.primary : palette.border,
                    ),
                    onSelected: (_) => setState(() => _frequency = frequency),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Tanggal mulai'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => _pickDate(end: false),
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(formatDate(_startDate)),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Tanggal akhir (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(end: true),
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(
                        _endDate == null
                            ? 'Tanpa batas'
                            : formatDate(_endDate!),
                      ),
                    ),
                  ),
                  if (_endDate != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      tooltip: tr('Hapus tanggal akhir'),
                      onPressed: () => setState(() => _endDate = null),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ],
              ),
              if (_dateError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _dateError!,
                  style: text.bodySmall?.copyWith(color: palette.error),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Catatan (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _noteController,
                maxLength: 120,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr('Contoh: langganan bulanan'),
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(_isEditing ? 'Simpan Perubahan' : 'Buat Jadwal'),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Transaksi tidak dibuat otomatis. Kamu akan diminta konfirmasi '
                'saat jadwal jatuh tempo.',
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(color: palette.textDisabled),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
