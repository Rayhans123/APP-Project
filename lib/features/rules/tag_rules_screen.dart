import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

/// Rules that add a tag or a category automatically when the note of a new
/// transaction contains a keyword.
class TagRulesScreen extends ConsumerWidget {
  const TagRulesScreen({super.key});

  Future<void> _editTag(
    BuildContext context,
    WidgetRef ref, {
    TagRule? rule,
  }) async {
    final result = await showDialog<({String pattern, String tag})>(
      context: context,
      builder: (_) => _TagRuleDialog(rule: rule),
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
        rule == null ? 'Aturan tag dibuat.' : 'Aturan tag disimpan.',
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppSnackBar(context, 'Gagal menyimpan aturan.', error: true);
    }
  }

  Future<void> _editCategory(
    BuildContext context,
    WidgetRef ref, {
    CategoryRule? rule,
  }) async {
    final categories = ref
        .read(categoriesProvider)
        .value
        ?.where((c) => !c.archived)
        .toList();
    if (categories == null || categories.isEmpty) {
      showAppSnackBar(context, 'Buat kategori dulu.', error: true);
      return;
    }
    final result = await showDialog<({String pattern, int categoryId})>(
      context: context,
      builder: (_) => _CategoryRuleDialog(
        rule: rule,
        categories: categories,
      ),
    );
    if (result == null) return;

    final db = ref.read(databaseProvider);
    try {
      if (rule == null) {
        await db.createCategoryRule(
          CategoryRulesCompanion.insert(
            pattern: result.pattern,
            categoryId: result.categoryId,
          ),
        );
      } else {
        await db.updateCategoryRule(
          rule.copyWith(
            pattern: result.pattern,
            categoryId: result.categoryId,
          ),
        );
      }
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        rule == null ? 'Aturan kategori dibuat.' : 'Aturan kategori disimpan.',
      );
    } catch (_) {
      if (!context.mounted) return;
      showAppSnackBar(context, 'Gagal menyimpan aturan.', error: true);
    }
  }

  Future<void> _deleteTag(
    BuildContext context,
    WidgetRef ref,
    TagRule rule,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Hapus aturan?'),
      message:
          tr('Transaksi lama tidak berubah. Aturan ini hanya berhenti dipakai.'),
    );
    if (!confirmed) return;
    await ref.read(databaseProvider).deleteTagRule(rule.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Aturan dihapus.');
  }

  Future<void> _deleteCategory(
    BuildContext context,
    WidgetRef ref,
    CategoryRule rule,
  ) async {
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Hapus aturan?'),
      message:
          tr('Transaksi lama tidak berubah. Aturan ini hanya berhenti dipakai.'),
    );
    if (!confirmed) return;
    await ref.read(databaseProvider).deleteCategoryRule(rule.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Aturan dihapus.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final palette = context.palette;
    final rules = ref.watch(tagRulesProvider).value ?? const <TagRule>[];
    final categoryRules =
        ref.watch(categoryRulesProvider).value ?? const <CategoryRule>[];
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    final categoryName = {
      for (final category in categories) category.id: category.name,
    };

    return Scaffold(
      appBar: AppBar(title: Text(tr('Aturan Otomatis'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          AppSpacing.sm,
          AppSpacing.page,
          AppSpacing.xxxl,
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
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            title: 'Aturan Tag (${rules.length})',
            actionLabel: tr('Tambah'),
            onAction: () => _editTag(context, ref),
          ),
          if (rules.isEmpty)
            AppCard(
              border: true,
              child: AppEmptyState(
                icon: Icons.rule,
                title: tr('Belum ada aturan tag'),
                message:
                    tr('Contoh: catatan berisi "indomaret" diberi tag belanja.'),
                actionLabel: tr('Buat aturan'),
                onAction: () => _editTag(context, ref),
                compact: true,
              ),
            )
          else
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
                    onTap: () => _editTag(context, ref, rule: rule),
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
                          tooltip: tr('Hapus aturan'),
                          onPressed: () => _deleteTag(context, ref, rule),
                          icon: const Icon(Icons.delete_outline, size: 20),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            title: 'Aturan Kategori (${categoryRules.length})',
            actionLabel: tr('Tambah'),
            onAction: () => _editCategory(context, ref),
          ),
          if (categoryRules.isEmpty)
            AppCard(
              border: true,
              child: AppEmptyState(
                icon: Icons.category_outlined,
                title: tr('Belum ada aturan kategori'),
                message:
                    'Contoh: catatan berisi "indomaret" otomatis masuk '
                    'kategori Belanja saat impor CSV.',
                actionLabel: tr('Buat aturan'),
                onAction: () => _editCategory(context, ref),
                compact: true,
              ),
            )
          else
            for (final rule in categoryRules)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: Icon(
                      Icons.category_outlined,
                      color: rule.active
                          ? palette.primary
                          : palette.textDisabled,
                    ),
                    title: Text(
                      '"${rule.pattern}" → '
                      '${categoryName[rule.categoryId] ?? 'Kategori dihapus'}',
                    ),
                    subtitle: Text(
                      rule.active ? 'Aktif' : 'Nonaktif',
                      style: text.bodySmall,
                    ),
                    onTap: () => _editCategory(context, ref, rule: rule),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: rule.active,
                          onChanged: (value) => ref
                              .read(databaseProvider)
                              .setCategoryRuleActive(rule.id, value),
                        ),
                        IconButton(
                          tooltip: tr('Hapus aturan'),
                          onPressed: () =>
                              _deleteCategory(context, ref, rule),
                          icon: const Icon(Icons.delete_outline, size: 20),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _TagRuleDialog extends StatefulWidget {
  const _TagRuleDialog({this.rule});

  final TagRule? rule;

  @override
  State<_TagRuleDialog> createState() => _TagRuleDialogState();
}

class _TagRuleDialogState extends State<_TagRuleDialog> {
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
      title: Text(widget.rule == null ? 'Aturan tag baru' : 'Edit aturan tag'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _pattern,
            autofocus: widget.rule == null,
            decoration: InputDecoration(
              labelText: tr('Kata kunci di catatan'),
              hintText: tr('mis. indomaret'),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _tag,
            decoration: InputDecoration(
              labelText: tr('Tag yang dipasang'),
              hintText: tr('mis. belanja'),
              prefixText: '#',
            ),
            onSubmitted: (_) => canSave ? _submit() : null,
          ),
          if (_error != null) ... [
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
          child: Text(tr('Batal')),
        ),
        FilledButton(
          onPressed: canSave ? _submit : null,
          child: Text(tr('Simpan')),
        ),
      ],
    );
  }
}

class _CategoryRuleDialog extends StatefulWidget {
  const _CategoryRuleDialog({this.rule, required this.categories});

  final CategoryRule? rule;
  final List<Category> categories;

  @override
  State<_CategoryRuleDialog> createState() => _CategoryRuleDialogState();
}

class _CategoryRuleDialogState extends State<_CategoryRuleDialog> {
  late final _pattern = TextEditingController(text: widget.rule?.pattern ?? '')
    ..addListener(_onChanged);
  late int? _categoryId = widget.rule?.categoryId;
  String? _error;

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    _pattern.dispose();
    super.dispose();
  }

  void _submit() {
    final pattern = _pattern.text.trim();
    if (pattern.isEmpty) {
      setState(() => _error = 'Isi kata kunci dulu.');
      return;
    }
    if (_categoryId == null) {
      setState(() => _error = 'Pilih kategori dulu.');
      return;
    }
    Navigator.of(context).pop((pattern: pattern, categoryId: _categoryId!));
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.categories;
    final selected = categories.any((c) => c.id == _categoryId)
        ? _categoryId
        : null;
    return AlertDialog(
      title: Text(
        widget.rule == null ? 'Aturan kategori baru' : 'Edit aturan kategori',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _pattern,
            autofocus: widget.rule == null,
            decoration: InputDecoration(
              labelText: tr('Kata kunci di catatan'),
              hintText: tr('mis. indomaret'),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<int>(
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Kategori'),
            items: [
              for (final category in categories)
                DropdownMenuItem<int>(
                  value: category.id,
                  child: Text(category.name),
                ),
            ],
            onChanged: (value) => setState(() => _categoryId = value),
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
          child: Text(tr('Batal')),
        ),
        FilledButton(
          onPressed: _pattern.text.trim().isEmpty || _categoryId == null
              ? null
              : _submit,
          child: Text(tr('Simpan')),
        ),
      ],
    );
  }
}
