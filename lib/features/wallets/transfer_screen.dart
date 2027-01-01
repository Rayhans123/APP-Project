import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  int? _fromWalletId;
  int? _toWalletId;
  DateTime _date = DateTime.now();
  bool _saving = false;

  String? _amountError;
  String? _walletError;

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
      _amountError = amount > 0 ? null : 'Nominal harus lebih dari nol.';
      _walletError = _fromWalletId == null || _toWalletId == null
          ? 'Pilih dompet sumber dan tujuan.'
          : _fromWalletId == _toWalletId
          ? 'Dompet sumber dan tujuan harus berbeda.'
          : null;
    });
    if (_amountError != null || _walletError != null) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(databaseProvider)
          .createTransaction(
            transactionCompanion(
              kind: TransactionKind.transfer,
              amount: amount,
              walletId: _fromWalletId!,
              toWalletId: _toWalletId,
              date: _date,
              note: _noteController.text.trim(),
            ),
          );
      if (!mounted) return;
      showAppSnackBar(context, 'Transfer berhasil dicatat.');
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan transfer.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final walletsAsync = ref.watch(activeWalletsProvider);
    final balances = ref.watch(walletBalancesProvider).value ?? const [];
    final wallets = walletsAsync.value ?? const <Wallet>[];
    final balanceById = {
      for (final item in balances) item.wallet.id: item.balance,
    };
    final fromBalance = _fromWalletId == null
        ? null
        : balanceById[_fromWalletId];

    return Scaffold(
      appBar: AppBar(title: Text(tr('Transfer Antar-Dompet'))),
      body: walletsAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (_) {
          if (wallets.length < 2) {
            return Center(
              child: AppEmptyState(
                icon: Icons.swap_horiz,
                title: tr('Butuh minimal dua dompet'),
                message: tr('Tambahkan dompet lain terlebih dahulu untuk melakukan transfer.'),
                actionLabel: tr('Kembali'),
                onAction: () => Navigator.of(context).pop(),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              AppSpacing.xxxl,
            ),
            children: [
              Text(tr('Dari dompet'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                key: ValueKey('from-$_fromWalletId-$_toWalletId'),
                isExpanded: true,
                initialValue: _fromWalletId,
                dropdownColor: palette.surfaceElevated,
                decoration: InputDecoration(
                  hintText: tr('Pilih dompet sumber'),
                ),
                items: wallets
                    .map(
                      (wallet) => DropdownMenuItem(
                        value: wallet.id,
                        child: Text(
                          '${wallet.name} · ${formatRupiah(balanceById[wallet.id] ?? 0)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() {
                  _fromWalletId = value;
                  if (_toWalletId == value) _toWalletId = null;
                  _walletError = null;
                }),
              ),
              _swapButton(),
              Text(tr('Ke dompet'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                key: ValueKey('to-$_fromWalletId-$_toWalletId'),
                isExpanded: true,
                initialValue: _toWalletId,
                dropdownColor: palette.surfaceElevated,
                decoration: InputDecoration(
                  hintText: tr('Pilih dompet tujuan'),
                  errorText: _walletError,
                ),
                items: wallets
                    .where((wallet) => wallet.id != _fromWalletId)
                    .map(
                      (wallet) => DropdownMenuItem(
                        value: wallet.id,
                        child: Text(
                          wallet.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() {
                  _toWalletId = value;
                  _walletError = null;
                }),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text(tr('Nominal'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                style: text.displayLarge,
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: 'Rp ',
                  prefixStyle: text.headlineMedium?.copyWith(
                    color: palette.textPrimary,
                  ),
                  errorText: _amountError,
                  helperText: fromBalance == null
                      ? null
                      : 'Saldo sumber saat ini: ${formatRupiah(fromBalance)}',
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text(tr('Tanggal'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              AppCard(
                onTap: _pickDate,
                border: true,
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
                    Text(formatDate(_date), style: text.bodyLarge),
                    const Spacer(),
                    Icon(Icons.chevron_right, color: palette.textDisabled),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text(tr('Catatan (opsional)'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _noteController,
                maxLines: 2,
                maxLength: 200,
                decoration: InputDecoration(
                  hintText: tr('Contoh: pindah ke rekening tabungan'),
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(tr('Transfer tidak dihitung sebagai pemasukan atau pengeluaran.'),
                      style: text.bodySmall,
                    ),
                  ),
                ],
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
                    : Text(tr('Simpan Transfer')),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _swapButton() {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () {
            if (_fromWalletId == null && _toWalletId == null) return;
            setState(() {
              final from = _fromWalletId;
              _fromWalletId = _toWalletId;
              _toWalletId = from;
            });
          },
          icon: const Icon(Icons.swap_vert, size: 18),
          style: TextButton.styleFrom(foregroundColor: palette.textSecondary),
          label: Text(tr('Tukar dompet')),
        ),
      ),
    );
  }
}
