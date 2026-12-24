import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'url_opener.dart';

/// App brand and version shown in the UI and used by the update checker.
/// The defaults match `pubspec.yaml`; the Vercel build script passes the same
/// values through `--dart-define`.
const String appBrandName = 'Finora';
const String appVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.1.0',
);
const int appBuild = int.fromEnvironment('APP_BUILD', defaultValue: 2);

const String _updateApiOverride = String.fromEnvironment('UPDATE_API_URL');
const String _updateUrlPrefsKey = 'update_api_url';

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.build,
    required this.notes,
    required this.apkUrl,
  });

  final String version;
  final int build;
  final String notes;
  final String apkUrl;
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.latest,
    required this.endpoint,
  });

  final String currentVersion;
  final UpdateInfo latest;
  final String endpoint;

  bool get hasUpdate => latest.build > appBuild || _versionGreater(
    latest.version,
    appVersion,
  );

  static bool _versionGreater(String a, String b) {
    final pa = a.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final pb = b.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}

class UpdateService {
  const UpdateService._();

  static const _installChannel = MethodChannel('keuangan/update');

  /// Saved update endpoint for mobile builds that were not compiled with a
  /// fixed `UPDATE_API_URL`.
  static String get overrideUrl => _updateApiOverride.trim();

  static Future<String> savedEndpoint(SharedPreferences prefs) async {
    if (overrideUrl.isNotEmpty) return overrideUrl;
    return (prefs.getString(_updateUrlPrefsKey) ?? '').trim();
  }

  static Future<void> saveEndpoint(
    SharedPreferences prefs,
    String url,
  ) async {
    await prefs.setString(_updateUrlPrefsKey, url.trim());
  }

  /// Resolves the endpoint to call. On web the same-origin `/api/version`
  /// route from Vercel is used automatically.
  static Future<String> resolveEndpoint(SharedPreferences prefs) async {
    final saved = await savedEndpoint(prefs);
    if (saved.isNotEmpty) return _normalize(saved);
    if (kIsWeb) return Uri.base.resolve('/api/version').toString();
    return '';
  }

  static String _normalize(String raw) {
    final trimmed = raw.trim();
    if (trimmed.endsWith('/api/version')) return trimmed;
    if (trimmed.endsWith('/api/version/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    if (trimmed.endsWith('/')) return '${trimmed}api/version';
    return '$trimmed/api/version';
  }

  static bool _isSecureUri(Uri uri) {
    if (uri.scheme == 'https') return true;
    if (uri.scheme == 'http') {
      return uri.host == 'localhost' || uri.host == '127.0.0.1';
    }
    return false;
  }

  static Future<http.Response> _get(Uri uri) async {
    final client = http.Client();
    try {
      final response = await client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
      return response;
    } finally {
      client.close();
    }
  }

  static Future<UpdateCheckResult> check(SharedPreferences prefs) async {
    final endpoint = await resolveEndpoint(prefs);
    if (endpoint.isEmpty) {
      throw const UpdateException(
        'Alamat server pembaruan belum diatur. Isi URL server Vercel atau '
        'alamat /api/version.',
      );
    }
    final base = Uri.parse(endpoint);
    if (!_isSecureUri(base)) {
      throw const UpdateException(
        'Alamat server pembaruan harus memakai HTTPS.',
      );
    }
    final http.Response response;
    try {
      response = await _get(base);
    } catch (_) {
      throw UpdateException(
        'Tidak dapat terhubung ke server pembaruan.\n$endpoint',
      );
    }
    if (response.statusCode != 200) {
      throw UpdateException(
        'Server pembaruan mengembalikan kode ${response.statusCode}.',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const UpdateException('Data pembaruan tidak valid.');
    }
    final version = (decoded['version'] ?? '').toString().trim();
    final build = int.tryParse('${decoded['build'] ?? 0}') ?? 0;
    final notes = (decoded['notes'] ?? '').toString();
    final rawApk = (decoded['apk_url'] ?? '').toString().trim();
    if (version.isEmpty) {
      throw const UpdateException('Data pembaruan tidak lengkap.');
    }
    final apkUri = rawApk.isEmpty ? null : base.resolve(rawApk);
    if (apkUri != null && !_isSecureUri(apkUri)) {
      throw const UpdateException(
        'Tautan unduhan pembaruan harus memakai HTTPS.',
      );
    }
    final apkUrl = apkUri?.toString() ?? '';
    return UpdateCheckResult(
      currentVersion: appVersion,
      latest: UpdateInfo(
        version: version,
        build: build,
        notes: notes,
        apkUrl: apkUrl,
      ),
      endpoint: endpoint,
    );
  }

  /// Downloads the APK and opens the Android package installer.
  /// Returns a short message for the UI.
  static Future<String> downloadAndInstall(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    if (kIsWeb) {
      if (info.apkUrl.isEmpty) {
        return 'Tautan unduhan tidak tersedia.';
      }
      await openUrl(info.apkUrl);
      return 'Tautan unduhan dibuka di tab baru.';
    }
    if (Platform.isAndroid) {
      if (info.apkUrl.isEmpty) {
        return 'Tautan APK belum tersedia di server pembaruan.';
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/finora-${info.version}.apk');
      final client = http.Client();
      try {
        final request = http.Request('GET', Uri.parse(info.apkUrl));
        final response = await client
            .send(request)
            .timeout(const Duration(seconds: 30));
        if (response.statusCode != 200) {
          return 'Unduhan gagal (kode ${response.statusCode}).';
        }
        final total = response.contentLength ?? 0;
        final sink = file.openWrite();
        var received = 0;
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call(received / total);
        }
        await sink.flush();
        await sink.close();
        onProgress?.call(1);
        final result = await _installChannel.invokeMethod<String>(
          'installApk',
          file.path,
        );
        if (result == 'permission') {
          return 'Izinkan pemasangan aplikasi dari Finora, lalu coba lagi.';
        }
        return 'Pemroses pemasangan APK dibuka.';
      } catch (error) {
        return 'Gagal mengunduh atau memasang pembaruan: $error';
      } finally {
        client.close();
      }
    }
    if (info.apkUrl.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: info.apkUrl));
      return 'Tautan pembaruan disalin: ${info.apkUrl}';
    }
    return 'Pembaruan iOS dipasang lewat App Store atau TestFlight.';
  }
}

class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}
