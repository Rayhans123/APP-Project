import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_lock.dart';
import '../../core/backup.dart';
import '../../core/csv_import.dart';
import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final themeMode = ref.watch(themeModeProvider);
    final hideBalance = ref.watch(hideBalanceProvider);
    final hideWalletBalance = ref.watch(hideWalletBalanceProvider);
    final wallets = ref.watch(activeWalletsProvider).value?.length ?? 0;
    final categories = ref.watch(activeCategoryProvider).length;
    final lockEnabled = ref.watch(appLockProvider).isEnabled;

    final themeLabel = switch (themeMode) {
      ThemeMode.light => 'Terang',
      ThemeMode.dark => 'Midnight (gelap)',
      ThemeMode.system => 'Ikuti sistem',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.sm,
          AppSpacing.page,
          AppSpacing.xxxl,
        ),
        children: [
          _SettingsGroup(
            title: 'Keuangan & Akun',
            children: [
              _SettingsTile(
                icon: Icons.payments_outlined,
                color: palette.primary,
                title: 'Mata Uang Utama',
                subtitle: 'Standar laporan & perhitungan saldo',
                trailing: _ValueTrailing(palette: palette, value: 'IDR (Rp)'),
              ),
              _SettingsTile(
                icon: Icons.category_outlined,
                color: palette.warning,
                title: 'Kategori Transaksi',
                subtitle: 'Kelola kategori pemasukan dan pengeluaran',
                trailing: _ValueTrailing(
                  palette: palette,
                  value: '$categories kategori',
                  chevron: true,
                ),
                onTap: () => context.push('/categories'),
              ),
              _SettingsTile(
                icon: Icons.account_balance_wallet_outlined,
                color: palette.income,
                title: 'Dompet & E-Wallet',
                subtitle: 'Tunai, rekening bank, dan e-wallet',
                trailing: _ValueTrailing(
                  palette: palette,
                  value: '$wallets aktif',
                  chevron: true,
                ),
                onTap: () => context.go('/wallets'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          _SettingsGroup(
            title: 'Tampilan & Preferensi',
            children: [
              _SettingsTile(
                icon: Icons.dark_mode_outlined,
                color: palette.primary,
                title: 'Tema Aplikasi',
                subtitle: 'Terang, gelap, atau ikuti sistem',
                trailing: _ValueTrailing(
                  palette: palette,
                  value: themeLabel,
                  chevron: true,
                ),
                onTap: () => _pickTheme(context, ref, themeMode),
              ),
              _SettingsTile(
                icon: Icons.lock_outline,
                color: palette.primary,
                title: 'Kunci Aplikasi',
                subtitle: lockEnabled
                    ? 'PIN aktif. Aplikasi minta PIN saat dibuka.'
                    : 'Minta PIN setiap aplikasi dibuka',
                trailing: Switch(
                  value: lockEnabled,
                  onChanged: (value) => value
                      ? _enableLock(context, ref)
                      : _disableLock(context, ref),
                ),
                onTap: () => lockEnabled
                    ? _disableLock(context, ref)
                    : _enableLock(context, ref),
              ),
              _SettingsTile(
                icon: Icons.visibility_off_outlined,
                color: palette.textSecondary,
                title: 'Sembunyikan Saldo',
                subtitle: 'Sensor nominal saat aplikasi dibuka',
                trailing: Switch(
                  value: hideBalance,
                  onChanged: (_) =>
                      ref.read(hideBalanceProvider.notifier).toggle(),
                ),
                onTap: () => ref.read(hideBalanceProvider.notifier).toggle(),
              ),
              _SettingsTile(
                icon: Icons.visibility_off_outlined,
                color: palette.textSecondary,
                title: 'Sembunyikan Saldo Dompet',
                subtitle: 'Sensor saldo di setiap kartu dompet',
                trailing: Switch(
                  value: hideWalletBalance,
                  onChanged: (_) =>
                      ref.read(hideWalletBalanceProvider.notifier).toggle(),
                ),
                onTap: () =>
                    ref.read(hideWalletBalanceProvider.notifier).toggle(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          _SettingsGroup(
            title: 'Data & Sistem',
            children: [
              _SettingsTile(
                icon: Icons.lock_outline,
                color: palette.income,
                title: 'Penyimpanan Lokal',
                subtitle:
                    'Seluruh transaksi, dompet, dan kategori disimpan di '
                    'perangkat ini. Fitur inti tetap berjalan tanpa internet '
                    'dan nominal tidak dikirim ke mana pun.',
                trailing: AppPill(
                  label: 'Lokal',
                  color: palette.income,
                  icon: Icons.check,
                ),
              ),
              _SettingsTile(
                icon: Icons.savings_outlined,
                color: palette.income,
                title: 'Target Tabungan',
                subtitle: 'Nabung untuk dana darurat atau tujuan lain',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.push('/savings-goals'),
              ),
              _SettingsTile(
                icon: Icons.repeat,
                color: palette.primary,
                title: 'Transaksi Berulang',
                subtitle: 'Jadwal transaksi rutin',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.push('/recurring'),
              ),
              _SettingsTile(
                icon: Icons.query_stats,
                color: palette.warning,
                title: 'Perkiraan Keuangan',
                subtitle: 'Estimasi saldo beberapa bulan ke depan',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.push('/forecast'),
              ),
              _SettingsTile(
                icon: Icons.backup_outlined,
                color: palette.primary,
                title: 'Backup Data',
                subtitle: 'Ekspor semua data ke file JSON',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () async {
                  final service = BackupService(ref.read(databaseProvider));
                  await service.shareBackup();
                },
              ),
              _SettingsTile(
                icon: Icons.restore_outlined,
                color: palette.warning,
                title: 'Restore Data',
                subtitle: 'Impor data dari file backup JSON',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () async {
                  final service = BackupService(ref.read(databaseProvider));
                  final ok = await service.restoreFromFile();
                  if (!context.mounted) return;
                  showAppSnackBar(
                    context,
                    ok ? 'Data berhasil dipulihkan.' : 'Restore dibatalkan.',
                    error: !ok,
                  );
                },
              ),
              _SettingsTile(
                icon: Icons.rule,
                color: palette.warning,
                title: 'Aturan Tag Otomatis',
                subtitle: 'Beri tag otomatis dari kata kunci catatan',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.push('/tag-rules'),
              ),
              _SettingsTile(
                icon: Icons.upload_file_outlined,
                color: palette.income,
                title: 'Impor CSV',
                subtitle: 'Impor dari file CSV aplikasi atau rekening bank',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _importCsv(context, ref),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          _SettingsGroup(
            title: 'Tentang Aplikasi',
            children: [
              _SettingsTile(
                icon: Icons.info_outline,
                color: palette.textSecondary,
                title: 'Keuangan',
                subtitle: 'Aplikasi pencatatan keuangan pribadi',
                trailing: _ValueTrailing(
                  palette: palette,
                  value: 'v1.0.0',
                  chevron: true,
                ),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'Keuangan',
                  applicationVersion: '1.0.0',
                  applicationIcon: Icon(
                    Icons.account_balance_wallet,
                    color: palette.primary,
                    size: 32,
                  ),
                  children: const [
                    Text(
                      'Aplikasi pencatatan keuangan pribadi: catat pemasukan '
                      'dan pengeluaran, kelola beberapa dompet, dan pahami '
                      'arus kasmu.',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            'Data keuangan tersimpan di perangkat ini · Nominal dalam Rupiah',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.textDisabled),
          ),
        ],
      ),
    );
  }

  Future<void> _enableLock(BuildContext context, WidgetRef ref) async {
    final first = await showDialog<String>(
      context: context,
      builder: (_) => const _PinDialog(title: 'Buat PIN'),
    );
    if (first == null || !context.mounted) return;
    final second = await showDialog<String>(
      context: context,
      builder: (_) => const _PinDialog(title: 'Ulangi PIN'),
    );
    if (second == null || !context.mounted) return;
    if (first != second) {
      showAppSnackBar(context, 'PIN tidak sama. Coba lagi.', error: true);
      return;
    }
    await ref.read(appLockProvider).setPin(first);
    if (!context.mounted) return;
    setState(() {});
    showAppSnackBar(context, 'Kunci aplikasi aktif.');
  }

  Future<void> _disableLock(BuildContext context, WidgetRef ref) async {
    final lock = ref.read(appLockProvider);
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => const _PinDialog(title: 'Masukkan PIN'),
    );
    if (pin == null || !context.mounted) return;
    if (!lock.verify(pin)) {
      showAppSnackBar(context, 'PIN salah.', error: true);
      return;
    }
    await lock.disable();
    if (!context.mounted) return;
    setState(() {});
    showAppSnackBar(context, 'Kunci aplikasi dimatikan.');
  }

  Future<void> _importCsv(BuildContext context, WidgetRef ref) async {
    final wallets = ref.read(activeWalletsProvider).value ?? const <Wallet>[];
    if (wallets.isEmpty) {
      showAppSnackBar(context, 'Buat dompet dulu sebelum impor.', error: true);
      return;
    }
    final wallet = await showDialog<Wallet>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Simpan ke dompet mana?'),
        children: [
          for (final item in wallets)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(item),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(item.name),
              ),
            ),
        ],
      ),
    );
    if (wallet == null || !context.mounted) return;

    final service = CsvImportService(ref.read(databaseProvider));
    final result = await service.importFromFile(walletId: wallet.id);
    if (!context.mounted) return;

    final parts = <String>[];
    if (result.imported > 0) parts.add('${result.imported} diimpor');
    if (result.duplicates > 0) {
      parts.add('${result.duplicates} duplikat dilewati');
    }
    if (result.skipped > 0) parts.add('${result.skipped} gagal');
    showAppSnackBar(
      context,
      result.imported > 0
          ? 'Impor ke ${wallet.name}: ${parts.join(', ')}.'
          : 'Tidak ada transaksi yang diimpor. Periksa kolom tanggal, '
                'keterangan, dan nominal di file.',
      error: result.imported == 0,
    );
  }

  Future<void> _pickTheme(
    BuildContext context,
    WidgetRef ref,
    ThemeMode current,
  ) async {
    final palette = context.palette;
    final chosen = await showModalBottomSheet<ThemeMode>(
      context: context,
      showDragHandle: true,
      constraints: context.sheetConstraints,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tema Aplikasi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final option in const [
                (ThemeMode.dark, 'Midnight (gelap)', Icons.dark_mode_outlined),
                (ThemeMode.light, 'Terang', Icons.light_mode_outlined),
                (
                  ThemeMode.system,
                  'Ikuti sistem',
                  Icons.settings_suggest_outlined,
                ),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(option.$3, color: palette.textSecondary),
                  title: Text(option.$2),
                  trailing: option.$1 == current
                      ? Icon(Icons.check_circle, color: palette.primary)
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(option.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    ref.read(themeModeProvider.notifier).setMode(chosen);
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.xs,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            title.toUpperCase(),
            style: text.labelSmall?.copyWith(
              letterSpacing: 0.8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.iconContainer),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.titleMedium?.copyWith(
                      color: palette.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class _ValueTrailing extends StatelessWidget {
  const _ValueTrailing({
    required this.palette,
    required this.value,
    this.chevron = false,
  });

  final AppPalette palette;
  final String value;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: palette.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (chevron) ...[
          const SizedBox(width: AppSpacing.xs),
          Icon(Icons.chevron_right, size: 18, color: palette.textDisabled),
        ],
      ],
    );
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.title});

  final String title;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _controller.text.trim();
    if (pin.length < AppLock.minLength) {
      setState(() => _error = 'PIN minimal ${AppLock.minLength} angka.');
      return;
    }
    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: AppLock.maxLength,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: 'PIN',
          errorText: _error,
          counterText: '',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Simpan')),
      ],
    );
  }
}
