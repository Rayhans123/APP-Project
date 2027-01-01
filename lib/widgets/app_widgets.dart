import 'package:material_ui/material_ui.dart';

import '../app/theme/app_colors.dart';
import '../app/theme/app_theme.dart';
import '../core/app_icons.dart';
import '../core/currencies.dart';
import '../core/db/database.dart';
import '../core/format.dart';
import '../core/providers.dart';
import '../core/localization.dart';


/// Currency selector used by forms that store an amount in a chosen currency.
class CurrencyDropdown extends StatelessWidget {
  const CurrencyDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Mata uang',
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final selected = currencyInfo(value).code;
    return DropdownButtonFormField<String>(
      key: ValueKey(selected),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final currency in appCurrencies)
          DropdownMenuItem<String>(
            value: currency.code,
            child: Text('${currency.code} · ${currency.name}'),
          ),
      ],
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.color,
    this.border = false,
    this.radius = AppRadius.card,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final bool border;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    // Use a Material as the outer surface so descendants such as ListTile
    // paint their ink/splashes on this Material instead of being hidden by
    // a DecoratedBox background (which triggers a debug-mode assertion).
    final content = Material(
      color: color ?? palette.surface,
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: Container(
        padding: padding,
        decoration: border
            ? BoxDecoration(
                border: Border.all(color: palette.border),
                borderRadius: BorderRadius.circular(radius),
              )
            : null,
        child: child,
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: content,
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: text.titleLarge?.copyWith(color: palette.textPrimary),
            ),
          ),
          ?trailing,
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? AppSpacing.lg : AppSpacing.xxxl,
        horizontal: AppSpacing.lg,
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: palette.surfaceElevated,
              borderRadius: BorderRadius.circular(AppRadius.iconContainer),
            ),
            child: Icon(icon, color: palette.textSecondary, size: 26),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(color: palette.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: text.bodyMedium,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class AppErrorState extends StatelessWidget {
  const AppErrorState({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: Icons.error_outline,
      title: tr('Gagal memuat data'),
      message: message,
      actionLabel: onRetry == null ? null : 'Coba lagi',
      onAction: onRetry,
    );
  }
}

class AppLoading extends StatelessWidget {
  const AppLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.xxxl),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class AmountText extends StatelessWidget {
  const AmountText({
    super.key,
    required this.amount,
    this.color,
    this.style,
    this.signed = false,
    this.isIncome = true,
    this.currencyCode,
  });

  final int amount;
  final Color? color;
  final TextStyle? style;
  final bool signed;
  final bool isIncome;

  /// Currency of the amount. Defaults to the active primary currency.
  final String? currencyCode;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final base = Theme.of(context).textTheme.titleMedium;
    final text = signed
        ? formatSignedAmount(
            amount,
            isIncome: isIncome,
            currencyCode: currencyCode,
          )
        : formatMoney(amount, currencyCode ?? activeCurrencyCode);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: (style ?? base)?.copyWith(
        color: color ?? palette.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Small rounded label used for deltas, statuses, and wallet types.
class AppPill extends StatelessWidget {
  const AppPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.filled = false,
  });

  final String label;
  final Color color;
  final IconData? icon;

  /// When true the pill uses a stronger tint, like a highlighted tag.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: filled ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            fit: FlexFit.loose,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class IdentityAvatar extends StatelessWidget {
  const IdentityAvatar({
    super.key,
    required this.icon,
    this.color,
    this.size = 40,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final accent = color ?? palette.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.iconContainer),
      ),
      child: Icon(icon, size: size * 0.5, color: accent),
    );
  }
}

class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.hint = 'Cari transaksi',
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        fillColor: palette.surface,
        prefixIcon: Icon(Icons.search, color: palette.textSecondary),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: tr('Hapus pencarian'),
                icon: const Icon(Icons.close),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      ),
    );
  }
}

/// Tags of [entry] as a plain list, without blanks.
List<String> entryTags(TransactionEntry entry) => [
  for (final part in entry.tags.split(','))
    if (part.trim().isNotEmpty) part.trim(),
];

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.details,
    this.onTap,
    this.showDate = false,
    this.onTagTap,
  });

  final TransactionDetails details;
  final VoidCallback? onTap;
  final bool showDate;

  /// Called when the user taps one of the tags. The parent screen usually
  /// uses it to filter the list by that tag.
  final ValueChanged<String>? onTagTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final entry = details.entry;
    final isTransfer = entry.kind == TransactionKind.transfer;
    final isIncome = entry.kind == TransactionKind.income;

    final categoryColor = details.category?.colorValue != null
        ? Color(details.category!.colorValue!)
        : null;
    final title = isTransfer
        ? 'Transfer'
        : details.category?.name ?? 'Tanpa kategori';
    final walletLabel = isTransfer
        ? '${details.wallet.name} → ${details.toWallet?.name ?? '-'}'
        : details.wallet.name;
    final subtitle = entry.note.trim().isEmpty
        ? walletLabel
        : '$walletLabel · ${entry.note.trim()}';
    final tags = entryTags(entry);

    final amountColor = isTransfer
        ? palette.textPrimary
        : isIncome
        ? palette.income
        : palette.expense;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              IdentityAvatar(
                icon: isTransfer
                    ? Icons.swap_horiz
                    : resolveCategoryIcon(details.category?.iconKey),
                color: isTransfer ? palette.primary : categoryColor,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final tag in tags.take(3))
                            InkWell(
                              onTap: onTagTap == null
                                  ? null
                                  : () => onTagTap!(tag),
                              borderRadius: BorderRadius.circular(999),
                              child: AppPill(
                                label: '#$tag',
                                color: palette.primary,
                              ),
                            ),
                          if (tags.length > 3)
                            AppPill(
                              label: '+${tags.length - 3}',
                              color: palette.textSecondary,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AmountText(
                      amount: entry.amount,
                      signed: !isTransfer,
                      isIncome: isIncome,
                      color: amountColor,
                      currencyCode: details.wallet.currencyCode,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      showDate
                          ? formatRelativeDay(entry.date)
                          : formatTime(entry.date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: palette.textDisabled,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Hapus',
  String cancelLabel = 'Batal',
  bool destructive = true,
}) async {
  final palette = context.palette;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(cancelLabel),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: destructive ? palette.error : palette.primary,
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  bool error = false,
}) {
  final palette = context.palette;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error ? Icons.error_outline : Icons.check_circle_outline,
              size: 18,
              color: error ? palette.error : palette.income,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

String walletBalanceLabel(
  int balance, {
  required bool hidden,
  String? currencyCode,
}) {
  if (hidden) return '$activeCurrencySymbol••••••';
  return formatMoney(balance, currencyCode ?? activeCurrencyCode);
}

String transactionKindLabel(TransactionKind kind) => kind.label;
