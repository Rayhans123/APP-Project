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
import '../../widgets/app_widgets.dart';

class HouseholdScreen extends ConsumerWidget {
  const HouseholdScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final summaryAsync = ref.watch(householdSummaryProvider);
    final membersAsync = ref.watch(allHouseholdMembersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Anggaran Bersama')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab-household',
        onPressed: () => _showMemberForm(context),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Tambah Anggota'),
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
                  Text('Pengeluaran Rumah Tangga', style: text.bodySmall),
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
              title: 'Pengeluaran per Anggota',
              actionLabel: 'Kelola',
              onAction: () => _showMemberForm(context),
            ),
            if (summary.perMember.isEmpty)
              AppCard(
                border: true,
                child: AppEmptyState(
                  icon: Icons.family_restroom_outlined,
                  title: 'Belum ada anggota',
                  message:
                      'Tambahkan anggota keluarga, lalu tandai transaksi '
                      'miliknya agar pengeluaran tiap orang terlihat.',
                  actionLabel: 'Tambah anggota',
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
                        tooltip: 'Opsi anggota',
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
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit'),
                          ),
                          PopupMenuItem(
                            value: 'archive',
                            child: Text(
                              member.archived ? 'Pulihkan' : 'Arsipkan',
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Hapus'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
            ],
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
      title: 'Hapus anggota?',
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
              Text('Nama anggota', style: text.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                decoration: InputDecoration(
                  hintText: 'Contoh: Ani',
                  errorText: _nameError,
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Warna identitas', style: text.labelLarge),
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
