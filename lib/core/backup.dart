import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'db/database.dart';

/// Backup format version written by [BackupService.exportData].
const int backupVersion = 2;

/// Reads a date written by `DataClass.toJson` (milliseconds) or an ISO string.
DateTime _parseDate(dynamic value) {
  if (value is DateTime) return value;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is String) return DateTime.parse(value);
  throw const FormatException('Tanggal tidak valid');
}

DateTime? _parseDateOrNull(dynamic value) =>
    value == null ? null : _parseDate(value);

class BackupService {
  BackupService(this.db);
  final AppDatabase db;

  /// Snapshot of every table as plain JSON-friendly maps.
  Future<Map<String, dynamic>> exportData() async {
    final wallets = await db.getWallets(includeArchived: true);
    final categories = await db.watchCategories(includeArchived: true).first;
    final transactions = await db
        .watchTransactions(const TransactionFilter())
        .first;
    final budgets = await db.watchBudgets(includeArchived: true).first;
    final goals = await db.watchSavingsGoals(includeArchived: true).first;
    final contributions = await db.watchContributions().first;
    final recurring = await db
        .watchRecurringTransactions(includeInactive: true)
        .first;
    final tagRules = await db.watchTagRules(includeInactive: true).first;
    final debts = await db.watchDebts(includeArchived: true).first;
    final debtPayments = await db.watchDebtPayments().first;
    final investments = await db
        .watchInvestments(includeArchived: true)
        .first;
    final members = await db
        .watchHouseholdMembers(includeArchived: true)
        .first;
    final categoryRules = await db
        .watchCategoryRules(includeInactive: true)
        .first;
    final splitBills = await db.watchSplitBills(includeArchived: true).first;
    final splitShares = await db.watchSplitShares().first;
    final templates = await db.watchTemplates().first;

    return {
      'version': backupVersion,
      'wallets': wallets.map((w) => w.toJson()).toList(),
      'categories': categories.map((c) => c.toJson()).toList(),
      'transactions': transactions.map((t) => t.entry.toJson()).toList(),
      'budgets': budgets.map((b) => b.toJson()).toList(),
      'savingsGoals': goals.map((g) => g.toJson()).toList(),
      'savingsContributions': contributions.map((c) => c.toJson()).toList(),
      'recurring': recurring.map((r) => r.toJson()).toList(),
      'tagRules': tagRules.map((r) => r.toJson()).toList(),
      'debts': debts.map((d) => d.toJson()).toList(),
      'debtPayments': debtPayments.map((p) => p.toJson()).toList(),
      'investments': investments.map((i) => i.toJson()).toList(),
      'householdMembers': members.map((m) => m.toJson()).toList(),
      'categoryRules': categoryRules.map((r) => r.toJson()).toList(),
      'splitBills': splitBills.map((b) => b.toJson()).toList(),
      'splitShares': splitShares.map((s) => s.toJson()).toList(),
      'templates': templates.map((t) => t.toJson()).toList(),
    };
  }

  Future<String> exportJson() async => jsonEncode(await exportData());

  Future<void> shareBackup() async {
    final json = await exportJson();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/keuangan-backup.json');
    await file.writeAsString(json, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: 'Backup Keuangan'),
    );
  }

  Future<bool> restoreFromFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (files.isEmpty) return false;
    final path = files.first.path;
    if (path == null) return false;
    final content = await File(path).readAsString();
    return restoreFromString(content);
  }

  /// Parses [content] and replaces the local data with it. Returns false when
  /// the backup is invalid or uses an unsupported version.
  Future<bool> restoreFromString(String content) async {
    final Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) return false;
      data = decoded;
    } catch (_) {
      return false;
    }
    return restoreData(data);
  }

  Future<bool> restoreData(Map<String, dynamic> data) async {
    final version = data['version'];
    if (version != 1 && version != backupVersion) return false;
    try {

    List<dynamic> list(String key) =>
        data[key] is List ? data[key] as List : const [];

    await db.transaction(() async {
      await db.delete(db.householdSplitShares).go();
      await db.delete(db.householdSplitBills).go();
      await db.delete(db.categoryRules).go();
      await db.delete(db.transactionTemplates).go();
      await db.delete(db.debtPayments).go();
      await db.delete(db.debts).go();
      await db.delete(db.investments).go();
      await db.delete(db.householdMembers).go();
      await db.delete(db.transactionEntries).go();
      await db.delete(db.budgets).go();
      await db.delete(db.savingsContributions).go();
      await db.delete(db.savingsGoals).go();
      await db.delete(db.recurringTransactions).go();
      await db.delete(db.tagRules).go();
      await db.delete(db.categories).go();
      await db.delete(db.wallets).go();

      for (final m in list('householdMembers')) {
        await db
            .into(db.householdMembers)
            .insert(
              HouseholdMembersCompanion.insert(
                name: m['name'] as String,
                colorValue: Value(m['colorValue'] as int?),
                archived: Value(m['archived'] as bool? ?? false),
              ).copyWith(id: Value(m['id'] as int)),
            );
      }
      for (final w in list('wallets')) {
        await db
            .into(db.wallets)
            .insert(
              WalletsCompanion.insert(
                name: w['name'] as String,
                type: WalletType.values[w['type'] as int],
                iconKey: Value(w['iconKey'] as String?),
                initialBalance: Value(w['initialBalance'] as int),
                colorValue: Value(w['colorValue'] as int?),
                currencyCode: Value(w['currencyCode'] as String? ?? 'IDR'),
                archived: Value(w['archived'] as bool? ?? false),
              ).copyWith(id: Value(w['id'] as int)),
            );
      }
      for (final c in list('categories')) {
        await db
            .into(db.categories)
            .insert(
              CategoriesCompanion.insert(
                name: c['name'] as String,
                kind: TransactionKind.values[c['kind'] as int],
                iconKey: Value(c['iconKey'] as String? ?? 'food'),
                colorValue: Value(c['colorValue'] as int?),
                archived: Value(c['archived'] as bool? ?? false),
              ).copyWith(id: Value(c['id'] as int)),
            );
      }
      for (final t in list('transactions')) {
        await db
            .into(db.transactionEntries)
            .insert(
              TransactionEntriesCompanion.insert(
                kind: TransactionKind.values[t['kind'] as int],
                amount: t['amount'] as int,
                walletId: t['walletId'] as int,
                toWalletId: Value(t['toWalletId'] as int?),
                categoryId: Value(t['categoryId'] as int?),
                date: _parseDate(t['date']),
                note: Value(t['note'] as String? ?? ''),
                tags: Value(t['tags'] as String? ?? ''),
                attachmentPath: Value(t['attachmentPath'] as String? ?? ''),
                memberId: Value(t['memberId'] as int?),
              ).copyWith(id: Value(t['id'] as int)),
            );
      }
      for (final b in list('budgets')) {
        await db
            .into(db.budgets)
            .insert(
              BudgetsCompanion.insert(
                categoryId: b['categoryId'] as int,
                amount: b['amount'] as int,
                currencyCode: Value(b['currencyCode'] as String? ?? 'IDR'),
                rollover: Value(b['rollover'] as bool? ?? false),
                period: BudgetPeriod.values[b['period'] as int],
                startDate: _parseDate(b['startDate']),
                endDate: Value(_parseDateOrNull(b['endDate'])),
                tag: Value(b['tag'] as String? ?? ''),
                archived: Value(b['archived'] as bool? ?? false),
              ).copyWith(id: Value(b['id'] as int)),
            );
      }
      for (final g in list('savingsGoals')) {
        await db
            .into(db.savingsGoals)
            .insert(
              SavingsGoalsCompanion.insert(
                name: g['name'] as String,
                targetAmount: g['targetAmount'] as int,
                initialAmount: Value(g['initialAmount'] as int? ?? 0),
                currencyCode: Value(g['currencyCode'] as String? ?? 'IDR'),
                deadline: Value(_parseDateOrNull(g['deadline'])),
                note: Value(g['note'] as String? ?? ''),
                archived: Value(g['archived'] as bool? ?? false),
              ).copyWith(id: Value(g['id'] as int)),
            );
      }
      for (final c in list('savingsContributions')) {
        await db
            .into(db.savingsContributions)
            .insert(
              SavingsContributionsCompanion.insert(
                goalId: c['goalId'] as int,
                amount: c['amount'] as int,
                walletId: Value(c['walletId'] as int?),
                entryId: Value(c['entryId'] as int?),
                date: _parseDate(c['date']),
                note: Value(c['note'] as String? ?? ''),
              ).copyWith(id: Value(c['id'] as int)),
            );
      }
      for (final r in list('recurring')) {
        await db
            .into(db.recurringTransactions)
            .insert(
              RecurringTransactionsCompanion.insert(
                kind: TransactionKind.values[r['kind'] as int],
                amount: r['amount'] as int,
                walletId: r['walletId'] as int,
                categoryId: Value(r['categoryId'] as int?),
                note: Value(r['note'] as String? ?? ''),
                frequency: RecurrenceFrequency.values[r['frequency'] as int],
                startDate: _parseDate(r['startDate']),
                nextDueDate: _parseDate(r['nextDueDate']),
                endDate: Value(_parseDateOrNull(r['endDate'])),
                active: Value(r['active'] as bool? ?? true),
              ).copyWith(id: Value(r['id'] as int)),
            );
      }
      for (final r in list('tagRules')) {
        await db
            .into(db.tagRules)
            .insert(
              TagRulesCompanion.insert(
                pattern: r['pattern'] as String,
                tag: r['tag'] as String,
                active: Value(r['active'] as bool? ?? true),
              ).copyWith(id: Value(r['id'] as int)),
            );
      }
      for (final d in list('debts')) {
        await db
            .into(db.debts)
            .insert(
              DebtsCompanion.insert(
                name: d['name'] as String,
                kind: DebtKind.values[d['kind'] as int],
                amount: d['amount'] as int,
                currencyCode: Value(d['currencyCode'] as String? ?? 'IDR'),
                dueDate: Value(_parseDateOrNull(d['dueDate'])),
                note: Value(d['note'] as String? ?? ''),
                archived: Value(d['archived'] as bool? ?? false),
              ).copyWith(id: Value(d['id'] as int)),
            );
      }
      for (final p in list('debtPayments')) {
        await db
            .into(db.debtPayments)
            .insert(
              DebtPaymentsCompanion.insert(
                debtId: p['debtId'] as int,
                amount: p['amount'] as int,
                date: _parseDate(p['date']),
                note: Value(p['note'] as String? ?? ''),
              ).copyWith(id: Value(p['id'] as int)),
            );
      }
      for (final i in list('investments')) {
        await db
            .into(db.investments)
            .insert(
              InvestmentsCompanion.insert(
                name: i['name'] as String,
                type: InvestmentType.values[i['type'] as int],
                investedAmount: i['investedAmount'] as int,
                currentValue: i['currentValue'] as int,
                currencyCode: Value(i['currencyCode'] as String? ?? 'IDR'),
                note: Value(i['note'] as String? ?? ''),
                archived: Value(i['archived'] as bool? ?? false),
              ).copyWith(id: Value(i['id'] as int)),
            );
      }
      for (final r in list('categoryRules')) {
        await db
            .into(db.categoryRules)
            .insert(
              CategoryRulesCompanion.insert(
                pattern: r['pattern'] as String,
                categoryId: r['categoryId'] as int,
                active: Value(r['active'] as bool? ?? true),
              ).copyWith(id: Value(r['id'] as int)),
            );
      }
      for (final b in list('splitBills')) {
        await db
            .into(db.householdSplitBills)
            .insert(
              HouseholdSplitBillsCompanion.insert(
                title: b['title'] as String,
                totalAmount: b['totalAmount'] as int,
                payerMemberId: b['payerMemberId'] as int,
                date: _parseDate(b['date']),
                note: Value(b['note'] as String? ?? ''),
                archived: Value(b['archived'] as bool? ?? false),
              ).copyWith(id: Value(b['id'] as int)),
            );
      }
      for (final s in list('splitShares')) {
        await db
            .into(db.householdSplitShares)
            .insert(
              HouseholdSplitSharesCompanion.insert(
                splitBillId: s['splitBillId'] as int,
                memberId: s['memberId'] as int,
                amount: s['amount'] as int,
                settled: Value(s['settled'] as bool? ?? false),
              ).copyWith(id: Value(s['id'] as int)),
            );
      }
      for (final t in list('templates')) {
        await db
            .into(db.transactionTemplates)
            .insert(
              TransactionTemplatesCompanion.insert(
                name: t['name'] as String,
                kind: TransactionKind.values[t['kind'] as int],
                amount: t['amount'] as int,
                walletId: Value(t['walletId'] as int?),
                categoryId: Value(t['categoryId'] as int?),
                note: Value(t['note'] as String? ?? ''),
                tags: Value(t['tags'] as String? ?? ''),
                memberId: Value(t['memberId'] as int?),
              ).copyWith(id: Value(t['id'] as int)),
            );
      }
    });
      return true;
    } catch (_) {
      return false;
    }
  }
}
