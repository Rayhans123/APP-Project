import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';
import 'secret_hash.dart';

/// PIN gate for the app. Only a salted PBKDF2 hash is stored, never the PIN.
class AppLock {
  AppLock(this._prefs);

  static const _pinKey = 'app_lock_pin';
  static const _failKey = 'app_lock_fail_count';
  static const _lockUntilKey = 'app_lock_lock_until';
  static const int minLength = 4;
  static const int maxLength = 6;
  static const int maxAttempts = 5;
  static const Duration lockDuration = Duration(seconds: 30);

  final SharedPreferences _prefs;

  bool get isEnabled => (_prefs.getString(_pinKey) ?? '').isNotEmpty;

  static String _legacyHash(String pin) =>
      sha256.convert(utf8.encode('keuangan:$pin')).toString();

  Future<void> setPin(String pin) async {
    await _prefs.setString(_pinKey, await SecretHash.create(pin));
    await _clearFailures();
  }

  Future<void> disable() async {
    await _prefs.remove(_pinKey);
    await _clearFailures();
  }

  /// Time left before another PIN attempt is allowed.
  Duration get retryAfter {
    final remaining =
        (_prefs.getInt(_lockUntilKey) ?? 0) -
        DateTime.now().millisecondsSinceEpoch;
    return remaining > 0 ? Duration(milliseconds: remaining) : Duration.zero;
  }

  static String tooManyAttemptsMessage(Duration wait) =>
      'Terlalu banyak percobaan. Coba lagi dalam '
      '${wait.inSeconds.clamp(1, 999)} detik.';

  Future<void> _clearFailures() async {
    await _prefs.remove(_failKey);
    await _prefs.remove(_lockUntilKey);
  }

  void _recordFailure() {
    final count = (_prefs.getInt(_failKey) ?? 0) + 1;
    if (count >= maxAttempts) {
      _prefs.setInt(_failKey, 0);
      _prefs.setInt(
        _lockUntilKey,
        DateTime.now().add(lockDuration).millisecondsSinceEpoch,
      );
    } else {
      _prefs.setInt(_failKey, count);
    }
  }

  bool verify(String pin) {
    if (retryAfter > Duration.zero) return false;
    final stored = _prefs.getString(_pinKey) ?? '';
    if (stored.isEmpty) return false;
    final isPbkdf2 = stored.startsWith('pbkdf2\$');
    final ok = isPbkdf2
        ? SecretHash.verify(pin, stored)
        : SecretHash.constantTimeStringEquals(stored, _legacyHash(pin));
    if (ok) {
      _clearFailures();
      if (!isPbkdf2) {
        // Upgrade old unsalted hash after a successful unlock.
        SecretHash.create(pin).then((value) => _prefs.setString(_pinKey, value));
      }
      return true;
    }
    _recordFailure();
    return false;
  }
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
