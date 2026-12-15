import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';

/// PIN gate for the app. Only a salted hash is stored, never the PIN itself.
class AppLock {
  AppLock(this._prefs);

  static const _pinKey = 'app_lock_pin';
  static const int minLength = 4;
  static const int maxLength = 6;

  final SharedPreferences _prefs;

  bool get isEnabled => (_prefs.getString(_pinKey) ?? '').isNotEmpty;

  static String _hash(String pin) =>
      sha256.convert(utf8.encode('keuangan:$pin')).toString();

  Future<void> setPin(String pin) => _prefs.setString(_pinKey, _hash(pin));

  Future<void> disable() => _prefs.remove(_pinKey);

  bool verify(String pin) => _prefs.getString(_pinKey) == _hash(pin);
}

final appLockProvider = Provider<AppLock>(
  (ref) => AppLock(ref.watch(sharedPreferencesProvider)),
);

/// True while the app is waiting for the PIN. The app starts locked when a PIN
/// is already set.
class AppLockController extends Notifier<bool> {
  @override
  bool build() => ref.watch(appLockProvider).isEnabled;

  void lock() => state = ref.read(appLockProvider).isEnabled;

  void unlock() => state = false;
}

final appLockedProvider = NotifierProvider<AppLockController, bool>(
  AppLockController.new,
);
