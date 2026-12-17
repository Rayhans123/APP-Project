import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/db/database.dart';
import '../../core/report_export.dart';
import '../../core/reports.dart';
import '../../widgets/app_widgets.dart';

String _fileStamp(ReportRange range) {
  final start = range.start;
  final end = range.end.subtract(const Duration(days: 1));
  return '${start.year}-${start.month.toString().padLeft(2, '0')}-'
      '${start.day.toString().padLeft(2, '0')}_'
      '${end.year}-${end.month.toString().padLeft(2, '0')}-'
      '${end.day.toString().padLeft(2, '0')}';
}

Future<void> _shareFile(
  BuildContext context, {
  required List<int> bytes,
  required String fileName,
  required String mimeType,
  required String subject,
}) async {
  try {
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: subject,
      ),
    );
    if (!context.mounted) return;
    showAppSnackBar(context, 'Laporan disiapkan: $fileName');
  } catch (_) {
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      'Gagal mengekspor laporan. Coba lagi.',
      error: true,
    );
  }
}

/// Exports the visible report period as CSV through the system share sheet.
Future<void> exportReportCsv(
  BuildContext context, {
  required ReportSummary report,
  required List<TransactionDetails> transactions,
  required String rangeLabel,
}) async {
  final csv = buildTransactionsCsv(
    report: report,
    transactions: transactions,
    rangeLabel: rangeLabel,
  );
  await _shareFile(
    context,
    bytes: utf8.encode(csv),
    fileName: 'laporan-keuangan-${_fileStamp(report.range)}.csv',
    mimeType: 'text/csv',
    subject: 'Laporan keuangan $rangeLabel',
  );
}

Future<void> exportReportPdf(
  BuildContext context, {
  required ReportSummary report,
  required List<TransactionDetails> transactions,
  required String rangeLabel,
}) async {
  try {
    final bytes = await buildReportPdf(
      report: report,
      transactions: transactions,
      rangeLabel: rangeLabel,
    );
    if (!context.mounted) return;
    await _shareFile(
      context,
      bytes: bytes,
      fileName: 'laporan-keuangan-${_fileStamp(report.range)}.pdf',
      mimeType: 'application/pdf',
      subject: 'Laporan keuangan $rangeLabel',
    );
  } catch (_) {
    if (!context.mounted) return;
    showAppSnackBar(context, 'Gagal membuat PDF. Coba lagi.', error: true);
  }
}
