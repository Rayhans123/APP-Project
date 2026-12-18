import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/app/app.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pumps the app with one income and one expense inside the current month so
/// the report charts have data to lay out.
Future<ProviderContainer> _pumpApp(
  WidgetTester tester, {
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final now = DateTime.now();

  final db = await tester.runAsync<AppDatabase>(() async {
    final database = AppDatabase(NativeDatabase.memory());
    await database.seedDefaultCategories();
    final walletId = await database.createWallet(
      WalletsCompanion.insert(
        name: 'Dompet Utama',
        type: WalletType.cash,
        initialBalance: const Value(500000),
      ),
    );
    final categories = await database.watchCategories().first;
    final food = categories.firstWhere((c) => c.name == 'Makanan');
    final salary = categories.firstWhere((c) => c.name == 'Gaji');
    await database.createTransaction(
      TransactionEntriesCompanion.insert(
        kind: TransactionKind.income,
        amount: 750000,
        walletId: walletId,
        categoryId: Value(salary.id),
        date: DateTime(now.year, now.month, 2),
      ),
    );
    await database.createTransaction(
      TransactionEntriesCompanion.insert(
        kind: TransactionKind.expense,
        amount: 150000,
        walletId: walletId,
        categoryId: Value(food.id),
        date: DateTime(now.year, now.month, 3),
      ),
    );
    return database;
  });

  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      databaseProvider.overrideWithValue(db!),
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const KeuanganApp()),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));

  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Laporan'),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));

  return container;
}

void main() {
  testWidgets('reports screen shows current month totals without overflow', (
    tester,
  ) async {
    // Tall viewport so the whole report lays out without scrolling.
    await _pumpApp(tester, size: const Size(1080, 9000));

    expect(tester.takeException(), isNull);
    expect(find.text('Ringkasan'), findsOneWidget);
    expect(find.text('Rp 750.000'), findsWidgets);
    expect(find.text('Rp 150.000'), findsWidgets);
    expect(find.text('Makanan'), findsWidgets);
  });

  testWidgets('budget and savings screens open from the report tab', (
    tester,
  ) async {
    await _pumpApp(tester, size: const Size(1080, 9000));

    await tester.tap(find.text('Anggaran'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Belum ada anggaran'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Target Tabungan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Belum ada target tabungan'), findsOneWidget);
  });

  testWidgets('recurring and forecast screens open from the report tab', (
    tester,
  ) async {
    await _pumpApp(tester, size: const Size(1080, 9000));

    expect(find.text('Ekspor'), findsOneWidget);

    await tester.tap(find.text('Transaksi Berulang'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Belum ada jadwal berulang'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Perkiraan Keuangan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Only the current month has data, so no estimate can be produced yet.
    expect(find.text('Estimasi belum tersedia'), findsOneWidget);
  });
}
