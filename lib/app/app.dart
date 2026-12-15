import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_lock.dart';
import '../core/notification_checks.dart';
import '../core/planning.dart';
import '../core/providers.dart';
import '../features/settings/app_lock_screen.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class KeuanganApp extends ConsumerWidget {
  const KeuanganApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Check budget warnings again whenever transactions or budgets change.
    ref.listen<AsyncValue<List<BudgetProgress>>>(budgetProgressProvider, (
      previous,
      next,
    ) {
      final items = next.value;
      if (items == null) return;
      unawaited(
        checkBudgetNotifications(items).catchError(
          (Object error) => debugPrint('Cek anggaran gagal: $error'),
        ),
      );
    });

    return MaterialApp.router(
      title: 'Keuangan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        final locked = ref.watch(appLockedProvider);
        return Stack(
          children: [
            child ?? const SizedBox.shrink(),
            if (locked) const Positioned.fill(child: AppLockScreen()),
          ],
        );
      },
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
