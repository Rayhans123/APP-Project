import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../core/balance.dart';
import '../../core/currencies.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/motion_widgets.dart';
import 'wallet_form_sheet.dart';
import '../../core/localization.dart';

class WalletsScreen extends ConsumerStatefulWidget {
  const WalletsScreen({super.key});

  @override
  ConsumerState<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends ConsumerState<WalletsScreen> {
  bool _showArchived = false;
  WalletType? _typeFilter;

  Future<void> _archive(Wallet wallet) async {
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Arsipkan dompet?'),
      message:
          'Dompet "${wallet.name}" tidak akan muncul saat mencatat transaksi baru. Transaksi lama tetap tersimpan.',
      confirmLabel: tr('Arsipkan'),
      destructive: false,
    );
    if (!confirmed) return;
    await ref.read(databaseProvider).setWalletArchived(wallet.id, true);
    if (!mounted) return;
    showAppSnackBar(context, 'Dompet diarsipkan.');
  }

  Future<void> _restore(Wallet wallet) async {
    await ref.read(databaseProvider).setWalletArchived(wallet.id, false);
    if (!mounted) return;
    showAppSnackBar(context, 'Dompet dipulihkan.');
  }

  Future<void> _delete(Wallet wallet) async {
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Hapus dompet?'),
      message:
          'Dompet "${wallet.name}" beserta semua transaksi, transaksi berulang, dan aturan yang terkait akan dihapus permanen.',
      confirmLabel: tr('Hapus'),
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await ref.read(databaseProvider).deleteWallet(wallet.id);
      if (!mounted) return;
      showAppSnackBar(context, 'Dompet dihapus.');
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, 'Gagal menghapus dompet.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final balancesAsync = ref.watch(walletBalancesProvider);
    final hidden = ref.watch(hideBalanceProvider);
    final walletHidden = ref.watch(hideWalletBalanceProvider);
    final month = ref.watch(currentMonthSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Dompet')),
        actions: [
          IconButton(
            tooltip: walletHidden
                ? 'Tampilkan saldo dompet'
                : 'Sembunyikan saldo dompet',
            onPressed: () =>
                ref.read(hideWalletBalanceProvider.notifier).toggle(),
            icon: Icon(
              walletHidden
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
          ),
          IconButton(
            tooltip: tr('Transfer antar-dompet'),
            onPressed: () => context.push('/transfer'),
            icon: const Icon(Icons.swap_horiz),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-wallets',
        onPressed: () => showWalletFormSheet(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Tambah Dompet')),
      ),
      body: balancesAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (balances) {
          final active = balances.where((b) => !b.wallet.archived).toList();
          final archived = balances.where((b) => b.wallet.archived).toList();
          final convert = ref.watch(amountConverterProvider);
          final total = computeTotalBalance(active, convert);
          final types = <WalletType>[
            for (final type in WalletType.values)
              if (active.any((item) => item.wallet.type == type)) type,
          ];
          final visible = _typeFilter == null
              ? active
              : active
                    .where((item) => item.wallet.type == _typeFilter)
                    .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              96,
            ),
            children: [
              Text(tr('RINGKASAN PORTFOLIO'),
                style: text.labelSmall?.copyWith(
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(tr('Dompet & Rekening'),
                      style: text.headlineMedium,
                    ),
                  ),
                  AppPill(
                    label: '${active.length} terhubung',
                    color: palette.income,
                    icon: Icons.link,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _PortfolioCard(
                total: total,
                walletCount: active.length,
                hidden: hidden,
                netThisMonth: month.net,
                onToggle: () => ref.read(hideBalanceProvider.notifier).toggle(),
                onAdd: () => showWalletFormSheet(context),
                onTransfer: () => context.push('/transfer'),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _TypeChip(
                      label: 'Semua (${active.length})',
                      selected: _typeFilter == null,
                      onTap: () => setState(() => _typeFilter = null),
                    ),
                    for (final type in types) ...[
                      const SizedBox(width: AppSpacing.sm),
                      _TypeChip(
                        label: type.label,
                        selected: _typeFilter == type,
                        onTap: () => setState(() => _typeFilter = type),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (visible.isEmpty)
                AppCard(
                  border: true,
                  child: AppEmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: tr('Belum ada dompet'),
                    message: tr('Tambahkan dompet tunai, rekening bank, atau e-wallet untuk mulai mencatat.'),
                    actionLabel: tr('Tambah dompet'),
                    onAction: () => showWalletFormSheet(context),
                    compact: true,
                  ),
                )
              else
                AppResponsiveWrap(
                  minItemWidth: 420,
                  maxColumns: 2,
                  children: [
                    for (final item in visible)
                      _WalletCard(
                        balance: item,
                        hidden: walletHidden,
                        onEdit: () =>
                            showWalletFormSheet(context, wallet: item.wallet),
                        onArchive: () => _archive(item.wallet),
                        onDelete: () => _delete(item.wallet),
                      ),
                  ],
                ),
              if (archived.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Dompet diarsipkan (${archived.length})',
                        style: text.labelLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _showArchived = !_showArchived),
                      child: Text(_showArchived ? 'Sembunyikan' : 'Tampilkan'),
                    ),
                  ],
                ),
                if (_showArchived)
                  AppResponsiveWrap(
                    minItemWidth: 420,
                    maxColumns: 2,
                    children: [
                      for (final item in archived)
                        _WalletCard(
                          balance: item,
                          hidden: walletHidden,
                          dimmed: true,
                          onEdit: () =>
                              showWalletFormSheet(context, wallet: item.wallet),
                          onRestore: () => _restore(item.wallet),
                          onDelete: () => _delete(item.wallet),
                        ),
                    ],
                  ),
              ],
              const SizedBox(height: AppSpacing.xxl),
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
                      child: Text(tr('Saldo dompet dihitung otomatis dari saldo awal ditambah pemasukan dan dikurangi pengeluaran serta transfer keluar.'),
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
}

class _PortfolioCard extends StatelessWidget {
  const _PortfolioCard({
    required this.total,
    required this.walletCount,
    required this.hidden,
    required this.netThisMonth,
    required this.onToggle,
    required this.onAdd,
    required this.onTransfer,
  });

  final int total;
  final int walletCount;
  final bool hidden;
  final int netThisMonth;
  final VoidCallback onToggle;
  final VoidCallback onAdd;
  final VoidCallback onTransfer;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.largeCard),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(tr('Total Saldo'),
                  style: text.bodySmall?.copyWith(
                    color: palette.textSecondary,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                onPressed: onToggle,
                tooltip: hidden ? 'Tampilkan saldo' : 'Sembunyikan saldo',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: palette.textSecondary,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: hidden
                ? Text(
                    '$activeCurrencySymbol••••••',
                    style: text.displayLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  )
                : RollingNumber(
                    value: total,
                    format: formatRupiah,
                    style: text.displayLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 14,
                color: palette.textDisabled,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '$walletCount dompet aktif · arus kas bulan ini '
                  '${netThisMonth >= 0 ? '+' : '-'}'
                  '${formatRupiah(netThisMonth.abs())}',
                  maxLines: 2,
                  style: text.bodySmall?.copyWith(color: palette.textDisabled),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onAdd,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(tr('Tambah Dompet')),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onTransfer,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                  ),
                  icon: const Icon(Icons.swap_horiz, size: 18),
                  label: Text(tr('Transfer Internal')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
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

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.balance,
    required this.hidden,
    required this.onEdit,
    this.onArchive,
    this.onRestore,
    this.onDelete,
    this.dimmed = false,
  });

  final WalletBalance balance;
  final bool hidden;
  final VoidCallback onEdit;
  final VoidCallback? onArchive;
  final VoidCallback? onRestore;
  final VoidCallback? onDelete;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final wallet = balance.wallet;
    final color = resolveIdentityColor(wallet.colorValue, palette.primary);

    return Opacity(
      opacity: dimmed ? 0.7 : 1,
      child: AppCard(
        border: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IdentityAvatar(
                  icon: resolveWalletIcon(wallet.iconKey, wallet.type.icon),
                  color: color,
                  size: 44,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              wallet.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleMedium,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          AppPill(label: wallet.type.label, color: color),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        wallet.archived ? 'Diarsipkan' : 'Aktif',
                        style: text.bodySmall?.copyWith(
                          color: wallet.archived
                              ? palette.warning
                              : palette.textDisabled,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onArchive != null || onRestore != null || onDelete != null)
                  PopupMenuButton<String>(
                    tooltip: tr('Opsi dompet'),
                    icon: Icon(Icons.more_vert, color: palette.textSecondary),
                    onSelected: (value) {
                      if (value == 'edit') onEdit();
                      if (value == 'archive') onArchive?.call();
                      if (value == 'restore') onRestore?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (context) => [
                      if (onArchive != null)
                        PopupMenuItem(
                          value: 'edit',
                          child: ListTile(
                            leading: Icon(Icons.edit_outlined, size: 20),
                            title: Text(tr('Edit')),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      if (onArchive != null)
                        PopupMenuItem(
                          value: 'archive',
                          child: ListTile(
                            leading: Icon(Icons.archive_outlined, size: 20),
                            title: Text(tr('Arsipkan')),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      if (onRestore != null)
                        PopupMenuItem(
                          value: 'restore',
                          child: ListTile(
                            leading: Icon(Icons.unarchive_outlined, size: 20),
                            title: Text(tr('Pulihkan')),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      if (onDelete != null)
                        PopupMenuItem(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: palette.error,
                            ),
                            title: Text(tr('Hapus'),
                              style: TextStyle(color: palette.error),
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                    ],
                  )
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Divider(height: 1),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Saldo'), style: text.bodySmall),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: hidden
                            ? Text(
                                '$activeCurrencySymbol••••••',
                                style: text.titleLarge?.copyWith(
                                  color: balance.balance < 0
                                      ? palette.error
                                      : palette.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              )
                            : RollingNumber(
                                value: balance.balance,
                                format: (value) => formatMoney(
                                  value,
                                  wallet.currencyCode,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleLarge?.copyWith(
                                  color: balance.balance < 0
                                      ? palette.error
                                      : palette.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
