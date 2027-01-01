import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../core/db/database.dart';
import '../../core/providers.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  TransactionKind _kind = TransactionKind.expense;

  Future<void> _archive(Category category) async {
    final confirmed = await showConfirmDialog(
      context,
      title: tr('Arsipkan kategori?'),
      message:
          'Kategori "${category.name}" tidak akan muncul saat mencatat transaksi baru. Transaksi lama tetap menampilkan kategori ini.',
      confirmLabel: tr('Arsipkan'),
      destructive: false,
    );
    if (!confirmed) return;
    await ref.read(databaseProvider).setCategoryArchived(category.id, true);
    if (!mounted) return;
    showAppSnackBar(context, 'Kategori diarsipkan.');
  }

  Future<void> _restore(Category category) async {
    await ref.read(databaseProvider).setCategoryArchived(category.id, false);
    if (!mounted) return;
    showAppSnackBar(context, 'Kategori dipulihkan.');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Kategori'))),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-categories',
        onPressed: () => showCategoryFormSheet(context, kind: _kind),
        icon: const Icon(Icons.add),
        label: Text(tr('Kategori')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.xs,
              AppSpacing.page,
              AppSpacing.md,
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                ChoiceChip(
                  label: Text(tr('Pengeluaran')),
                  selected: _kind == TransactionKind.expense,
                  showCheckmark: false,
                  selectedColor: palette.expense.withValues(alpha: 0.16),
                  onSelected: (_) =>
                      setState(() => _kind = TransactionKind.expense),
                ),
                const SizedBox(width: AppSpacing.sm),
                ChoiceChip(
                  label: Text(tr('Pemasukan')),
                  selected: _kind == TransactionKind.income,
                  showCheckmark: false,
                  selectedColor: palette.income.withValues(alpha: 0.16),
                  onSelected: (_) =>
                      setState(() => _kind = TransactionKind.income),
                ),
              ],
            ),
          ),
          Expanded(
            child: categoriesAsync.when(
              loading: () => const AppLoading(),
              error: (error, _) => AppErrorState(message: '$error'),
              data: (categories) {
                final filtered = categories
                    .where((c) => c.kind == _kind)
                    .toList();
                if (filtered.isEmpty) {
                  return ListView(
                    children: [
                      AppEmptyState(
                        icon: Icons.category_outlined,
                        title: tr('Belum ada kategori'),
                        message:
                            'Tambahkan kategori ${_kind.label.toLowerCase()} untuk mengelompokkan transaksi.',
                        actionLabel: tr('Tambah kategori'),
                        onAction: () =>
                            showCategoryFormSheet(context, kind: _kind),
                      ),
                    ],
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.page,
                    AppSpacing.xs,
                    AppSpacing.page,
                    96,
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final category = filtered[index];
                    final color = resolveIdentityColor(
                      category.colorValue,
                      palette.primary,
                    );
                    return AppCard(
                      border: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          IdentityAvatar(
                            icon: resolveCategoryIcon(category.iconKey),
                            color: color,
                            size: 38,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  category.name,
                                  style: text.titleMedium?.copyWith(
                                    color: category.archived
                                        ? palette.textDisabled
                                        : palette.textPrimary,
                                  ),
                                ),
                                Text(
                                  category.archived
                                      ? 'Diarsipkan'
                                      : category.kind.label,
                                  style: text.bodySmall?.copyWith(
                                    color: category.archived
                                        ? palette.warning
                                        : palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (category.archived)
                            TextButton(
                              onPressed: () => _restore(category),
                              child: Text(tr('Pulihkan')),
                            )
                          else
                            PopupMenuButton<String>(
                              tooltip: tr('Opsi kategori'),
                              icon: Icon(
                                Icons.more_vert,
                                color: palette.textSecondary,
                              ),
                              onSelected: (value) {
                                if (value == 'edit') {
                                  showCategoryFormSheet(
                                    context,
                                    category: category,
                                    kind: category.kind,
                                  );
                                } else if (value == 'archive') {
                                  _archive(category);
                                }
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(tr('Edit')),
                                ),
                                PopupMenuItem(
                                  value: 'archive',
                                  child: Text(tr('Arsipkan')),
                                ),
                              ],
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showCategoryFormSheet(
  BuildContext context, {
  Category? category,
  TransactionKind kind = TransactionKind.expense,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (_) => _CategoryFormSheet(category: category, kind: kind),
  );
}

class _CategoryFormSheet extends ConsumerStatefulWidget {
  const _CategoryFormSheet({this.category, required this.kind});

  final Category? category;
  final TransactionKind kind;

  @override
  ConsumerState<_CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<_CategoryFormSheet> {
  late final _nameController = TextEditingController(
    text: widget.category?.name ?? '',
  );
  late String _iconKey =
      widget.category?.iconKey ??
      (widget.kind == TransactionKind.income ? 'salary' : 'food');
  late int _colorValue =
      widget.category?.colorValue ?? identityColors.first.toARGB32();
  String? _nameError;
  bool _saving = false;

  bool get _isEditing => widget.category != null;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    setState(() {
      _nameError = name.isEmpty ? 'Nama kategori wajib diisi.' : null;
    });
    if (_nameError != null) return;

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      if (_isEditing) {
        await db.updateCategory(
          widget.category!.copyWith(
            name: name,
            iconKey: _iconKey,
            colorValue: Value(_colorValue),
          ),
        );
      } else {
        await db.createCategory(
          CategoriesCompanion.insert(
            name: name,
            kind: widget.kind,
            iconKey: Value(_iconKey),
            colorValue: Value(_colorValue),
          ),
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Kategori diperbarui.' : 'Kategori dibuat.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan kategori.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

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
              Text(
                _isEditing ? 'Edit Kategori' : 'Tambah Kategori',
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('Jenis: ${widget.kind.label}', style: text.bodySmall),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: InputDecoration(
                  hintText: tr('Nama kategori'),
                  errorText: _nameError,
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Ikon'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: categoryIconOptions.map((key) {
                  final selected = _iconKey == key;
                  return InkWell(
                    onTap: () => setState(() => _iconKey = key),
                    borderRadius: BorderRadius.circular(
                      AppRadius.iconContainer,
                    ),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: selected
                            ? palette.primary.withValues(alpha: 0.16)
                            : palette.surfaceElevated,
                        borderRadius: BorderRadius.circular(
                          AppRadius.iconContainer,
                        ),
                        border: Border.all(
                          color: selected ? palette.primary : palette.border,
                        ),
                      ),
                      child: Icon(
                        resolveCategoryIcon(key),
                        size: 20,
                        color: selected
                            ? palette.primary
                            : palette.textSecondary,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Warna'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: identityColors.map((color) {
                  final selected = color.toARGB32() == _colorValue;
                  return InkWell(
                    onTap: () => setState(() => _colorValue = color.toARGB32()),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? palette.textPrimary
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: selected
                          ? const Icon(
                              Icons.check,
                              size: 16,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.xxl),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Kategori'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
