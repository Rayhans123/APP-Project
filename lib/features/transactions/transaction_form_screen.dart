import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../core/attachments.dart';
import '../../core/currencies.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/tag_rules.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/attachment_photo.dart';
import '../wallets/wallet_form_sheet.dart';
import '../../core/localization.dart';

class TransactionFormScreen extends ConsumerStatefulWidget {
  const TransactionFormScreen({
    super.key,
    this.transactionId,
    this.initialKind = TransactionKind.expense,
    this.initialAttachmentSource,
  });

  final int? transactionId;
  final TransactionKind initialKind;
  final AttachmentSource? initialAttachmentSource;

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _tagsController = TextEditingController();

  TransactionKind _kind = TransactionKind.expense;
  int? _selectedCategoryId;
  int? _selectedWalletId;
  int? _selectedMemberId;
  DateTime _date = DateTime.now();
  bool _saving = false;
  bool _loading = false;
  bool _notFound = false;
  bool _initialized = false;
  String _attachmentPath = '';
  String _originalAttachment = '';
  bool _saved = false;

  String? _amountError;
  String? _categoryError;
  String? _walletError;

  bool get _isEditing => widget.transactionId != null;

  @override
  void initState() {
    super.initState();
    _kind = widget.initialKind;
    if (_isEditing) {
      _loading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadExisting());
    } else {
      _initialized = true;
      final source = widget.initialAttachmentSource;
      if (source != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pickAttachmentSource(source);
        });
      }
    }
  }

  Future<void> _loadExisting() async {
    final details = await ref.read(
      transactionDetailsProvider(widget.transactionId!).future,
    );
    if (!mounted) return;
    if (details == null) {
      setState(() {
        _loading = false;
        _notFound = true;
      });
      return;
    }
    setState(() {
      _loading = false;
      _initialized = true;
      _kind = details.entry.kind;
      _amountController.text = formatAmountInput(details.entry.amount);
      _noteController.text = details.entry.note;
      _tagsController.text = details.entry.tags;
      _selectedCategoryId = details.entry.categoryId;
      _selectedWalletId = details.entry.walletId;
      _selectedMemberId = details.entry.memberId;
      _date = details.entry.date;
      _attachmentPath = details.entry.attachmentPath;
      _originalAttachment = details.entry.attachmentPath;
    });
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
              const SizedBox(height: AppSpacing.xs),
              Text(tr('Ambil foto langsung atau pilih dari galeri.'),
                style: Theme.of(sheetContext).textTheme.bodySmall,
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
    await _pickAttachmentSource(source);
  }

  Future<void> _pickAttachmentSource(AttachmentSource source) async {
    try {
      final path = await AttachmentService.pickAndSave(source: source);
      if (path == null || !mounted) return;
      final previous = _attachmentPath;
      setState(() => _attachmentPath = path);
      if (previous.isNotEmpty && previous != _originalAttachment) {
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
    if (path.isNotEmpty && path != _originalAttachment) {
      await AttachmentService.deleteIfExists(path);
    }
  }

  @override
  void dispose() {
    if (!_saved &&
        _attachmentPath.isNotEmpty &&
        _attachmentPath != _originalAttachment) {
      AttachmentService.deleteIfExists(_attachmentPath);
    }
    _amountController.dispose();
    _noteController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final amount = parseAmount(_amountController.text);
    setState(() {
      _amountError = amount > 0 ? null : 'Nominal harus lebih dari nol.';
      _categoryError = _selectedCategoryId == null
          ? 'Pilih kategori terlebih dahulu.'
          : null;
      _walletError = _selectedWalletId == null
          ? 'Pilih dompet terlebih dahulu.'
          : null;
    });
    if (_amountError != null ||
        _categoryError != null ||
        _walletError != null) {
      return;
    }

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    final note = _noteController.text.trim();
    final tags = mergeTags(
      _tagsController.text.trim(),
      tagsFromRules(note, await db.getTagRules()),
    );
    try {
      if (_isEditing) {
        await db.updateTransactionFields(
          widget.transactionId!,
          TransactionEntriesCompanion(
            kind: Value(_kind),
            amount: Value(amount),
            walletId: Value(_selectedWalletId!),
            categoryId: Value(_selectedCategoryId),
            date: Value(_date),
            note: Value(note),
            tags: Value(tags),
            attachmentPath: Value(_attachmentPath),
            memberId: Value(_selectedMemberId),
          ),
        );
      } else {
        await db.createTransaction(
          transactionCompanion(
            kind: _kind,
            amount: amount,
            walletId: _selectedWalletId!,
            categoryId: _selectedCategoryId,
            date: _date,
            note: note,
            tags: tags,
            attachmentPath: _attachmentPath,
            memberId: _selectedMemberId,
          ),
        );
      }
      _saved = true;
      if (_originalAttachment.isNotEmpty &&
          _originalAttachment != _attachmentPath) {
        await AttachmentService.deleteIfExists(_originalAttachment);
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Transaksi diperbarui.' : 'Transaksi berhasil disimpan.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan transaksi.', error: true);
    }
  }

  String _currencyFor(int? walletId) {
    final wallets = ref.watch(activeWalletsProvider).value ?? const <Wallet>[];
    for (final wallet in wallets) {
      if (wallet.id == walletId) return wallet.currencyCode;
    }
    return ref.watch(primaryCurrencyProvider);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final currencyCode = _currencyFor(_selectedWalletId);
    final title = _isEditing
        ? 'Edit Transaksi'
        : _kind == TransactionKind.income
        ? 'Tambah Pemasukan'
        : 'Tambah Pengeluaran';

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_isEditing) ...[
              Hero(
                tag: _kind == TransactionKind.income
                    ? 'quick-action-income'
                    : 'quick-action-expense',
                child: IdentityAvatar(
                  icon: _kind == TransactionKind.income
                      ? Icons.south_west
                      : Icons.north_east,
                  color: _kind == TransactionKind.income
                      ? palette.income
                      : palette.expense,
                  size: 28,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
      body: _loading
          ? const AppLoading()
          : _notFound
          ? Center(
              child: AppEmptyState(
                icon: Icons.search_off,
                title: tr('Transaksi tidak ditemukan'),
                message: tr('Data mungkin sudah dihapus.'),
                actionLabel: tr('Kembali'),
                onAction: () => Navigator.of(context).pop(),
              ),
            )
          : !_initialized
          ? const AppLoading()
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                AppSpacing.sm,
                AppSpacing.page,
                AppSpacing.xxxl,
              ),
              children: [
                if (!_isEditing) ...[
                  SegmentedButton<TransactionKind>(
                    segments: [
                      ButtonSegment(
                        value: TransactionKind.income,
                        label: Text(tr('Pemasukan')),
                        icon: Icon(Icons.south_west, size: 18),
                      ),
                      ButtonSegment(
                        value: TransactionKind.expense,
                        label: Text(tr('Pengeluaran')),
                        icon: Icon(Icons.north_east, size: 18),
                      ),
                    ],
                    selected: {_kind},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _kind = selection.first;
                        _selectedCategoryId = null;
                        _categoryError = null;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
                Text(tr('Nominal'), style: text.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [RupiahInputFormatter()],
                  style: text.displayLarge,
                  autofocus: !_isEditing,
                  decoration: InputDecoration(
                    hintText: tr('0'),
                    prefixText: currencyInfo(currencyCode).symbol,
                    prefixStyle: text.headlineMedium?.copyWith(
                      color: palette.textPrimary,
                    ),
                    errorText: _amountError,
                    helperText: 'Mata uang dompet: $currencyCode',
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                _CategoryPicker(
                  kind: _kind,
                  selectedId: _selectedCategoryId,
                  errorText: _categoryError,
                  onSelected: (id) => setState(() {
                    _selectedCategoryId = id;
                    _categoryError = null;
                  }),
                  onManageCategories: () => context.push('/categories'),
                ),
                const SizedBox(height: AppSpacing.xxl),
                _WalletPicker(
                  selectedId: _selectedWalletId,
                  errorText: _walletError,
                  onSelected: (id) => setState(() {
                    _selectedWalletId = id;
                    _walletError = null;
                  }),
                  onManageWallets: () => showWalletFormSheet(context),
                ),
                const SizedBox(height: AppSpacing.xxl),
                _MemberPicker(
                  selectedId: _selectedMemberId,
                  onSelected: (id) =>
                      setState(() => _selectedMemberId = id),
                ),
                const SizedBox(height: AppSpacing.xxl),
                Text(tr('Tanggal'), style: text.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  onTap: _pickDate,
                  border: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 20,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Text(
                        formatDate(_date),
                        style: text.bodyLarge?.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Icon(Icons.chevron_right, color: palette.textDisabled),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                Text(tr('Catatan (opsional)'), style: text.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _noteController,
                  maxLines: 3,
                  maxLength: 200,
                  decoration: InputDecoration(
                    hintText: tr('Contoh: makan siang di kantin'),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                Text(tr('Tag (opsional, pisahkan dengan koma)'),
                  style: text.labelLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _tagsController,
                  decoration: InputDecoration(
                    hintText: tr('Contoh: kerja, rutin'),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                Text(tr('Lampiran bukti (opsional)'), style: text.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                if (_attachmentPath.isNotEmpty) ...[
                  AttachmentPhoto(source: _attachmentPath),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickAttachment,
                        icon: const Icon(
                          Icons.add_a_photo_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _attachmentPath.isEmpty
                              ? 'Unggah foto struk'
                              : 'Ganti foto',
                        ),
                      ),
                    ),
                    if (_attachmentPath.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.sm),
                      IconButton(
                        tooltip: tr('Hapus lampiran'),
                        onPressed: _removeAttachment,
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ],
                ),
              ],
            ),
      bottomNavigationBar: _loading || !_initialized
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  AppSpacing.sm,
                  AppSpacing.page,
                  AppSpacing.lg,
                ),
                child: FilledButton(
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
                      : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan'),
                ),
              ),
            ),
    );
  }
}

class _CategoryPicker extends ConsumerWidget {
  const _CategoryPicker({
    required this.kind,
    required this.selectedId,
    required this.onSelected,
    required this.onManageCategories,
    this.errorText,
  });

  final TransactionKind kind;
  final int? selectedId;
  final ValueChanged<int> onSelected;
  final VoidCallback onManageCategories;
  final String? errorText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final categories = ref.watch(categoriesProvider);
    final list =
        categories.value
            ?.where((c) => !c.archived && c.kind == kind)
            .toList() ??
        const <Category>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(tr('Kategori'), style: text.labelLarge)),
            TextButton(
              onPressed: onManageCategories,
              child: Text(tr('Kelola')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (list.isEmpty)
          AppCard(
            border: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Belum ada kategori ${kind.label.toLowerCase()}.',
                  style: text.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: onManageCategories,
                  child: Text(tr('Tambah kategori')),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: list.map((category) {
              final color = resolveIdentityColor(
                category.colorValue,
                palette.primary,
              );
              final selected = category.id == selectedId;
              return ChoiceChip(
                selected: selected,
                onSelected: (_) => onSelected(category.id),
                avatar: Icon(
                  resolveCategoryIcon(category.iconKey),
                  size: 18,
                  color: selected ? color : palette.textSecondary,
                ),
                label: Text(category.name),
                labelStyle: text.bodyMedium?.copyWith(
                  color: selected ? palette.textPrimary : palette.textSecondary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              );
            }).toList(),
          ),
        if (errorText != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            errorText!,
            style: text.bodySmall?.copyWith(color: palette.error),
          ),
        ],
      ],
    );
  }
}

class _MemberPicker extends ConsumerWidget {
  const _MemberPicker({required this.selectedId, required this.onSelected});

  final int? selectedId;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final members =
        (ref.watch(householdMembersProvider).value ?? const <HouseholdMember>[]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(tr('Anggota keluarga (opsional)'), style: text.labelLarge),
            ),
            TextButton(
              onPressed: () => context.push('/household'),
              child: Text(tr('Kelola')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (members.isEmpty)
          AppCard(
            border: true,
            child: Text(
              tr(
                'Tambahkan anggota di menu Anggaran Bersama untuk menandai '
                'transaksi milik seseorang.',
              ),
              style: text.bodySmall,
            ),
          )
        else
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: members.any((m) => m.id == selectedId)
                ? selectedId
                : 0,
            dropdownColor: palette.surfaceElevated,
            items: [
              DropdownMenuItem(
                value: 0,
                child: Text(tr('Tanpa anggota')),
              ),
              for (final member in members)
                DropdownMenuItem(value: member.id, child: Text(member.name)),
            ],
            onChanged: (value) => onSelected(value == 0 ? null : value),
          ),
      ],
    );
  }
}

class _WalletPicker extends ConsumerWidget {
  const _WalletPicker({
    required this.selectedId,
    required this.onSelected,
    required this.onManageWallets,
    this.errorText,
  });

  final int? selectedId;
  final ValueChanged<int> onSelected;
  final VoidCallback onManageWallets;
  final String? errorText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final wallets = ref.watch(activeWalletsProvider);
    final balances = ref.watch(walletBalancesProvider).value ?? const [];
    final list = wallets.value ?? const <Wallet>[];

    final balanceById = {
      for (final item in balances) item.wallet.id: item.balance,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(tr('Dompet'), style: text.labelLarge)),
            TextButton(onPressed: onManageWallets, child: Text(tr('Kelola'))),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        if (list.isEmpty)
          AppCard(
            border: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Belum ada dompet aktif.'), style: text.bodyMedium),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: onManageWallets,
                  child: Text(tr('Buat dompet')),
                ),
              ],
            ),
          )
        else
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: list.any((w) => w.id == selectedId)
                ? selectedId
                : null,
            decoration: InputDecoration(
              hintText: tr('Pilih dompet'),
              errorText: errorText,
            ),
            dropdownColor: palette.surfaceElevated,
            items: list
                .map(
                  (wallet) => DropdownMenuItem(
                    value: wallet.id,
                    child: Row(
                      children: [
                        Icon(
                          resolveWalletIcon(wallet.iconKey, wallet.type.icon),
                          size: 18,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            wallet.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          formatMoney(
                            balanceById[wallet.id] ?? 0,
                            wallet.currencyCode,
                          ),
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) onSelected(value);
            },
          ),
      ],
    );
  }
}
