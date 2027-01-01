import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/currencies.dart';
import '../../core/db/database.dart';
import '../../core/debts.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

enum _DebtFilter { all, receivable, payable, settled }

class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  _DebtFilter _filter = _DebtFilter.all;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final progressAsync = ref.watch(debtProgressProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Hutang & Piutang'))),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-debts',
        onPressed: () => _showDebtForm(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Tambah')),
      ),
      body: progressAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (items) {
          final summary = summarizeDebts(
            items,
            converter: ref.watch(amountConverterProvider),
          );
          final visible = items.where((item) {
            return switch (_filter) {
              _DebtFilter.all => true,
              _DebtFilter.receivable => item.debt.kind == DebtKind.receivable,
              _DebtFilter.payable => item.debt.kind == DebtKind.payable,
              _DebtFilter.settled => item.settled,
            };
          }).toList();

          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.only(top: AppSpacing.xxxl),
              children: [
                AppEmptyState(
                  icon: Icons.handshake_outlined,
                  title: tr('Belum ada hutang atau piutang'),
                  message:
                      'Catat uang yang kamu pinjam atau pinjamkan agar sisa '
                      'kewajibannya mudah dipantau.',
                  actionLabel: tr('Tambah catatan'),
                  onAction: () => _showDebtForm(context),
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
              _DebtSummaryCard(summary: summary),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _FilterChip(
                      label: tr('Semua'),
                      selected: _filter == _DebtFilter.all,
                      onTap: () => setState(() => _filter = _DebtFilter.all),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _FilterChip(
                      label: tr('Piutang'),
                      selected: _filter == _DebtFilter.receivable,
                      onTap: () =>
                          setState(() => _filter = _DebtFilter.receivable),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _FilterChip(
                      label: tr('Hutang'),
                      selected: _filter == _DebtFilter.payable,
                      onTap: () =>
                          setState(() => _filter = _DebtFilter.payable),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _FilterChip(
                      label: tr('Lunas'),
                      selected: _filter == _DebtFilter.settled,
                      onTap: () => setState(() => _filter = _DebtFilter.settled),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (visible.isEmpty)
                AppCard(
                  border: true,
                  child: AppEmptyState(
                    icon: Icons.filter_alt_off_outlined,
                    title: tr('Tidak ada data'),
                    message: tr('Coba pilih filter lain.'),
                    compact: true,
                  ),
                )
              else
                for (final item in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _DebtCard(
                      item: item,
                      onPay: () => _showPaymentForm(context, item),
                      onEdit: () => _showDebtForm(context, debt: item.debt),
                      onPayments: () => _showPaymentHistory(context, item),
                      onDelete: item.settled
                          ? () => _deleteDebt(context, item.debt)
                          : null,
                    ),
                  ),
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
                        'Sisa hutang atau piutang dihitung dari nominal awal '
                        'dikurangi semua pembayaran yang dicatat.',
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

  Future<void> _showDebtForm(BuildContext context, {Debt? debt}) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: context.sheetConstraints,
      builder: (_) => _DebtFormSheet(debt: debt),
    );
  }

  Future<void> _showPaymentForm(BuildContext context, DebtProgress item) async {
    if (item.settled) {
      showAppSnackBar(context, 'Catatan ini sudah lunas.', error: true);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: context.sheetConstraints,
      builder: (_) => _PaymentFormSheet(progress: item),
    );
  }

  Future<void> _showPaymentHistory(BuildContext context, DebtProgress item) async {
    final payments = ref.read(debtPaymentsProvider).value ?? const <DebtPayment>[];
    final own = payments.where((p) => p.debtId == item.debt.id).toList();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: context.sheetConstraints,
      builder: (sheetContext) => SafeArea(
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
              Text(tr('Riwayat Pembayaran'), style: Theme.of(sheetContext).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(item.debt.name, style: Theme.of(sheetContext).textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.md),
              if (own.isEmpty)
                AppEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: tr('Belum ada pembayaran'),
                  message: tr('Pembayaran yang dicatat akan muncul di sini.'),
                  compact: true,
                )
              else
                for (final payment in own)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.payments_outlined),
                    title: Text(formatMoney(payment.amount, item.debt.currencyCode)),
                    subtitle: Text(
                      payment.note.trim().isEmpty
                          ? formatDate(payment.date)
                          : '${formatDate(payment.date)} · ${payment.note}',
                    ),
                    trailing: IconButton(
                      tooltip: tr('Hapus pembayaran'),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await ref
                            .read(databaseProvider)
                            .deleteDebtPayment(payment.id);
                        if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                      },
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteDebt(BuildContext context, Debt debt) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Hapus catatan?'),
      message:
          'Catatan "${debt.name}" dan semua riwayat pembayarannya akan dihapus.',
    );
    if (!ok) return;
    await ref.read(databaseProvider).deleteDebt(debt.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Catatan dihapus.');
  }
}

class _DebtSummaryCard extends StatelessWidget {
  const _DebtSummaryCard({required this.summary});

  final DebtSummary summary;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    Widget column(String label, int amount, Color color) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(amount),
              style: text.titleLarge?.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );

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
              Expanded(child: Text(tr('Ringkasan'), style: text.titleMedium)),
              if (summary.overdueCount > 0)
                AppPill(
                  label: '${summary.overdueCount} jatuh tempo',
                  color: palette.error,
                  icon: Icons.warning_amber_outlined,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              column('Total Piutang', summary.receivable, palette.income),
              const SizedBox(width: AppSpacing.md),
              column('Total Hutang', summary.payable, palette.expense),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: palette.divider),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Text(tr('Selisih bersih'), style: text.bodySmall),
              const Spacer(),
              Text(
                formatSignedAmount(summary.net, isIncome: summary.net >= 0),
                style: text.titleMedium?.copyWith(
                  color: summary.net >= 0 ? palette.income : palette.expense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.item,
    required this.onPay,
    required this.onEdit,
    required this.onPayments,
    this.onDelete,
  });

  final DebtProgress item;
  final VoidCallback onPay;
  final VoidCallback onEdit;
  final VoidCallback onPayments;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final debt = item.debt;
    final isReceivable = debt.kind == DebtKind.receivable;
    final accent = item.settled
        ? palette.income
        : isReceivable
        ? palette.primary
        : palette.expense;

    return AppCard(
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IdentityAvatar(
                icon: isReceivable ? Icons.call_received : Icons.call_made,
                color: accent,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        AppPill(label: debt.kind.label, color: accent),
                        const SizedBox(width: AppSpacing.xs),
                        if (item.settled)
                          AppPill(label: tr('Lunas'), color: palette.income)
                        else if (item.overdue)
                          AppPill(
                            label: 'Terlambat ${item.daysOverdue} hari',
                            color: palette.error,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: tr('Opsi catatan'),
                icon: Icon(Icons.more_vert, color: palette.textSecondary),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'payments') onPayments();
                  if (value == 'delete') onDelete?.call();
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
                    value: 'payments',
                    child: ListTile(
                      leading: Icon(Icons.history, size: 20),
                      title: Text(tr('Riwayat pembayaran')),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  if (onDelete != null)
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline, size: 20),
                        title: Text(tr('Hapus')),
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
                    Text(
                      item.settled ? 'Sudah lunas' : 'Sisa',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatMoney(item.remaining, item.debt.currencyCode),
                      style: text.titleLarge?.copyWith(color: accent),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(tr('Nominal awal'), style: text.bodySmall),
                  const SizedBox(height: 2),
                  Text(formatMoney(item.total, item.debt.currencyCode), style: text.bodyMedium),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: item.ratio,
              minHeight: 6,
              backgroundColor: palette.surfaceElevated,
              color: accent,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Terbayar ${formatMoney(item.paid, item.debt.currencyCode)} (${item.percent}%)',
                  style: text.bodySmall,
                ),
              ),
              if (debt.dueDate != null)
                Text(
                  'Jatuh tempo ${formatDate(debt.dueDate!)}',
                  style: text.bodySmall?.copyWith(
                    color: item.overdue ? palette.error : palette.textDisabled,
                  ),
                ),
            ],
          ),
          if (!item.settled) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onPay,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: Text(tr('Catat Pembayaran')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
      showCheckmark: false,
      onSelected: (_) => onTap(),
      labelStyle: text.bodyMedium?.copyWith(
        color: selected ? palette.primary : palette.textSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      ),
      selectedColor: palette.primary.withValues(alpha: 0.14),
      backgroundColor: palette.surface,
      side: BorderSide(color: selected ? palette.primary : palette.border),
    );
  }
}

class _DebtFormSheet extends ConsumerStatefulWidget {
  const _DebtFormSheet({this.debt});

  final Debt? debt;

  @override
  ConsumerState<_DebtFormSheet> createState() => _DebtFormSheetState();
}

class _DebtFormSheetState extends ConsumerState<_DebtFormSheet> {
  late final _nameController = TextEditingController(
    text: widget.debt?.name ?? '',
  );
  late final _amountController = TextEditingController(
    text: widget.debt == null ? '' : formatAmountInput(widget.debt!.amount),
  );
  late final _noteController = TextEditingController(
    text: widget.debt?.note ?? '',
  );
  late DebtKind _kind = widget.debt?.kind ?? DebtKind.receivable;
  late String _currencyCode =
      widget.debt?.currencyCode ?? ref.read(primaryCurrencyProvider);
  late DateTime? _dueDate = widget.debt?.dueDate;
  String? _nameError;
  String? _amountError;
  bool _saving = false;

  bool get _isEditing => widget.debt != null;

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final amount = parseAmount(_amountController.text);
    setState(() {
      _nameError = name.isEmpty ? 'Nama wajib diisi.' : null;
      _amountError = amount > 0 ? null : 'Nominal harus lebih dari nol.';
    });
    if (_nameError != null || _amountError != null) return;

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      if (_isEditing) {
        await db.updateDebt(
          widget.debt!.copyWith(
            name: name,
            kind: _kind,
            amount: amount,
            currencyCode: _currencyCode,
            dueDate: Value(_dueDate),
            note: _noteController.text.trim(),
          ),
        );
      } else {
        await db.createDebt(
          DebtsCompanion.insert(
            name: name,
            kind: _kind,
            amount: amount,
            currencyCode: Value(_currencyCode),
            dueDate: Value(_dueDate),
            note: Value(_noteController.text.trim()),
          ),
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Catatan diperbarui.' : 'Catatan ditambahkan.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan catatan.', error: true);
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
                _isEditing ? 'Edit Catatan' : 'Tambah Hutang / Piutang',
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              SegmentedButton<DebtKind>(
                segments: [
                  ButtonSegment(
                    value: DebtKind.receivable,
                    label: Text(tr('Piutang')),
                    icon: Icon(Icons.call_received, size: 18),
                  ),
                  ButtonSegment(
                    value: DebtKind.payable,
                    label: Text(tr('Hutang')),
                    icon: Icon(Icons.call_made, size: 18),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (selection) =>
                    setState(() => _kind = selection.first),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(_kind.explanation, style: text.bodySmall),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Nama / orang'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 80,
                decoration: InputDecoration(
                  hintText: tr('Contoh: Pinjaman ke Budi'),
                  errorText: _nameError,
                  counterText: '',
                ),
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
              Text(tr('Jatuh tempo (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                border: true,
                onTap: _pickDueDate,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.event_outlined,
                      size: 20,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      _dueDate == null
                          ? 'Tidak ada jatuh tempo'
                          : formatDate(_dueDate!),
                      style: text.bodyLarge?.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (_dueDate != null)
                      IconButton(
                        tooltip: tr('Hapus jatuh tempo'),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _dueDate = null),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                  ],
                ),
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

class _PaymentFormSheet extends ConsumerStatefulWidget {
  const _PaymentFormSheet({required this.progress});

  final DebtProgress progress;

  @override
  ConsumerState<_PaymentFormSheet> createState() => _PaymentFormSheetState();
}

class _PaymentFormSheetState extends ConsumerState<_PaymentFormSheet> {
  late final _amountController = TextEditingController(
    text: formatAmountInput(widget.progress.remaining),
  );
  late final _noteController = TextEditingController();
  DateTime _date = DateTime.now();
  String? _amountError;
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final amount = parseAmount(_amountController.text);
    setState(() {
      _amountError = amount <= 0
          ? 'Nominal harus lebih dari nol.'
          : amount > widget.progress.remaining
          ? 'Melebihi sisa (${formatMoney(widget.progress.remaining, widget.progress.debt.currencyCode)}).'
          : null;
    });
    if (_amountError != null) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(databaseProvider)
          .addDebtPayment(
            DebtPaymentsCompanion.insert(
              debtId: widget.progress.debt.id,
              amount: amount,
              date: _date,
              note: Value(_noteController.text.trim()),
            ),
          );
      if (!mounted) return;
      showAppSnackBar(context, 'Pembayaran dicatat.');
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal mencatat pembayaran.', error: true);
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
              Text(tr('Catat Pembayaran'), style: text.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${widget.progress.debt.name} · sisa '
                '${formatMoney(widget.progress.remaining, widget.progress.debt.currencyCode)}',
                style: text.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Nominal'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _amountController,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: currencyInfo(widget.progress.debt.currencyCode).symbol,
                  errorText: _amountError,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                border: true,
                onTap: _pickDate,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 20,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      formatDate(_date),
                      style: text.bodyLarge?.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    Icon(Icons.chevron_right, color: palette.textDisabled),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Catatan (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _noteController,
                maxLength: 200,
                decoration: const InputDecoration(counterText: ''),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Menyimpan…' : 'Simpan Pembayaran'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
