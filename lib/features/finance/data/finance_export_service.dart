import 'dart:io';
import 'dart:typed_data';

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/features/finance/domain/finance_models.dart';
import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Layanan ekspor laporan Rekap Keuangan ke PDF dan Excel (.xlsx) (PRD §4.4).
abstract final class FinanceExportService {
  /// Menghasilkan dokumen PDF A4 laporan keuangan sederhana lengkap dengan
  /// indikator kelengkapan data modal (PRD §4.3.1 & §11.3).
  static Future<Uint8List> generatePdfReportBytes({
    required FinancialSummary summary,
    required StoreProfileRecord? store,
  }) async {
    final doc = pw.Document(
      title: 'Laporan Keuangan - ${store?.name ?? 'Catat Laris'}',
      author: store?.name ?? 'Catat Laris',
    );

    final periodLabel =
        '${DateFormatter.formatDate(summary.startDate)} - ${DateFormatter.formatDate(summary.endDate)}';
    final marginText = summary.netProfitMarginPercent != null
        ? '${summary.netProfitMarginPercent!.toStringAsFixed(1)}%'
        : 'Tidak tersedia';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (pw.Context ctx) => [
          pw.Text(
            store?.name ?? 'Catat Laris',
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'Laporan Rekap Keuangan Sederhana',
            style: const pw.TextStyle(fontSize: 12),
          ),
          pw.Text(
            'Periode: $periodLabel',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 12),

          // Indikator kelengkapan data modal (wajib sesuai PRD §11.3)
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: summary.isCostDataComplete
                  ? PdfColors.green50
                  : PdfColors.amber50,
              border: pw.Border.all(
                color: summary.isCostDataComplete
                    ? PdfColors.green700
                    : PdfColors.amber800,
              ),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Text(
              summary.isCostDataComplete
                  ? 'Kelengkapan Data Modal: 100% lengkap untuk seluruh item terjual pada periode ini.'
                  : 'CATATAN ESTIMASI: Data harga modal tersedia untuk ${summary.costCompletenessPercent.toStringAsFixed(0)}% unit terjual '
                      '(${summary.missingCostLineCount} baris item tanpa harga modal). HPP dan Estimasi Laba bersifat estimasi.',
              style: const pw.TextStyle(fontSize: 9),
            ),
          ),
          pw.SizedBox(height: 14),

          pw.Text(
            '1. Ringkasan Keuangan',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: const ['Komponen', 'Nilai'],
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerRight,
            },
            data: [
              [
                'Omzet Kotor (${summary.transactionCount} transaksi)',
                CurrencyFormatter.format(summary.grossSales),
              ],
              [
                'Nilai Refund Penjualan (${summary.refundCount} refund)',
                '-${CurrencyFormatter.format(summary.salesRefundTotal)}',
              ],
              ['Omzet Bersih', CurrencyFormatter.format(summary.netSales)],
              [
                'Pembayaran Diterima (Kas Masuk Penjualan)',
                CurrencyFormatter.format(summary.paymentsReceived),
              ],
              [
                'Dana Dikembalikan (Refund Kas)',
                '-${CurrencyFormatter.format(summary.cashRefunded)}',
              ],
              [
                'Sisa Tagihan / Piutang Aktif',
                CurrencyFormatter.format(summary.outstandingReceivables),
              ],
              [
                'HPP (Berdasarkan Data Modal Tersedia)',
                CurrencyFormatter.format(summary.knownCogs),
              ],
              ['Laba Kotor', CurrencyFormatter.format(summary.grossProfit)],
              [
                'Pengeluaran Operasional',
                CurrencyFormatter.format(summary.operatingExpenses),
              ],
              [
                'Estimasi Laba Bersih',
                CurrencyFormatter.format(summary.estimatedNetProfit),
              ],
              ['Margin Keuntungan', marginText],
              [
                'Pemasukan Lain (Non-Penjualan)',
                CurrencyFormatter.format(summary.otherIncomeTotal),
              ],
            ],
          ),

          if (summary.expensesByCategory.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              '2. Pengeluaran per Kategori',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: const ['Kategori', 'Total'],
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9.5),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerRight,
              },
              data: [
                for (final entry in summary.expensesByCategory.entries)
                  [entry.key, CurrencyFormatter.format(entry.value)],
              ],
            ),
          ],

          if (summary.ledgerEntries.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              '3. Riwayat Keuangan (${summary.ledgerEntries.length} catatan)',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: const ['Tanggal', 'Jenis', 'Keterangan', 'Nominal'],
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerRight,
              },
              data: [
                for (final row in summary.ledgerEntries.take(200))
                  [
                    DateFormatter.formatShortDate(
                      DateTime.fromMillisecondsSinceEpoch(row.dateMs),
                    ),
                    row.type.label,
                    row.title,
                    '${row.isInflow ? '+' : '-'}${CurrencyFormatter.format(row.amount)}',
                  ],
              ],
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }

  /// Menghasilkan file Excel (.xlsx) dengan 3 sheet: Ringkasan, Pengeluaran, & Riwayat.
  static Uint8List generateExcelReportBytes({
    required FinancialSummary summary,
    required StoreProfileRecord? store,
  }) {
    final excel = Excel.createExcel();
    final defaultSheetName = excel.getDefaultSheet();
    const summarySheetName = 'Ringkasan';
    if (defaultSheetName != null && defaultSheetName != summarySheetName) {
      excel.rename(defaultSheetName, summarySheetName);
    }

    final summarySheet = excel[summarySheetName];
    summarySheet.appendRow([
      TextCellValue('Laporan Keuangan Catat Laris'),
      TextCellValue(store?.name ?? 'Usaha Kuliner'),
    ]);
    summarySheet.appendRow([
      TextCellValue('Periode'),
      TextCellValue(
        '${DateFormatter.formatDate(summary.startDate)} - ${DateFormatter.formatDate(summary.endDate)}',
      ),
    ]);
    summarySheet.appendRow([
      TextCellValue('Kelengkapan Data Modal'),
      TextCellValue(
        summary.isCostDataComplete
            ? '100% Lengkap'
            : 'Estimasi (${summary.costCompletenessPercent.toStringAsFixed(0)}% unit bermodal; ${summary.missingCostLineCount} item tanpa modal)',
      ),
    ]);
    summarySheet.appendRow([TextCellValue('')]);
    summarySheet.appendRow([
      TextCellValue('Komponen'),
      TextCellValue('Nilai (Rp)'),
    ]);

    final metrics = <(String, int)>[
      ('Omzet Kotor', summary.grossSales),
      ('Nilai Refund Penjualan', -summary.salesRefundTotal),
      ('Omzet Bersih', summary.netSales),
      ('Pembayaran Diterima', summary.paymentsReceived),
      ('Dana Dikembalikan', -summary.cashRefunded),
      ('Sisa Tagihan / Piutang', summary.outstandingReceivables),
      ('HPP (Modal Tersedia)', summary.knownCogs),
      ('Laba Kotor', summary.grossProfit),
      ('Pengeluaran Operasional', summary.operatingExpenses),
      ('Estimasi Laba Bersih', summary.estimatedNetProfit),
      ('Pemasukan Lain', summary.otherIncomeTotal),
    ];
    for (final m in metrics) {
      summarySheet.appendRow([
        TextCellValue(m.$1),
        IntCellValue(m.$2),
      ]);
    }
    summarySheet.appendRow([
      TextCellValue('Margin Keuntungan (%)'),
      summary.netProfitMarginPercent != null
          ? DoubleCellValue(
              double.parse(summary.netProfitMarginPercent!.toStringAsFixed(2)),
            )
          : TextCellValue('Tidak tersedia'),
    ]);

    // Sheet 2: Pengeluaran
    final expSheet = excel['Pengeluaran'];
    expSheet.appendRow([
      TextCellValue('Tanggal'),
      TextCellValue('Judul'),
      TextCellValue('Metode'),
      TextCellValue('Nominal (Rp)'),
      TextCellValue('Catatan'),
    ]);
    for (final e in summary.expenses) {
      expSheet.appendRow([
        TextCellValue(
          DateFormatter.formatDateTime(
            DateTime.fromMillisecondsSinceEpoch(e.expenseDate),
          ),
        ),
        TextCellValue(e.title),
        TextCellValue(e.paymentMethod),
        IntCellValue(e.amount),
        TextCellValue(e.notes ?? ''),
      ]);
    }

    // Sheet 3: Riwayat Keuangan
    final ledgerSheet = excel['Riwayat Keuangan'];
    ledgerSheet.appendRow([
      TextCellValue('Tanggal'),
      TextCellValue('Jenis'),
      TextCellValue('Judul'),
      TextCellValue('Detail'),
      TextCellValue('Arah'),
      TextCellValue('Nominal (Rp)'),
    ]);
    for (final row in summary.ledgerEntries) {
      ledgerSheet.appendRow([
        TextCellValue(
          DateFormatter.formatDateTime(
            DateTime.fromMillisecondsSinceEpoch(row.dateMs),
          ),
        ),
        TextCellValue(row.type.label),
        TextCellValue(row.title),
        TextCellValue(row.subtitle),
        TextCellValue(row.isInflow ? 'Masuk' : 'Keluar'),
        IntCellValue(row.isInflow ? row.amount : -row.amount),
      ]);
    }

    final encoded = excel.encode();
    if (encoded == null) {
      throw StateError('Gagal membuat file Excel.');
    }
    return Uint8List.fromList(encoded);
  }

  static Future<void> printOrPreviewPdf({
    required FinancialSummary summary,
    required StoreProfileRecord? store,
  }) async {
    final stamp = DateFormatter.formatFileTimestamp(DateTime.now());
    await Printing.layoutPdf(
      name: 'Laporan_Keuangan_$stamp.pdf',
      onLayout: (_) => generatePdfReportBytes(summary: summary, store: store),
    );
  }

  static Future<File> saveExcelToExports({
    required FinancialSummary summary,
    required StoreProfileRecord? store,
    required FileStorageService storage,
  }) async {
    final dir = await storage.getExportsDirectory();
    final stamp = DateFormatter.formatFileTimestamp(DateTime.now());
    final file = File(p.join(dir.path, 'Laporan_Keuangan_$stamp.xlsx'));
    final bytes = generateExcelReportBytes(summary: summary, store: store);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
