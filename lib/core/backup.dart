import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'db/database.dart';

class BackupService {
  BackupService(this.db);
  final AppDatabase db;

  Future<String> exportJson() async {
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

    final payload = {
      'version': 1,
      'wallets': wallets.map((w) => w.toJson()).toList(),
      'categories': categories.map((c) => c.toJson()).toList(),
      'transactions': transactions.map((t) => t.entry.toJson()).toList(),
      'budgets': budgets.map((b) => b.toJson()).toList(),
      'savingsGoals': goals.map((g) => g.toJson()).toList(),
      'savingsContributions': contributions.map((c) => c.toJson()).toList(),
      'recurring': recurring.map((r) => r.toJson()).toList(),
    };
    return jsonEncode(payload);
  }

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
    final data = jsonDecode(content) as Map<String, dynamic>;
    if (data['version'] != 1) return false;

    await db.transaction(() async {
      await db.delete(db.transactionEntries).go();
      await db.delete(db.budgets).go();
      await db.delete(db.savingsContributions).go();
      await db.delete(db.savingsGoals).go();
      await db.delete(db.recurringTransactions).go();
      await db.delete(db.categories).go();
      await db.delete(db.wallets).go();

      for (final w in (data['wallets'] as List)) {
        await db
            .into(db.wallets)
            .insert(
              WalletsCompanion.insert(
                name: w['name'] as String,
                type: WalletType.values[w['type'] as int],
                iconKey: Value(w['iconKey'] as String?),
                initialBalance: Value(w['initialBalance'] as int),
                colorValue: Value(w['colorValue'] as int?),
                archived: Value(w['archived'] as bool),
              ).copyWith(id: Value(w['id'] as int)),
            );
      }
      for (final c in (data['categories'] as List)) {
        await db
            .into(db.categories)
            .insert(
              CategoriesCompanion.insert(
                name: c['name'] as String,
                kind: TransactionKind.values[c['kind'] as int],
                iconKey: Value(c['iconKey'] as String? ?? 'food'),
                colorValue: Value(c['colorValue'] as int?),
                archived: Value(c['archived'] as bool),
              ).copyWith(id: Value(c['id'] as int)),
            );
      }
      for (final t in (data['transactions'] as List)) {
        await db
            .into(db.transactionEntries)
            .insert(
              TransactionEntriesCompanion.insert(
                kind: TransactionKind.values[t['kind'] as int],
                amount: t['amount'] as int,
                walletId: t['walletId'] as int,
                toWalletId: Value(t['toWalletId'] as int?),
                categoryId: Value(t['categoryId'] as int?),
                date: DateTime.parse(t['date'] as String),
                note: Value(t['note'] as String? ?? ''),
                tags: Value(t['tags'] as String? ?? ''),
              ).copyWith(id: Value(t['id'] as int)),
            );
      }
      for (final b in (data['budgets'] as List)) {
        await db
            .into(db.budgets)
            .insert(
              BudgetsCompanion.insert(
                categoryId: b['categoryId'] as int,
                amount: b['amount'] as int,
                period: BudgetPeriod.values[b['period'] as int],
                startDate: DateTime.parse(b['startDate'] as String),
                endDate: Value(
                  b['endDate'] == null
                      ? null
                      : DateTime.parse(b['endDate'] as String),
                ),
                archived: Value(b['archived'] as bool),
              ).copyWith(id: Value(b['id'] as int)),
            );
      }
      for (final g in (data['savingsGoals'] as List)) {
        await db
            .into(db.savingsGoals)
            .insert(
              SavingsGoalsCompanion.insert(
                name: g['name'] as String,
                targetAmount: g['targetAmount'] as int,
                initialAmount: Value(g['initialAmount'] as int? ?? 0),
                deadline: Value(
                  g['deadline'] == null
                      ? null
                      : DateTime.parse(g['deadline'] as String),
                ),
                note: Value(g['note'] as String? ?? ''),
                archived: Value(g['archived'] as bool),
              ).copyWith(id: Value(g['id'] as int)),
            );
      }
      for (final c in (data['savingsContributions'] as List)) {
        await db
            .into(db.savingsContributions)
            .insert(
              SavingsContributionsCompanion.insert(
                goalId: c['goalId'] as int,
                amount: c['amount'] as int,
                date: DateTime.parse(c['date'] as String),
                note: Value(c['note'] as String? ?? ''),
              ).copyWith(id: Value(c['id'] as int)),
            );
      }
      for (final r in (data['recurring'] as List)) {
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
                startDate: DateTime.parse(r['startDate'] as String),
                nextDueDate: DateTime.parse(r['nextDueDate'] as String),
                endDate: Value(
                  r['endDate'] == null
                      ? null
                      : DateTime.parse(r['endDate'] as String),
                ),
                active: Value(r['active'] as bool),
              ).copyWith(id: Value(r['id'] as int)),
            );
      }
    });
    return true;
  }
}
