import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../app/theme/app_colors.dart';
import '../app/theme/app_theme.dart';
import '../core/attachments.dart';
import '../core/localization.dart';

/// Shows a saved receipt photo from either a local file path or a web data
/// URI. Tapping the photo opens a full-screen zoom viewer.
class AttachmentPhoto extends StatelessWidget {
  const AttachmentPhoto({
    super.key,
    required this.source,
    this.height = 180,
    this.fit = BoxFit.cover,
    this.enableZoom = true,
    this.borderRadius,
  });

  final String source;
  final double height;
  final BoxFit fit;
  final bool enableZoom;
  final BorderRadius? borderRadius;

  Widget _broken(BuildContext context, [Object? error, StackTrace? stack]) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: borderRadius ?? BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        children: [
          Icon(Icons.broken_image_outlined, color: palette.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(tr('Gambar lampiran tidak dapat dibuka.'), style: text.bodySmall),
          ),
        ],
      ),
    );
  }

  Widget _image(BuildContext context) {
    if (AttachmentService.isDataUri(source)) {
      try {
        final encoded = source.substring(source.indexOf(',') + 1);
        return Image.memory(
          base64Decode(encoded),
          height: height,
          width: double.infinity,
          fit: fit,
          errorBuilder: _broken,
        );
      } catch (_) {
        return _broken(context);
      }
    }
    if (kIsWeb) return _broken(context);
    return Image.file(
      File(source),
      height: height,
      width: double.infinity,
      fit: fit,
      errorBuilder: _broken,
    );
  }

  Future<void> _openViewer(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Center(
                  child: AttachmentPhoto(
                    source: source,
                    height: MediaQuery.sizeOf(dialogContext).height * 0.82,
                    fit: BoxFit.contain,
                    enableZoom: false,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: tr('Tutup'),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.close),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(AppRadius.input);
    final content = ClipRRect(borderRadius: radius, child: _image(context));
    if (!enableZoom) return content;
    return GestureDetector(
      onTap: () => _openViewer(context),
      child: Stack(
        children: [
          content,
          Positioned(
            right: AppSpacing.sm,
            bottom: AppSpacing.sm,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.zoom_in, size: 18, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
