import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'currencies.dart';
import 'db/database.dart';
import 'format.dart';
import 'reports.dart';

/// Home screen widget designs the user can pick in Settings.
abstract final class WidgetStyle {
  static const styleKey = 'widget_style';
  static const ringkasan = 'ringkasan';
  static const grafik = 'grafik';
  static const minimal = 'minimal';

  static const values = [ringkasan, grafik, minimal];

  static String normalize(String? value) =>
      values.contains(value) ? value! : ringkasan;
}

/// Pushes the balance summary to the home screen widget. Android reads the
/// values from Flutter's SharedPreferences (`FlutterSharedPreferences`, keys
/// prefixed with `flutter.`). iOS copies them into the App Group store used by
/// the WidgetKit extension.
///
/// The widget can also send actions back to the app (for example "quick add"
/// pressed straight from the home screen). Those actions are delivered by the
/// native widget through the same method channel.
class HomeWidgetService {
  const HomeWidgetService._();

  static const _channel = MethodChannel('keuangan/widget');

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get isIOS => !kIsWeb && Platform.isIOS;
  static bool get isSupported => isAndroid || isIOS;

  static final StreamController<String> _launchController =
      StreamController<String>.broadcast();

  static Stream<String> get launchActions => _launchController.stream;

  static String? _pendingLaunch;
  static bool _initialized = false;

  /// Installs the method channel handler once, before the first frame.
  static void init() {
    if (_initialized) return;
    _initialized = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'launchAction') {
        final action = call.arguments?.toString() ?? '';
        if (action.isNotEmpty) {
          _pendingLaunch = action;
          _launchController.add(action);
        }
      }
      return null;
    });
  }

  /// Returns and clears the action that launched the app from the widget.
  static Future<String?> takeLaunchAction() async {
    if (!isSupported) return null;
    try {
      final action = await _channel.invokeMethod<String>('getLaunchAction');
      if (action != null && action.isNotEmpty) {
        _pendingLaunch = null;
        return action;
      }
    } catch (_) {
      // No native side (e.g. tests) must not break startup.
    }
    final pending = _pendingLaunch;
    _pendingLaunch = null;
    return pending;
  }

  /// Maps a widget action name to a route inside the app.
  static String? quickAddRouteFor(String action) {
    if (!action.startsWith('quick_add')) return null;
    return action.contains('income')
        ? '/transaction/new?kind=income'
        : '/transaction/new?kind=expense';
  }

  static Future<String> style() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return WidgetStyle.normalize(prefs.getString(WidgetStyle.styleKey));
    } catch (_) {
      return WidgetStyle.ringkasan;
    }
  }

  static Future<void> setStyle(String style) async {
    try {
      final normalized = WidgetStyle.normalize(style);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(WidgetStyle.styleKey, normalized);
      if (isSupported) {
        await _channel.invokeMethod<void>('update');
      }
    } catch (_) {
      // Missing plugin or unsupported platform must not break the app.
    }
  }

  static Future<void> update({
    required int balance,
    required int walletCount,
    required bool hidden,
    int todayIncome = 0,
    int todayExpense = 0,
    int monthIncome = 0,
    int monthExpense = 0,
    List<int> chartIncome = const [],
    List<int> chartExpense = const [],
    List<String> chartLabels = const [],
    String? style,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final actual = formatRupiah(balance);
      await prefs.setString('widget_balance_value', actual);
      await prefs.setString('widget_balance_label', hidden ? '••••••' : actual);
      await prefs.setBool('widget_balance_hidden', hidden);
      await prefs.setString('widget_summary', '$walletCount dompet aktif');
      await prefs.setString('widget_today_income', formatRupiah(todayIncome));
      await prefs.setString('widget_today_expense', formatRupiah(todayExpense));
      await prefs.setString('widget_month_income', formatRupiah(monthIncome));
      await prefs.setString('widget_month_expense', formatRupiah(monthExpense));
      await prefs.setString('widget_chart_income', chartIncome.join(','));
      await prefs.setString('widget_chart_expense', chartExpense.join(','));
      await prefs.setString('widget_chart_labels', chartLabels.join(','));
      await prefs.setString(
        WidgetStyle.styleKey,
        WidgetStyle.normalize(
          style ?? prefs.getString(WidgetStyle.styleKey),
        ),
      );
      await prefs.setString(
        'widget_updated_at',
        DateTime.now().toIso8601String(),
      );
      if (isSupported) {
        await _channel.invokeMethod<void>('update');
      }
    } catch (_) {
      // A missing plugin or unsupported platform must not break the app.
    }
  }

  /// True when the launcher supports the "add widget" pin dialog.
  static Future<bool> canPin() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('canPin') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Asks Android to show the pin widget confirmation dialog.
  static Future<bool> requestPin() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('pin') ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// All values the home screen widget shows, computed from local data.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.balance,
    required this.walletCount,
    required this.hidden,
    required this.todayIncome,
    required this.todayExpense,
    required this.monthIncome,
    required this.monthExpense,
    required this.chartIncome,
    required this.chartExpense,
    required this.chartLabels,
  });

  final int balance;
  final int walletCount;
  final bool hidden;
  final int todayIncome;
  final int todayExpense;
  final int monthIncome;
  final int monthExpense;
  final List<int> chartIncome;
  final List<int> chartExpense;
  final List<String> chartLabels;
}

WidgetSnapshot buildWidgetSnapshot({
  required List<TransactionDetails> transactions,
  required AmountConverter convert,
  required int balance,
  required int walletCount,
  required bool hidden,
  DateTime? now,
}) {
  final anchor = now ?? DateTime.now();
  var todayIncome = 0;
  var todayExpense = 0;
  var monthIncome = 0;
  var monthExpense = 0;
  for (final item in transactions) {
    final entry = item.entry;
    if (entry.kind == TransactionKind.transfer) continue;
    final date = entry.date;
    final amount = convert(entry.amount, item.wallet.currencyCode);
    final isIncome = entry.kind == TransactionKind.income;
    if (date.year == anchor.year && date.month == anchor.month) {
      if (isIncome) {
        monthIncome += amount;
      } else {
        monthExpense += amount;
      }
      if (date.day == anchor.day) {
        if (isIncome) {
          todayIncome += amount;
        } else {
          todayExpense += amount;
        }
      }
    }
  }
  final trend = buildTrend(
    transactions: transactions,
    period: ReportPeriod.daily,
    anchor: anchor,
    length: 7,
    converter: convert,
  );
  return WidgetSnapshot(
    balance: balance,
    walletCount: walletCount,
    hidden: hidden,
    todayIncome: todayIncome,
    todayExpense: todayExpense,
    monthIncome: monthIncome,
    monthExpense: monthExpense,
    chartIncome: [for (final slice in trend) slice.income],
    chartExpense: [for (final slice in trend) slice.expense],
    chartLabels: [for (final slice in trend) formatShortDate(slice.start)],
  );
}

/// Computes and pushes the widget data in one call.
Future<void> syncHomeWidget({
  required List<TransactionDetails> transactions,
  required AmountConverter convert,
  required int balance,
  required int walletCount,
  required bool hidden,
  String? style,
}) {
  final snapshot = buildWidgetSnapshot(
    transactions: transactions,
    convert: convert,
    balance: balance,
    walletCount: walletCount,
    hidden: hidden,
  );
  return HomeWidgetService.update(
    balance: snapshot.balance,
    walletCount: snapshot.walletCount,
    hidden: snapshot.hidden,
    todayIncome: snapshot.todayIncome,
    todayExpense: snapshot.todayExpense,
    monthIncome: snapshot.monthIncome,
    monthExpense: snapshot.monthExpense,
    chartIncome: snapshot.chartIncome,
    chartExpense: snapshot.chartExpense,
    chartLabels: snapshot.chartLabels,
    style: style,
  );
}

