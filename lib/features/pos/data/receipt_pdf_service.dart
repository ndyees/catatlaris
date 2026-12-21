import 'dart:typed_data';

import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Layanan pembuatan, pratinjau cetak, dan berbagi struk transaksi PDF (PRD §4.2).
abstract final class ReceiptPdfService {
  static Future<Uint8List> generateReceiptPdfBytes({
    required SaleDetailBundle bundle,
    required StoreProfileRecord? store,
  }) async {
    final doc = pw.Document(
      title: 'Struk ${bundle.sale.invoiceNumber}',
      author: store?.name ?? 'Catat Laris',
    );

    final sale = bundle.sale;
    final saleDate = DateTime.fromMillisecondsSinceEpoch(sale.saleDate);
    final orderTypeLabel = OrderType.fromDb(sale.orderType).label;
    final paymentStatusLabel = switch (sale.paymentStatus) {
      'paid' => 'LUNAS',
      'partial' => 'SEBAGIAN',
      'unpaid' => 'BELUM LUNAS',
      'refunded' => 'REFUND',
      _ => sale.paymentStatus.toUpperCase(),
    };

    const pageFormat = PdfPageFormat(
      80 * PdfPageFormat.mm,
      double.infinity,
      marginAll: 6 * PdfPageFormat.mm,
    );

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Text(
                store?.name ?? 'Catat Laris',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (store?.address != null && store!.address!.isNotEmpty)
                pw.Text(
                  store.address!,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
              if (store?.phone != null && store!.phone!.isNotEmpty)
                pw.Text(
                  'Telp: ${store.phone!}',
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8),
                ),
              pw.SizedBox(height: 6),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.6),
              _kvRow('No. Struk', sale.invoiceNumber),
              _kvRow('Tanggal', DateFormatter.formatDateTime(saleDate)),
              _kvRow('Tipe', orderTypeLabel),
              if (sale.customerName != null && sale.customerName!.isNotEmpty)
                _kvRow('Pelanggan', sale.customerName!),
              _kvRow('Status', paymentStatusLabel, bold: true),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.6),

              // Daftar Item Snapshot
              for (final line in bundle.items) ...[
                pw.Text(
                  line.item.variantNameSnapshot != null
                      ? '${line.item.productNameSnapshot} (${line.item.variantNameSnapshot})'
                      : line.item.productNameSnapshot,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '${line.item.quantity} x ${CurrencyFormatter.format(line.item.unitPrice + line.item.modifierTotalPerUnit)}',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      CurrencyFormatter.format(line.item.subtotal),
                      style: const pw.TextStyle(fontSize: 8.5),
                    ),
                  ],
                ),
                for (final mod in line.modifiers)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 6),
                    child: pw.Text(
                      '+ ${mod.modifierNameSnapshot}${mod.priceDelta > 0 ? ' (${CurrencyFormatter.format(mod.priceDelta)})' : ''}',
                      style: const pw.TextStyle(fontSize: 7.5),
                    ),
                  ),
                if (line.item.discountAmount > 0)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 6),
                    child: pw.Text(
                      'Diskon item: -${CurrencyFormatter.format(line.item.discountAmount)}',
                      style: const pw.TextStyle(fontSize: 7.5),
                    ),
                  ),
                if (line.item.notes != null && line.item.notes!.isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 6),
                    child: pw.Text(
                      'Catatan: ${line.item.notes!}',
                      style: const pw.TextStyle(fontSize: 7.5),
                    ),
                  ),
                pw.SizedBox(height: 3),
              ],

              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.6),
              _kvRow('Subtotal', CurrencyFormatter.format(sale.subtotal)),
              if (sale.discountAmount > 0)
                _kvRow(
                  'Diskon',
                  '-${CurrencyFormatter.format(sale.discountAmount)}',
                ),
              if (sale.additionalFee > 0)
                _kvRow(
                  'Biaya Tambahan',
                  CurrencyFormatter.format(sale.additionalFee),
                ),
              pw.SizedBox(height: 2),
              _kvRow(
                'TOTAL',
                CurrencyFormatter.format(sale.totalAmount),
                bold: true,
                fontSize: 10,
              ),
              if (sale.refundedSalesAmount > 0)
                _kvRow(
                  'Penyesuaian Refund',
                  '-${CurrencyFormatter.format(sale.refundedSalesAmount)}',
                ),

              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.6),
              _kvRow(
                'Total Dibayar',
                CurrencyFormatter.format(sale.paidAmount),
              ),
              if (bundle.payments.isNotEmpty) ...[
                for (final p in bundle.payments) ...[
                  _kvRow(
                    '  ${p.paymentMethodName}',
                    CurrencyFormatter.format(p.amount),
                  ),
                  if (p.changeAmount > 0)
                    _kvRow(
                      '  Kembalian',
                      CurrencyFormatter.format(p.changeAmount),
                    ),
                ],
              ],
              if (sale.refundedCashAmount > 0)
                _kvRow(
                  'Dana Dikembalikan',
                  '-${CurrencyFormatter.format(sale.refundedCashAmount)}',
                ),
              if (sale.remainingBalance > 0)
                _kvRow(
                  'Sisa Tagihan',
                  CurrencyFormatter.format(sale.remainingBalance),
                  bold: true,
                ),
              if (sale.notes != null && sale.notes!.isNotEmpty) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  'Catatan: ${sale.notes!}',
                  style: const pw.TextStyle(fontSize: 7.5),
                ),
              ],
              pw.SizedBox(height: 8),
              pw.Divider(borderStyle: pw.BorderStyle.dashed, thickness: 0.6),
              pw.Text(
                store?.receiptFooter ?? 'Terima kasih telah berbelanja!',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 8),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _kvRow(
    String label,
    String value, {
    bool bold = false,
    double fontSize = 8.5,
  }) {
    final style = pw.TextStyle(
      fontSize: fontSize,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(child: pw.Text(label, style: style)),
          pw.Text(value, style: style),
        ],
      ),
    );
  }

  static Future<void> printOrPreview({
    required SaleDetailBundle bundle,
    required StoreProfileRecord? store,
  }) async {
    await Printing.layoutPdf(
      name: 'Struk_${bundle.sale.invoiceNumber}.pdf',
      onLayout: (_) => generateReceiptPdfBytes(bundle: bundle, store: store),
    );
  }

  static Future<void> shareReceipt({
    required SaleDetailBundle bundle,
    required StoreProfileRecord? store,
  }) async {
    final bytes = await generateReceiptPdfBytes(bundle: bundle, store: store);
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Struk_${bundle.sale.invoiceNumber}.pdf',
    );
  }
}
