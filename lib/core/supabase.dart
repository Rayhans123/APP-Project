import 'dart:convert';

import 'package:http/http.dart' as http;

/// Connection settings for Supabase.
///
/// Isi `SUPABASE_URL` dan `SUPABASE_ANON_KEY` di file `.env` pada root
/// proyek (lihat `.env.example`), lalu jalankan:
///
///   flutter run --dart-define-from-file=.env
///
/// Saat build:
///
///   flutter build linux --dart-define-from-file=.env
///
/// Selama keduanya masih kosong, aplikasi memakai login lokal (email dan
/// kata sandi disimpan sebagai hash di perangkat).
class SupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// True only when both values exist and the URL uses HTTPS (HTTP is
  /// allowed only for localhost during development).
  static bool get isConfigured {
    final base = url.trim();
    final key = anonKey.trim();
    if (base.isEmpty || key.isEmpty) return false;
    final uri = Uri.tryParse(base);
    if (uri == null) return false;
    if (uri.scheme == 'https') return true;
    return uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1');
  }
}

class AuthResult {
  const AuthResult.success([this.message])
    : ok = true,
      accessToken = null,
      refreshToken = null,
      userId = null;

  const AuthResult.session({
    this.message,
    required this.accessToken,
    this.refreshToken,
    required this.userId,
  }) : ok = true;

  const AuthResult.failure(this.message)
    : ok = false,
      accessToken = null,
      refreshToken = null,
      userId = null;

  final bool ok;

  /// Informasi tambahan, misalnya "cek email untuk konfirmasi".
  final String? message;

  /// Session data returned by Supabase Auth, needed for cloud sync.
  final String? accessToken;
  final String? refreshToken;
  final String? userId;
}

/// Klien auth Supabase berbasis REST agar tidak perlu menambah paket berat.
/// Hanya endpoint email + kata sandi yang dipakai.
class SupabaseAuth {
  SupabaseAuth({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _notConfigured = AuthResult.failure(
    'Koneksi Supabase belum benar. Periksa SUPABASE_URL (wajib https) '
    'dan SUPABASE_ANON_KEY di file .env.',
  );

  Uri _uri(String path) {
    final base = SupabaseConfig.url.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base$path');
  }

  Map<String, String> get _headers => {
    'apikey': SupabaseConfig.anonKey.trim(),
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    if (!SupabaseConfig.isConfigured) return _notConfigured;
    try {
      final response = await _client.post(
        _uri('/auth/v1/token?grant_type=password'),
        headers: _headers,
        body: jsonEncode({'email': email, 'password': password}),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = _decode(response.body);
        final token = data['access_token'];
        if (token is! String || token.isEmpty) {
          return const AuthResult.failure('Login gagal. Coba lagi.');
        }
        final user = data['user'];
        final userId = user is Map ? user['id']?.toString() : null;
        if (userId == null || userId.isEmpty) {
          return const AuthResult.failure('Login gagal. Coba lagi.');
        }
        return AuthResult.session(
          accessToken: token,
          refreshToken: data['refresh_token'] is String
              ? data['refresh_token'] as String
              : null,
          userId: userId,
        );
      }
      if (response.statusCode == 400 || response.statusCode == 401) {
        return const AuthResult.failure('Email atau kata sandi salah.');
      }
      return AuthResult.failure(_errorMessage(response));
    } catch (_) {
      return const AuthResult.failure(
        'Tidak dapat terhubung ke Supabase. Periksa koneksi internet.',
      );
    }
  }

  Future<AuthResult> signUp({
    required String email,
    required String password,
  }) async {
    if (!SupabaseConfig.isConfigured) return _notConfigured;
    try {
      final response = await _client.post(
        _uri('/auth/v1/signup'),
        headers: _headers,
        body: jsonEncode({'email': email, 'password': password}),
      );
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final data = _decode(response.body);
        final session = data['session'];
        final hasSession =
            data['access_token'] != null ||
            (session is Map && session['access_token'] != null);
        if (hasSession) return const AuthResult.success();
        return const AuthResult.success(
          'Akun dibuat. Cek email untuk konfirmasi, lalu masuk.',
        );
      }
      return AuthResult.failure(_errorMessage(response));
    } catch (_) {
      return const AuthResult.failure(
        'Tidak dapat terhubung ke Supabase. Periksa koneksi internet.',
      );
    }
  }

  Map<String, dynamic> _decode(String body) {
    if (body.trim().isEmpty) return const {};
    final decoded = jsonDecode(body);
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  String _errorMessage(http.Response response) {
    String? detail;
    try {
      final data = _decode(response.body);
      final candidate =
          data['msg'] ?? data['error_description'] ?? data['message'];
      if (candidate is String && candidate.isNotEmpty) detail = candidate;
    } catch (_) {}
    final lower = detail?.toLowerCase() ?? '';
    if (lower.contains('invalid login credentials')) {
      return 'Email atau kata sandi salah.';
    }
    if (lower.contains('already registered') ||
        lower.contains('already exists')) {
      return 'Email sudah terdaftar. Silakan masuk.';
    }
    if (lower.contains('password')) {
      return 'Kata sandi minimal 6 karakter.';
    }
    if (lower.contains('email')) {
      return 'Email tidak valid atau belum dikonfirmasi.';
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'Terlalu banyak percobaan. Coba lagi nanti.';
    }
    return 'Permintaan gagal (kode ${response.statusCode}).';
  }
}
