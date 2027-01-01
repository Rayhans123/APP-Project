import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../core/currencies.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/planning.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

Future<void> showBudgetFormSheet(BuildContext context, {Budget? budget}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (_) => _BudgetFormSheet(budget: budget),
  );
}

class _BudgetFormSheet extends ConsumerStatefulWidget {
  const _BudgetFormSheet({this.budget});

  final Budget? budget;

  @override
  ConsumerState<_BudgetFormSheet> createState() => _BudgetFormSheetState();
}

class _BudgetFormSheetState extends ConsumerState<_BudgetFormSheet> {
  late final _amountController = TextEditingController(
    text: widget.budget == null ? '' : formatAmountInput(widget.budget!.amount),
  );
  late final _tagController = TextEditingController(
    text: widget.budget?.tag ?? '',
  );
  late int? _categoryId = widget.budget?.categoryId;
  late BudgetPeriod _period = widget.budget?.period ?? BudgetPeriod.monthly;
  late DateTime _startDate =
      widget.budget?.startDate ??
      DateTime(DateTime.now().year, DateTime.now().month, 1);
  late DateTime? _endDate = widget.budget?.endDate;
  late String _currencyCode =
      widget.budget?.currencyCode ?? ref.read(primaryCurrencyProvider);
  late bool _rollover = widget.budget?.rollover ?? false;

  String? _categoryError;
  String? _amountError;
  String? _tagError;
  String? _dateError;
  bool _saving = false;

  bool get _isEditing => widget.budget != null;

  @override
  void dispose() {
    _amountController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate,
      firstDate: _startDate,
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _endDate = picked);
  }

  Future<void> _save() async {
    final amount = parseAmount(_amountController.text);
    final tag = _tagController.text.trim();
    setState(() {
      _categoryError = _categoryId == null
          ? 'Pilih kategori pengeluaran.'
          : null;
      _amountError = amount <= 0
          ? 'Batas anggaran harus lebih dari nol.'
          : null;
      _tagError = tag.contains(',') ? 'Satu tag saja, tanpa koma.' : null;
      _dateError = _endDate != null && _endDate!.isBefore(_startDate)
          ? 'Tanggal akhir tidak boleh sebelum tanggal mulai.'
          : null;
    });
    if (_categoryError != null ||
        _amountError != null ||
        _tagError != null ||
        _dateError != null) {
      return;
    }

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      if (_isEditing) {
        await db.updateBudget(
          widget.budget!.copyWith(
            categoryId: _categoryId,
            amount: amount,
            currencyCode: _currencyCode,
            rollover: _rollover,
            period: _period,
            startDate: _startDate,
            endDate: Value(_endDate),
            tag: tag,
          ),
        );
      } else {
        await db.createBudget(
          BudgetsCompanion.insert(
            categoryId: _categoryId!,
            amount: amount,
            currencyCode: Value(_currencyCode),
            rollover: Value(_rollover),
            period: _period,
            startDate: _startDate,
            endDate: Value(_endDate),
            tag: Value(tag),
          ),
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Anggaran diperbarui.' : 'Anggaran dibuat.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan anggaran.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final categories = (ref.watch(categoriesProvider).value ?? const [])
        .where(
          (category) =>
              category.kind == TransactionKind.expense &&
              (!category.archived || category.id == _categoryId),
        )
        .toList();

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
                _isEditing ? 'Edit Anggaran' : 'Tambah Anggaran',
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Kategori pengeluaran'), style: text.labelLarge),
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
              Text(tr('Batas anggaran'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: currencyInfo(_currencyCode).symbol,
                  errorText: _amountError,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              CurrencyDropdown(
                value: _currencyCode,
                onChanged: (code) => setState(() => _currencyCode = code),
              ),
              const SizedBox(height: AppSpacing.lg),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('Bawa sisa ke periode berikutnya')),
                subtitle: const Text(
                  'Sisa anggaran periode lalu menambah batas periode ini.',
                ),
                value: _rollover,
                onChanged: (value) => setState(() => _rollover = value),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Batasi ke tag (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _tagController,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: tr('mis. jajan'),
                  prefixIcon: Icon(Icons.tag, color: palette.textSecondary),
                  errorText: _tagError,
                  helperText: tr('Kosongkan untuk menghitung semua transaksi kategori ini.'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Periode'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: BudgetPeriod.values.map((period) {
                  final selected = _period == period;
                  return ChoiceChip(
                    label: Text(period.label),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: palette.primary.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: selected ? palette.primary : palette.border,
                    ),
                    onSelected: (_) => setState(() => _period = period),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Tanggal mulai'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _pickStartDate,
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
                      onPressed: _pickEndDate,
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
                    : Text(_isEditing ? 'Simpan Perubahan' : 'Buat Anggaran'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
