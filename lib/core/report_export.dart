import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'db/database.dart';
import 'format.dart';
import 'reports.dart';

final DateFormat _csvDate = DateFormat('yyyy-MM-dd');

/// Income and expense entries inside the report period, oldest first.
/// Transfers are excluded because the report never counts them.
List<TransactionDetails> reportExportRows(
  ReportSummary report,
  List<TransactionDetails> transactions,
) {
  final rows =
      transactions
          .where(
            (item) =>
                item.entry.kind != TransactionKind.transfer &&
                report.range.contains(item.entry.date),
          )
          .toList()
        ..sort((a, b) {
          final byDate = a.entry.date.compareTo(b.entry.date);
          return byDate != 0 ? byDate : a.entry.id.compareTo(b.entry.id);
        });
  return rows;
}

String _csvField(String value) {
  if (!value.contains(RegExp(r'[",\n\r]'))) return value;
  return '"${value.replaceAll('"', '""')}"';
}

String _csvLine(List<Object?> values) =>
    values.map((value) => _csvField('${value ?? ''}')).join(',');

String _kindLabel(TransactionKind kind) => switch (kind) {
  TransactionKind.income => 'Pemasukan',
  TransactionKind.expense => 'Pengeluaran',
  TransactionKind.transfer => 'Transfer',
};

/// CSV with the same totals as the report screen. Amounts are integers so a
/// spreadsheet can sum them without parsing the currency format.
String buildTransactionsCsv({
  required ReportSummary report,
  required List<TransactionDetails> transactions,
  required String rangeLabel,
}) {
  final rows = reportExportRows(report, transactions);
  final lines = <String>[
    _csvLine(['Laporan Keuangan', rangeLabel]),
    _csvLine(['Total Pemasukan', report.income]),
    _csvLine(['Total Pengeluaran', report.expense]),
    _csvLine(['Arus Kas Bersih', report.net]),
    _csvLine(['Jumlah Transaksi', report.transactionCount]),
    '',
    _csvLine([
      'Tanggal',
      'Jenis',
      'Kategori',
      'Dompet',
      'Catatan',
      'Nominal (Rp)',
    ]),
    for (final item in rows)
      _csvLine([
        _csvDate.format(item.entry.date),
        _kindLabel(item.entry.kind),
        item.category?.name ?? 'Tanpa kategori',
        item.wallet.name,
        item.entry.note,
        item.entry.amount,
      ]),
  ];
  return lines.join('\n');
}

pw.Widget _table({
  required List<String> headers,
  required List<List<String>> data,
  Map<int, pw.Alignment>? alignments,
}) {
  return pw.TableHelper.fromTextArray(
    headers: headers,
    data: data,
    headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
    cellStyle: const pw.TextStyle(fontSize: 9),
    headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
    cellHeight: 18,
    cellAlignments: alignments,
  );
}

/// PDF report: summary, spending per category, and every transaction inside
/// the period.
Future<Uint8List> buildReportPdf({
  required ReportSummary report,
  required List<TransactionDetails> transactions,
  required String rangeLabel,
}) async {
  final rows = reportExportRows(report, transactions);
  final document = pw.Document();
  final heading = pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold);

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      header: (context) => pw.Container(
        alignment: pw.Alignment.centerLeft,
        margin: const pw.EdgeInsets.only(bottom: 12),
        child: pw.Text(
          'Laporan Keuangan',
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
      ),
      footer: (context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Halaman ${context.pageNumber} dari ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ),
      build: (context) => [
        pw.Text(
          'Periode: $rangeLabel',
          style: const pw.TextStyle(fontSize: 10),
        ),
        pw.SizedBox(height: 16),
        pw.Text('Ringkasan', style: heading),
        pw.SizedBox(height: 6),
        _table(
          headers: ['Keterangan', 'Nilai'],
          data: [
            ['Total pemasukan', formatRupiah(report.income)],
            ['Total pengeluaran', formatRupiah(report.expense)],
            ['Arus kas bersih', formatRupiah(report.net)],
            ['Jumlah transaksi', '${report.transactionCount}'],
          ],
          alignments: {1: pw.Alignment.centerRight},
        ),
        pw.SizedBox(height: 18),
        pw.Text('Pengeluaran per Kategori', style: heading),
        pw.SizedBox(height: 6),
        if (report.expenseByCategory.isEmpty)
          pw.Text(
            'Belum ada pengeluaran pada periode ini.',
            style: const pw.TextStyle(fontSize: 9),
          )
        else
          _table(
            headers: ['Kategori', 'Jumlah', 'Porsi'],
            data: [
              for (final item in report.expenseByCategory)
                [
                  item.name,
                  formatRupiah(item.amount),
                  report.expense == 0
                      ? '0%'
                      : '${(item.amount / report.expense * 100).toStringAsFixed(0)}%',
                ],
            ],
            alignments: {
              1: pw.Alignment.centerRight,
              2: pw.Alignment.centerRight,
            },
          ),
        pw.SizedBox(height: 18),
        pw.Text('Daftar Transaksi', style: heading),
        pw.SizedBox(height: 6),
        if (rows.isEmpty)
          pw.Text(
            'Belum ada transaksi pada periode ini.',
            style: const pw.TextStyle(fontSize: 9),
          )
        else
          _table(
            headers: ['Tanggal', 'Jenis', 'Kategori', 'Dompet', 'Nominal'],
            data: [
              for (final item in rows)
                [
                  _csvDate.format(item.entry.date),
                  _kindLabel(item.entry.kind),
                  item.category?.name ?? 'Tanpa kategori',
                  item.wallet.name,
                  formatRupiah(item.entry.amount),
                ],
            ],
            alignments: {4: pw.Alignment.centerRight},
          ),
        pw.SizedBox(height: 18),
        pw.Text(
          'Dibuat dari aplikasi Keuangan. Transfer antar-dompet tidak '
          'dihitung sebagai pemasukan atau pengeluaran.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ],
    ),
  );

  return document.save();
}
