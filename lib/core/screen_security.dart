import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

/// Platform bridge for screen protection. On Android it sets FLAG_SECURE so
/// screenshots, screen recordings and the app switcher preview are blocked.
class ScreenSecurity {
  ScreenSecurity._();

  static const _channel = MethodChannel('keuangan/security');

  static Future<void> setEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod('setSecure', enabled);
    } catch (_) {
      // Not supported on this platform; keep the preference saved anyway.
    }
  }
}

class BlockScreenshotsController extends Notifier<bool> {
  static const key = 'block_screenshots';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(key) ?? false;

  Future<void> setEnabled(bool value) async {
    state = value;
    await ref.read(sharedPreferencesProvider).setBool(key, value);
    await ScreenSecurity.setEnabled(value);
  }

  Future<void> toggle() => setEnabled(!state);
}

final blockScreenshotsProvider =
    NotifierProvider<BlockScreenshotsController, bool>(
      BlockScreenshotsController.new,
    );
