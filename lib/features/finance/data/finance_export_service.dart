import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/services/file_storage_service.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/features/finance/domain/finance_models.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Layanan ekspor laporan Rekap Keuangan ke PDF dan Excel (.xlsx) (PRD §4.4).
abstract final class FinanceExportService {
  /// Menghasilkan dokumen PDF A4 laporan keuangan sederhana yang rapi dan mudah dipahami.
  static Future<Uint8List> generatePdfReportBytes({
    required FinancialSummary summary,
    required StoreProfileRecord? store,
  }) async {
    final doc = pw.Document(
      title: 'Laporan Keuangan - ${store?.name ?? 'Catat Laris'}',
      author: store?.name ?? 'Catat Laris',
    );

    const brandDark = PdfColor.fromInt(0xFF542A18);
    const brandAccent = PdfColor.fromInt(0xFF87451F);
    const brandCream = PdfColor.fromInt(0xFFFFF0D8);
    const brandSurface = PdfColor.fromInt(0xFFFBF7F2);
    const brandBorder = PdfColor.fromInt(0xFFE4D2BC);
    const textPrimary = PdfColor.fromInt(0xFF2B160C);
    const textMuted = PdfColor.fromInt(0xFF6B4E3D);

    final periodLabel =
        '${DateFormatter.formatDate(summary.startDate)} - ${DateFormatter.formatDate(summary.endDate)}';
    final printedAt = DateFormatter.formatDateTime(DateTime.now());
    final marginText = summary.netProfitMarginPercent != null
        ? '${summary.netProfitMarginPercent!.toStringAsFixed(1)}%'
        : 'Tidak tersedia';

    String formatNegative(int value) =>
        value > 0 ? '-${CurrencyFormatter.format(value)}' : 'Rp 0';

    var sectionNo = 1;
    final summarySectionNo = sectionNo++;
    final expenseSectionNo =
        summary.expensesByCategory.isNotEmpty ? sectionNo++ : null;
    final ledgerSectionNo =
        summary.ledgerEntries.isNotEmpty ? sectionNo++ : null;

    pw.Widget buildKpiBox(String label, String value) {
      return pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: pw.BoxDecoration(
            color: brandCream,
            borderRadius: pw.BorderRadius.circular(6),
            border: pw.Border.all(color: brandBorder, width: 0.8),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                label,
                style: const pw.TextStyle(fontSize: 8.5, color: textMuted),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: brandDark,
                ),
              ),
            ],
          ),
        ),
      );
    }

    pw.Widget buildSummaryRow(
      String label,
      String value, {
      bool highlight = false,
    }) {
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
        decoration: pw.BoxDecoration(
          color: highlight ? brandCream : PdfColors.white,
          border: const pw.Border(
            bottom: pw.BorderSide(color: brandBorder, width: 0.5),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                label,
                style: pw.TextStyle(
                  fontSize: highlight ? 9.8 : 9.3,
                  fontWeight:
                      highlight ? pw.FontWeight.bold : pw.FontWeight.normal,
                  color: highlight ? brandDark : textPrimary,
                ),
              ),
            ),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: highlight ? 9.8 : 9.3,
                fontWeight:
                    highlight ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: highlight ? brandDark : textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 32),
        footer: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 12),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: brandBorder, width: 0.6),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Catat Laris - Dicetak $printedAt',
                style: const pw.TextStyle(fontSize: 8, color: textMuted),
              ),
              pw.Text(
                'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: textMuted),
              ),
            ],
          ),
        ),
        build: (pw.Context ctx) => [
          // Header Laporan bergaya Catat Laris
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: brandDark,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      store?.name ?? 'Catat Laris',
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Laporan Keuangan Usaha',
                      style: const pw.TextStyle(
                        fontSize: 10.5,
                        color: brandCream,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Periode Laporan',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: brandCream,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      periodLabel,
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Ringkasan Cepat 4 KPI Utama
          pw.Row(
            children: [
              buildKpiBox(
                'Omzet Bersih',
                CurrencyFormatter.format(summary.netSales),
              ),
              pw.SizedBox(width: 8),
              buildKpiBox(
                'Pengeluaran',
                CurrencyFormatter.format(summary.operatingExpenses),
              ),
              pw.SizedBox(width: 8),
              buildKpiBox(
                'Estimasi Laba Bersih',
                CurrencyFormatter.format(summary.estimatedNetProfit),
              ),
              pw.SizedBox(width: 8),
              buildKpiBox('Margin', marginText),
            ],
          ),
          pw.SizedBox(height: 16),

          // Bagian 1: Ringkasan Keuangan Terstruktur
          pw.Text(
            '$summarySectionNo. Ringkasan Keuangan',
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
              color: brandDark,
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: brandBorder, width: 0.8),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              children: [
                pw.Container(
                  color: brandAccent,
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Komponen',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                      pw.Text(
                        'Nilai',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                buildSummaryRow(
                  'Omzet Kotor (${summary.transactionCount} transaksi)',
                  CurrencyFormatter.format(summary.grossSales),
                ),
                buildSummaryRow(
                  'Refund Penjualan (${summary.refundCount} refund)',
                  formatNegative(summary.salesRefundTotal),
                ),
                buildSummaryRow(
                  'Omzet Bersih',
                  CurrencyFormatter.format(summary.netSales),
                  highlight: true,
                ),
                buildSummaryRow(
                  'Pembayaran Diterima (Kas Masuk)',
                  CurrencyFormatter.format(summary.paymentsReceived),
                ),
                buildSummaryRow(
                  'Dana Dikembalikan (Refund Kas)',
                  formatNegative(summary.cashRefunded),
                ),
                buildSummaryRow(
                  'Sisa Tagihan / Piutang',
                  CurrencyFormatter.format(summary.outstandingReceivables),
                ),
                buildSummaryRow(
                  'Harga Pokok Penjualan (HPP)',
                  CurrencyFormatter.format(summary.knownCogs),
                ),
                buildSummaryRow(
                  'Laba Kotor',
                  CurrencyFormatter.format(summary.grossProfit),
                  highlight: true,
                ),
                buildSummaryRow(
                  'Pengeluaran Operasional',
                  CurrencyFormatter.format(summary.operatingExpenses),
                ),
                buildSummaryRow(
                  'Estimasi Laba Bersih',
                  CurrencyFormatter.format(summary.estimatedNetProfit),
                  highlight: true,
                ),
                buildSummaryRow('Margin Keuntungan', marginText),
                buildSummaryRow(
                  'Pemasukan Lain (Non-Penjualan)',
                  CurrencyFormatter.format(summary.otherIncomeTotal),
                ),
              ],
            ),
          ),

          if (expenseSectionNo != null) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              '$expenseSectionNo. Pengeluaran per Kategori',
              style: pw.TextStyle(
                fontSize: 11.5,
                fontWeight: pw.FontWeight.bold,
                color: brandDark,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: const ['Kategori', 'Total'],
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9.5,
                color: PdfColors.white,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9.2, color: textPrimary),
              headerDecoration: const pw.BoxDecoration(color: brandAccent),
              oddRowDecoration: const pw.BoxDecoration(color: brandSurface),
              border: pw.TableBorder.symmetric(
                inside: const pw.BorderSide(color: brandBorder, width: 0.5),
                outside: const pw.BorderSide(color: brandBorder, width: 0.8),
              ),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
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

          if (ledgerSectionNo != null) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              '$ledgerSectionNo. Riwayat Keuangan (${summary.ledgerEntries.length} catatan)',
              style: pw.TextStyle(
                fontSize: 11.5,
                fontWeight: pw.FontWeight.bold,
                color: brandDark,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: const ['Tanggal', 'Jenis', 'Keterangan', 'Nominal'],
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
                color: PdfColors.white,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.8, color: textPrimary),
              headerDecoration: const pw.BoxDecoration(color: brandAccent),
              oddRowDecoration: const pw.BoxDecoration(color: brandSurface),
              border: pw.TableBorder.symmetric(
                inside: const pw.BorderSide(color: brandBorder, width: 0.5),
                outside: const pw.BorderSide(color: brandBorder, width: 0.8),
              ),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5.5,
              ),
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

  /// Menghasilkan file Excel (.xlsx) OOXML standar dengan 3 sheet:
  /// `Ringkasan`, `Pengeluaran`, dan `Riwayat Keuangan`.
  ///
  /// Dibangun langsung sebagai arsip OOXML murni agar 100% bebas peringatan
  /// repair di Microsoft Excel, LibreOffice Calc, maupun Google Sheets.
  static Uint8List generateExcelReportBytes({
    required FinancialSummary summary,
    required StoreProfileRecord? store,
  }) {
    final ringkasanRows = <List<Object?>>[
      ['Laporan Keuangan Catat Laris', store?.name ?? 'Usaha Kuliner'],
      [
        'Periode',
        '${DateFormatter.formatDate(summary.startDate)} - ${DateFormatter.formatDate(summary.endDate)}',
      ],
      [
        'Kelengkapan Data Modal',
        summary.isCostDataComplete
            ? '100% Lengkap'
            : 'Estimasi (${summary.costCompletenessPercent.toStringAsFixed(0)}% unit bermodal; ${summary.missingCostLineCount} item tanpa modal)',
      ],
      [''],
      ['Komponen', 'Nilai (Rp)'],
      ['Omzet Kotor', summary.grossSales],
      ['Nilai Refund Penjualan', -summary.salesRefundTotal],
      ['Omzet Bersih', summary.netSales],
      ['Pembayaran Diterima', summary.paymentsReceived],
      ['Dana Dikembalikan', -summary.cashRefunded],
      ['Sisa Tagihan / Piutang', summary.outstandingReceivables],
      ['HPP (Modal Tersedia)', summary.knownCogs],
      ['Laba Kotor', summary.grossProfit],
      ['Pengeluaran Operasional', summary.operatingExpenses],
      ['Estimasi Laba Bersih', summary.estimatedNetProfit],
      ['Pemasukan Lain', summary.otherIncomeTotal],
      [
        'Margin Keuntungan (%)',
        summary.netProfitMarginPercent != null
            ? double.parse(summary.netProfitMarginPercent!.toStringAsFixed(2))
            : 'Tidak tersedia',
      ],
    ];

    final pengeluaranRows = <List<Object?>>[
      ['Tanggal', 'Judul', 'Metode', 'Nominal (Rp)', 'Catatan'],
      for (final e in summary.expenses)
        [
          DateFormatter.formatDateTime(
            DateTime.fromMillisecondsSinceEpoch(e.expenseDate),
          ),
          e.title,
          e.paymentMethod,
          e.amount,
          e.notes ?? '',
        ],
    ];

    final ledgerRows = <List<Object?>>[
      ['Tanggal', 'Jenis', 'Judul', 'Detail', 'Arah', 'Nominal (Rp)'],
      for (final row in summary.ledgerEntries)
        [
          DateFormatter.formatDateTime(
            DateTime.fromMillisecondsSinceEpoch(row.dateMs),
          ),
          row.type.label,
          row.title,
          row.subtitle,
          row.isInflow ? 'Masuk' : 'Keluar',
          row.isInflow ? row.amount : -row.amount,
        ],
    ];

    final archive = Archive();
    void addXml(String path, String xml) {
      final data = utf8.encode(xml);
      archive.addFile(ArchiveFile(path, data.length, data));
    }

    addXml(
      '[Content_Types].xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/worksheets/sheet3.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '</Types>',
    );

    addXml(
      '_rels/.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>',
    );

    addXml(
      'xl/workbook.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<bookViews><workbookView xWindow="0" yWindow="0" windowWidth="24000" windowHeight="14000"/></bookViews>'
      '<sheets>'
      '<sheet name="Ringkasan" sheetId="1" r:id="rId1"/>'
      '<sheet name="Pengeluaran" sheetId="2" r:id="rId2"/>'
      '<sheet name="Riwayat Keuangan" sheetId="3" r:id="rId3"/>'
      '</sheets>'
      '</workbook>',
    );

    addXml(
      'xl/_rels/workbook.xml.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/>'
      '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet3.xml"/>'
      '<Relationship Id="rId4" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>',
    );

    addXml(
      'xl/styles.xml',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<fonts count="2">'
      '<font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font>'
      '</fonts>'
      '<fills count="2">'
      '<fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill>'
      '</fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="3">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '<xf numFmtId="3" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
      '</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>',
    );

    addXml(
      'xl/worksheets/sheet1.xml',
      _buildWorksheetXml(ringkasanRows, headerRowIndices: const {0, 4}),
    );
    addXml(
      'xl/worksheets/sheet2.xml',
      _buildWorksheetXml(pengeluaranRows, headerRowIndices: const {0}),
    );
    addXml(
      'xl/worksheets/sheet3.xml',
      _buildWorksheetXml(ledgerRows, headerRowIndices: const {0}),
    );

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null || encoded.isEmpty) {
      throw StateError('Gagal membuat file Excel.');
    }
    return Uint8List.fromList(encoded);
  }

  static String _buildWorksheetXml(
    List<List<Object?>> rows, {
    Set<int> headerRowIndices = const {},
  }) {
    final maxCols = rows.fold<int>(
      1,
      (prev, r) => r.length > prev ? r.length : prev,
    );
    final lastCol = _excelColName(maxCols - 1);
    final lastRow = rows.isEmpty ? 1 : rows.length;

    final sb = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write(
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
      )
      ..write('<dimension ref="A1:$lastCol$lastRow"/>')
      ..write('<sheetViews><sheetView workbookViewId="0"/></sheetViews>')
      ..write('<sheetFormatPr defaultRowHeight="18"/>')
      ..write('<sheetData>');

    for (var rIdx = 0; rIdx < rows.length; rIdx++) {
      final rowNum = rIdx + 1;
      final isHeader = headerRowIndices.contains(rIdx);
      sb.write('<row r="$rowNum">');
      final row = rows[rIdx];
      for (var cIdx = 0; cIdx < row.length; cIdx++) {
        final val = row[cIdx];
        if (val == null) continue;
        final cellRef = '${_excelColName(cIdx)}$rowNum';
        if (val is int) {
          sb.write('<c r="$cellRef" s="2"><v>$val</v></c>');
        } else if (val is num) {
          sb.write('<c r="$cellRef" s="0"><v>$val</v></c>');
        } else {
          final escaped = _escapeXml(val.toString());
          final styleIdx = isHeader ? 1 : 0;
          sb.write(
            '<c r="$cellRef" t="inlineStr" s="$styleIdx"><is><t>$escaped</t></is></c>',
          );
        }
      }
      sb.write('</row>');
    }

    sb.write('</sheetData></worksheet>');
    return sb.toString();
  }

  static String _excelColName(int zeroBasedIndex) {
    var n = zeroBasedIndex;
    final chars = <String>[];
    do {
      chars.add(String.fromCharCode(65 + (n % 26)));
      n = (n ~/ 26) - 1;
    } while (n >= 0);
    return chars.reversed.join();
  }

  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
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

  /// Menyimpan file PDF langsung via dialog pilih lokasi sistem (tanpa popup Print Setup).
  /// Mengembalikan path tujuan bila tersimpan, atau `null` bila pengguna membatalkan dialog.
  static Future<String?> exportPdfWithSaveDialog({
    required FinancialSummary summary,
    required StoreProfileRecord? store,
    required FileStorageService storage,
  }) async {
    final stamp = DateFormatter.formatFileTimestamp(DateTime.now());
    final fileName = 'Laporan_Keuangan_$stamp.pdf';
    final bytes = await generatePdfReportBytes(summary: summary, store: store);

    try {
      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Simpan Laporan Keuangan PDF',
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/pdf',
      );
      if (savedUri == null) return null;
      return savedUri.scheme == 'file'
          ? savedUri.toFilePath()
          : savedUri.toString();
    } catch (_) {
      final dir = await storage.getExportsDirectory();
      final file = File(p.join(dir.path, fileName));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    }
  }

  /// Menyimpan file Excel via dialog pilih lokasi sistem (dengan fallback folder `exports/`).
  /// Mengembalikan path tujuan bila tersimpan, atau `null` bila pengguna membatalkan dialog.
  static Future<String?> exportExcelWithSaveDialog({
    required FinancialSummary summary,
    required StoreProfileRecord? store,
    required FileStorageService storage,
  }) async {
    final stamp = DateFormatter.formatFileTimestamp(DateTime.now());
    final fileName = 'Laporan_Keuangan_$stamp.xlsx';
    final bytes = generateExcelReportBytes(summary: summary, store: store);

    try {
      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Simpan Laporan Keuangan Excel',
        fileName: fileName,
        bytes: bytes,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (savedUri == null) return null;
      return savedUri.scheme == 'file'
          ? savedUri.toFilePath()
          : savedUri.toString();
    } catch (_) {
      final file = await saveExcelToExports(
        summary: summary,
        store: store,
        storage: storage,
      );
      return file.path;
    }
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
