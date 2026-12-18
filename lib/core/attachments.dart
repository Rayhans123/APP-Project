import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Stores receipt photos inside the app documents folder so transactions keep
/// their proof even when the original picked file moves.
class AttachmentService {
  const AttachmentService._();

  static Future<String?> pickAndSave() async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    if (result.isEmpty) return null;
    final sourcePath = result.first.path;
    if (sourcePath == null) return null;
    final source = File(sourcePath);
    if (!await source.exists()) return null;

    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory('${docs.path}/receipts');
    if (!await folder.exists()) await folder.create(recursive: true);

    final extension = sourcePath.contains('.')
        ? sourcePath.substring(sourcePath.lastIndexOf('.'))
        : '.jpg';
    final target =
        '${folder.path}/receipt_'
        '${DateTime.now().microsecondsSinceEpoch}$extension';
    await source.copy(target);
    return target;
  }

  static Future<void> deleteIfExists(String path) async {
    if (path.trim().isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // A missing or unreadable file must never block deleting a transaction.
    }
  }
}
