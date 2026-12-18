import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/attachments.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';

Future<void> showTransactionActionsSheet(
  BuildContext context,
  WidgetRef ref,
  TransactionDetails details, {
  ValueChanged<String>? onTagTap,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (sheetContext) =>
        _TransactionDetailSheet(details: details, onTagTap: onTagTap),
  );
}

class _TransactionDetailSheet extends ConsumerWidget {
  const _TransactionDetailSheet({required this.details, this.onTagTap});

  final TransactionDetails details;
  final ValueChanged<String>? onTagTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final entry = details.entry;
    final isTransfer = entry.kind == TransactionKind.transfer;
    final isIncome = entry.kind == TransactionKind.income;
    final amountColor = isTransfer
        ? palette.textPrimary
        : isIncome
        ? palette.income
        : palette.expense;
    final members = ref.watch(householdMembersProvider).value ?? const [];
    String? memberName;
    for (final member in members) {
      if (member.id == entry.memberId) {
        memberName = member.name;
        break;
      }
    }

    return SafeArea(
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
            Text(
              entry.kind.label,
              textAlign: TextAlign.center,
              style: text.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            AmountText(
              amount: entry.amount,
              style: text.displayLarge,
              color: amountColor,
              currencyCode: details.wallet.currencyCode,
            ),
            const SizedBox(height: AppSpacing.xl),
            _DetailRow(
              label: 'Kategori',
              value: isTransfer
                  ? 'Transfer antar-dompet'
                  : details.category?.name ?? 'Tanpa kategori',
            ),
            _DetailRow(
              label: 'Dompet',
              value: isTransfer
                  ? '${details.wallet.name} → ${details.toWallet?.name ?? '-'}'
                  : details.wallet.name,
            ),
            if (memberName != null)
              _DetailRow(label: 'Anggota', value: memberName),
            _DetailRow(label: 'Tanggal', value: formatDate(entry.date)),
            _DetailRow(
              label: 'Catatan',
              value: entry.note.trim().isEmpty ? '-' : entry.note.trim(),
            ),
            if (entryTags(entry).isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text('Tag', style: text.bodyMedium),
                    ),
                    Expanded(
                      child: Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final tag in entryTags(entry))
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: onTagTap == null
                                  ? null
                                  : () {
                                      Navigator.of(context).pop();
                                      onTagTap!(tag);
                                    },
                              child: AppPill(
                                label: '#$tag',
                                color: palette.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (isTransfer) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Transfer tidak dihitung sebagai pemasukan atau pengeluaran.',
                style: text.bodySmall,
              ),
            ],
            if (entry.attachmentPath.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text('Lampiran bukti', style: text.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.input),
                child: Image.file(
                  File(entry.attachmentPath),
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => AppCard(
                    border: true,
                    child: Row(
                      children: [
                        Icon(
                          Icons.broken_image_outlined,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Gambar lampiran tidak dapat dibuka.',
                            style: text.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final confirmed = await showConfirmDialog(
                        context,
                        title: 'Hapus transaksi?',
                        message: 'Transaksi ini akan dihapus dan saldo dompet diperbarui. Tindakan ini tidak dapat dibatalkan.',
                      );
                      if (!confirmed) return;

                      try {
                        await ref
                            .read(databaseProvider)
                            .deleteTransaction(entry.id);
                        await AttachmentService.deleteIfExists(
                          entry.attachmentPath,
                        );
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                        showAppSnackBar(context, 'Transaksi dihapus.');
                      } catch (_) {
                        if (!context.mounted) return;
                        showAppSnackBar(
                          context,
                          'Gagal menghapus transaksi.',
                          error: true,
                        );
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.error,
                      side: BorderSide(color: palette.error),
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Hapus'),
                  ),
                ),
                if (!isTransfer) ...[
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/transaction/${entry.id}/edit');
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(label, style: text.bodyMedium)),
          Expanded(
            child: Text(
              value,
              style: text.bodyLarge?.copyWith(color: palette.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
