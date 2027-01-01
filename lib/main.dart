import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/app_lock.dart';
import 'core/auth.dart';
import 'core/db/database.dart';
import 'core/notification_checks.dart';
import 'core/notifications.dart';
import 'core/providers.dart';
import 'core/recurring.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Every startup step is guarded: a missing plugin on one platform (web,
  // phone, desktop) must never leave the user with a blank screen.
  try {
    await initializeDateFormatting('id_ID');
    await initializeDateFormatting('en_US');
  } catch (_) {}

  final prefs = await SharedPreferences.getInstance();
  final database = AppDatabase();
  final auth = AuthService(prefs);
  await auth.init();
  final appLock = AppLock(prefs);
  await appLock.init();

  try {
    await database.seedDefaultCategories();
  } catch (error, stack) {
    debugPrint('Seed kategori gagal: $error\n$stack');
  }

  try {
    await NotificationService.instance.init();
  } catch (error) {
    debugPrint('Notifikasi tidak tersedia: $error');
  }

  // Automatic posting is opt-in and runs before the first screen reads data.
  if (prefs.getBool(AutoPostRecurringController.key) ?? false) {
    try {
      final posted = await autoPostDueRecurring(database);
      if (posted > 0) {
        await NotificationService.instance.show(
          id: 3000,
          title: 'Transaksi berulang dicatat',
          body: '$posted transaksi berulang dibuat otomatis.',
        );
      }
    } catch (error) {
      debugPrint('Auto-post transaksi berulang gagal: $error');
    }
  }

  // Fire-and-forget startup notification checks.
  runNotificationChecks(
    database,
    recurring: prefs.getBool(NotificationPrefsController.recurringKey) ?? true,
    budget: prefs.getBool(NotificationPrefsController.budgetKey) ?? true,
  ).catchError((Object error) {
    debugPrint('Cek notifikasi gagal: $error');
  });

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        sharedPreferencesProvider.overrideWithValue(prefs),
        authServiceProvider.overrideWithValue(auth),
        appLockProvider.overrideWithValue(appLock),
      ],
      child: const KeuanganApp(),
    ),
  );
}
