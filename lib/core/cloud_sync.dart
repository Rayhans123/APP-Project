import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'backup.dart';
import 'db/database.dart';
import 'supabase.dart';

class SyncResult {
  const SyncResult({
    required this.ok,
    required this.message,
    this.pushed = false,
    this.pulled = false,
  });

  final bool ok;
  final String message;
  final bool pushed;
  final bool pulled;
}

/// Syncs the whole local snapshot to a Supabase table named `keuangan_sync`.
///
/// Required table (run once in the Supabase SQL editor):
///
/// ```sql
/// create table if not exists keuangan_sync (
///   user_id text primary key,
///   data jsonb not null,
///   updated_at_ms bigint not null
/// );
/// alter table keuangan_sync enable row level security;
/// create policy "user owns row" on keuangan_sync
///   for all using (auth.uid()::text = user_id)
///   with check (auth.uid()::text = user_id);
/// ```
///
/// Conflict policy: the newest change wins. A local change timestamp is stored
/// in SharedPreferences and compared with the remote `updated_at_ms`.
class CloudSyncService {
  CloudSyncService({
    required this.db,
    required this.prefs,
    http.Client? client,
    this.baseUrlOverride,
    this.apiKeyOverride,
    this.userIdOverride,
    this.tokenOverride,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null;

  final bool _ownsClient;

  static const table = 'keuangan_sync';
  static const localChangeKey = 'sync_local_changed_at';
  static const pushedAtKey = 'sync_pushed_at';
  static const lastSyncKey = 'sync_last_at';
  static const autoSyncKey = 'auto_cloud_sync';

  final AppDatabase db;
  final SharedPreferences prefs;
  final http.Client _client;
  final String? baseUrlOverride;
  final String? apiKeyOverride;
  final String? userIdOverride;
  final String? tokenOverride;

  bool get isConfigured =>
      (baseUrlOverride != null && apiKeyOverride != null)
      ? baseUrlOverride!.trim().isNotEmpty && apiKeyOverride!.trim().isNotEmpty
      : SupabaseConfig.isConfigured;
  bool get isSignedIn =>
      (_token ?? '').isNotEmpty && (_userId ?? '').isNotEmpty;
  bool get canSync => isConfigured && isSignedIn;

  String? get _token =>
      tokenOverride ?? prefs.getString('supabase_access_token');
  String? get _userId =>
      userIdOverride ?? prefs.getString('supabase_user_id');

  Uri _uri([String query = '']) {
    final base = (baseUrlOverride ?? SupabaseConfig.url)
        .trim()
        .replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base/rest/v1/$table$query');
  }

  Map<String, String> _headers({bool upsert = false}) => {
    'apikey': (apiKeyOverride ?? SupabaseConfig.anonKey).trim(),
    'Authorization': 'Bearer ${_token ?? ''}',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    if (upsert) 'Prefer': 'resolution=merge-duplicates',
  };

  Future<void> markLocalChange() async {
    await prefs.setInt(
      localChangeKey,
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<List<Map<String, dynamic>>> _fetchRow() async {
    final userId = _userId!;
    final uri = _uri(
      '?user_id=eq.${Uri.encodeQueryComponent(userId)}'
      '&select=data,updated_at_ms',
    );
    final response = await _client.get(uri, headers: _headers());
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpExceptionLike('Gagal membaca cloud (${response.statusCode}).');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<SyncResult> upload() async {
    if (!canSync) return _notReady();
    try {
      final data = await BackupService(db).exportData();
      final now = DateTime.now().millisecondsSinceEpoch;
      final response = await _client.post(
        _uri(),
        headers: _headers(upsert: true),
        body: jsonEncode([
          {'user_id': _userId, 'data': data, 'updated_at_ms': now},
        ]),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return SyncResult(
          ok: false,
          message: 'Unggah gagal (kode ${response.statusCode}).',
        );
      }
      await prefs.setInt(pushedAtKey, now);
      await prefs.setInt(localChangeKey, now);
      await prefs.setInt(lastSyncKey, now);
      return const SyncResult(
        ok: true,
        message: 'Data lokal diunggah ke cloud.',
        pushed: true,
      );
    } catch (_) {
      return const SyncResult(
        ok: false,
        message: 'Tidak dapat terhubung ke cloud. Periksa internet.',
      );
    } finally {
      if (_ownsClient) _client.close();
    }
  }

  Future<SyncResult> download() async {
    if (!canSync) return _notReady();
    try {
      final rows = await _fetchRow();
      if (rows.isEmpty) {
        return const SyncResult(
          ok: false,
          message: 'Belum ada data di cloud untuk akun ini.',
        );
      }
      final row = rows.first;
      final rawData = row['data'];
      if (rawData is! Map) {
        return const SyncResult(ok: false, message: 'Data cloud tidak valid.');
      }
      final updatedMs = row['updated_at_ms'];
      final restored = await BackupService(
        db,
      ).restoreData(Map<String, dynamic>.from(rawData));
      if (!restored) {
        return const SyncResult(ok: false, message: 'Data cloud tidak valid.');
      }
      final stamp = updatedMs is int
          ? updatedMs
          : int.tryParse('$updatedMs') ?? DateTime.now().millisecondsSinceEpoch;
      await prefs.setInt(pushedAtKey, stamp);
      await prefs.setInt(localChangeKey, stamp);
      await prefs.setInt(lastSyncKey, DateTime.now().millisecondsSinceEpoch);
      return const SyncResult(
        ok: true,
        message: 'Data cloud berhasil diunduh.',
        pulled: true,
      );
    } catch (_) {
      return const SyncResult(
        ok: false,
        message: 'Tidak dapat terhubung ke cloud. Periksa internet.',
      );
    } finally {
      if (_ownsClient) _client.close();
    }
  }

  /// Picks the side with the newer change. Pushes when this device has newer
  /// data, pulls when the cloud has newer data, uploads when the cloud is
  /// empty.
  Future<SyncResult> syncNow() async {
    if (!canSync) return _notReady();
    try {
      final rows = await _fetchRow();
      if (rows.isEmpty) return await upload();
      final row = rows.first;
      final remoteRaw = row['updated_at_ms'];
      final remoteMs = remoteRaw is int
          ? remoteRaw
          : int.tryParse('$remoteRaw') ?? 0;
      final localChanged = prefs.getInt(localChangeKey) ?? 0;
      final pushedAt = prefs.getInt(pushedAtKey) ?? 0;
      if (remoteMs > localChanged && remoteMs > pushedAt) {
        return await download();
      }
      return await upload();
    } catch (_) {
      return const SyncResult(
        ok: false,
        message: 'Tidak dapat terhubung ke cloud. Periksa internet.',
      );
    } finally {
      if (_ownsClient) _client.close();
    }
  }

  /// Syncs quietly when the user turned on auto sync and local data changed
  /// since the last push. Returns null when nothing was done.
  Future<SyncResult?> autoSyncIfNeeded() async {
    if (!(prefs.getBool(autoSyncKey) ?? false)) return null;
    if (!canSync) return null;
    final localChanged = prefs.getInt(localChangeKey) ?? 0;
    final pushedAt = prefs.getInt(pushedAtKey) ?? 0;
    if (localChanged <= pushedAt) return null;
    return syncNow();
  }

  SyncResult _notReady() {
    if (!isConfigured) {
      return const SyncResult(
        ok: false,
        message:
            'Supabase belum diatur. Isi SUPABASE_URL dan SUPABASE_ANON_KEY di .env.',
      );
    }
    return const SyncResult(
      ok: false,
      message: 'Masuk dulu dengan akun Supabase untuk memakai sinkronisasi.',
    );
  }
}

class HttpExceptionLike implements Exception {
  const HttpExceptionLike(this.message);
  final String message;

  @override
  String toString() => message;
}
