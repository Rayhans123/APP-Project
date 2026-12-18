import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/app/app.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _pumpApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  final db = await tester.runAsync<AppDatabase>(() async {
    final database = AppDatabase(NativeDatabase.memory());
    await database.seedDefaultCategories();

    final walletId = await database.createWallet(
      WalletsCompanion.insert(
        name: 'Dompet Utama',
        type: WalletType.cash,
        initialBalance: const Value(100000),
      ),
    );
    final categories = await database.watchCategories().first;
    final food = categories.firstWhere((c) => c.name == 'Makanan');
    await database.createTransaction(
      TransactionEntriesCompanion.insert(
        kind: TransactionKind.expense,
        amount: 25000,
        walletId: walletId,
        categoryId: Value(food.id),
        date: DateTime(2026, 11, 25),
        note: const Value('makan siang'),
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
  // Let the rolling numbers and staggered entrance animations finish.
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('dashboard renders balances and recent transactions', (
    tester,
  ) async {
    await _pumpApp(tester);

    expect(find.text('Total Saldo'), findsOneWidget);
    expect(find.text('Rp 75.000'), findsWidgets);
    expect(find.text('Dompet & Rekening'), findsOneWidget);
    expect(find.text('Belum ada transaksi'), findsNothing);
  });

  testWidgets('main tabs render on a small phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await _pumpApp(tester);

    for (final tab in [
      'Transaksi',
      'Dompet',
      'Laporan',
      'Kalkulator',
      'Home',
    ]) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(tester.takeException(), isNull);
  });
}
