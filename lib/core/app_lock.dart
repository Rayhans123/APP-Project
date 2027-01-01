import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';
import 'secret_hash.dart';

/// PIN gate for the app. Only a salted PBKDF2 hash is stored, never the PIN.
class AppLock {
  AppLock(this._prefs, {FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  final Map<String, String> _secureCache = {};

  Future<void> init() async {
    final value = await _storage.read(key: _pinKey);
    if (value != null && value.isNotEmpty) {
      _secureCache[_pinKey] = value;
    } else {
      final legacy = _prefs.getString(_pinKey);
      if (legacy != null && legacy.isNotEmpty) {
        _secureCache[_pinKey] = legacy;
        await _storage.write(key: _pinKey, value: legacy);
        await _prefs.remove(_pinKey);
      }
    }
  }

  String? _secure(String key) => _secureCache[key];

  Future<void> _setSecure(String key, String? value) async {
    if (value == null || value.isEmpty) {
      _secureCache.remove(key);
      await _storage.delete(key: key);
    } else {
      _secureCache[key] = value;
      await _storage.write(key: key, value: value);
    }
  }

  static const _pinKey = 'app_lock_pin';
  static const _biometricKey = 'app_lock_biometric';
  static const _failKey = 'app_lock_fail_count';
  static const _lockUntilKey = 'app_lock_lock_until';
  static const int minLength = 4;
  static const int maxLength = 6;
  static const int maxAttempts = 5;
  static const Duration lockDuration = Duration(seconds: 30);

  final SharedPreferences _prefs;

  bool get isEnabled => (_secure(_pinKey) ?? '').isNotEmpty;

  /// True when the user turned on biometric unlock. It only applies while a
  /// PIN is also set, so the PIN always works as a fallback.
  bool get biometricEnabled =>
      isEnabled && (_prefs.getBool(_biometricKey) ?? false);

  final LocalAuthentication _localAuth = LocalAuthentication();

  /// True when the device supports biometrics and has one enrolled.
  Future<bool> isBiometricAvailable() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (!supported) return false;
      return await _localAuth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  /// Turns on biometric unlock after a successful check.
  Future<bool> enableBiometric() async {
    if (!isEnabled) return false;
    if (!await isBiometricAvailable()) return false;
    try {
      final ok = await _localAuth.authenticate(
        localizedReason: 'Izinkan membuka Kunci Biometrik',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (!ok) return false;
      await _prefs.setBool(_biometricKey, true);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> disableBiometric() => _prefs.remove(_biometricKey);

  /// Asks for the fingerprint or face. Returns false on cancel or error.
  Future<bool> authenticateBiometric() async {
    if (!biometricEnabled) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Buka aplikasi Finora',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  static String _legacyHash(String pin) =>
      sha256.convert(utf8.encode('keuangan:$pin')).toString();

  Future<void> setPin(String pin) async {
    await _setSecure(_pinKey, await SecretHash.create(pin));
    await _clearFailures();
  }

  Future<void> disable() async {
    await _setSecure(_pinKey, null);
    await _prefs.remove(_biometricKey);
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

  Future<void> _recordFailure() async {
    final count = (_prefs.getInt(_failKey) ?? 0) + 1;
    if (count >= maxAttempts) {
      await _prefs.setInt(_failKey, 0);
      await _prefs.setInt(
        _lockUntilKey,
        DateTime.now().add(lockDuration).millisecondsSinceEpoch,
      );
    } else {
      await _prefs.setInt(_failKey, count);
    }
  }

  bool verify(String pin) {
    if (retryAfter > Duration.zero) return false;
    final stored = _secure(_pinKey) ?? '';
    if (stored.isEmpty) return false;
    final isPbkdf2 = stored.startsWith('pbkdf2\$');
    final ok = isPbkdf2
        ? SecretHash.verify(pin, stored)
        : SecretHash.constantTimeStringEquals(stored, _legacyHash(pin));
    if (ok) {
      _clearFailures();
      if (!isPbkdf2) {
        // Upgrade old unsalted hash after a successful unlock.
        SecretHash.create(pin)
            .then((value) => _setSecure(_pinKey, value))
            .catchError((Object error) {
              // Ignore upgrade failures; the legacy hash still verifies.
            });
      }
      return true;
    }
    unawaited(_recordFailure());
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
