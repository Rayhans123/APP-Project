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
import 'savings_goal_form_sheet.dart';
import '../../core/localization.dart';

class SavingsGoalsScreen extends ConsumerStatefulWidget {
  const SavingsGoalsScreen({super.key});

  @override
  ConsumerState<SavingsGoalsScreen> createState() => _SavingsGoalsScreenState();
}

class _SavingsGoalsScreenState extends ConsumerState<SavingsGoalsScreen> {
  bool _showArchived = false;

  Future<void> _archive(SavingsGoal goal, bool archived) async {
    await ref.read(databaseProvider).setSavingsGoalArchived(goal.id, archived);
    if (!mounted) return;
    showAppSnackBar(
      context,
      archived ? 'Target diarsipkan.' : 'Target dipulihkan.',
    );
  }

  Future<void> _delete(SavingsGoal goal) async {
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Hapus target tabungan?'),
      message:
          'Target "${goal.name}" beserta catatan kontribusinya akan dihapus. Transaksi dan saldo dompet tidak berubah.',
    );
    if (!confirmed) return;
    await ref.read(databaseProvider).deleteSavingsGoal(goal.id);
    if (!mounted) return;
    showAppSnackBar(context, 'Target dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final progressAsync = ref.watch(savingsProgressProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Target Tabungan'))),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-savings',
        onPressed: () => showSavingsGoalFormSheet(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Target')),
      ),
      body: progressAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (items) {
          final active = items.where((i) => !i.goal.archived).toList();
          final archived = items.where((i) => i.goal.archived).toList();
          final visible = _showArchived ? archived : active;
          final convert = ref.watch(amountConverterProvider);
          final savedTotal = totalSaved(active, converter: convert);
          final targetTotal = totalTarget(active, converter: convert);
          final overallRatio = targetTotal <= 0
              ? 0.0
              : (savedTotal / targetTotal).clamp(0.0, 1.0);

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
                    Text(tr('Total dana terkumpul'), style: text.bodyMedium),
                    const SizedBox(height: AppSpacing.xs),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatRupiah(savedTotal),
                        style: text.displayLarge,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: overallRatio,
                        minHeight: 8,
                        color: palette.income,
                        backgroundColor: palette.border,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${active.length} target aktif',
                            style: text.bodySmall,
                          ),
                        ),
                        Text(
                          'dari ${formatRupiah(targetTotal)}',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              if (visible.isEmpty)
                AppCard(
                  border: true,
                  child: AppEmptyState(
                    icon: _showArchived
                        ? Icons.archive_outlined
                        : Icons.flag_outlined,
                    title: _showArchived
                        ? 'Tidak ada target diarsipkan'
                        : 'Belum ada target tabungan',
                    message: _showArchived
                        ? 'Target yang diarsipkan dapat dipulihkan dari sini.'
                        : 'Tentukan target seperti dana darurat, lalu tambahkan dana secara bertahap.',
                    actionLabel: _showArchived ? null : 'Buat target',
                    onAction: _showArchived
                        ? null
                        : () => showSavingsGoalFormSheet(context),
                    compact: true,
                  ),
                )
              else
                AppResponsiveWrap(
                  minItemWidth: 380,
                  maxColumns: 2,
                  children: [
                    for (final item in visible)
                      _SavingsGoalCard(
                        progress: item,
                        onAddFunds: () =>
                            showContributionSheet(context, item.goal),
                        onEdit: () =>
                            showSavingsGoalFormSheet(context, goal: item.goal),
                        onArchive: () =>
                            _archive(item.goal, !item.goal.archived),
                        onDelete: () => _delete(item.goal),
                      ),
                  ],
                ),
              if (archived.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Target diarsipkan (${archived.length})',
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
              ],
              const SizedBox(height: AppSpacing.lg),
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
                        'Kontribusi hanya menambah progres target. Uang yang dipindahkan dari dompet yang sudah dimiliki tidak dihitung sebagai pemasukan baru.',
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

class _SavingsGoalCard extends StatelessWidget {
  const _SavingsGoalCard({
    required this.progress,
    required this.onAddFunds,
    required this.onEdit,
    required this.onArchive,
    required this.onDelete,
  });

  final SavingsProgress progress;
  final VoidCallback onAddFunds;
  final VoidCallback onEdit;
  final VoidCallback onArchive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final goal = progress.goal;
    final accent = progress.achieved ? palette.income : palette.primary;

    return AppCard(
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IdentityAvatar(
                icon: progress.achieved ? Icons.flag : Icons.flag_outlined,
                color: accent,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      goal.deadline == null
                          ? 'Tanpa tenggat'
                          : 'Tenggat ${formatDate(goal.deadline!)}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: tr('Opsi target'),
                icon: Icon(Icons.more_vert, color: palette.textSecondary),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'archive') onArchive();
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
                    value: 'archive',
                    child: ListTile(
                      leading: Icon(
                        goal.archived
                            ? Icons.unarchive_outlined
                            : Icons.archive_outlined,
                        size: 20,
                      ),
                      title: Text(goal.archived ? 'Pulihkan' : 'Arsipkan'),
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
          if (goal.note.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              goal.note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress.ratio,
              minHeight: 8,
              color: accent,
              backgroundColor: palette.border,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${formatMoney(progress.total, goal.currencyCode)} terkumpul',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ),
              Text('${progress.percent}%', style: text.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Icon(
                progress.achieved
                    ? Icons.check_circle_outline
                    : Icons.flag_outlined,
                size: 14,
                color: accent,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  progress.achieved
                      ? 'Target tercapai'
                      : 'Sisa ${formatMoney(progress.remaining, goal.currencyCode)} dari ${formatMoney(goal.targetAmount, goal.currencyCode)}',
                  maxLines: 2,
                  style: text.bodySmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: onAddFunds,
              icon: const Icon(Icons.add, size: 18),
              label: Text(tr('Tambah Dana')),
            ),
          ),
        ],
      ),
    );
  }
}
