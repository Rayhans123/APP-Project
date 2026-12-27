import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Where a receipt photo comes from.
enum AttachmentSource { gallery, camera }

/// Stores receipt photos inside the app documents folder so transactions keep
/// their proof even when the original picked file moves. On the web the image
/// is kept as a compressed data URI in the transaction row.
class AttachmentService {
  const AttachmentService._();

  static const String dataUriPrefix = 'data:image/';

  static bool isDataUri(String source) =>
      source.trim().startsWith(dataUriPrefix);

  static String _mimeFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }

  static String _extensionFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('.')) {
      final ext = lower.substring(lower.lastIndexOf('.'));
      if (ext.length <= 6) return ext;
    }
    return '.jpg';
  }

  /// Lets the user pick a photo from the gallery or take a new one with the
  /// camera, then saves it locally (or as a data URI on the web).
  static Future<String?> pickAndSave({
    AttachmentSource source = AttachmentSource.gallery,
  }) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source == AttachmentSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return null;

    if (kIsWeb) {
      final mime = _mimeFromName(picked.name);
      return '$dataUriPrefix${mime.substring('image/'.length)};base64,'
          '${base64Encode(bytes)}';
    }

    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory('${docs.path}/receipts');
    if (!await folder.exists()) await folder.create(recursive: true);

    final extension = _extensionFromName(picked.name);
    final target =
        '${folder.path}/receipt_'
        '${DateTime.now().microsecondsSinceEpoch}$extension';
    await File(target).writeAsBytes(bytes, flush: true);
    return target;
  }

  static Future<void> deleteIfExists(String path) async {
    if (path.trim().isEmpty || isDataUri(path) || kIsWeb) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // A missing or unreadable file must never block deleting a transaction.
    }
  }
}
