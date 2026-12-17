import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/db/database.dart';
import 'core/notification_checks.dart';
import 'core/notifications.dart';
import 'core/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Every startup step is guarded: a missing plugin on one platform (web,
  // phone, desktop) must never leave the user with a blank screen.
  try {
    await initializeDateFormatting('id_ID');
  } catch (_) {}

  final prefs = await SharedPreferences.getInstance();
  final database = AppDatabase();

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

  // Fire-and-forget startup notification checks.
  runNotificationChecks(database).catchError((Object error) {
    debugPrint('Cek notifikasi gagal: $error');
  });

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const KeuanganApp(),
    ),
  );
}
