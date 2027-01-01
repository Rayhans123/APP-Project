import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_lock.dart';
import '../core/auth.dart';
import '../core/cloud_sync.dart';
import '../core/db/database.dart';
import '../core/exchange_rates.dart';
import '../core/motion.dart';
import '../core/notification_checks.dart';
import '../core/planning.dart';
import '../core/providers.dart';
import '../core/screen_security.dart';
import '../core/widget_service.dart';
import '../features/settings/app_lock_screen.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class KeuanganApp extends ConsumerWidget {
  const KeuanganApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    // Keep the global formatters in sync with the chosen settings.
    ref.watch(primaryCurrencyProvider);
    final language = ref.watch(languageProvider);
    final notificationPrefs = ref.watch(notificationPrefsProvider);
    ref.listen<bool>(blockScreenshotsProvider, (_, next) {
      unawaited(ScreenSecurity.setEnabled(next));
    });

    // Check budget warnings again whenever transactions or budgets change.
    ref.listen<AsyncValue<List<BudgetProgress>>>(budgetProgressProvider, (
      previous,
      next,
    ) {
      final items = next.value;
      if (items == null) return;
      if (!notificationPrefs.budget) return;
      unawaited(
        checkBudgetNotifications(items).catchError(
          (Object error) => debugPrint('Cek anggaran gagal: $error'),
        ),
      );
    });

    return MaterialApp.router(
      title: 'Finora',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => _AppGate(
        child: _StartupTasks(
          child: _WidgetSummarySync(
            child: _CloudChangeTracker(child: child ?? const SizedBox.shrink()),
          ),
        ),
      ),
      locale: Locale(language, language == 'id' ? 'ID' : 'US'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}


/// Runs quiet startup work: refresh stale exchange rates once a day.
class _StartupTasks extends ConsumerStatefulWidget {
  const _StartupTasks({required this.child});

  final Widget child;

  @override
  ConsumerState<_StartupTasks> createState() => _StartupTasksState();
}

class _StartupTasksState extends ConsumerState<_StartupTasks>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (liveRatesAvailable) {
        unawaited(
          ref
              .read(exchangeRatesProvider.notifier)
              .refreshIfStale()
              .catchError((Object error) {
                debugPrint('Pembaruan kurs gagal: $error');
                return false;
              }),
        );
      }
      unawaited(_autoSync());
      if (ref.read(blockScreenshotsProvider)) {
        unawaited(ScreenSecurity.setEnabled(true));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pull the latest market rates again whenever the app comes back.
    if (state == AppLifecycleState.resumed && liveRatesAvailable) {
      unawaited(
        ref
            .read(exchangeRatesProvider.notifier)
            .refreshIfStale()
            .catchError((Object error) {
              debugPrint('Pembaruan kurs gagal: $error');
              return false;
            }),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _autoSync() async {
    if (!ref.read(autoCloudSyncProvider)) return;
    try {
      final auth = ref.read(authServiceProvider);
      final service = CloudSyncService(
        db: ref.read(databaseProvider),
        prefs: ref.read(sharedPreferencesProvider),
        tokenOverride: auth.accessToken,
        userIdOverride: auth.userId,
      );
      await service.autoSyncIfNeeded();
    } catch (error) {
      debugPrint('Sinkronisasi otomatis gagal: $error');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Keeps the Android home screen widget in sync with the current balance.
class _WidgetSummarySync extends ConsumerStatefulWidget {
  const _WidgetSummarySync({required this.child});

  final Widget child;

  @override
  ConsumerState<_WidgetSummarySync> createState() => _WidgetSummarySyncState();
}

class _WidgetSummarySyncState extends ConsumerState<_WidgetSummarySync> {
  StreamSubscription<String>? _launchSub;
  String? _pendingAction;

  @override
  void initState() {
    super.initState();
    HomeWidgetService.init();
    _launchSub = HomeWidgetService.launchActions.listen(_handleLaunch);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _sync();
      final action = await HomeWidgetService.takeLaunchAction();
      if (action != null) _handleLaunch(action);
    });
  }

  @override
  void dispose() {
    _launchSub?.cancel();
    super.dispose();
  }

  void _handleLaunch(String action) {
    if (!mounted) return;
    final location = HomeWidgetService.quickAddRouteFor(action);
    if (location == null) return;
    if (!ref.read(loggedInProvider)) {
      _pendingAction = action;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(routerProvider).push(location));
    });
  }

  void _sync() {
    if (!mounted) return;
    final balances = ref.read(activeWalletBalancesProvider).value;
    final count =
        balances?.where((item) => !item.wallet.archived).length ?? 0;
    final transactions =
        ref.read(transactionsProvider).value ?? const <TransactionDetails>[];
    final convert = ref.read(amountConverterProvider);
    unawaited(
      syncHomeWidget(
        transactions: transactions,
        convert: convert,
        balance: ref.read(totalBalanceProvider),
        walletCount: count,
        hidden: ref.read(hideBalanceProvider),
        wallets: buildWidgetWallets(
          balances: balances ?? const [],
          convert: convert,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(totalBalanceProvider, (_, _) => _sync());
    ref.listen<bool>(hideBalanceProvider, (_, _) => _sync());
    ref.listen<PeriodSummary>(currentMonthSummaryProvider, (_, _) => _sync());
    // Refresh widget totals when the latest exchange rates arrive.
    ref.listen<Map<String, double>>(exchangeRatesProvider, (_, _) => _sync());
    ref.listen<bool>(loggedInProvider, (_, next) {
      final action = _pendingAction;
      if (next && action != null) {
        _pendingAction = null;
        _handleLaunch(action);
      }
    });
    return widget.child;
  }
}

/// Marks local data as changed after the first frame so cloud sync can tell
/// whether this device has newer data than the cloud.
class _CloudChangeTracker extends ConsumerStatefulWidget {
  const _CloudChangeTracker({required this.child});

  final Widget child;

  @override
  ConsumerState<_CloudChangeTracker> createState() =>
      _CloudChangeTrackerState();
}

class _CloudChangeTrackerState extends ConsumerState<_CloudChangeTracker> {
  bool _ready = false;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ready = true;
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  void _mark() {
    if (!_ready) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if ((prefs.getString('supabase_user_id') ?? '').isEmpty) return;
    unawaited(
      prefs.setInt(
        CloudSyncService.localChangeKey,
        DateTime.now().millisecondsSinceEpoch,
      ),
    );
    if (!ref.read(autoCloudSyncProvider)) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(seconds: 10), () {
      if (!mounted) return;
      final auth = ref.read(authServiceProvider);
      final service = CloudSyncService(
        db: ref.read(databaseProvider),
        prefs: ref.read(sharedPreferencesProvider),
        tokenOverride: auth.accessToken,
        userIdOverride: auth.userId,
      );
      unawaited(
        service.autoSyncIfNeeded().catchError((Object error) {
          debugPrint('Sinkronisasi otomatis gagal: $error');
          return null;
        }),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(transactionsProvider, (_, _) => _mark());
    ref.listen(allWalletsProvider, (_, _) => _mark());
    ref.listen(categoriesProvider, (_, _) => _mark());
    ref.listen(budgetsProvider, (_, _) => _mark());
    ref.listen(allSavingsGoalsProvider, (_, _) => _mark());
    ref.listen(contributionsProvider, (_, _) => _mark());
    ref.listen(recurringRulesProvider, (_, _) => _mark());
    ref.listen(debtsProvider, (_, _) => _mark());
    ref.listen(investmentsProvider, (_, _) => _mark());
    ref.listen(householdMembersProvider, (_, _) => _mark());
    ref.listen(categoryRulesProvider, (_, _) => _mark());
    ref.listen(splitBillsProvider, (_, _) => _mark());
    ref.listen(templatesProvider, (_, _) => _mark());
    return widget.child;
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
    final textScale = ref.watch(textScaleProvider);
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
        textScaler: TextScaler.linear(textScale),
      ),
      child: content,
    );
  }
}
