import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keuangan/app/app.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('large text on a small phone does not overflow main tabs',
      (tester) async {
    SharedPreferences.setMockInitialValues({'text_scale': 1.3});
    final prefs = await SharedPreferences.getInstance();

    final db = await tester.runAsync<AppDatabase>(() async {
      final database = AppDatabase(NativeDatabase.memory());
      await database.seedDefaultCategories();
      final walletId = await database.createWallet(
        WalletsCompanion.insert(
          name: 'Dompet Utama',
          type: WalletType.cash,
          initialBalance: const Value(1500000),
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
          date: DateTime(2026, 12, 1),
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

    tester.view.physicalSize = const Size(960, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const KeuanganApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final tab in ['Transaksi', 'Dompet', 'Laporan', 'Kalkulator', 'Home']) {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'tab $tab');
    }
  });
}
