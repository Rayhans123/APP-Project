import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/recurring.dart';
import '../../widgets/app_widgets.dart';
import 'recurring_form_sheet.dart';
import '../../core/localization.dart';

class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  Future<void> _postDue(
    BuildContext context,
    WidgetRef ref,
    List<RecurringDue> due,
  ) async {
    final total = due.fold<int>(0, (sum, item) => sum + item.count);
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Buat transaksi berulang?'),
      message:
          '$total transaksi akan dibuat dari ${due.length} jadwal yang jatuh tempo. '
          'Saldo dompet ikut berubah sesuai jenis transaksi.',
      confirmLabel: tr('Buat transaksi'),
      destructive: false,
    );
    if (!confirmed) return;

    final db = ref.read(databaseProvider);
    final now = DateTime.now();
    var created = 0;
    try {
      for (final item in due) {
        created += await db.postRecurringDue(item.rule, through: now);
      }
      if (!context.mounted) return;
      showAppSnackBar(context, '$created transaksi berulang dibuat.');
    } catch (_) {
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        'Gagal membuat transaksi berulang.',
        error: true,
      );
    }
  }

  /// Posts the next occurrence of a single schedule right away, without
  /// waiting for its due date.
  Future<void> _postNow(
    BuildContext context,
    WidgetRef ref,
    RecurringTransaction rule,
  ) async {
    if (!rule.active) {
      showAppSnackBar(context, 'Jadwal sedang dijeda.', error: true);
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Catat transaksi ini sekarang?'),
      message:
          'Satu transaksi bertanggal ${formatDate(rule.nextDueDate)} akan '
          'dibuat, lalu jadwal maju ke periode berikutnya.',
      confirmLabel: tr('Catat'),
      destructive: false,
    );
    if (!confirmed) return;

    try {
      final posted = await ref.read(databaseProvider).postRecurringNext(rule);
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        posted
            ? 'Transaksi dicatat dari jadwal.'
            : 'Jadwal sudah berakhir, tidak ada transaksi dibuat.',
        error: !posted,
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppSnackBar(context, 'Gagal mencatat transaksi.', error: true);
    }
  }

  Future<void> _setActive(
    BuildContext context,
    WidgetRef ref,
    RecurringTransaction rule,
    bool active,
  ) async {
    await ref.read(databaseProvider).setRecurringActive(rule.id, active);
    if (!context.mounted) return;
    showAppSnackBar(context, active ? 'Jadwal dilanjutkan.' : 'Jadwal dijeda.');
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    RecurringTransaction rule,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Hapus jadwal?'),
      message: tr('Jadwal dihapus. Transaksi yang sudah pernah dibuat tidak ikut terhapus.'),
    );
    if (!confirmed) return;
    await ref.read(databaseProvider).deleteRecurring(rule.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Jadwal dihapus.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final rulesAsync = ref.watch(recurringRulesProvider);
    final due = ref.watch(recurringDueProvider).value ?? const <RecurringDue>[];
    final autoPost = ref.watch(autoPostRecurringProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Transaksi Berulang'))),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-recurring',
        onPressed: () => showRecurringFormSheet(context),
        icon: const Icon(Icons.add),
        label: Text(tr('Jadwal')),
      ),
      body: rulesAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (rules) {
          if (rules.isEmpty) {
            return ListView(
              padding: const EdgeInsets.only(top: AppSpacing.xxxl),
              children: [
                AppEmptyState(
                  icon: Icons.repeat,
                  title: tr('Belum ada jadwal berulang'),
                  message:
                      'Catat transaksi rutin seperti gaji atau langganan sekali, '
                      'lalu jadwalkan agar mudah dibuat ulang.',
                  actionLabel: tr('Buat jadwal'),
                  onAction: () => showRecurringFormSheet(context),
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
              if (due.isNotEmpty) ...[
                AppCard(
                  color: palette.warning.withValues(alpha: 0.12),
                  border: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                            color: palette.warning,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              '${due.fold<int>(0, (sum, item) => sum + item.count)} '
                              'transaksi jatuh tempo',
                              style: text.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Periksa jadwal di bawah, lalu buat transaksinya setelah '
                        'kamu yakin nominal dan dompetnya benar.',
                        style: text.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton(
                        onPressed: () => _postDue(context, ref, due),
                        child: Text(tr('Buat Transaksi Sekarang')),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
              ],
              SectionHeader(title: 'Jadwal (${rules.length})'),
              for (final rule in rules)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _RecurringCard(
                    rule: rule,
                    onToggle: (active) =>
                        _setActive(context, ref, rule, active),
                    onPostNow: () => _postNow(context, ref, rule),
                    onEdit: () => showRecurringFormSheet(context, rule: rule),
                    onDelete: () => _delete(context, ref, rule),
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
                        autoPost
                            ? 'Catat otomatis aktif. Jadwal yang jatuh tempo '
                                  'dibuat saat aplikasi dibuka, termasuk jadwal '
                                  'yang terlewat.'
                            : 'Transaksi tidak dibuat otomatis. Jadwal yang '
                                  'terlewat, misalnya karena aplikasi lama tidak '
                                  'dibuka, akan dibuat sekaligus setelah kamu '
                                  'mengonfirmasi.',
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

class _RecurringCard extends StatelessWidget {
  const _RecurringCard({
    required this.rule,
    required this.onToggle,
    required this.onPostNow,
    required this.onEdit,
    required this.onDelete,
  });

  final RecurringTransaction rule;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPostNow;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final isIncome = rule.kind == TransactionKind.income;
    final accent = isIncome ? palette.income : palette.expense;

    return AppCard(
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IdentityAvatar(
                icon: isIncome ? Icons.south_west : Icons.north_east,
                color: accent,
                size: 40,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isIncome ? 'Pemasukan berulang' : 'Pengeluaran berulang',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${rule.frequency.label} · '
                      '${rule.active ? 'aktif' : 'dijeda'}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              Switch(value: rule.active, onChanged: onToggle),
              PopupMenuButton<String>(
                tooltip: tr('Opsi jadwal'),
                icon: Icon(Icons.more_vert, color: palette.textSecondary),
                onSelected: (value) {
                  if (value == 'post') onPostNow();
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'post',
                    child: ListTile(
                      leading: Icon(Icons.playlist_add_check, size: 20),
                      title: Text(tr('Catat sekarang')),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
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
          AmountText(
            amount: rule.amount,
            style: text.titleLarge,
            color: accent,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                Icons.event_outlined,
                size: 14,
                color: palette.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Berikutnya ${formatDate(rule.nextDueDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ),
              if (rule.endDate != null)
                Text(
                  's.d. ${formatDate(rule.endDate!)}',
                  style: text.bodySmall?.copyWith(color: palette.textDisabled),
                ),
            ],
          ),
          if (rule.note.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              rule.note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: palette.textDisabled),
            ),
          ],
        ],
      ),
    );
  }
}
