import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:keuangan/core/backup.dart';
import 'package:keuangan/core/cloud_sync.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('upload sends the local snapshot to Supabase', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.createWallet(
      WalletsCompanion.insert(
        name: 'Dompet Cloud',
        type: WalletType.cash,
        initialBalance: const Value(10000),
      ),
    );

    String? sentBody;
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, contains('/rest/v1/keuangan_sync'));
      expect(request.headers['Authorization'], 'Bearer token-123');
      sentBody = request.body;
      return http.Response('[]', 201);
    });

    final service = CloudSyncService(
      db: db,
      prefs: prefs,
      client: client,
      baseUrlOverride: 'https://example.supabase.co',
      apiKeyOverride: 'anon-key',
      userIdOverride: 'user-1',
      tokenOverride: 'token-123',
    );

    final result = await service.upload();
    expect(result.ok, isTrue);
    expect(result.pushed, isTrue);
    expect(sentBody, contains('Dompet Cloud'));
    expect(sentBody, contains('user-1'));
  });

  test('download replaces local data with the cloud snapshot', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    // Build a snapshot from a separate database.
    final cloudDb = AppDatabase(NativeDatabase.memory());
    addTearDown(cloudDb.close);
    await cloudDb.createWallet(
      WalletsCompanion.insert(
        name: 'Dompet Awan',
        type: WalletType.bank,
      ),
    );
    final data = await BackupService(cloudDb).exportData();

    final client = MockClient((request) async {
      expect(request.method, 'GET');
      return http.Response(
        jsonEncode([
          {'data': data, 'updated_at_ms': 1700000000000},
        ]),
        200,
      );
    });

    final service = CloudSyncService(
      db: db,
      prefs: prefs,
      client: client,
      baseUrlOverride: 'https://example.supabase.co',
      apiKeyOverride: 'anon-key',
      userIdOverride: 'user-1',
      tokenOverride: 'token-123',
    );

    final result = await service.download();
    expect(result.ok, isTrue);
    expect(result.pulled, isTrue);
    expect((await db.getWallets()).single.name, 'Dompet Awan');
  });

  test('sync is not ready without a Supabase session', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final service = CloudSyncService(db: db, prefs: prefs);
    expect(service.canSync, isFalse);
    final result = await service.syncNow();
    expect(result.ok, isFalse);
  });
}
