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
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

Future<void> showWalletFormSheet(BuildContext context, {Wallet? wallet}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (_) => _WalletFormSheet(wallet: wallet),
  );
}

class _WalletFormSheet extends ConsumerStatefulWidget {
  const _WalletFormSheet({this.wallet});

  final Wallet? wallet;

  @override
  ConsumerState<_WalletFormSheet> createState() => _WalletFormSheetState();
}

class _WalletFormSheetState extends ConsumerState<_WalletFormSheet> {
  late final _nameController = TextEditingController(
    text: widget.wallet?.name ?? '',
  );
  late final _balanceController = TextEditingController(
    text: widget.wallet == null
        ? ''
        : formatAmountInput(widget.wallet!.initialBalance),
  );
  late WalletType _type = widget.wallet?.type ?? WalletType.cash;
  late String _currencyCode =
      widget.wallet?.currencyCode ??
      currencyInfo(ref.read(primaryCurrencyProvider)).code;
  late String _iconKey =
      widget.wallet?.iconKey ?? _defaultIconFor(widget.wallet?.type ?? WalletType.cash);
  late int _colorValue =
      widget.wallet?.colorValue ?? identityColors.first.toARGB32();
  String? _nameError;
  String? _balanceError;
  bool _saving = false;

  bool get _isEditing => widget.wallet != null;

  static String _defaultIconFor(WalletType type) => switch (type) {
    WalletType.cash => 'cash',
    WalletType.bank => 'bank',
    WalletType.ewallet => 'ewallet',
    WalletType.savings => 'savings',
    WalletType.other => 'wallet',
  };

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final initialBalance = parseAmount(_balanceController.text);
    setState(() {
      _nameError = name.isEmpty ? 'Nama dompet wajib diisi.' : null;
      _balanceError = initialBalance < 0
          ? 'Saldo awal tidak boleh negatif.'
          : null;
    });
    if (_nameError != null || _balanceError != null) return;

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      if (_isEditing) {
        await db.updateWallet(
          widget.wallet!.copyWith(
            name: name,
            type: _type,
            iconKey: Value(_iconKey),
            initialBalance: initialBalance,
            colorValue: Value(_colorValue),
            currencyCode: _currencyCode,
          ),
        );
      } else {
        await db.createWallet(
          WalletsCompanion.insert(
            name: name,
            type: _type,
            iconKey: Value(_iconKey),
            initialBalance: Value(initialBalance),
            colorValue: Value(_colorValue),
            currencyCode: Value(_currencyCode),
          ),
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Dompet diperbarui.' : 'Dompet berhasil dibuat.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan dompet.', error: true);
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
                _isEditing ? 'Edit Dompet' : 'Tambah Dompet',
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Nama dompet'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: InputDecoration(
                  hintText: tr('Contoh: Dompet Utama'),
                  errorText: _nameError,
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Jenis dompet'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: WalletType.values.map((type) {
                  final selected = _type == type;
                  return ChoiceChip(
                    selected: selected,
                    showCheckmark: false,
                    avatar: Icon(
                      type.icon,
                      size: 18,
                      color: selected ? palette.primary : palette.textSecondary,
                    ),
                    label: Text(type.label),
                    selectedColor: palette.primary.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: selected ? palette.primary : palette.border,
                    ),
                    onSelected: (_) => setState(() => _type = type),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Mata uang dompet'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: _currencyCode,
                dropdownColor: palette.surfaceElevated,
                items: [
                  for (final currency in appCurrencies)
                    DropdownMenuItem(
                      value: currency.code,
                      child: Text('${currency.code} · ${currency.name}'),
                    ),
                ],
                onChanged: (value) {
                  if (value == null || value == _currencyCode) return;
                  final oldCode = _currencyCode;
                  final current = parseAmount(_balanceController.text);
                  final rates = ref.read(exchangeRatesProvider);
                  final primary = ref.read(primaryCurrencyProvider);
                  final converted = convertAmount(
                    amount: current,
                    from: oldCode,
                    to: value,
                    primary: primary,
                    rates: rates,
                  );
                  setState(() {
                    _currencyCode = value;
                    _balanceController.text = formatAmountInput(converted);
                  });
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Saldo awal'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _balanceController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: currencyInfo(_currencyCode).symbol,
                  errorText: _balanceError,
                  helperText: tr(
                    'Saldo awal berbeda dari transaksi pemasukan. '
                    'Nominal dalam $_currencyCode.',
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Ikon dompet'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: walletIconOptions.map((key) {
                  final selected = _iconKey == key;
                  return Semantics(
                    label: tr('Pilih ikon'),
                    selected: selected,
                    child: InkWell(
                      onTap: () => setState(() => _iconKey = key),
                      borderRadius: BorderRadius.circular(
                        AppRadius.iconContainer,
                      ),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: selected
                              ? Color(_colorValue).withValues(alpha: 0.18)
                              : palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(
                            AppRadius.iconContainer,
                          ),
                          border: Border.all(
                            color: selected
                                ? Color(_colorValue)
                                : palette.border,
                          ),
                        ),
                        child: Icon(
                          resolveWalletIcon(key, _type.icon),
                          size: 20,
                          color: selected
                              ? Color(_colorValue)
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Warna identitas'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: identityColors.map((color) {
                  final selected = color.toARGB32() == _colorValue;
                  return Semantics(
                    label: tr('Pilih warna'),
                    selected: selected,
                    child: InkWell(
                      onTap: () =>
                          setState(() => _colorValue = color.toARGB32()),
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? palette.textPrimary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check,
                                size: 18,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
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
                    : Text(_isEditing ? 'Simpan Perubahan' : 'Buat Dompet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
