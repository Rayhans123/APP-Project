import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/planning.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import 'budget_form_sheet.dart';
import '../../core/localization.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Budget budget,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Hapus anggaran?'),
      message: tr('Anggaran untuk kategori ini dihapus. Transaksi dan saldo tidak berubah.'),
    );
    if (!confirmed) return;
    await ref.read(databaseProvider).deleteBudget(budget.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Anggaran dihapus.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final progress = ref.watch(budgetProgressProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Anggaran'))),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-budgets',
        onPressed: () => showBudgetFormSheet(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Anggaran')),
      ),
      body: progress.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (items) {
          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.only(top: AppSpacing.xxxl),
              children: [
                AppEmptyState(
                  icon: Icons.savings_outlined,
                  title: tr('Belum ada anggaran'),
                  message: tr('Tetapkan batas pengeluaran per kategori, mingguan atau bulanan, untuk memantau penggunaannya.'),
                  actionLabel: tr('Buat anggaran'),
                  onAction: () => showBudgetFormSheet(context),
                ),
              ],
            );
          }

          final totalLimit = items.fold<int>(0, (sum, i) => sum + i.limit);
          final totalSpent = items.fold<int>(0, (sum, i) => sum + i.spent);
          final remaining = totalLimit - totalSpent;

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.sm,
              AppSpacing.page,
              96,
            ),
            children: [
              AppCard(
                color: palette.surfaceElevated,
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      remaining < 0 ? 'Melebihi anggaran' : 'Sisa anggaran',
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatRupiah(remaining.abs()),
                        style: text.displayLarge?.copyWith(
                          color: remaining < 0
                              ? palette.error
                              : palette.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _AmountRow(
                      label: tr('Total anggaran'),
                      amount: totalLimit,
                      color: palette.textPrimary,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _AmountRow(
                      label: tr('Total terpakai'),
                      amount: totalSpent,
                      color: palette.expense,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              SectionHeader(title: 'Anggaran per Kategori (${items.length})'),
              AppResponsiveWrap(
                minItemWidth: 380,
                maxColumns: 2,
                children: [
                  for (final item in items)
                    _BudgetCard(
                      progress: item,
                      onEdit: () =>
                          showBudgetFormSheet(context, budget: item.budget),
                      onDelete: () => _delete(context, ref, item.budget),
                    ),
                ],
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
                        'Anggaran menghitung pengeluaran pada kategori dan periode yang sama (mingguan, bulanan, atau tahunan). Pemasukan dan transfer tidak dihitung. Notifikasi muncul saat terpakai 80% dan saat melebihi batas.',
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

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final int amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: text.bodySmall)),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              formatRupiah(amount),
              style: text.bodyMedium?.copyWith(
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.progress,
    required this.onEdit,
    required this.onDelete,
  });

  final BudgetProgress progress;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final category = progress.category;
    final color = switch (progress.status) {
      BudgetStatus.normal => palette.primary,
      BudgetStatus.warning => palette.warning,
      BudgetStatus.exceeded => palette.error,
    };
    final statusIcon = switch (progress.status) {
      BudgetStatus.normal => Icons.check_circle_outline,
      BudgetStatus.warning => Icons.warning_amber_outlined,
      BudgetStatus.exceeded => Icons.error_outline,
    };

    return AppCard(
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IdentityAvatar(
                icon: resolveCategoryIcon(category?.iconKey),
                color: category?.colorValue != null
                    ? Color(category!.colorValue!)
                    : palette.primary,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category?.name ?? 'Tanpa kategori',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${progress.budget.period.label} · '
                      '${progress.isActive ? 'berjalan' : 'belum berlaku'}',
                      style: text.bodySmall,
                    ),
                    if (progress.isTagBudget) ...[
                      const SizedBox(height: 4),
                      AppPill(
                        label: '#${progress.tag}',
                        color: palette.primary,
                        icon: Icons.tag,
                      ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: tr('Opsi anggaran'),
                icon: Icon(Icons.more_vert, color: palette.textSecondary),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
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
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress.ratio.clamp(0.0, 1.0),
              minHeight: 8,
              color: color,
              backgroundColor: palette.border,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(statusIcon, size: 14, color: color),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  progress.status.label,
                  style: text.bodySmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text('${progress.percent}%', style: text.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Terpakai ${formatRupiah(progress.spent)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'dari ${formatRupiah(progress.limit)}',
                style: text.bodySmall,
              ),
            ],
          ),
          if (progress.rolloverAmount > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Termasuk sisa periode lalu ${formatRupiah(progress.rolloverAmount)}',
              style: text.bodySmall?.copyWith(color: palette.income),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            progress.remaining < 0
                ? 'Lebih ${formatRupiah(progress.remaining.abs())} dari batas'
                : 'Sisa ${formatRupiah(progress.remaining)}',
            style: text.bodySmall?.copyWith(
              color: progress.remaining < 0
                  ? palette.error
                  : palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
