import 'dart:io';

import 'package:csv/csv.dart';
import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';

import 'db/database.dart';
import 'tag_rules.dart';

/// Which columns a CSV file has, so the same importer can read the app's own
/// export and a bank statement.
class CsvLayout {
  const CsvLayout({
    required this.dateIndex,
    this.kindIndex,
    this.noteIndex,
    this.amountIndex,
    this.debitIndex,
    this.creditIndex,
  });

  final int dateIndex;
  final int? kindIndex;
  final int? noteIndex;
  final int? amountIndex;
  final int? debitIndex;
  final int? creditIndex;

  bool get isValid =>
      amountIndex != null || (debitIndex != null || creditIndex != null);
}

/// Reads the column layout from [header]. Returns null when the file is not a
/// transaction list.
CsvLayout? detectCsvLayout(List<String> header) {
  int? find(List<String> names) {
    for (var i = 0; i < header.length; i++) {
      final cell = header[i].trim().toLowerCase();
      for (final name in names) {
        if (cell == name ||
            cell.startsWith('$name ') ||
            cell.startsWith(name)) {
          return i;
        }
      }
    }
    return null;
  }

  final date = find(['tanggal', 'tgl', 'date', 'tanggal transaksi', 'waktu']);
  if (date == null) return null;

  final layout = CsvLayout(
    dateIndex: date,
    kindIndex: find(['jenis', 'tipe', 'type', 'jenis transaksi']),
    noteIndex: find([
      'catatan',
      'keterangan',
      'deskripsi',
      'uraian',
      'berita',
      'note',
      'description',
      'remark',
    ]),
    amountIndex: find([
      'nominal (rp)',
      'nominal',
      'jumlah',
      'nilai',
      'mutasi',
      'amount',
      'total',
    ]),
    debitIndex: find(['debit', 'pengeluaran', 'keluar', 'debet']),
    creditIndex: find(['kredit', 'credit', 'pemasukan', 'masuk']),
  );
  return layout.isValid ? layout : null;
}

/// Turns a bank amount such as `1.234,56`, `Rp -50.000`, or `1,234.56` into
/// whole rupiah. The sign is kept.
int? parseCsvAmount(String raw) {
  var text = raw.replaceAll(RegExp(r'[^0-9,.\-]'), '');
  if (text.isEmpty) return null;
  final negative = text.startsWith('-');
  text = text.replaceAll('-', '');
  if (text.isEmpty) return null;

  final lastComma = text.lastIndexOf(',');
  final lastDot = text.lastIndexOf('.');
  if (lastComma >= 0 && lastComma > lastDot) {
    // Decimal comma, dot as thousands separator: 1.234,56
    text = text.replaceAll('.', '').replaceAll(',', '.');
  } else {
    text = text.replaceAll(',', '');
  }

  final value = double.tryParse(text);
  if (value == null) return null;
  final rounded = value.round();
  return negative ? -rounded : rounded;
}

/// Reads the first line to pick the delimiter used by the file.
String detectDelimiter(String content) {
  final firstLine = content
      .split(RegExp(r'\r?\n'))
      .firstWhere((line) => line.trim().isNotEmpty, orElse: () => '');
  final semicolons = ';'.allMatches(firstLine).length;
  final commas = ','.allMatches(firstLine).length;
  final tabs = '\t'.allMatches(firstLine).length;
  if (tabs > commas && tabs > semicolons) return '\t';
  if (semicolons > commas) return ';';
  return ',';
}

/// One row of a CSV file after parsing.
class CsvRowData {
  const CsvRowData({
    required this.date,
    required this.kind,
    required this.amount,
    required this.note,
  });

  final DateTime date;
  final TransactionKind kind;
  final int amount;
  final String note;
}

/// Converts the parsed [rows] into transactions. Rows that cannot be read are
/// skipped. When the file has no date, the row is skipped too.
List<CsvRowData> readCsvRows(List<List<dynamic>> rows, CsvLayout layout) {
  final result = <CsvRowData>[];
  for (var i = 1; i < rows.length; i++) {
    final row = rows[i];
    if (row.isEmpty) continue;

    String cell(int? index) {
      if (index == null || index >= row.length) return '';
      return '${row[index] ?? ''}'.trim();
    }

    final date = _parseDate(cell(layout.dateIndex));
    if (date == null) continue;

    final note = cell(layout.noteIndex);

    final kindText = cell(layout.kindIndex).toLowerCase();
    TransactionKind? kindFromText;
    if (kindText.contains('pemasukan') || kindText.contains('masuk')) {
      kindFromText = TransactionKind.income;
    } else if (kindText.contains('pengeluaran') ||
        kindText.contains('keluar')) {
      kindFromText = TransactionKind.expense;
    }

    final int amount;
    final TransactionKind kind;
    final debit = parseCsvAmount(cell(layout.debitIndex));
    final credit = parseCsvAmount(cell(layout.creditIndex));
    if (debit != null && debit != 0) {
      amount = debit.abs();
      kind = TransactionKind.expense;
    } else if (credit != null && credit != 0) {
      amount = credit.abs();
      kind = TransactionKind.income;
    } else {
      final rawAmount = cell(layout.amountIndex);
      final value = parseCsvAmount(rawAmount);
      if (value == null || value == 0) continue;
      amount = value.abs();
      final marker = rawAmount.toLowerCase();
      final markedDebit =
          marker.contains(' db') || marker.contains('dr') || marker.contains('debit');
      final markedCredit =
          marker.contains(' cr') || marker.contains('credit') || marker.contains('kredit');
      // A negative amount or a DB marker on a bank statement is money leaving.
      kind =
          kindFromText ??
          (markedDebit || (!markedCredit && value < 0)
              ? TransactionKind.expense
              : TransactionKind.income);
    }

    if (amount == 0) continue;
    result.add(CsvRowData(date: date, kind: kind, amount: amount, note: note));
  }
  return result;
}

DateTime? _parseDate(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final direct = DateTime.tryParse(text);
  if (direct != null) return DateTime(direct.year, direct.month, direct.day);

  // dd/mm/yyyy, dd-mm-yyyy, dd.mm.yyyy
  final match = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{2,4})')
      .firstMatch(text);
  if (match == null) return null;
  final day = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  var year = int.parse(match.group(3)!);
  if (year < 100) year += 2000;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  return DateTime(year, month, day);
}


/// Bank or e-wallet whose statement layout is recognized from the file text.
String? detectCsvPreset(String content) {
  final lower = content.toLowerCase();
  if (lower.contains('bca')) return 'BCA';
  if (lower.contains('mandiri')) return 'Mandiri';
  if (lower.contains('bri')) return 'BRI';
  if (lower.contains('gopay')) return 'GoPay';
  if (lower.contains('shopeepay')) return 'ShopeePay';
  if (lower.contains('ovo')) return 'OVO';
  if (lower.contains('dana')) return 'DANA';
  return null;
}

/// Finds the header row, skipping title or account info lines that bank
/// statements often put before the table. Returns null when no row looks like
/// a transaction header.
({int index, CsvLayout layout})? findCsvHeader(List<List<dynamic>> rows) {
  final limit = rows.length < 40 ? rows.length : 40;
  for (var i = 0; i < limit; i++) {
    final cells = rows[i].map((e) => e.toString().trim().toLowerCase()).toList();
    final layout = detectCsvLayout(cells);
    if (layout != null) return (index: i, layout: layout);
  }
  return null;
}

class CsvImportResult {
  const CsvImportResult({
    required this.imported,
    this.skipped = 0,
    this.duplicates = 0,
    this.preset,
  });

  final int imported;
  final int skipped;
  final int duplicates;

  /// Recognized bank or e-wallet layout, when any.
  final String? preset;
}

class CsvImportService {
  CsvImportService(this.db);
  final AppDatabase db;

  /// Lets the user pick a CSV file and imports every readable row into
  /// [walletId]. When [walletId] is null the first active wallet is used.
  Future<CsvImportResult> importFromFile({int? walletId}) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
    );
    if (files.isEmpty || files.first.path == null) {
      return const CsvImportResult(imported: 0);
    }

    final content = await File(files.first.path!).readAsString();
    return importContent(content, walletId: walletId);
  }

  Future<CsvImportResult> importContent(String content, {int? walletId}) async {
    final rows = Csv(
      fieldDelimiter: detectDelimiter(content),
      autoDetect: false,
    ).decode(content);
    if (rows.isEmpty) return const CsvImportResult(imported: 0);

    final headerInfo = findCsvHeader(rows);
    if (headerInfo == null) return const CsvImportResult(imported: 0);
    final layout = headerInfo.layout;
    final dataRows = [rows[headerInfo.index], ...rows.skip(headerInfo.index + 1)];
    final preset = detectCsvPreset(content);

    var targetWalletId = walletId;
    if (targetWalletId == null) {
      final wallets = await db.getWallets();
      if (wallets.isEmpty) return const CsvImportResult(imported: 0);
      targetWalletId = wallets.first.id;
    }

    final existing = await db
        .watchTransactions(const TransactionFilter())
        .first;
    final seen = <String>{
      for (final item in existing)
        _fingerprint(item.entry.date, item.entry.amount, item.entry.note),
    };

    final rules = await db.getTagRules();
    final categoryRules = await db.getCategoryRules();
    final categories = await db.watchCategories(includeArchived: true).first;
    final parsed = readCsvRows(dataRows, layout);
    var imported = 0;
    var duplicates = 0;
    var skipped = 0;

    for (final row in parsed) {
      final fingerprint = _fingerprint(row.date, row.amount, row.note);
      if (seen.contains(fingerprint)) {
        duplicates++;
        continue;
      }
      seen.add(fingerprint);

      final categoryId = categoryFromRules(
        note: row.note,
        kind: row.kind,
        rules: categoryRules,
        categories: categories,
      );
      try {
        await db.createTransaction(
          TransactionEntriesCompanion.insert(
            kind: row.kind,
            amount: row.amount,
            walletId: targetWalletId,
            categoryId: Value(categoryId),
            date: row.date,
            note: Value(row.note),
            tags: Value(mergeTags('', tagsFromRules(row.note, rules))),
          ),
        );
        imported++;
      } catch (_) {
        skipped++;
      }
    }

    return CsvImportResult(
      imported: imported,
      skipped: skipped,
      duplicates: duplicates,
      preset: preset,
    );
  }
}

String _fingerprint(DateTime date, int amount, String note) {
  final day = '${date.year}-${date.month}-${date.day}';
  return '$day|$amount|${note.trim().toLowerCase()}';
}
