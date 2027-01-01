import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/currencies.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/planning.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

Future<void> showSavingsGoalFormSheet(
  BuildContext context, {
  SavingsGoal? goal,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (_) => _SavingsGoalFormSheet(goal: goal),
  );
}

Future<void> showContributionSheet(BuildContext context, SavingsGoal goal) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (_) => _ContributionFormSheet(goal: goal),
  );
}

/// Quick "nabung" sheet: pick an active target and add money to it.
/// Returns true when a contribution was saved.
Future<bool> showNabungSheet(BuildContext context) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (_) => const _NabungSheet(),
  );
  return saved ?? false;
}

class _NabungSheet extends ConsumerStatefulWidget {
  const _NabungSheet();

  @override
  ConsumerState<_NabungSheet> createState() => _NabungSheetState();
}

class _NabungSheetState extends ConsumerState<_NabungSheet> {
  final _amountController = TextEditingController();
  int? _goalId;
  int? _walletId;
  DateTime _date = DateTime.now();
  String? _amountError;
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save(SavingsGoal goal) async {
    final amount = parseAmount(_amountController.text);
    setState(() {
      _amountError = amount <= 0 ? 'Nominal harus lebih dari nol.' : null;
    });
    if (_amountError != null) return;

    setState(() => _saving = true);
    try {
      await ref.read(databaseProvider).contributeToSavings(
        goalId: goal.id,
        amount: amount,
        date: _date,
        walletId: _walletId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menabung.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final goals =
        ref
            .watch(savingsProgressProvider)
            .value
            ?.where((item) => !item.goal.archived)
            .toList() ??
        const <SavingsProgress>[];

    SavingsProgress? selected;
    for (final item in goals) {
      if (item.goal.id == _goalId) selected = item;
    }
    if (selected == null && goals.isNotEmpty) selected = goals.first;
    final wallets = (ref.watch(activeWalletsProvider).value ?? const <Wallet>[])
        .where(
          (wallet) =>
              wallet.currencyCode ==
              (selected?.goal.currencyCode ?? wallet.currencyCode),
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
              Text(tr('Nabung'), style: text.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Pilih target tabungan, lalu masukkan nominalnya.',
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xl),
              if (goals.isEmpty) ...[
                AppEmptyState(
                  icon: Icons.savings_outlined,
                  title: tr('Belum ada target tabungan'),
                  message:
                      tr('Buat target dulu, misalnya dana darurat atau liburan.'),
                  actionLabel: tr('Buat target'),
                  onAction: () {
                    Navigator.of(context).pop(false);
                    showSavingsGoalFormSheet(context);
                  },
                  compact: true,
                ),
              ] else ...[
                Text(tr('Target'), style: text.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final item in goals)
                      ChoiceChip(
                        label: Text(item.goal.name),
                        selected: selected?.goal.id == item.goal.id,
                        showCheckmark: false,
                        onSelected: (_) => setState(() {
                          _goalId = item.goal.id;
                          _walletId = null;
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
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: tr('0'),
                    prefixText: currencyInfo(
                      selected?.goal.currencyCode ?? activeCurrencyCode,
                    ).symbol,
                    errorText: _amountError,
                  ),
                ),
                if (wallets.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Kurangi saldo dompet (opsional)',
                    style: text.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<int?>(
                    key: ValueKey(_walletId),
                    initialValue: wallets.any((w) => w.id == _walletId)
                        ? _walletId
                        : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      hintText: tr('Tidak mengurangi dompet'),
                    ),
                    items: [
                      DropdownMenuItem<int?>(
                        value: null,
                        child: Text(tr('Tidak mengurangi dompet')),
                      ),
                      for (final wallet in wallets)
                        DropdownMenuItem<int?>(
                          value: wallet.id,
                          child: Text(wallet.name),
                        ),
                    ],
                    onChanged: (value) => setState(() => _walletId = value),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text(tr('Tanggal'), style: text.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(formatDate(_date)),
                ),
                const SizedBox(height: AppSpacing.xxl),
                FilledButton(
                  onPressed: _saving || selected == null
                      ? null
                      : () => _save(selected!.goal),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(tr('Simpan')),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _walletId == null
                      ? 'Dana hanya menambah progres target. Pilih dompet agar saldonya ikut berkurang.'
                      : 'Nominal dipindahkan dari dompet ke dompet "Tabungan Target" sebagai transfer.',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: palette.textDisabled),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SavingsGoalFormSheet extends ConsumerStatefulWidget {
  const _SavingsGoalFormSheet({this.goal});

  final SavingsGoal? goal;

  @override
  ConsumerState<_SavingsGoalFormSheet> createState() =>
      _SavingsGoalFormSheetState();
}

class _SavingsGoalFormSheetState extends ConsumerState<_SavingsGoalFormSheet> {
  late final _nameController = TextEditingController(
    text: widget.goal?.name ?? '',
  );
  late final _targetController = TextEditingController(
    text: widget.goal == null
        ? ''
        : formatAmountInput(widget.goal!.targetAmount),
  );
  late final _initialController = TextEditingController(
    text: widget.goal == null
        ? ''
        : formatAmountInput(widget.goal!.initialAmount),
  );
  late final _noteController = TextEditingController(
    text: widget.goal?.note ?? '',
  );
  late String _currencyCode =
      widget.goal?.currencyCode ?? ref.read(primaryCurrencyProvider);
  late DateTime? _deadline = widget.goal?.deadline;

  String? _nameError;
  String? _targetError;
  String? _initialError;
  bool _saving = false;

  bool get _isEditing => widget.goal != null;

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    _initialController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now.add(const Duration(days: 30)),
      firstDate: now,
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _deadline = picked);
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final target = parseAmount(_targetController.text);
    final initial = parseAmount(_initialController.text);
    setState(() {
      _nameError = name.isEmpty ? 'Nama target wajib diisi.' : null;
      _targetError = target <= 0
          ? 'Nominal target harus lebih dari nol.'
          : null;
      _initialError = initial < 0
          ? 'Nominal awal tidak boleh negatif.'
          : (initial > target
                ? 'Nominal awal tidak boleh melebihi target.'
                : null);
    });
    if (_nameError != null || _targetError != null || _initialError != null) {
      return;
    }

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      if (_isEditing) {
        await db.updateSavingsGoal(
          widget.goal!.copyWith(
            name: name,
            targetAmount: target,
            initialAmount: initial,
            currencyCode: _currencyCode,
            deadline: Value(_deadline),
            note: _noteController.text.trim(),
          ),
        );
      } else {
        await db.createSavingsGoal(
          SavingsGoalsCompanion.insert(
            name: name,
            targetAmount: target,
            initialAmount: Value(initial),
            currencyCode: Value(_currencyCode),
            deadline: Value(_deadline),
            note: Value(_noteController.text.trim()),
          ),
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Target diperbarui.' : 'Target tabungan dibuat.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan target.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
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
                _isEditing ? 'Edit Target Tabungan' : 'Target Tabungan Baru',
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Nama target'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 80,
                decoration: InputDecoration(
                  hintText: tr('Contoh: Dana darurat'),
                  errorText: _nameError,
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Nominal target'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _targetController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: currencyInfo(_currencyCode).symbol,
                  errorText: _targetError,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Sudah terkumpul (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _initialController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: currencyInfo(_currencyCode).symbol,
                  errorText: _initialError,
                  helperText: tr('Bukan pemasukan; hanya progres awal target.'),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              CurrencyDropdown(
                value: _currencyCode,
                onChanged: (code) => setState(() => _currencyCode = code),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Tenggat waktu (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDeadline,
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(
                        _deadline == null
                            ? 'Tanpa tenggat'
                            : formatDate(_deadline!),
                      ),
                    ),
                  ),
                  if (_deadline != null) ...[
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      tooltip: tr('Hapus tenggat'),
                      onPressed: () => setState(() => _deadline = null),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Catatan (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _noteController,
                maxLength: 120,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr('Contoh: 6 bulan pengeluaran'),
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
                    : Text(_isEditing ? 'Simpan Perubahan' : 'Buat Target'),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Kontribusi tidak dicatat sebagai pemasukan baru karena uang hanya dipindahkan dari dompet yang sudah dimiliki.',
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

class _ContributionFormSheet extends ConsumerStatefulWidget {
  const _ContributionFormSheet({required this.goal});

  final SavingsGoal goal;

  @override
  ConsumerState<_ContributionFormSheet> createState() =>
      _ContributionFormSheetState();
}

class _ContributionFormSheetState
    extends ConsumerState<_ContributionFormSheet> {
  final _amountController = TextEditingController();
  int? _walletId;
  DateTime _date = DateTime.now();
  String? _amountError;
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final amount = parseAmount(_amountController.text);
    setState(() {
      _amountError = amount <= 0 ? 'Nominal harus lebih dari nol.' : null;
    });
    if (_amountError != null) return;

    setState(() => _saving = true);
    try {
      await ref.read(databaseProvider).contributeToSavings(
        goalId: widget.goal.id,
        amount: amount,
        date: _date,
        walletId: _walletId,
      );
      if (!mounted) return;
      showAppSnackBar(context, 'Kontribusi ditambahkan.');
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menambah kontribusi.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final wallets = (ref.watch(activeWalletsProvider).value ?? const <Wallet>[])
        .where((wallet) => wallet.currencyCode == widget.goal.currencyCode)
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
              Text(tr('Tambah Dana'), style: text.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(widget.goal.name, style: text.bodyMedium),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Nominal'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                autofocus: true,
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: currencyInfo(widget.goal.currencyCode).symbol,
                  errorText: _amountError,
                ),
              ),
              if (wallets.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Kurangi saldo dompet (opsional)',
                  style: text.labelLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<int?>(
                  key: ValueKey(_walletId),
                  initialValue: wallets.any((w) => w.id == _walletId)
                      ? _walletId
                      : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    hintText: tr('Tidak mengurangi dompet'),
                  ),
                  items: [
                    DropdownMenuItem<int?>(
                      value: null,
                      child: Text(tr('Tidak mengurangi dompet')),
                    ),
                    for (final wallet in wallets)
                      DropdownMenuItem<int?>(
                        value: wallet.id,
                        child: Text(wallet.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _walletId = value),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Tanggal'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(formatDate(_date)),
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
                    : Text(tr('Simpan Kontribusi')),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _walletId == null
                    ? 'Kontribusi hanya menambah progres target. Pilih dompet agar saldonya ikut berkurang.'
                    : 'Nominal dipindahkan dari dompet ke dompet "Tabungan Target" sebagai transfer.',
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
