import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../app/responsive.dart';
import '../../core/attachments.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/tag_rules.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/attachment_photo.dart';
import '../../core/localization.dart';

/// Small form for a fast entry: amount, kind, and category only. Used from the
/// dashboard so a coffee can be recorded in a few taps.
Future<bool> showQuickAddSheet(
  BuildContext context, {
  TransactionKind initialKind = TransactionKind.expense,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: context.sheetConstraints,
    builder: (_) => _QuickAddSheet(initialKind: initialKind),
  );
  return saved ?? false;
}

class _QuickAddSheet extends ConsumerStatefulWidget {
  const _QuickAddSheet({required this.initialKind});

  final TransactionKind initialKind;

  @override
  ConsumerState<_QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<_QuickAddSheet> {
  static const _lastWalletKey = 'quick_add_wallet';

  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _amountFocus = FocusNode();

  late TransactionKind _kind = widget.initialKind;
  int? _categoryId;
  int? _walletId;
  String _templateTags = '';
  String? _amountError;
  bool _saving = false;
  bool _saved = false;
  String _attachmentPath = '';

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    final saved = prefs.getInt(_lastWalletKey);
    final wallets = ref.read(activeWalletsProvider).value ?? const <Wallet>[];
    if (saved != null && wallets.any((w) => w.id == saved)) {
      _walletId = saved;
    } else if (wallets.isNotEmpty) {
      _walletId = wallets.first.id;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _amountFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    if (!_saved && _attachmentPath.isNotEmpty) {
      AttachmentService.deleteIfExists(_attachmentPath);
    }
    _amountController.dispose();
    _noteController.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    final source = await showModalBottomSheet<AttachmentSource>(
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
              Text(tr('Unggah Foto Bukti'),
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_camera_outlined),
                title: Text(tr('Ambil dari kamera')),
                onTap: () => Navigator.of(
                  sheetContext,
                ).pop(AttachmentSource.camera),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(tr('Pilih dari galeri')),
                onTap: () => Navigator.of(
                  sheetContext,
                ).pop(AttachmentSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final path = await AttachmentService.pickAndSave(source: source);
      if (path == null || !mounted) return;
      final previous = _attachmentPath;
      setState(() => _attachmentPath = path);
      if (previous.isNotEmpty) {
        await AttachmentService.deleteIfExists(previous);
      }
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, 'Gagal mengunggah foto.', error: true);
    }
  }

  Future<void> _removeAttachment() async {
    final path = _attachmentPath;
    setState(() => _attachmentPath = '');
    await AttachmentService.deleteIfExists(path);
  }

  void _applyTemplate(TransactionTemplate template) {
    final wallets = ref.read(activeWalletsProvider).value ?? const <Wallet>[];
    final categories =
        ref.read(categoriesProvider).value ?? const <Category>[];
    setState(() {
      _kind = template.kind;
      _amountController.text = formatAmountInput(template.amount);
      _noteController.text = template.note;
      _categoryId = categories.any((c) => c.id == template.categoryId)
          ? template.categoryId
          : null;
      _walletId = wallets.any((w) => w.id == template.walletId)
          ? template.walletId
          : _walletId;
      _templateTags = template.tags;
    });
  }

  Future<void> _saveTemplate() async {
    final amount = parseAmount(_amountController.text);
    if (amount <= 0) {
      setState(() => _amountError = 'Isi nominal dulu sebelum simpan template.');
      return;
    }
    final controller = TextEditingController(
      text: _noteController.text.trim().isEmpty
          ? 'Template'
          : _noteController.text.trim(),
    );
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Simpan sebagai template')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: InputDecoration(
            labelText: tr('Nama template'),
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(tr('Batal')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text(tr('Simpan')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    try {
      await ref.read(databaseProvider).createTemplate(
        TransactionTemplatesCompanion.insert(
          name: name,
          kind: _kind,
          amount: amount,
          walletId: Value(_walletId),
          categoryId: Value(_categoryId),
          note: Value(_noteController.text.trim()),
          tags: Value(_templateTags),
        ),
      );
      if (!mounted) return;
      showAppSnackBar(context, 'Template disimpan.');
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, 'Gagal menyimpan template.', error: true);
    }
  }

  Future<void> _save() async {
    final amount = parseAmount(_amountController.text);
    final walletId = _walletId;
    setState(() {
      _amountError = amount <= 0 ? 'Isi nominal lebih dari nol.' : null;
    });
    if (_amountError != null) return;
    if (walletId == null) {
      showAppSnackBar(context, 'Belum ada dompet aktif.', error: true);
      return;
    }

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      final note = _noteController.text.trim();
      final rules = await db.getTagRules();
      await db.createTransaction(
        TransactionEntriesCompanion.insert(
          kind: _kind,
          amount: amount,
          walletId: walletId,
          categoryId: Value(_categoryId),
          date: DateTime.now(),
          note: Value(note),
          tags: Value(
            mergeTags(_templateTags, tagsFromRules(note, rules)),
          ),
          attachmentPath: Value(_attachmentPath),
        ),
      );
      await ref
          .read(sharedPreferencesProvider)
          .setInt(_lastWalletKey, walletId);
      _saved = true;
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan transaksi.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final categories = (ref.watch(categoriesProvider).value ?? const [])
        .where((c) => !c.archived && c.kind == _kind)
        .toList();
    final wallets = ref.watch(activeWalletsProvider).value ?? const <Wallet>[];
    final templates =
        ref.watch(templatesProvider).value ?? const <TransactionTemplate>[];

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
              Row(
                children: [
                  Expanded(child: Text(tr('Catat Cepat'), style: text.titleLarge)),
                  SegmentedButton<TransactionKind>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: TransactionKind.expense,
                        label: Text(tr('Keluar')),
                      ),
                      ButtonSegment(
                        value: TransactionKind.income,
                        label: Text(tr('Masuk')),
                      ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (value) => setState(() {
                      _kind = value.first;
                      _categoryId = null;
                    }),
                  ),
                ],
              ),
              if (templates.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text(tr('Template cepat'), style: text.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final template in templates)
                      InputChip(
                        avatar: const Icon(Icons.bookmark_outline, size: 16),
                        label: Text(template.name),
                        onPressed: () => _applyTemplate(template),
                        onDeleted: () => ref
                            .read(databaseProvider)
                            .deleteTemplate(template.id),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _amountController,
                focusNode: _amountFocus,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                style: text.headlineMedium,
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: 'Rp ',
                  errorText: _amountError,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(tr('Kategori'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final category in categories)
                    ChoiceChip(
                      avatar: Icon(
                        resolveCategoryIcon(category.iconKey),
                        size: 16,
                      ),
                      label: Text(category.name),
                      selected: _categoryId == category.id,
                      showCheckmark: false,
                      selectedColor: palette.primary.withValues(alpha: 0.14),
                      side: BorderSide(
                        color: _categoryId == category.id
                            ? palette.primary
                            : palette.border,
                      ),
                      onSelected: (selected) => setState(
                        () => _categoryId = selected ? category.id : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: wallets.any((w) => w.id == _walletId)
                    ? _walletId
                    : null,
                dropdownColor: palette.surfaceElevated,
                decoration: InputDecoration(labelText: tr('Dompet')),
                items: [
                  for (final wallet in wallets)
                    DropdownMenuItem<int>(
                      value: wallet.id,
                      child: Text(wallet.name),
                    ),
                ],
                onChanged: (value) => setState(() => _walletId = value),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _noteController,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: tr('Catatan (opsional)'),
                ),
                onSubmitted: (_) => _saving ? null : _save(),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_attachmentPath.isNotEmpty) ...[
                AttachmentPhoto(source: _attachmentPath, height: 140),
                const SizedBox(height: AppSpacing.sm),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : _pickAttachment,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: Text(
                        _attachmentPath.isEmpty
                            ? 'Unggah foto bukti'
                            : 'Ganti foto',
                      ),
                    ),
                  ),
                  if (_attachmentPath.isNotEmpty) ...[
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      tooltip: tr('Hapus foto'),
                      onPressed: _saving ? null : _removeAttachment,
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _saving ? null : _saveTemplate,
                  icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: Text(tr('Simpan sebagai template')),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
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
                    : Text(tr('Simpan')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
