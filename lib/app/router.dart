import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/attachments.dart';
import '../core/auth.dart';
import '../core/db/database.dart';
import '../features/auth/login_screen.dart';
import '../features/calculators/calculators_screen.dart';
import '../features/categories/categories_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/debts/debts_screen.dart';
import '../features/forecast/forecast_screen.dart';
import '../features/household/household_screen.dart';
import '../features/investments/investments_screen.dart';
import '../features/planning/budgets_screen.dart';
import '../features/planning/savings_goals_screen.dart';
import '../features/recurring/recurring_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/rules/tag_rules_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/transactions/transaction_form_screen.dart';
import '../features/transactions/transactions_screen.dart';
import '../features/wallets/transfer_screen.dart';
import '../features/wallets/wallets_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // Re-evaluate redirects whenever the login state changes.
  final refresh = ValueNotifier<int>(0);
  ref.listen<bool>(loggedInProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = ref.read(loggedInProvider);
      final atLogin = state.matchedLocation == '/login';
      if (!loggedIn) return atLogin ? null : '/login';
      if (atLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                builder: (context, state) => TransactionsScreen(
                  initialTag: state.uri.queryParameters['tag'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/wallets',
                builder: (context, state) => const WalletsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/reports',
                builder: (context, state) => const ReportsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calculators',
                builder: (context, state) => const CalculatorsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/transaction/new',
        builder: (context, state) {
          final kind = state.uri.queryParameters['kind'];
          final source = state.uri.queryParameters['source'];
          return TransactionFormScreen(
            initialKind: kind == 'income'
                ? TransactionKind.income
                : TransactionKind.expense,
            initialAttachmentSource: source == 'camera'
                ? AttachmentSource.camera
                : source == 'gallery'
                ? AttachmentSource.gallery
                : null,
          );
        },
      ),
      GoRoute(
        path: '/transaction/:id/edit',
        builder: (context, state) => TransactionFormScreen(
          transactionId: int.tryParse(state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/transfer',
        builder: (context, state) => const TransferScreen(),
      ),
      GoRoute(
        path: '/manage-wallets',
        builder: (context, state) => const WalletsScreen(),
      ),
      GoRoute(
        path: '/categories',
        builder: (context, state) => const CategoriesScreen(),
      ),
      GoRoute(
        path: '/budgets',
        builder: (context, state) => const BudgetsScreen(),
      ),
      GoRoute(
        path: '/savings-goals',
        builder: (context, state) => const SavingsGoalsScreen(),
      ),
      GoRoute(
        path: '/recurring',
        builder: (context, state) => const RecurringScreen(),
      ),
      GoRoute(
        path: '/forecast',
        builder: (context, state) => const ForecastScreen(),
      ),
      GoRoute(
        path: '/household',
        builder: (context, state) => const HouseholdScreen(),
      ),
      GoRoute(
        path: '/investments',
        builder: (context, state) => const InvestmentsScreen(),
      ),
      GoRoute(
        path: '/debts',
        builder: (context, state) => const DebtsScreen(),
      ),
      GoRoute(
        path: '/tag-rules',
        builder: (context, state) => const TagRulesScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
