import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'format.dart';

/// Pushes the balance summary to the home screen widget. Android reads the
/// values from Flutter's SharedPreferences (`FlutterSharedPreferences`, keys
/// prefixed with `flutter.`). iOS copies them into the App Group store used by
/// the WidgetKit extension.
class HomeWidgetService {
  const HomeWidgetService._();

  static const _channel = MethodChannel('keuangan/widget');

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get isIOS => !kIsWeb && Platform.isIOS;

  static Future<void> update({
    required int balance,
    required int walletCount,
    required bool hidden,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final label = hidden ? '••••••' : formatRupiah(balance);
      await prefs.setString('widget_balance_label', label);
      await prefs.setString('widget_summary', '$walletCount dompet aktif');
      await prefs.setString(
        'widget_updated_at',
        DateTime.now().toIso8601String(),
      );
      if (isAndroid || isIOS) {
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
