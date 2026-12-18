import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'format.dart';

/// Pushes the balance summary to the Android home screen widget. The widget
/// reads the same SharedPreferences file through Flutter's Android plugin
/// (`FlutterSharedPreferences`, keys prefixed with `flutter.`).
class HomeWidgetService {
  const HomeWidgetService._();

  static const _channel = MethodChannel('keuangan/widget');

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
      if (!kIsWeb && Platform.isAndroid) {
        await _channel.invokeMethod<void>('update');
      }
    } catch (_) {
      // A missing plugin or unsupported platform must not break the app.
    }
  }
}
