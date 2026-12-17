import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_lock.dart';
import '../core/auth.dart';
import '../core/motion.dart';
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
      builder: (context, child) =>
          _AppGate(child: child ?? const SizedBox.shrink()),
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

/// Applies app lock and the reduced motion preference without rebuilding the
/// whole router when either setting changes.
class _AppGate extends ConsumerWidget {
  const _AppGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = ref.watch(appLockedProvider);
    final loggedIn = ref.watch(loggedInProvider);
    final reduceMotion = ref.watch(reduceMotionProvider);
    final content = Stack(
      children: [
        child,
        if (loggedIn && locked) const Positioned.fill(child: AppLockScreen()),
      ],
    );
    final media = MediaQuery.maybeOf(context);
    if (media == null) return content;
    return MediaQuery(
      data: media.copyWith(
        disableAnimations: media.disableAnimations || reduceMotion,
      ),
      child: content,
    );
  }
}
