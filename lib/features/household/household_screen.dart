import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/responsive.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/app_icons.dart';
import '../../core/db/database.dart';
import '../../core/format.dart';
import '../../core/household.dart';
import '../../core/providers.dart';
import '../../core/splits.dart';
import '../../widgets/app_widgets.dart';
import '../../core/localization.dart';

class HouseholdScreen extends ConsumerWidget {
  const HouseholdScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final summaryAsync = ref.watch(householdSummaryProvider);
    final membersAsync = ref.watch(allHouseholdMembersProvider);
    final splitBills = ref.watch(splitBillsProvider).value ??
        const <HouseholdSplitBill>[];
    final splitShares = ref.watch(splitSharesProvider).value ??
        const <HouseholdSplitShare>[];
    final balances =
        ref.watch(splitBalancesProvider).value ?? const <SplitBalance>[];
    final members = membersAsync.value ?? const <HouseholdMember>[];
    final memberNames = {for (final member in members) member.id: member.name};

    return Scaffold(
      appBar: AppBar(title: Text(tr('Anggaran Bersama'))),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-household',
        onPressed: () => _showMemberForm(context),
        icon: const Icon(Icons.person_add_alt),
        label: Text(tr('Tambah Anggota')),
      ),
      body: summaryAsync.when(
        loading: () => const AppLoading(),
        error: (error, _) => AppErrorState(message: '$error'),
        data: (summary) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            AppSpacing.sm,
            AppSpacing.page,
            96,
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.largeCard),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Pengeluaran Rumah Tangga'), style: text.bodySmall),
                  const SizedBox(height: AppSpacing.xs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatRupiah(summary.totalSpent),
                      style: text.displayLarge?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Bulan ini · semua anggota ikut dihitung ke anggaran bersama.',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(
              title: tr('Pengeluaran per Anggota'),
              actionLabel: tr('Kelola'),
              onAction: () => _showMemberForm(context),
            ),
            if (summary.perMember.isEmpty)
              AppCard(
                border: true,
                child: AppEmptyState(
                  icon: Icons.family_restroom_outlined,
                  title: tr('Belum ada anggota'),
                  message:
                      'Tambahkan anggota keluarga, lalu tandai transaksi '
                      'miliknya agar pengeluaran tiap orang terlihat.',
                  actionLabel: tr('Tambah anggota'),
                  onAction: () => _showMemberForm(context),
                  compact: true,
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < summary.perMember.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _MemberRow(item: summary.perMember[i]),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            if (membersAsync.value?.isNotEmpty ?? false) ...[
              SectionHeader(title: 'Anggota (${membersAsync.value!.length})'),
              for (final member in membersAsync.value!)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppCard(
                    border: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: IdentityAvatar(
                        icon: member.archived
                            ? Icons.person_off_outlined
                            : Icons.person_outline,
                        color: resolveIdentityColor(
                          member.colorValue,
                          palette.primary,
                        ),
                      ),
                      title: Text(member.name),
                      subtitle: Text(member.archived ? 'Diarsipkan' : 'Aktif'),
                      trailing: PopupMenuButton<String>(
                        tooltip: tr('Opsi anggota'),
                        onSelected: (value) {
                          if (value == 'edit') {
                            _showMemberForm(context, member: member);
                          } else if (value == 'archive') {
                            _toggleArchive(context, ref, member);
                          } else if (value == 'delete') {
                            _delete(context, ref, member);
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text(tr('Edit')),
                          ),
                          PopupMenuItem(
                            value: 'archive',
                            child: Text(
                              member.archived ? 'Pulihkan' : 'Arsipkan',
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(tr('Hapus')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
            ],
            const SizedBox(height: AppSpacing.lg),
            SectionHeader(
              title: 'Patungan / Split Bill (${splitBills.length})',
              actionLabel: members.isEmpty ? null : 'Tambah',
              onAction: members.isEmpty ? null : () => _showSplitForm(context),
            ),
            if (members.isEmpty)
              AppCard(
                border: true,
                child: Text(
                  'Tambahkan anggota dulu untuk mencatat patungan.',
                  style: text.bodySmall,
                ),
              )
            else if (splitBills.isEmpty)
              AppCard(
                border: true,
                child: AppEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: tr('Belum ada patungan'),
                  message:
                      'Catat tagihan bersama, pilih siapa yang membayar dan '
                      'siapa saja yang ikut menanggung.',
                  actionLabel: tr('Tambah patungan'),
                  onAction: () => _showSplitForm(context),
                  compact: true,
                ),
              )
            else ...[
              if (balances.isNotEmpty) ...[
                AppCard(
                  border: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Posisi per anggota'), style: text.labelLarge),
                      const SizedBox(height: AppSpacing.sm),
                      for (final balance in balances)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  memberNames[balance.memberId] ??
                                      'Anggota dihapus',
                                  style: text.bodyMedium,
                                ),
                              ),
                              Text(
                                balance.receives
                                    ? 'Menerima ${formatRupiah(balance.net)}'
                                    : 'Berutang ${formatRupiah(balance.net.abs())}',
                                style: text.bodyMedium?.copyWith(
                                  color: balance.receives
                                      ? palette.income
                                      : palette.expense,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              for (final bill in splitBills)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _SplitBillCard(
                    bill: bill,
                    shares: splitShares
                        .where((share) => share.splitBillId == bill.id)
                        .toList(),
                    memberNames: memberNames,
                    onToggleShare: (share) => ref
                        .read(databaseProvider)
                        .setSplitShareSettled(share.id, !share.settled),
                    onDelete: () => _deleteSplit(context, ref, bill),
                  ),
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
                      'Anggaran per kategori otomatis bersifat bersama: semua '
                      'transaksi pengeluaran anggota ikut dihitung. Tandai '
                      'transaksi dengan nama anggota agar laporan per orang '
                      'tersedia.',
                      style: text.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSplitForm(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: context.sheetConstraints,
      builder: (_) => const _SplitFormSheet(),
    );
  }

  Future<void> _deleteSplit(
    BuildContext context,
    WidgetRef ref,
    HouseholdSplitBill bill,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Hapus patungan?'),
      message: 'Patungan "${bill.title}" beserta pembagiannya akan dihapus.',
    );
    if (!ok) return;
    await ref.read(databaseProvider).deleteSplitBill(bill.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Patungan dihapus.');
  }

  Future<void> _showMemberForm(
    BuildContext context, {
    HouseholdMember? member,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: context.sheetConstraints,
      builder: (_) => _MemberFormSheet(member: member),
    );
  }

  Future<void> _toggleArchive(
    BuildContext context,
    WidgetRef ref,
    HouseholdMember member,
  ) async {
    await ref
        .read(databaseProvider)
        .setHouseholdMemberArchived(member.id, !member.archived);
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      member.archived ? 'Anggota dipulihkan.' : 'Anggota diarsipkan.',
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    HouseholdMember member,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: tr('Hapus anggota?'),
      message:
          'Anggota "${member.name}" akan dihapus. Transaksi lama tetap ada '
          'dan menjadi tanpa anggota.',
    );
    if (!ok) return;
    await ref.read(databaseProvider).deleteHouseholdMember(member.id);
    if (!context.mounted) return;
    showAppSnackBar(context, 'Anggota dihapus.');
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.item});

  final MemberSpend item;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final member = item.member;
    final color = member == null
        ? palette.textSecondary
        : resolveIdentityColor(member.colorValue, palette.primary);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          IdentityAvatar(
            icon: member == null ? Icons.person_off_outlined : Icons.person,
            color: color,
            size: 38,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member?.name ?? 'Tanpa anggota',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium,
                ),
                const SizedBox(height: 2),
                Text('${item.count} transaksi', style: text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatRupiah(item.spent),
                style: text.titleMedium?.copyWith(color: palette.expense),
              ),
              if (item.income > 0)
                Text(
                  '+${formatRupiah(item.income)}',
                  style: text.bodySmall?.copyWith(color: palette.income),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemberFormSheet extends ConsumerStatefulWidget {
  const _MemberFormSheet({this.member});

  final HouseholdMember? member;

  @override
  ConsumerState<_MemberFormSheet> createState() => _MemberFormSheetState();
}

class _MemberFormSheetState extends ConsumerState<_MemberFormSheet> {
  late final _nameController = TextEditingController(
    text: widget.member?.name ?? '',
  );
  late int _colorValue =
      widget.member?.colorValue ?? identityColors.first.toARGB32();
  String? _nameError;
  bool _saving = false;

  bool get _isEditing => widget.member != null;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    setState(() => _nameError = name.isEmpty ? 'Nama wajib diisi.' : null);
    if (_nameError != null) return;

    setState(() => _saving = true);
    final db = ref.read(databaseProvider);
    try {
      if (_isEditing) {
        await db.updateHouseholdMember(
          widget.member!.copyWith(
            name: name,
            colorValue: Value(_colorValue),
          ),
        );
      } else {
        await db.createHouseholdMember(
          HouseholdMembersCompanion.insert(
            name: name,
            colorValue: Value(_colorValue),
          ),
        );
      }
      if (!mounted) return;
      showAppSnackBar(
        context,
        _isEditing ? 'Anggota diperbarui.' : 'Anggota ditambahkan.',
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan anggota.', error: true);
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
                _isEditing ? 'Edit Anggota' : 'Tambah Anggota',
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Nama anggota'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: InputDecoration(
                  hintText: tr('Contoh: Ani'),
                  errorText: _nameError,
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Warna identitas'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: identityColors.map((color) {
                  final selected = color.toARGB32() == _colorValue;
                  return InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () =>
                        setState(() => _colorValue = color.toARGB32()),
                    child: Container(
                      width: 36,
                      height: 36,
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
                              size: 18,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Menyimpan…' : 'Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _SplitBillCard extends StatelessWidget {
  const _SplitBillCard({
    required this.bill,
    required this.shares,
    required this.memberNames,
    required this.onToggleShare,
    required this.onDelete,
  });

  final HouseholdSplitBill bill;
  final List<HouseholdSplitShare> shares;
  final Map<int, String> memberNames;
  final ValueChanged<HouseholdSplitShare> onToggleShare;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return AppCard(
      border: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(bill.title, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${memberNames[bill.payerMemberId] ?? 'Anggota dihapus'} '
                      'membayar · ${formatDate(bill.date)}',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatRupiah(bill.totalAmount),
                    style: text.titleMedium?.copyWith(color: palette.primary),
                  ),
                  IconButton(
                    tooltip: tr('Hapus patungan'),
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
                ],
              ),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          for (final share in shares)
            Row(
              children: [
                Checkbox(
                  value: share.settled,
                  onChanged: (_) => onToggleShare(share),
                ),
                Expanded(
                  child: Text(
                    memberNames[share.memberId] ?? 'Anggota dihapus',
                    style: text.bodyMedium,
                  ),
                ),
                Text(
                  formatRupiah(share.amount),
                  style: text.bodyMedium?.copyWith(
                    color: share.settled
                        ? palette.textDisabled
                        : palette.textPrimary,
                    decoration: share.settled
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
              ],
            ),
          Text(
            'Centang bagian yang sudah dibayar ke pembayar.',
            style: text.bodySmall?.copyWith(color: palette.textDisabled),
          ),
        ],
      ),
    );
  }
}

class _SplitFormSheet extends ConsumerStatefulWidget {
  const _SplitFormSheet();

  @override
  ConsumerState<_SplitFormSheet> createState() => _SplitFormSheetState();
}

class _SplitFormSheetState extends ConsumerState<_SplitFormSheet> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  int? _payerId;
  final Set<int> _selected = {};
  DateTime _date = DateTime.now();
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final members =
          ref.read(householdMembersProvider).value ?? const <HouseholdMember>[];
      if (members.isEmpty) return;
      setState(() {
        _payerId ??= members.first.id;
        if (_selected.isEmpty) {
          _selected.addAll(members.map((member) => member.id));
        }
      });
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final total = parseAmount(_amountController.text);
    final payerId = _payerId;
    final selected = _selected.toList()..sort();
    setState(() {
      _error = title.isEmpty
          ? 'Isi nama patungan dulu.'
          : total <= 0
          ? 'Nominal harus lebih dari nol.'
          : payerId == null
          ? 'Pilih siapa yang membayar.'
          : selected.isEmpty
          ? 'Pilih minimal satu anggota yang ikut menanggung.'
          : null;
    });
    if (_error != null) return;

    setState(() => _saving = true);
    final amounts = evenShares(total, selected.length);
    try {
      await ref.read(databaseProvider).createSplitBill(
        HouseholdSplitBillsCompanion.insert(
          title: title,
          totalAmount: total,
          payerMemberId: payerId!,
          date: _date,
        ),
        [
          for (var i = 0; i < selected.length; i++)
            HouseholdSplitSharesCompanion.insert(
              splitBillId: 0,
              memberId: selected[i],
              amount: amounts[i],
            ),
        ],
      );
      if (!mounted) return;
      showAppSnackBar(context, 'Patungan disimpan.');
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(context, 'Gagal menyimpan patungan.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final members =
        ref.watch(householdMembersProvider).value ?? const <HouseholdMember>[];
    final total = parseAmount(_amountController.text);
    final selectedList = _selected.toList()..sort();
    final preview = selectedList.isEmpty
        ? const <int>[]
        : evenShares(total, selectedList.length);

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
              Text(tr('Patungan Baru'), style: text.titleLarge),
              const SizedBox(height: AppSpacing.xl),
              Text(tr('Nama patungan'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _titleController,
                maxLength: 80,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr('Contoh: Makan malam'),
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Total tagihan'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: const [RupiahInputFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr('0'),
                  prefixText: activeCurrencySymbol,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Yang membayar'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                key: ValueKey(_payerId),
                initialValue: members.any((m) => m.id == _payerId)
                    ? _payerId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(hintText: 'Pilih anggota'),
                items: [
                  for (final member in members)
                    DropdownMenuItem<int>(
                      value: member.id,
                      child: Text(member.name),
                    ),
                ],
                onChanged: (value) => setState(() => _payerId = value),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(tr('Ikut menanggung'), style: text.labelLarge),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final member in members)
                    FilterChip(
                      label: Text(member.name),
                      selected: _selected.contains(member.id),
                      onSelected: (value) => setState(() {
                        if (value) {
                          _selected.add(member.id);
                        } else {
                          _selected.remove(member.id);
                        }
                      }),
                    ),
                ],
              ),
              if (preview.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                for (var i = 0; i < selectedList.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            members
                                    .where((m) => m.id == selectedList[i])
                                    .map((m) => m.name)
                                    .firstOrNull ??
                                '-',
                            style: text.bodySmall,
                          ),
                        ),
                        Text(formatRupiah(preview[i]), style: text.bodySmall),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text(formatDate(_date)),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _error!,
                  style: text.bodySmall?.copyWith(color: palette.error),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Menyimpan…' : 'Simpan Patungan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
