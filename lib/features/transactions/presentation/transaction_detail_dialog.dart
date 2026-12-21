import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/utils/date_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/payments/presentation/follow_up_payment_dialog.dart';
import 'package:catat_laris/features/pos/data/receipt_pdf_service.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/pos/presentation/cart_controller.dart';
import 'package:catat_laris/features/refunds/presentation/refund_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Modal detail transaksi historis lengkap: snapshot item, riwayat pembayaran,
/// pembayaran lanjutan, riwayat refund, proses refund, dan cetak struk PDF.
Future<void> showTransactionDetailDialog(
  BuildContext context, {
  required String saleId,
}) {
  return AppModal.show<void>(
    context,
    title: 'Detail Transaksi',
    maxWidth: 700,
    body: _TransactionDetailBody(saleId: saleId),
  );
}

class _TransactionDetailBody extends ConsumerStatefulWidget {
  const _TransactionDetailBody({required this.saleId});

  final String saleId;

  @override
  ConsumerState<_TransactionDetailBody> createState() =>
      _TransactionDetailBodyState();
}

class _TransactionDetailBodyState
    extends ConsumerState<_TransactionDetailBody> {
  SaleDetailBundle? _bundle;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref
          .read(posRepositoryProvider)
          .getSaleDetailBundle(widget.saleId);
      if (mounted) {
        setState(() {
          _bundle = data;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppLoadingState(message: 'Memuat detail transaksi...');
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _load);
    }
    final bundle = _bundle;
    if (bundle == null) {
      return const AppEmptyState(
        title: 'Transaksi tidak ditemukan',
        subtitle: 'Data transaksi tidak tersedia.',
      );
    }

    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final sale = bundle.sale;
    final saleDate = DateTime.fromMillisecondsSinceEpoch(sale.saleDate);
    final missingCostCount =
        bundle.items.where((l) => l.item.unitCost == null).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Header Ringkasan
        Card(
          color: semantic.brandWarmSurface,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sale.invoiceNumber,
                            style: theme.textTheme.titleLarge,
                          ),
                          Text(
                            '${DateFormatter.formatDateTime(saleDate)} • ${OrderType.fromDb(sale.orderType).label}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    StatusBadge.paymentStatus(sale.paymentStatus),
                  ],
                ),
                if (sale.customerName != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Pelanggan: ${sale.customerName!}${sale.customerPhone != null ? ' (${sale.customerPhone!})' : ''}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                if (sale.notes != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Catatan: ${sale.notes!}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Aksi Cepat Transaksi
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            if (bundle.canReceiveFollowUpPayment)
              PrimaryButton(
                label: 'Tambah Pembayaran',
                icon: LucideIcons.banknote,
                onPressed: () async {
                  final updated = await showFollowUpPaymentDialog(
                    context,
                    sale: sale,
                  );
                  if (updated != null && mounted) {
                    setState(() => _bundle = updated);
                  }
                },
              ),
            if (bundle.canProcessRefund)
              SecondaryButton(
                label: 'Proses Refund',
                icon: LucideIcons.rotateCcw,
                isDestructive: true,
                onPressed: () async {
                  final updated = await showProcessRefundDialog(
                    context,
                    bundle: bundle,
                  );
                  if (updated != null && mounted) {
                    setState(() => _bundle = updated);
                  }
                },
              ),
            SecondaryButton(
              label: 'Cetak Struk',
              icon: LucideIcons.printer,
              onPressed: () async {
                final store =
                    await ref.read(appDatabaseProvider).getStoreProfile();
                await ReceiptPdfService.printOrPreview(
                  bundle: bundle,
                  store: store,
                );
              },
            ),
            SecondaryButton(
              label: 'Bagikan PDF',
              icon: LucideIcons.share2,
              onPressed: () async {
                final store =
                    await ref.read(appDatabaseProvider).getStoreProfile();
                await ReceiptPdfService.shareReceipt(
                  bundle: bundle,
                  store: store,
                );
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        if (missingCostCount > 0) ...[
          AppInfoBanner(
            tone: StatusTone.info,
            message:
                '$missingCostCount item pada transaksi ini tidak memiliki snapshot harga modal saat dibeli (estimasi HPP parsial).',
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // Daftar Item Snapshot
        Text('Rincian Item (Snapshot Historis)', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < bundle.items.length; i++) ...[
                if (i > 0) const Divider(),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bundle.items[i].item.variantNameSnapshot != null
                                  ? '${bundle.items[i].item.productNameSnapshot} (${bundle.items[i].item.variantNameSnapshot})'
                                  : bundle.items[i].item.productNameSnapshot,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              '${bundle.items[i].item.quantity} x ${CurrencyFormatter.format(bundle.items[i].item.unitPrice + bundle.items[i].item.modifierTotalPerUnit)}'
                              '${bundle.items[i].item.refundedQuantity > 0 ? ' • Direfund: ${bundle.items[i].item.refundedQuantity}' : ''}',
                              style: theme.textTheme.bodySmall,
                            ),
                            if (bundle.items[i].modifiers.isNotEmpty)
                              Text(
                                bundle.items[i].modifiers
                                    .map((m) => '+ ${m.modifierNameSnapshot}')
                                    .join(', '),
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(bundle.items[i].item.subtotal),
                        style: AppTypography.moneyStyle(context, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Ringkasan Keuangan Transaksi
        Card(
          color: semantic.surfaceSubtle,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                _SummaryRow('Subtotal', CurrencyFormatter.format(sale.subtotal)),
                if (sale.discountAmount > 0)
                  _SummaryRow(
                    'Diskon Transaksi',
                    '-${CurrencyFormatter.format(sale.discountAmount)}',
                  ),
                if (sale.additionalFee > 0)
                  _SummaryRow(
                    'Biaya Tambahan',
                    CurrencyFormatter.format(sale.additionalFee),
                  ),
                const Divider(),
                _SummaryRow(
                  'Total Tagihan Awal',
                  CurrencyFormatter.format(sale.totalAmount),
                  bold: true,
                ),
                if (sale.refundedSalesAmount > 0)
                  _SummaryRow(
                    'Pengurangan Nilai Refund',
                    '-${CurrencyFormatter.format(sale.refundedSalesAmount)}',
                    valueColor: semantic.danger,
                  ),
                _SummaryRow(
                  'Total Pembayaran Diterima',
                  CurrencyFormatter.format(sale.paidAmount),
                  valueColor: semantic.success,
                ),
                if (sale.refundedCashAmount > 0)
                  _SummaryRow(
                    'Dana Dikembalikan (Refund)',
                    '-${CurrencyFormatter.format(sale.refundedCashAmount)}',
                    valueColor: semantic.danger,
                  ),
                _SummaryRow(
                  'Sisa Tagihan',
                  CurrencyFormatter.format(sale.remainingBalance),
                  bold: true,
                  valueColor:
                      sale.remainingBalance > 0 ? semantic.warning : semantic.success,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Riwayat Pembayaran (Append-Only)
        Text(
          'Riwayat Pembayaran (${bundle.payments.length})',
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        if (bundle.payments.isEmpty)
          Text(
            'Belum ada pembayaran diterima untuk transaksi ini.',
            style: theme.textTheme.bodySmall,
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < bundle.payments.length; i++) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    dense: true,
                    leading: Icon(
                      LucideIcons.banknote,
                      size: 18,
                      color: semantic.success,
                    ),
                    title: Text(
                      '${bundle.payments[i].paymentMethodName} • '
                      '${bundle.payments[i].isInitialPayment ? 'Pembayaran Awal' : 'Pembayaran Lanjutan'}',
                    ),
                    subtitle: Text(
                      DateFormatter.formatDateTime(
                        DateTime.fromMillisecondsSinceEpoch(
                          bundle.payments[i].paymentDate,
                        ),
                      ),
                    ),
                    trailing: Text(
                      CurrencyFormatter.format(bundle.payments[i].amount),
                      style: AppTypography.moneyStyle(
                        context,
                        fontSize: 14,
                        color: semantic.success,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

        // Riwayat Refund
        if (bundle.refunds.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Riwayat Refund (${bundle.refunds.length})',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < bundle.refunds.length; i++) ...[
                  if (i > 0) const Divider(),
                  ListTile(
                    dense: true,
                    leading: Icon(
                      LucideIcons.rotateCcw,
                      size: 18,
                      color: semantic.danger,
                    ),
                    title: Text(
                      '${bundle.refunds[i].refund.refundNumber} (${bundle.refunds[i].refund.refundType == 'full' ? 'Penuh' : 'Parsial'})',
                    ),
                    subtitle: Text(
                      '${bundle.refunds[i].refund.reason} • '
                      '${DateFormatter.formatDateTime(DateTime.fromMillisecondsSinceEpoch(bundle.refunds[i].refund.refundDate))}',
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '-${CurrencyFormatter.format(bundle.refunds[i].refund.salesAdjustmentAmount)}',
                          style: AppTypography.moneyStyle(
                            context,
                            fontSize: 13,
                            color: semantic.danger,
                          ),
                        ),
                        Text(
                          'Kas: ${CurrencyFormatter.format(bundle.refunds[i].refund.cashRefundAmount)}',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(
    this.label,
    this.value, {
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: bold ? theme.textTheme.titleSmall : theme.textTheme.bodySmall,
          ),
          Text(
            value,
            style: AppTypography.moneyStyle(
              context,
              fontSize: bold ? 15 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: valueColor ?? theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
