import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';
import 'secret_hash.dart';
import 'supabase.dart';

/// Login with email. When Supabase is configured, email and password are
/// checked by Supabase Auth. Otherwise a salted PBKDF2 hash is stored on the
/// device.
class AuthService {
  AuthService(
    this._prefs, {
    SupabaseAuth? supabase,
    FlutterSecureStorage? storage,
  }) : _supabase = supabase ?? SupabaseAuth(),
       _storage = storage ?? const FlutterSecureStorage();

  static const _secureKeys = {
    _passwordKey,
    tokenKey,
    userIdKey,
    refreshTokenKey,
  };

  final FlutterSecureStorage _storage;
  final Map<String, String> _secureCache = {};

  Future<void> init() async {
    for (final key in _secureKeys) {
      final value = await _storage.read(key: key);
      if (value != null && value.isNotEmpty) {
        _secureCache[key] = value;
      } else {
        final legacy = _prefs.getString(key);
        if (legacy != null && legacy.isNotEmpty) {
          _secureCache[key] = legacy;
          await _storage.write(key: key, value: legacy);
          await _prefs.remove(key);
        }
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

  static const _emailKey = 'login_email';
  static const _passwordKey = 'login_password';
  static const _failKey = 'login_fail_count';
  static const _lockUntilKey = 'login_lock_until';
  static const _sessionKey = 'login_session_active';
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
          (_secure(_passwordKey) ?? '').isNotEmpty);

  /// True when this device already completed a login. The saved session lets
  /// the app open straight to the dashboard instead of asking for the email
  /// and password again on every launch.
  bool get hasSavedSession {
    if (!isEnabled) return true;
    if (usesSupabase) {
      final token = _secure(tokenKey) ?? '';
      final userId = _secure(userIdKey) ?? '';
      return token.isNotEmpty && userId.isNotEmpty;
    }
    return _prefs.getBool(_sessionKey) ?? false;
  }

  /// Marks the current login as remembered after a successful sign-in.
  Future<void> markLoggedIn() => _prefs.setBool(_sessionKey, true);

  /// Email of the last account that signed in, or the local account email.
  String get email => _prefs.getString(_emailKey) ?? '';

  /// Cloud session data cached from secure storage.
  String? get accessToken => _secure(tokenKey);
  String? get userId => _secure(userIdKey);
  String? get refreshToken => _secure(refreshTokenKey);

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
    await _setSecure(_passwordKey, hash);
    await _prefs.remove(_sessionKey);
    await _clearFailures();
  }

  Future<void> disable() async {
    if (usesSupabase) return;
    await _prefs.remove(_emailKey);
    await _setSecure(_passwordKey, null);
    await _prefs.remove(_sessionKey);
    await _clearFailures();
  }

  /// Clears the stored session, e.g. when the user signs out.
  Future<void> clearCloudSession() async {
    await _setSecure(tokenKey, null);
    await _setSecure(userIdKey, null);
    await _setSecure(refreshTokenKey, null);
    await _prefs.remove(_sessionKey);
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
          await _setSecure(tokenKey, result.accessToken!);
        }
        if (result.userId != null) {
          await _setSecure(userIdKey, result.userId!);
        }
        if (result.refreshToken != null) {
          await _setSecure(refreshTokenKey, result.refreshToken!);
        }
        await markLoggedIn();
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
    final storedHash = _secure(_passwordKey) ?? '';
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
      await _setSecure(_passwordKey, await SecretHash.create(secret));
    }
    await _prefs.setString(_emailKey, normalized);
    await markLoggedIn();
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

/// True while the user may use the app. When login is not set up, or a login
/// session was saved on this device, the app opens directly.
class AuthController extends Notifier<bool> {
  @override
  bool build() {
    final auth = ref.watch(authServiceProvider);
    return !auth.isEnabled || auth.hasSavedSession;
  }

  Future<void> login() async {
    await ref.read(authServiceProvider).markLoggedIn();
    state = true;
  }

  Future<void> logout() async {
    await ref.read(authServiceProvider).clearCloudSession();
    final auth = ref.read(authServiceProvider);
    state = auth.isEnabled ? false : true;
  }
}

final loggedInProvider = NotifierProvider<AuthController, bool>(
  AuthController.new,
);
