import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_lock.dart';
import '../../core/app_update.dart';
import '../../core/auth.dart';
import '../../core/cloud_sync.dart';
import '../../core/currencies.dart';
import '../../core/exchange_rates.dart';
import '../../core/backup.dart';
import '../../core/csv_import.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/providers.dart';
import '../../core/screen_security.dart';
import '../../core/widget_service.dart';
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
    final biometricEnabled = ref.watch(appLockProvider).biometricEnabled;
    final auth = ref.watch(authServiceProvider);
    final loginEnabled = auth.isEnabled;
    final reduceMotion = ref.watch(reduceMotionProvider);
    final autoPostRecurring = ref.watch(autoPostRecurringProvider);
    final autoCloudSync = ref.watch(autoCloudSyncProvider);
    final blockScreenshots = ref.watch(blockScreenshotsProvider);
    final primaryCurrency = ref.watch(primaryCurrencyProvider);
    final rates = ref.watch(exchangeRatesProvider);
    final ratesUpdatedAt = ref.watch(ratesUpdatedAtProvider);
    final language = ref.watch(languageProvider);
    final notificationPrefs = ref.watch(notificationPrefsProvider);
    final textScale = ref.watch(textScaleProvider);

    final syncService = CloudSyncService(
      db: ref.read(databaseProvider),
      prefs: ref.read(sharedPreferencesProvider),
    );
    final syncReady = syncService.canSync;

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
                trailing: _ValueTrailing(
                  palette: palette,
                  value:
                      '$primaryCurrency (${currencyInfo(primaryCurrency).symbol.trim()})',
                  chevron: true,
                ),
                onTap: () => _pickCurrency(context, ref, primaryCurrency),
              ),
              _SettingsTile(
                icon: Icons.currency_exchange,
                color: palette.warning,
                title: 'Kurs Mata Uang',
                subtitle: rates.isEmpty
                    ? 'Atur nilai tukar untuk dompet mata uang asing'
                    : ratesUpdatedAt == null
                    ? '${rates.length} kurs tersimpan'
                    : '${rates.length} kurs · diperbarui '
                          '${formatDate(ratesUpdatedAt)} ${formatTime(ratesUpdatedAt)}',
                trailing: _ValueTrailing(
                  palette: palette,
                  value: 'Atur',
                  chevron: true,
                ),
                onTap: () => _showRates(context, ref),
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
            title: 'Akun & Login',
            children: [
              if (auth.usesSupabase)
                _SettingsTile(
                  icon: Icons.mark_email_read_outlined,
                  color: palette.primary,
                  title: 'Login Email (Supabase)',
                  subtitle:
                      'Aktif. Email dan kata sandi diperiksa oleh Supabase.',
                  trailing: AppPill(
                    label: 'Supabase',
                    color: palette.income,
                    icon: Icons.cloud_done_outlined,
                  ),
                )
              else
                _SettingsTile(
                  icon: Icons.person_outline,
                  color: palette.primary,
                  title: 'Login Aplikasi',
                  subtitle: loginEnabled
                      ? 'Aktif. Aplikasi minta email dan kata sandi saat dibuka.'
                      : 'Minta email dan kata sandi saat aplikasi dibuka',
                  trailing: Switch(
                    value: loginEnabled,
                    onChanged: (value) => value
                        ? _enableLogin(context, ref)
                        : _disableLogin(context, ref),
                  ),
                  onTap: () => loginEnabled
                      ? _disableLogin(context, ref)
                      : _enableLogin(context, ref),
                ),
              if (loginEnabled)
                _SettingsTile(
                  icon: Icons.logout,
                  color: palette.expense,
                  title: 'Keluar',
                  subtitle: auth.email.isEmpty
                      ? 'Keluar dari akun'
                      : 'Masuk sebagai ${auth.email}',
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _logout(context, ref),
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
                icon: Icons.language_outlined,
                color: palette.primary,
                title: 'Bahasa',
                subtitle: 'Bahasa aplikasi dan format tanggal',
                trailing: _ValueTrailing(
                  palette: palette,
                  value: language == 'en' ? 'English' : 'Indonesia',
                  chevron: true,
                ),
                onTap: () => _pickLanguage(context, ref, language),
              ),
              _SettingsTile(
                icon: Icons.notifications_outlined,
                color: palette.warning,
                title: 'Peringatan Anggaran',
                subtitle: 'Beri tahu saat anggaran mendekati atau melewati batas',
                trailing: Switch(
                  value: notificationPrefs.budget,
                  onChanged: (_) => ref
                      .read(notificationPrefsProvider.notifier)
                      .toggleBudget(),
                ),
                onTap: () => ref
                    .read(notificationPrefsProvider.notifier)
                    .toggleBudget(),
              ),
              _SettingsTile(
                icon: Icons.repeat_on_outlined,
                color: palette.warning,
                title: 'Pengingat Transaksi Berulang',
                subtitle: 'Beri tahu saat ada jadwal yang jatuh tempo',
                trailing: Switch(
                  value: notificationPrefs.recurring,
                  onChanged: (_) => ref
                      .read(notificationPrefsProvider.notifier)
                      .toggleRecurring(),
                ),
                onTap: () => ref
                    .read(notificationPrefsProvider.notifier)
                    .toggleRecurring(),
              ),
              _SettingsTile(
                icon: Icons.autorenew,
                color: palette.primary,
                title: 'Catat Otomatis Berulang',
                subtitle: autoPostRecurring
                    ? 'Transaksi berulang yang jatuh tempo dibuat otomatis saat aplikasi dibuka.'
                    : 'Transaksi berulang dibuat setelah kamu mengonfirmasi.',
                trailing: Switch(
                  value: autoPostRecurring,
                  onChanged: (_) =>
                      ref.read(autoPostRecurringProvider.notifier).toggle(),
                ),
                onTap: () =>
                    ref.read(autoPostRecurringProvider.notifier).toggle(),
              ),
              _SettingsTile(
                icon: Icons.format_size,
                color: palette.primary,
                title: 'Perbesar Teks',
                subtitle: textScale > 1.0
                    ? 'Aktif. Teks ditampilkan 30% lebih besar.'
                    : 'Perbesar teks agar lebih mudah dibaca',
                trailing: Switch(
                  value: textScale > 1.0,
                  onChanged: (_) =>
                      ref.read(textScaleProvider.notifier).toggle(),
                ),
                onTap: () => ref.read(textScaleProvider.notifier).toggle(),
              ),
              _SettingsTile(
                icon: Icons.motion_photos_off_outlined,
                color: palette.textSecondary,
                title: 'Kurangi Gerakan',
                subtitle: 'Matikan animasi agar tampilan lebih tenang',
                trailing: Switch(
                  value: reduceMotion,
                  onChanged: (value) =>
                      ref.read(reduceMotionProvider.notifier).setEnabled(value),
                ),
                onTap: () => ref.read(reduceMotionProvider.notifier).toggle(),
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
                icon: Icons.fingerprint,
                color: palette.primary,
                title: 'Buka dengan Biometrik',
                subtitle: !lockEnabled
                    ? 'Aktifkan Kunci Aplikasi terlebih dahulu'
                    : biometricEnabled
                    ? 'Aktif. Gunakan sidik jari atau wajah saat aplikasi dibuka.'
                    : 'Gunakan sidik jari atau wajah untuk membuka aplikasi',
                trailing: Switch(
                  value: biometricEnabled,
                  onChanged: lockEnabled
                      ? (value) => _toggleBiometric(context, ref, value)
                      : null,
                ),
                onTap: lockEnabled
                    ? () => _toggleBiometric(context, ref, !biometricEnabled)
                    : null,
              ),
              _SettingsTile(
                icon: Icons.screenshot_monitor_outlined,
                color: palette.primary,
                title: 'Larang Tangkapan Layar',
                subtitle: blockScreenshots
                    ? 'Aktif. Screenshot dan pratinjau aplikasi diblokir di Android.'
                    : 'Cegah screenshot dan pratinjau aplikasi di Android',
                trailing: Switch(
                  value: blockScreenshots,
                  onChanged: (_) =>
                      ref.read(blockScreenshotsProvider.notifier).toggle(),
                ),
                onTap: () =>
                    ref.read(blockScreenshotsProvider.notifier).toggle(),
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
                icon: Icons.handshake_outlined,
                color: palette.warning,
                title: 'Hutang & Piutang',
                subtitle: 'Catat uang yang dipinjam atau dipinjamkan',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.push('/debts'),
              ),
              _SettingsTile(
                icon: Icons.family_restroom_outlined,
                color: palette.warning,
                title: 'Anggaran Bersama',
                subtitle: 'Kelola anggota rumah tangga dan pengeluaran bersama',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.push('/household'),
              ),
              _SettingsTile(
                icon: Icons.trending_up,
                color: palette.primary,
                title: 'Investasi',
                subtitle: 'Pantau modal dan nilai aset investasi',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => context.push('/investments'),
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
            title: 'Sinkronisasi Cloud',
            children: [
              _SettingsTile(
                icon: Icons.cloud_outlined,
                color: palette.primary,
                title: 'Cloud Sync (Supabase)',
                subtitle: syncReady
                    ? 'Akun siap. Data dapat disinkronkan antar perangkat.'
                    : !syncService.isConfigured
                    ? 'Isi SUPABASE_URL dan SUPABASE_ANON_KEY di file .env (wajib https).'
                    : 'Masuk dengan akun Supabase agar data dapat disinkronkan.',
                trailing: AppPill(
                  label: syncReady ? 'Siap' : 'Belum aktif',
                  color: syncReady ? palette.income : palette.warning,
                  icon: syncReady
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                ),
              ),
              _SettingsTile(
                icon: Icons.sync,
                color: palette.primary,
                title: 'Sinkronkan Sekarang',
                subtitle:
                    'Ambil versi terbaru di antara data lokal dan cloud',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _syncNow(context, ref),
              ),
              _SettingsTile(
                icon: Icons.cloud_sync_outlined,
                color: palette.primary,
                title: 'Sinkronisasi Otomatis',
                subtitle: autoCloudSync
                    ? 'Perubahan data diunggah otomatis saat aplikasi dibuka dan setelah ada perubahan.'
                    : 'Sinkronkan manual lewat tombol di bawah.',
                trailing: Switch(
                  value: autoCloudSync,
                  onChanged: (_) =>
                      ref.read(autoCloudSyncProvider.notifier).toggle(),
                ),
                onTap: () =>
                    ref.read(autoCloudSyncProvider.notifier).toggle(),
              ),
              _SettingsTile(
                icon: Icons.cloud_upload_outlined,
                color: palette.income,
                title: 'Unggah ke Cloud',
                subtitle: 'Kirim salinan data lokal ke akun Supabase',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _syncUpload(context, ref),
              ),
              _SettingsTile(
                icon: Icons.cloud_download_outlined,
                color: palette.warning,
                title: 'Unduh dari Cloud',
                subtitle: 'Ganti data lokal dengan data terakhir di cloud',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _syncDownload(context, ref),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          _SettingsGroup(
            title: 'Tentang Aplikasi',
            children: [
              _SettingsTile(
                icon: Icons.widgets_outlined,
                color: palette.primary,
                title: 'Widget Layar Utama',
                subtitle: HomeWidgetService.isAndroid
                    ? 'Tambahkan ringkasan saldo ke layar utama'
                    : HomeWidgetService.isIOS
                    ? 'Tambahkan Finora dari galeri widget iOS'
                    : 'Tersedia di aplikasi Android dan iOS',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _showWidgetSheet(context, ref),
              ),
              _SettingsTile(
                icon: Icons.system_update_outlined,
                color: palette.warning,
                title: 'Periksa Pembaruan',
                subtitle: 'Versi terpasang v$appVersion ($appBuild)',
                trailing: const Icon(Icons.chevron_right, size: 18),
                onTap: () => _showUpdateSheet(context, ref),
              ),
              _SettingsTile(
                icon: Icons.info_outline,
                color: palette.textSecondary,
                title: appBrandName,
                subtitle: 'Aplikasi pencatatan keuangan pribadi',
                trailing: _ValueTrailing(
                  palette: palette,
                  value: 'v$appVersion',
                  chevron: true,
                ),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: appBrandName,
                  applicationVersion: appVersion,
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

  Future<void> _enableLogin(BuildContext context, WidgetRef ref) async {
    final credentials = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _AccountDialog(title: 'Buat Akun Login'),
    );
    if (credentials == null || !context.mounted) return;
    await ref
        .read(authServiceProvider)
        .setCredentials(email: credentials.$1, password: credentials.$2);
    if (!context.mounted) return;
    setState(() {});
    showAppSnackBar(
      context,
      'Login aktif. Simpan email dan kata sandi dengan baik.',
    );
  }

  Future<void> _disableLogin(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Matikan login?'),
        content: const Text(
          'Aplikasi akan terbuka tanpa email dan kata sandi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Matikan'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await ref.read(authServiceProvider).disable();
    if (!context.mounted) return;
    setState(() {});
    showAppSnackBar(context, 'Login aplikasi dimatikan.');
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    ref.read(loggedInProvider.notifier).logout();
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

  Future<void> _toggleBiometric(
    BuildContext context,
    WidgetRef ref,
    bool enable,
  ) async {
    final lock = ref.read(appLockProvider);
    if (!enable) {
      await lock.disableBiometric();
      if (!context.mounted) return;
      setState(() {});
      showAppSnackBar(context, 'Biometrik dimatikan.');
      return;
    }
    final ok = await lock.enableBiometric();
    if (!context.mounted) return;
    setState(() {});
    showAppSnackBar(
      context,
      ok
          ? 'Biometrik diaktifkan.'
          : 'Biometrik tidak tersedia di perangkat ini atau dibatalkan.',
      error: !ok,
    );
  }

  Future<void> _disableLock(BuildContext context, WidgetRef ref) async {
    final lock = ref.read(appLockProvider);
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => const _PinDialog(title: 'Masukkan PIN'),
    );
    if (pin == null || !context.mounted) return;
    final wait = lock.retryAfter;
    if (wait > Duration.zero) {
      showAppSnackBar(
        context,
        AppLock.tooManyAttemptsMessage(wait),
        error: true,
      );
      return;
    }
    if (!lock.verify(pin)) {
      final after = lock.retryAfter;
      showAppSnackBar(
        context,
        after > Duration.zero
            ? AppLock.tooManyAttemptsMessage(after)
            : 'PIN salah.',
        error: true,
      );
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
    if (result.preset != null) parts.add('format ${result.preset}');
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

  Future<void> _pickCurrency(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final palette = context.palette;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      constraints: context.sheetConstraints,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            0,
            AppSpacing.page,
            AppSpacing.lg,
          ),
          children: [
            Text('Mata Uang Utama', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            for (final currency in appCurrencies)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.payments_outlined,
                  color: palette.textSecondary,
                ),
                title: Text('${currency.code} · ${currency.name}'),
                subtitle: Text('Simbol ${currency.symbol.trim()}'),
                trailing: currency.code == current
                    ? Icon(Icons.check_circle, color: palette.primary)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(currency.code),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || chosen == current) return;
    // Always try the latest market rates first. When offline, re-base the
    // saved rates, and as a last resort use the built-in market table so an
    // amount is never treated as 1:1 across different currencies.
    Map<String, double>? latest;
    if (liveRatesAvailable) {
      try {
        latest = await ExchangeRateService().fetchRatesFor(chosen);
      } catch (_) {
        latest = null;
      }
    }
    final fromMarket = latest != null && latest.isNotEmpty;
    final rebased = rebaseRates(
      oldPrimary: current,
      newPrimary: chosen,
      oldRates: ref.read(exchangeRatesProvider),
    );
    final nextRates = fromMarket
        ? latest
        : (rebased.isNotEmpty ? rebased : fallbackRatesFor(chosen));
    ref.read(primaryCurrencyProvider.notifier).setCode(chosen);
    await ref.read(exchangeRatesProvider.notifier).setRates(
      nextRates,
      updatedAt: fromMarket ? DateTime.now() : null,
      markUpdated: fromMarket,
    );
    if (!context.mounted) return;
    final message = fromMarket
        ? 'Mata uang utama: $chosen. Nilai uang dikonversi dengan kurs terbaru.'
        : nextRates.isNotEmpty
        ? 'Mata uang utama: $chosen. Nilai uang dikonversi dengan kurs pasar terakhir.'
        : 'Mata uang utama: $chosen. Kurs terbaru belum dapat diambil.';
    showAppSnackBar(context, message, error: nextRates.isEmpty);
  }

  Future<void> _showRates(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: context.sheetConstraints,
      builder: (_) => const _RatesSheet(),
    );
  }

  CloudSyncService _cloudSync(WidgetRef ref) => CloudSyncService(
    db: ref.read(databaseProvider),
    prefs: ref.read(sharedPreferencesProvider),
  );

  Future<void> _syncNow(BuildContext context, WidgetRef ref) async {
    final result = await _cloudSync(ref).syncNow();
    if (!context.mounted) return;
    setState(() {});
    showAppSnackBar(context, result.message, error: !result.ok);
  }

  Future<void> _syncUpload(BuildContext context, WidgetRef ref) async {
    final result = await _cloudSync(ref).upload();
    if (!context.mounted) return;
    setState(() {});
    showAppSnackBar(context, result.message, error: !result.ok);
  }

  Future<void> _syncDownload(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Unduh dari cloud?',
      message:
          'Data lokal akan diganti dengan data terakhir yang tersimpan di cloud '
          'untuk akun ini.',
      confirmLabel: 'Unduh',
      destructive: false,
    );
    if (!confirmed) return;
    final result = await _cloudSync(ref).download();
    if (!context.mounted) return;
    setState(() {});
    showAppSnackBar(context, result.message, error: !result.ok);
  }

  Future<void> _pickLanguage(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final palette = context.palette;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      constraints: context.sheetConstraints,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            0,
            AppSpacing.page,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Bahasa', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              for (final option in const [
                ('id', 'Indonesia'),
                ('en', 'English'),
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.translate_outlined,
                    color: palette.textSecondary,
                  ),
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
    ref.read(languageProvider.notifier).setLanguage(chosen);
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      chosen == 'en' ? 'Language: English.' : 'Bahasa: Indonesia.',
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

  Future<void> _showWidgetSheet(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      constraints: context.sheetConstraints,
      builder: (sheetContext) => _WidgetSheet(
        onPin: () async {
          final ok = await HomeWidgetService.requestPin();
          if (!sheetContext.mounted) return;
          Navigator.of(sheetContext).pop();
          if (!context.mounted) return;
          showAppSnackBar(
            context,
            ok
                ? 'Konfirmasi widget dibuka. Tekan Tambahkan.'
                : 'Widget tidak dapat ditambahkan otomatis. Tahan area kosong '
                      'di layar utama, pilih Widget, lalu pilih Finora.',
          );
        },
        onRefresh: () async {
          final balances = ref.read(activeWalletBalancesProvider).value;
          final count =
              balances?.where((item) => !item.wallet.archived).length ?? 0;
          final transactions =
              ref.read(transactionsProvider).value ??
              const <TransactionDetails>[];
          await syncHomeWidget(
            transactions: transactions,
            convert: ref.read(amountConverterProvider),
            balance: ref.read(totalBalanceProvider),
            walletCount: count,
            hidden: ref.read(hideBalanceProvider),
          );
          if (!sheetContext.mounted) return;
          Navigator.of(sheetContext).pop();
          if (!context.mounted) return;
          showAppSnackBar(context, 'Data widget diperbarui.');
        },
      ),
    );
  }

  Future<void> _showUpdateSheet(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: context.sheetConstraints,
      builder: (_) => const _UpdateSheet(),
    );
  }
}

class _WidgetSheet extends ConsumerStatefulWidget {
  const _WidgetSheet({required this.onPin, required this.onRefresh});

  final Future<void> Function() onPin;
  final Future<void> Function() onRefresh;

  @override
  ConsumerState<_WidgetSheet> createState() => _WidgetSheetState();
}

class _WidgetSheetState extends ConsumerState<_WidgetSheet> {
  String _style = WidgetStyle.ringkasan;

  @override
  void initState() {
    super.initState();
    HomeWidgetService.style().then((value) {
      if (mounted) setState(() => _style = value);
    });
  }

  Future<void> _selectStyle(String style) async {
    if (_style == style) return;
    setState(() => _style = style);
    await HomeWidgetService.setStyle(style);
    if (!mounted) return;
    showAppSnackBar(context, 'Desain widget diperbarui.');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = context.palette;
    const designs = [
      (
        key: WidgetStyle.ringkasan,
        label: 'Ringkasan',
        description: 'Saldo, masuk/keluar hari ini & bulan ini',
        icon: Icons.dashboard_customize_outlined,
      ),
      (
        key: WidgetStyle.grafik,
        label: 'Grafik',
        description: 'Saldo dengan grafik 7 hari terakhir',
        icon: Icons.bar_chart,
      ),
      (
        key: WidgetStyle.minimal,
        label: 'Minimal',
        description: 'Hanya saldo dan tombol tampilkan saldo',
        icon: Icons.crop_square,
      ),
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Widget Layar Utama', style: text.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              HomeWidgetService.isAndroid
                  ? 'Tampilkan saldo, catatan masuk/keluar hari ini dan bulan '
                        'ini, tombol catat cepat, dan tombol tampilkan saldo '
                        'langsung di layar utama. Widget tetap bekerja tanpa '
                        'membuka aplikasi.'
                  : HomeWidgetService.isIOS
                  ? 'Tekan lama area kosong di layar utama iPhone, pilih Widget, '
                        'cari Finora, lalu pilih desain yang diinginkan.'
                  : 'Widget layar utama tersedia di aplikasi Android dan iOS. '
                        'Di web, gunakan menu browser "Tambahkan ke layar '
                        'utama" untuk akses cepat.',
              style: text.bodySmall,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Pilih desain widget', style: text.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < designs.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _WidgetDesignCard(
                      label: designs[i].label,
                      description: designs[i].description,
                      icon: designs[i].icon,
                      selected: _style == designs[i].key,
                      onTap: () => _selectStyle(designs[i].key),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (HomeWidgetService.isAndroid)
              FilledButton.icon(
                onPressed: widget.onPin,
                icon: const Icon(Icons.widgets_outlined, size: 18),
                label: const Text('Tambahkan Widget'),
              ),
            if (HomeWidgetService.isAndroid)
              const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: widget.onRefresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Perbarui Data Widget'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Di Android, widget juga dapat ditambahkan lewat layar utama: '
              'tahan area kosong → Widget → Finora. Ukuran widget menyesuaikan '
              'ruang yang tersedia di layar utama.',
              style: text.bodySmall?.copyWith(color: palette.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _WidgetDesignCard extends StatelessWidget {
  const _WidgetDesignCard({
    required this.label,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Material(
      color: selected
          ? palette.primary.withValues(alpha: 0.12)
          : palette.surfaceElevated,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: selected ? palette.primary : palette.textSecondary,
                  ),
                  const Spacer(),
                  if (selected)
                    Icon(
                      Icons.check_circle,
                      size: 18,
                      color: palette.primary,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(label, style: text.titleSmall),
              const SizedBox(height: 2),
              Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: palette.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpdateSheet extends ConsumerStatefulWidget {
  const _UpdateSheet();

  @override
  ConsumerState<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends ConsumerState<_UpdateSheet> {
  final _urlController = TextEditingController();
  bool _loading = true;
  bool _downloading = false;
  double _progress = 0;
  String? _error;
  String? _message;
  UpdateCheckResult? _result;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedEndpoint() async {
    final prefs = ref.read(sharedPreferencesProvider);
    _urlController.text = await UpdateService.savedEndpoint(prefs);
  }

  Future<void> _check() async {
    setState(() {
      _loading = true;
      _error = null;
      _message = null;
    });
    await _loadSavedEndpoint();
    if (!mounted) return;
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final result = await UpdateService.check(prefs);
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on UpdateException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memeriksa pembaruan: $error';
        _loading = false;
      });
    }
  }

  Future<void> _saveEndpointAndCheck() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await UpdateService.saveEndpoint(prefs, _urlController.text);
    await _check();
  }

  Future<void> _download() async {
    final info = _result?.latest;
    if (info == null) return;
    setState(() {
      _downloading = true;
      _progress = 0;
      _message = null;
    });
    final message = await UpdateService.downloadAndInstall(
      info,
      onProgress: (value) {
        if (!mounted) return;
        setState(() => _progress = value);
      },
    );
    if (!mounted) return;
    setState(() {
      _downloading = false;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = context.palette;
    final result = _result;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Periksa Pembaruan', style: text.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Versi terpasang: v$appVersion ($appBuild)',
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (!_loading && _error != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: palette.expense.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Text(
                    _error!,
                    style: text.bodySmall?.copyWith(color: palette.expense),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (!kIsWeb) ...[
                  TextField(
                    controller: _urlController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Alamat server pembaruan',
                      hintText: 'https://aplikasi-anda.vercel.app',
                      helperText:
                          'Isi alamat aplikasi di Vercel atau URL /api/version.',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                FilledButton.icon(
                  onPressed: _saveEndpointAndCheck,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Coba Lagi'),
                ),
              ],
              if (!_loading && _error == null && result != null) ...[
                if (!result.hasUpdate) ...[
                  Row(
                    children: [
                      Icon(Icons.verified_outlined, color: palette.income),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Aplikasi sudah menggunakan versi terbaru '
                          '(v${result.latest.version}).',
                          style: text.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Versi baru tersedia: v${result.latest.version}',
                          style: text.titleMedium,
                        ),
                        if (result.latest.notes.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(result.latest.notes, style: text.bodySmall),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _downloading ? null : _download,
                    icon: _downloading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.system_update_alt, size: 18),
                    label: Text(
                      _downloading
                          ? 'Mengunduh ${(_progress * 100).round()}%'
                          : kIsWeb
                          ? 'Buka Tautan Unduhan'
                          : 'Unduh & Pasang',
                    ),
                  ),
                  if (kIsWeb) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Di web, pembaruan berjalan otomatis saat halaman '
                      'dimuat ulang. Tombol ini membuka file APK terbaru.',
                      style: text.bodySmall?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ],
              ],
              if (_message != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(_message!, style: text.bodySmall),
              ],
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: _downloading ? null : _check,
                child: const Text('Periksa Ulang'),
              ),
            ],
          ),
        ),
      ),
    );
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

class _AccountDialog extends StatefulWidget {
  const _AccountDialog({required this.title});

  final String title;

  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!AuthService.isValidEmail(email)) {
      setState(() => _error = 'Masukkan alamat email yang valid.');
      return;
    }
    if (password.length < AuthService.minPasswordLength) {
      setState(
        () => _error =
            'Kata sandi minimal ${AuthService.minPasswordLength} karakter.',
      );
      return;
    }
    Navigator.of(context).pop((email, password));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _emailController,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _passwordController,
            obscureText: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Kata sandi',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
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

class _RatesSheet extends ConsumerStatefulWidget {
  const _RatesSheet();

  @override
  ConsumerState<_RatesSheet> createState() => _RatesSheetState();
}

class _RatesSheetState extends ConsumerState<_RatesSheet> {
  final Map<String, TextEditingController> _controllers = {};
  late final String _primary;
  bool _saving = false;
  bool _fetching = false;

  @override
  void initState() {
    super.initState();
    _primary = ref.read(primaryCurrencyProvider);
    final rates = ref.read(exchangeRatesProvider);
    for (final currency in appCurrencies) {
      if (currency.code == _primary) continue;
      final value = rates[currency.code];
      _controllers[currency.code] = TextEditingController(
        text: value == null ? '' : _formatRate(value),
      );
    }
  }

  static String _formatRate(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toString();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final notifier = ref.read(exchangeRatesProvider.notifier);
    for (final entry in _controllers.entries) {
      final raw = entry.value.text.trim().replaceAll(',', '.');
      final rate = double.tryParse(raw);
      if (rate == null || rate <= 0) {
        await notifier.setRate(entry.key, 0);
      } else {
        await notifier.setRate(entry.key, rate);
      }
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    showAppSnackBar(context, 'Kurs mata uang disimpan.');
  }

  Future<void> _fetchLatest() async {
    if (!liveRatesAvailable) {
      showAppSnackBar(
        context,
        'Kurs terbaru hanya tersedia di versi web (Vercel) atau jika RATES_API_URL diatur.',
        error: true,
      );
      return;
    }
    setState(() => _fetching = true);
    try {
      final rates = await ExchangeRateService().fetchRatesFor(_primary);
      for (final entry in _controllers.entries) {
        final value = rates[entry.key];
        entry.value.text = value == null ? '' : _formatRate(value);
      }
      if (!mounted) return;
      showAppSnackBar(context, 'Kurs terbaru diambil. Tekan Simpan Kurs untuk menyimpan.');
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'Kurs terbaru tidak dapat diambil. Periksa koneksi internet.',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = context.palette;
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
              Text('Kurs Mata Uang', style: text.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Isi berapa $_primary untuk 1 unit mata uang asing. '
                'Kosongkan jika tidak dipakai.',
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final currency in appCurrencies)
                if (currency.code != _primary) ...[
                  Row(
                    children: [
                      SizedBox(
                        width: 84,
                        child: Text(
                          currency.code,
                          style: text.titleMedium?.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _controllers[currency.code],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Kurs ke $_primary',
                            suffixText: _primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _fetching || _saving ? null : _fetchLatest,
                icon: const Icon(Icons.cloud_download_outlined, size: 18),
                label: Text(
                  _fetching ? 'Mengambil kurs…' : 'Ambil Kurs Terbaru',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Menyimpan…' : 'Simpan Kurs'),
              ),
            ],
          ),
        ),
      ),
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
