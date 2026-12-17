import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:keuangan/core/db/database.dart';
import 'package:keuangan/core/report_export.dart';
import 'package:keuangan/core/reports.dart';

final _wallet = Wallet(
  id: 1,
  name: 'Dompet Utama',
  type: WalletType.cash,
  initialBalance: 0,
  currencyCode: 'IDR',
  archived: false,
  createdAt: DateTime(2026, 1, 1),
);

final _salary = Category(
  id: 1,
  name: 'Gaji',
  kind: TransactionKind.income,
  iconKey: 'salary',
  archived: false,
);

final _food = Category(
  id: 2,
  name: 'Makanan',
  kind: TransactionKind.expense,
  iconKey: 'food',
  archived: false,
);

TransactionDetails _entry(
  TransactionKind kind,
  int amount,
  DateTime date, {
  Category? category,
  String note = '',
  int id = 1,
}) => TransactionDetails(
  entry: TransactionEntry(
    id: id,
    kind: kind,
    amount: amount,
    walletId: _wallet.id,
    categoryId: category?.id,
    date: date,
    note: note,
    tags: '',
    attachmentPath: '',
    createdAt: date,
  ),
  wallet: _wallet,
  category: category,
);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  final transactions = [
    _entry(
      TransactionKind.income,
      5000000,
      DateTime(2026, 11, 1),
      category: _salary,
      id: 1,
    ),
    _entry(
      TransactionKind.expense,
      150000,
      DateTime(2026, 11, 3),
      category: _food,
      note: 'makan, minum "enak"',
      id: 2,
    ),
    _entry(TransactionKind.transfer, 400000, DateTime(2026, 11, 4), id: 3),
    // Outside the month being reported.
    _entry(
      TransactionKind.expense,
      99000,
      DateTime(2026, 12, 1),
      category: _food,
      id: 4,
    ),
  ];
  ReportSummary report() => buildReport(
    transactions: transactions,
    period: ReportPeriod.monthly,
    anchor: DateTime(2026, 11, 15),
  );

  test('report rows match the report totals and skip transfers', () {
    final rows = reportExportRows(report(), transactions);
    expect(rows.length, 2);
    expect(rows.first.entry.kind, TransactionKind.income);
    expect(rows.last.entry.amount, 150000);
  });

  test('csv contains the period, the totals and one row per transaction', () {
    final csv = buildTransactionsCsv(
      report: report(),
      transactions: transactions,
      rangeLabel: 'November 2026',
    );
    final lines = csv.split('\n');

    expect(lines.first, 'Laporan Keuangan,November 2026');
    expect(lines, contains('Total Pemasukan,5000000'));
    expect(lines, contains('Total Pengeluaran,150000'));
    expect(lines, contains('Arus Kas Bersih,4850000'));
    expect(
      lines,
      contains('Tanggal,Jenis,Kategori,Dompet,Catatan,Nominal (Rp)'),
    );
    expect(lines, contains('2026-11-01,Pemasukan,Gaji,Dompet Utama,,5000000'));
    // Comma and quotes are escaped so the column count stays stable.
    expect(
      lines,
      contains(
        '2026-11-03,Pengeluaran,Makanan,Dompet Utama,'
        '"makan, minum ""enak""",150000',
      ),
    );
    // Transfers and out-of-period rows are not exported.
    expect(csv.contains('400000'), isFalse);
    expect(csv.contains('99000'), isFalse);
  });

  test('pdf report is generated with the summary and the rows', () async {
    final bytes = await buildReportPdf(
      report: report(),
      transactions: transactions,
      rangeLabel: 'November 2026',
    );

    expect(bytes.length, greaterThan(1000));
    // PDF files start with a header marker.
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
