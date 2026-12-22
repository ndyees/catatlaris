import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/data/receipt_pdf_service.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/pos/presentation/cart_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Membuka modal checkout pembayaran POS (Lunas / Sebagian / Belum Lunas)
/// serta dialog struk selesai transaksi (PRD §4.2 & §4.2.1).
Future<SaleDetailBundle?> showPosCheckoutDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final completed = await AppModal.show<SaleDetailBundle>(
    context,
    title: 'Pembayaran & Selesaikan Transaksi',
    subtitle: 'Mendukung pembayaran Lunas, Sebagian, dan Belum Lunas.',
    maxWidth: 600,
    body: const _PosCheckoutBody(),
  );

  if (completed != null && context.mounted) {
    await showSaleCompletedReceiptDialog(context, ref, bundle: completed);
  }
  return completed;
}

class _PosCheckoutBody extends ConsumerStatefulWidget {
  const _PosCheckoutBody();

  @override
  ConsumerState<_PosCheckoutBody> createState() => _PosCheckoutBodyState();
}

class _PosCheckoutBodyState extends ConsumerState<_PosCheckoutBody> {
  CheckoutPaymentMode _mode = CheckoutPaymentMode.paid;
  PaymentMethodRecord? _selectedMethod;
  late final TextEditingController _tenderedCtrl;
  late final TextEditingController _partialPaidCtrl;
  late final TextEditingController _customerNameCtrl;
  late final TextEditingController _customerPhoneCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _refCtrl;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final cart = ref.read(cartControllerProvider);
    _tenderedCtrl = TextEditingController(
      text: CurrencyFormatter.formatPlain(cart.totalAmount),
    );
    _partialPaidCtrl = TextEditingController();
    _customerNameCtrl = TextEditingController(text: cart.customerName);
    _customerPhoneCtrl = TextEditingController(text: cart.customerPhone);
    _notesCtrl = TextEditingController(text: cart.orderNotes);
    _refCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _tenderedCtrl.dispose();
    _partialPaidCtrl.dispose();
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    _notesCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(List<PaymentMethodRecord> methods) async {
    final cart = ref.read(cartControllerProvider).copyWith(
          customerName: _customerNameCtrl.text.trim(),
          customerPhone: _customerPhoneCtrl.text.trim(),
          orderNotes: _notesCtrl.text.trim(),
        );
    final method = _selectedMethod ?? (methods.isNotEmpty ? methods.first : null);
    final tendered = CurrencyFormatter.parse(_tenderedCtrl.text) ?? 0;
    final partialPaid = CurrencyFormatter.parse(_partialPaidCtrl.text) ?? 0;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final bundle = await ref.read(posRepositoryProvider).completeCheckout(
            CheckoutRequest(
              cart: cart,
              paymentMode: _mode,
              paymentMethod: _mode == CheckoutPaymentMode.unpaid ? null : method,
              paidAmount: _mode == CheckoutPaymentMode.partial
                  ? partialPaid
                  : (_mode == CheckoutPaymentMode.paid ? cart.totalAmount : 0),
              tenderedAmount: _mode == CheckoutPaymentMode.paid
                  ? tendered
                  : (_mode == CheckoutPaymentMode.partial ? partialPaid : 0),
              referenceNumber: _refCtrl.text.trim(),
            ),
          );

      ref.read(cartControllerProvider.notifier).clear();
      if (mounted) {
        Navigator.of(context).pop(bundle);
      }
    } on AppException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final cart = ref.watch(cartControllerProvider);
    final methodsAsync = ref.watch(activePaymentMethodsProvider);
    final methods = methodsAsync.value ?? [];
    final effectiveMethod =
        _selectedMethod ?? (methods.isNotEmpty ? methods.first : null);

    final total = cart.totalAmount;
    final tendered = CurrencyFormatter.parse(_tenderedCtrl.text) ?? 0;
    final partialPaid = CurrencyFormatter.parse(_partialPaidCtrl.text) ?? 0;
    final change = _mode == CheckoutPaymentMode.paid
        ? (tendered - total)
        : 0;
    final remaining = switch (_mode) {
      CheckoutPaymentMode.paid => 0,
      CheckoutPaymentMode.partial => (total - partialPaid).clamp(0, total),
      CheckoutPaymentMode.unpaid => total,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Ringkasan Total Tagihan
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: semantic.brandWarmSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Tagihan (${cart.totalQuantity} item • ${cart.orderType.label})',
                      style: theme.textTheme.labelMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CurrencyFormatter.format(total),
                      style: AppTypography.moneyStyle(
                        context,
                        fontSize: 24,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (remaining > 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Sisa Tagihan', style: theme.textTheme.labelSmall),
                    Text(
                      CurrencyFormatter.format(remaining),
                      style: AppTypography.moneyStyle(
                        context,
                        fontSize: 16,
                        color: semantic.warning,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        if (_error != null) ...[
          AppInfoBanner(tone: StatusTone.danger, message: _error!),
          const SizedBox(height: AppSpacing.sm),
        ],

        // Status Pembayaran (Lunas / Sebagian / Belum Lunas)
        Text('Status Pembayaran', style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        SegmentedButton<CheckoutPaymentMode>(
          segments: const [
            ButtonSegment(
              value: CheckoutPaymentMode.paid,
              label: Text('Lunas'),
              icon: Icon(LucideIcons.circleCheck, size: 16),
            ),
            ButtonSegment(
              value: CheckoutPaymentMode.partial,
              label: Text('Sebagian'),
              icon: Icon(LucideIcons.clock, size: 16),
            ),
            ButtonSegment(
              value: CheckoutPaymentMode.unpaid,
              label: Text('Belum Lunas'),
              icon: Icon(LucideIcons.circleAlert, size: 16),
            ),
          ],
          selected: {_mode},
          onSelectionChanged: (sel) {
            setState(() {
              _mode = sel.first;
              _error = null;
            });
          },
        ),
        const SizedBox(height: AppSpacing.md),

        // Metode Pembayaran & Nominal (kecuali Belum Lunas)
        if (_mode != CheckoutPaymentMode.unpaid) ...[
          Text('Metode Pembayaran', style: theme.textTheme.labelLarge),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final m in methods)
                ChoiceChip(
                  label: Text(m.name),
                  selected: effectiveMethod?.id == m.id,
                  onSelected: (_) => setState(() => _selectedMethod = m),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          if (_mode == CheckoutPaymentMode.paid) ...[
            AppCurrencyInputField(
              key: const Key('checkout_tendered_field'),
              label: 'Uang Diterima',
              controller: _tenderedCtrl,
              isRequired: true,
              onAmountChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                ActionChip(
                  label: const Text('Uang Pas'),
                  onPressed: () {
                    _tenderedCtrl.text = CurrencyFormatter.formatPlain(total);
                    setState(() {});
                  },
                ),
                for (final preset in const [20000, 50000, 100000])
                  if (preset >= total)
                    ActionChip(
                      label: Text(CurrencyFormatter.format(preset)),
                      onPressed: () {
                        _tenderedCtrl.text =
                            CurrencyFormatter.formatPlain(preset);
                        setState(() {});
                      },
                    ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Kembalian', style: theme.textTheme.titleSmall),
                Text(
                  change >= 0
                      ? CurrencyFormatter.format(change)
                      : 'Kurang ${CurrencyFormatter.format(change.abs())}',
                  style: AppTypography.moneyStyle(
                    context,
                    fontSize: 18,
                    color: change >= 0 ? semantic.success : semantic.danger,
                  ),
                ),
              ],
            ),
          ] else ...[
            AppCurrencyInputField(
              key: const Key('checkout_partial_field'),
              label: 'Nominal Bayar Sekarang (DP / Sebagian)',
              controller: _partialPaidCtrl,
              isRequired: true,
              helperText:
                  'Sisa tagihan dapat dilunasi nanti di Riwayat Transaksi tanpa membuat penjualan baru.',
              onAmountChanged: (_) => setState(() {}),
            ),
          ],
          if (effectiveMethod?.type != 'cash') ...[
            const SizedBox(height: AppSpacing.sm),
            AppInputField(
              label: 'No. Referensi Transfer / QRIS (Opsional)',
              controller: _refCtrl,
              hintText: 'Contoh: TRF-88912',
            ),
          ],
        ] else
          const AppInfoBanner(
            tone: StatusTone.warning,
            title: 'Transaksi Belum Lunas (Piutang)',
            message:
                'Penjualan tetap tercatat sebagai omzet hari ini, dengan pembayaran diterima Rp 0 dan sisa tagihan penuh.',
          ),

        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: AppInputField(
                label: _mode == CheckoutPaymentMode.paid
                    ? 'Nama Pelanggan (Opsional)'
                    : 'Nama Pelanggan (Disarankan)',
                controller: _customerNameCtrl,
                hintText: 'Contoh: Ibu Sari',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppInputField(
                label: 'No. HP (Opsional)',
                controller: _customerPhoneCtrl,
                keyboardType: TextInputType.phone,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        AppInputField(
          label: 'Catatan Pesanan (Opsional)',
          controller: _notesCtrl,
          hintText: 'Catatan dapur atau pengiriman',
        ),
        const SizedBox(height: AppSpacing.lg),

        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SecondaryButton(
              label: 'Batal',
              onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: AppSpacing.xs),
            PrimaryButton(
              key: const Key('checkout_confirm_button'),
              label: 'Simpan Transaksi',
              icon: LucideIcons.check,
              isLoading: _submitting,
              onPressed: () => _submit(methods),
            ),
          ],
        ),
      ],
    );
  }
}

/// Dialog konfirmasi selesai transaksi dengan aksi cetak/pratinjau dan bagikan struk PDF.
Future<void> showSaleCompletedReceiptDialog(
  BuildContext context,
  WidgetRef ref, {
  required SaleDetailBundle bundle,
}) {
  final sale = bundle.sale;
  final lastChange =
      bundle.payments.isNotEmpty ? bundle.payments.last.changeAmount : 0;

  return AppModal.show<void>(
    context,
    title: 'Transaksi Berhasil Disimpan',
    subtitle: sale.invoiceNumber,
    maxWidth: 460,
    body: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: StatusBadge.paymentStatus(sale.paymentStatus),
        ),
        const SizedBox(height: AppSpacing.md),
        _ReceiptSummaryLine(
          label: 'Total Tagihan',
          value: CurrencyFormatter.format(sale.totalAmount),
          bold: true,
        ),
        _ReceiptSummaryLine(
          label: 'Dibayar',
          value: CurrencyFormatter.format(sale.paidAmount),
        ),
        if (lastChange > 0)
          _ReceiptSummaryLine(
            label: 'Kembalian',
            value: CurrencyFormatter.format(lastChange),
            highlightColor: context.semanticColors.success,
          ),
        if (sale.remainingBalance > 0)
          _ReceiptSummaryLine(
            label: 'Sisa Tagihan',
            value: CurrencyFormatter.format(sale.remainingBalance),
            highlightColor: context.semanticColors.warning,
          ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.center,
          children: [
            SecondaryButton(
              label: 'Cetak / Pratinjau Struk',
              icon: LucideIcons.printer,
              onPressed: () async {
                final store = await ref.read(appDatabaseProvider).getStoreProfile();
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
                final store = await ref.read(appDatabaseProvider).getStoreProfile();
                await ReceiptPdfService.shareReceipt(
                  bundle: bundle,
                  store: store,
                );
              },
            ),
          ],
        ),
      ],
    ),
    actions: [
      Builder(
        builder: (modalContext) => PrimaryButton(
          label: 'Transaksi Baru',
          icon: LucideIcons.plus,
          onPressed: () => Navigator.of(modalContext).pop(),
        ),
      ),
    ],
  );
}

class _ReceiptSummaryLine extends StatelessWidget {
  const _ReceiptSummaryLine({
    required this.label,
    required this.value,
    this.bold = false,
    this.highlightColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Text(
            value,
            style: AppTypography.moneyStyle(
              context,
              fontSize: bold ? 18 : 15,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: highlightColor ?? theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
