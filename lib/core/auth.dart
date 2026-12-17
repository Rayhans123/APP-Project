import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';
import 'secret_hash.dart';
import 'supabase.dart';

/// Login with email. When Supabase is configured, email and password are
/// checked by Supabase Auth. Otherwise a salted PBKDF2 hash is stored on the
/// device.
class AuthService {
  AuthService(this._prefs, {SupabaseAuth? supabase})
    : _supabase = supabase ?? SupabaseAuth();

  static const _emailKey = 'login_email';
  static const _passwordKey = 'login_password';
  static const _failKey = 'login_fail_count';
  static const _lockUntilKey = 'login_lock_until';
  static const tokenKey = 'supabase_access_token';
  static const userIdKey = 'supabase_user_id';
  static const refreshTokenKey = 'supabase_refresh_token';
  static const int minPasswordLength = 6;
  static const int maxAttempts = 5;
  static const Duration lockDuration = Duration(seconds: 30);

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final SharedPreferences _prefs;
  final SupabaseAuth _supabase;

  static bool isValidEmail(String value) =>
      _emailPattern.hasMatch(value.trim());

  /// True when Supabase URL and anon key are filled in.
  bool get usesSupabase => SupabaseConfig.isConfigured;

  /// Login is active when Supabase is configured or local credentials exist.
  bool get isEnabled =>
      usesSupabase ||
      ((_prefs.getString(_emailKey) ?? '').isNotEmpty &&
          (_prefs.getString(_passwordKey) ?? '').isNotEmpty);

  /// Email of the last account that signed in, or the local account email.
  String get email => _prefs.getString(_emailKey) ?? '';

  /// Old unsalted format, kept only to verify and upgrade existing installs.
  static String _legacyHash(String email, String password) =>
      sha256.convert(utf8.encode('keuangan-login:$email:$password')).toString();

  /// Time left before another login attempt is allowed.
  Duration get retryAfter {
    final remaining =
        (_prefs.getInt(_lockUntilKey) ?? 0) -
        DateTime.now().millisecondsSinceEpoch;
    return remaining > 0 ? Duration(milliseconds: remaining) : Duration.zero;
  }

  static String tooManyAttemptsMessage(Duration wait) =>
      'Terlalu banyak percobaan. Coba lagi dalam '
      '${wait.inSeconds.clamp(1, 999)} detik.';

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

  Future<void> _clearFailures() async {
    await _prefs.remove(_failKey);
    await _prefs.remove(_lockUntilKey);
  }

  Future<AuthResult> _failAttempt(String message) async {
    await _recordFailure();
    final wait = retryAfter;
    return AuthResult.failure(
      wait > Duration.zero ? tooManyAttemptsMessage(wait) : message,
    );
  }

  /// Saves local credentials, used when Supabase is not configured.
  Future<void> setCredentials({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final hash = await SecretHash.create('$normalized:$password');
    await _prefs.setString(_emailKey, normalized);
    await _prefs.setString(_passwordKey, hash);
    await _clearFailures();
  }

  Future<void> disable() async {
    if (usesSupabase) return;
    await _prefs.remove(_emailKey);
    await _prefs.remove(_passwordKey);
    await _clearFailures();
  }

  /// Clears the stored Supabase session, e.g. when the user signs out.
  Future<void> clearCloudSession() async {
    await _prefs.remove(tokenKey);
    await _prefs.remove(userIdKey);
    await _prefs.remove(refreshTokenKey);
  }

  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final wait = retryAfter;
    if (wait > Duration.zero) {
      return AuthResult.failure(tooManyAttemptsMessage(wait));
    }
    if (usesSupabase) {
      final result = await _supabase.signIn(
        email: normalized,
        password: password,
      );
      if (result.ok) {
        await _prefs.setString(_emailKey, normalized);
        if (result.accessToken != null) {
          await _prefs.setString(tokenKey, result.accessToken!);
        }
        if (result.userId != null) {
          await _prefs.setString(userIdKey, result.userId!);
        }
        if (result.refreshToken != null) {
          await _prefs.setString(refreshTokenKey, result.refreshToken!);
        }
        await _clearFailures();
        return result;
      }
      return _failAttempt(result.message ?? 'Login gagal. Coba lagi.');
    }
    if (!isEnabled) return const AuthResult.failure('Login belum diatur.');
    final stored = this.email;
    final wrong = const AuthResult.failure('Email atau kata sandi salah.');
    if (normalized != stored) {
      return _failAttempt(wrong.message!);
    }
    final storedHash = _prefs.getString(_passwordKey) ?? '';
    final secret = '$normalized:$password';
    final valid = storedHash.startsWith('pbkdf2\$')
        ? SecretHash.verify(secret, storedHash)
        : SecretHash.constantTimeStringEquals(
            storedHash,
            _legacyHash(normalized, password),
          );
    if (!valid) return _failAttempt(wrong.message!);
    if (!storedHash.startsWith('pbkdf2\$')) {
      // Upgrade old unsalted hash after a successful sign-in.
      await _prefs.setString(_passwordKey, await SecretHash.create(secret));
    }
    await _prefs.setString(_emailKey, normalized);
    await _clearFailures();
    return const AuthResult.success();
  }

  Future<AuthResult> signUp({
    required String email,
    required String password,
  }) async {
    if (!usesSupabase) {
      return const AuthResult.failure(
        'Pendaftaran hanya tersedia setelah Supabase dihubungkan.',
      );
    }
    return _supabase.signUp(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }
}

final authServiceProvider = Provider<AuthService>(
  (ref) => AuthService(ref.watch(sharedPreferencesProvider)),
);

/// True while the user may use the app. When login is not set up, the app
/// opens directly.
class AuthController extends Notifier<bool> {
  @override
  bool build() => !ref.watch(authServiceProvider).isEnabled;

  void login() => state = true;

  void logout() {
    ref.read(authServiceProvider).clearCloudSession();
    state = ref.read(authServiceProvider).isEnabled ? false : true;
  }
}

final loggedInProvider = NotifierProvider<AuthController, bool>(
  AuthController.new,
);
