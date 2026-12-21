import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/pos/presentation/cart_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Modal pencatatan pembayaran lanjutan atas transaksi Belum Lunas / Sebagian (PRD §4.2.1).
/// Pembayaran lanjutan TIDAK membuat transaksi penjualan baru.
Future<SaleDetailBundle?> showFollowUpPaymentDialog(
  BuildContext context, {
  required SaleRecord sale,
}) {
  return AppModal.show<SaleDetailBundle>(
    context,
    title: 'Tambah Pembayaran Lanjutan',
    subtitle: '${sale.invoiceNumber} • Sisa tagihan ${CurrencyFormatter.format(sale.remainingBalance)}',
    maxWidth: 500,
    body: _FollowUpPaymentBody(sale: sale),
  );
}

class _FollowUpPaymentBody extends ConsumerStatefulWidget {
  const _FollowUpPaymentBody({required this.sale});

  final SaleRecord sale;

  @override
  ConsumerState<_FollowUpPaymentBody> createState() =>
      _FollowUpPaymentBodyState();
}

class _FollowUpPaymentBodyState extends ConsumerState<_FollowUpPaymentBody> {
  PaymentMethodRecord? _selectedMethod;
  late final TextEditingController _amountCtrl;
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: CurrencyFormatter.formatPlain(widget.sale.remainingBalance),
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _refCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(List<PaymentMethodRecord> methods) async {
    final method = _selectedMethod ?? (methods.isNotEmpty ? methods.first : null);
    if (method == null) {
      setState(() => _error = 'Metode pembayaran belum tersedia.');
      return;
    }
    final amount = CurrencyFormatter.parse(_amountCtrl.text) ?? 0;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final updated =
          await ref.read(posRepositoryProvider).recordFollowUpPayment(
                saleId: widget.sale.id,
                paymentMethod: method,
                amount: amount,
                referenceNumber: _refCtrl.text.trim(),
                notes: _notesCtrl.text.trim(),
              );
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Pembayaran lanjutan berhasil dicatat.',
        );
        Navigator.of(context).pop(updated);
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final methods = ref.watch(activePaymentMethodsProvider).value ?? [];
    final effectiveMethod =
        _selectedMethod ?? (methods.isNotEmpty ? methods.first : null);
    final entered = CurrencyFormatter.parse(_amountCtrl.text) ?? 0;
    final remainingAfter =
        (widget.sale.remainingBalance - entered).clamp(0, widget.sale.remainingBalance);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppInfoBanner(
          tone: StatusTone.info,
          message:
              'Pembayaran lanjutan dicatat ke riwayat pembayaran tanpa menambah omzet penjualan baru.',
        ),
        const SizedBox(height: AppSpacing.md),
        if (_error != null) ...[
          AppInfoBanner(tone: StatusTone.danger, message: _error!),
          const SizedBox(height: AppSpacing.sm),
        ],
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
        AppCurrencyInputField(
          label: 'Nominal Pembayaran',
          controller: _amountCtrl,
          isRequired: true,
          helperText:
              'Maksimal ${CurrencyFormatter.format(widget.sale.remainingBalance)}',
          onAmountChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Sisa setelah pembayaran', style: theme.textTheme.bodySmall),
            Text(
              CurrencyFormatter.format(remainingAfter),
              style: AppTypography.moneyStyle(
                context,
                fontSize: 14,
                color: remainingAfter == 0 ? semantic.success : semantic.warning,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        AppInputField(
          label: 'No. Referensi (Opsional)',
          controller: _refCtrl,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppInputField(
          label: 'Catatan (Opsional)',
          controller: _notesCtrl,
          hintText: 'Contoh: Pelunasan cicilan ke-2',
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
              label: 'Simpan Pembayaran',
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
