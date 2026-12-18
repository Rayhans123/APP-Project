import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';

/// Rules that add a tag automatically when the note of a new transaction
/// contains a keyword.
class TagRulesScreen extends ConsumerWidget {
  const TagRulesScreen({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    TagRule? rule,
  }) async {
    final result = await showDialog<({String pattern, String tag})>(
      context: context,
      builder: (_) => _RuleDialog(rule: rule),
    );
    if (result == null) return;

    final db = ref.read(databaseProvider);
    try {
      if (rule == null) {
        await db.createTagRule(
          TagRulesCompanion.insert(pattern: result.pattern, tag: result.tag),
        );
      } else {
        await db.updateTagRule(
          rule.copyWith(pattern: result.pattern, tag: result.tag),
        );
      }
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        rule == null ? 'Aturan dibuat.' : 'Aturan disimpan.',
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppSnackBar(context, 'Gagal menyimpan aturan.', error: true);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    TagRule rule,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Hapus aturan?',
      message:
          'Transaksi lama tidak berubah. Aturan ini hanya berhenti dipakai.',
    );
    if (!confirmed) return;
    await ref.read(databaseProvider).deleteTagRule(rule.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Aturan dihapus.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final palette = context.palette;
    final rulesAsync = ref.watch(tagRulesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Aturan Tag Otomatis')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-tag-rules',
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Aturan'),
      ),
      body: rulesAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (rules) {
          if (rules.isEmpty) {
            return ListView(
              padding: const EdgeInsets.only(top: AppSpacing.xxl),
              children: [
                AppEmptyState(
                  icon: Icons.rule,
                  title: 'Belum ada aturan',
                  message:
                      'Buat aturan supaya transaksi baru langsung dapat tag. '
                      'Contoh: catatan berisi "indomaret" diberi tag belanja.',
                  actionLabel: 'Buat aturan',
                  onAction: () => _edit(context, ref),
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
                        'Aturan berlaku saat transaksi disimpan, termasuk saat '
                        'impor CSV. Kata kunci dicocokkan dengan catatan dan '
                        'tidak membedakan huruf besar atau kecil.',
                        style: text.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SectionHeader(title: 'Aturan (${rules.length})'),
              for (final rule in rules)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      leading: Icon(
                        Icons.rule,
                        color: rule.active
                            ? palette.primary
                            : palette.textDisabled,
                      ),
                      title: Text('"${rule.pattern}" → #${rule.tag}'),
                      subtitle: Text(
                        rule.active ? 'Aktif' : 'Nonaktif',
                        style: text.bodySmall,
                      ),
                      onTap: () => _edit(context, ref, rule: rule),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: rule.active,
                            onChanged: (value) => ref
                                .read(databaseProvider)
                                .setTagRuleActive(rule.id, value),
                          ),
                          IconButton(
                            tooltip: 'Hapus aturan',
                            onPressed: () => _delete(context, ref, rule),
                            icon: const Icon(Icons.delete_outline, size: 20),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _RuleDialog extends StatefulWidget {
  const _RuleDialog({this.rule});

  final TagRule? rule;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  late final _pattern = TextEditingController(text: widget.rule?.pattern ?? '')
    ..addListener(_onChanged);
  late final _tag = TextEditingController(text: widget.rule?.tag ?? '')
    ..addListener(_onChanged);

  String? _error;

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _pattern.dispose();
    _tag.dispose();
    super.dispose();
  }

  void _submit() {
    final pattern = _pattern.text.trim();
    final tag = _tag.text.trim().replaceAll('\n', '');
    if (pattern.isEmpty) {
      setState(() => _error = 'Isi kata kunci dulu.');
      return;
    }
    if (tag.isEmpty) {
      setState(() => _error = 'Isi nama tag dulu.');
      return;
    }
    Navigator.of(context).pop((pattern: pattern, tag: tag));
  }

  @override
  Widget build(BuildContext context) {
    final canSave =
        _pattern.text.trim().isNotEmpty && _tag.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.rule == null ? 'Aturan baru' : 'Edit aturan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _pattern,
            autofocus: widget.rule == null,
            decoration: const InputDecoration(
              labelText: 'Kata kunci di catatan',
              hintText: 'mis. indomaret',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _tag,
            decoration: const InputDecoration(
              labelText: 'Tag yang dipasang',
              hintText: 'mis. belanja',
              prefixText: '#',
            ),
            onSubmitted: (_) => canSave ? _submit() : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _error!,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: canSave ? _submit : null,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
