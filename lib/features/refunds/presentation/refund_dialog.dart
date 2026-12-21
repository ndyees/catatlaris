import 'dart:math' as math;

import 'package:catat_laris/app/theme/app_colors.dart';
import 'package:catat_laris/app/theme/app_spacing.dart';
import 'package:catat_laris/app/theme/app_typography.dart';
import 'package:catat_laris/core/errors/app_exception.dart';
import 'package:catat_laris/core/utils/currency_formatter.dart';
import 'package:catat_laris/core/widgets/design_system.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:catat_laris/features/pos/presentation/cart_controller.dart';
import 'package:catat_laris/features/refunds/data/refund_repository.dart';
import 'package:catat_laris/features/refunds/domain/refund_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Modal proses Refund Penuh & Parsial dengan validasi batas transaksi,
/// batas pembayaran diterima, dan kebijakan pengembalian stok (PRD §6).
Future<SaleDetailBundle?> showProcessRefundDialog(
  BuildContext context, {
  required SaleDetailBundle bundle,
}) {
  return AppModal.show<SaleDetailBundle>(
    context,
    title: 'Proses Refund Transaksi',
    subtitle: bundle.sale.invoiceNumber,
    maxWidth: 640,
    body: _ProcessRefundBody(bundle: bundle),
  );
}

class _ProcessRefundBody extends ConsumerStatefulWidget {
  const _ProcessRefundBody({required this.bundle});

  final SaleDetailBundle bundle;

  @override
  ConsumerState<_ProcessRefundBody> createState() => _ProcessRefundBodyState();
}

class _ProcessRefundBodyState extends ConsumerState<_ProcessRefundBody> {
  bool _isFullRefund = false;
  final Map<String, int> _selectedQtyByItem = {};
  final Map<String, bool> _restockByItem = {};
  late final TextEditingController _cashRefundCtrl;
  final _reasonCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _refundMethod = 'Tunai';
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final line in widget.bundle.items) {
      _selectedQtyByItem[line.item.id] = 0;
      _restockByItem[line.item.id] = false;
    }
    _cashRefundCtrl = TextEditingController(text: '0');
  }

  @override
  void dispose() {
    _cashRefundCtrl.dispose();
    _reasonCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _applyFullRefundToggle(bool isFull) {
    setState(() {
      _isFullRefund = isFull;
      _error = null;
      for (final line in widget.bundle.items) {
        _selectedQtyByItem[line.item.id] =
            isFull ? line.remainingRefundableQuantity : 0;
      }
      _syncRecommendedCashRefund();
    });
  }

  int get _computedSalesAdjustment {
    if (_isFullRefund) return widget.bundle.maxRefundableSalesAmount;
    var total = 0;
    for (final line in widget.bundle.items) {
      final qty = _selectedQtyByItem[line.item.id] ?? 0;
      if (qty > 0) {
        total += RefundCalculator.computeLineRefundValue(line.item, qty);
      }
    }
    return math.min(total, widget.bundle.maxRefundableSalesAmount);
  }

  int get _maxCashRefundAllowed => math.min(
        _computedSalesAdjustment,
        widget.bundle.maxRefundableCashAmount,
      );

  void _syncRecommendedCashRefund() {
    final recommended = _maxCashRefundAllowed;
    _cashRefundCtrl.text =
        recommended > 0 ? CurrencyFormatter.formatPlain(recommended) : '0';
  }

  Future<void> _submit() async {
    final selectedItems = <RefundItemRequest>[];
    for (final line in widget.bundle.items) {
      final qty = _selectedQtyByItem[line.item.id] ?? 0;
      if (qty > 0) {
        final restock = _restockByItem[line.item.id] ?? false;
        selectedItems.add(
          RefundItemRequest(
            saleItemId: line.item.id,
            quantity: qty,
            restockItem: restock,
            itemCondition: restock ? 'good' : 'damaged',
          ),
        );
      }
    }

    final cashRefund = CurrencyFormatter.parse(_cashRefundCtrl.text) ?? 0;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final updated = await ref.read(refundRepositoryProvider).processRefund(
            ProcessRefundRequest(
              saleId: widget.bundle.sale.id,
              isFullRefund: _isFullRefund,
              items: selectedItems,
              cashRefundAmount: cashRefund,
              refundMethod: _refundMethod,
              reason: _reasonCtrl.text.trim(),
              notes: _notesCtrl.text.trim(),
            ),
          );

      if (mounted) {
        AppSnackbar.showSuccess(context, 'Refund berhasil dicatat.');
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
    final methodNames = methods.isNotEmpty
        ? methods.map((m) => m.name).toList()
        : const ['Tunai', 'Transfer Bank', 'QRIS'];
    if (!methodNames.contains(_refundMethod)) {
      _refundMethod = methodNames.first;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppInfoBanner(
          tone: StatusTone.info,
          title: 'Batas Pengembalian Transaksi',
          message:
              'Sisa nilai dapat direfund: ${CurrencyFormatter.format(widget.bundle.maxRefundableSalesAmount)} • '
              'Maks. dana tunai/transfer dikembalikan (sesuai pembayaran diterima): '
              '${CurrencyFormatter.format(widget.bundle.maxRefundableCashAmount)}.',
        ),
        const SizedBox(height: AppSpacing.md),
        if (_error != null) ...[
          AppInfoBanner(tone: StatusTone.danger, message: _error!),
          const SizedBox(height: AppSpacing.sm),
        ],

        // Pilihan Refund Parsial vs Penuh
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('Refund Parsial'),
              icon: Icon(LucideIcons.listChecks, size: 16),
            ),
            ButtonSegment(
              value: true,
              label: Text('Refund Penuh'),
              icon: Icon(LucideIcons.rotateCcw, size: 16),
            ),
          ],
          selected: {_isFullRefund},
          onSelectionChanged: (sel) => _applyFullRefundToggle(sel.first),
        ),
        const SizedBox(height: AppSpacing.md),

        Text('Pilih Item yang Direfund', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        for (final line in widget.bundle.items)
          if (line.remainingRefundableQuantity > 0)
            Card(
              color: semantic.surfaceSubtle,
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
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
                                line.item.variantNameSnapshot != null
                                    ? '${line.item.productNameSnapshot} (${line.item.variantNameSnapshot})'
                                    : line.item.productNameSnapshot,
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                'Sisa bisa direfund: ${line.remainingRefundableQuantity} dari ${line.item.quantity} • '
                                '${CurrencyFormatter.format(line.item.unitPrice + line.item.modifierTotalPerUnit)}/unit',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Kurangi qty refund',
                              onPressed: _isFullRefund ||
                                      (_selectedQtyByItem[line.item.id] ?? 0) <= 0
                                  ? null
                                  : () {
                                      setState(() {
                                        _selectedQtyByItem[line.item.id] =
                                            (_selectedQtyByItem[line.item.id] ?? 0) -
                                                1;
                                        _syncRecommendedCashRefund();
                                      });
                                    },
                              icon: const Icon(LucideIcons.minus, size: 16),
                            ),
                            Text(
                              '${_selectedQtyByItem[line.item.id] ?? 0}',
                              style: AppTypography.moneyStyle(
                                context,
                                fontSize: 15,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Tambah qty refund',
                              onPressed: _isFullRefund ||
                                      (_selectedQtyByItem[line.item.id] ?? 0) >=
                                          line.remainingRefundableQuantity
                                  ? null
                                  : () {
                                      setState(() {
                                        _selectedQtyByItem[line.item.id] =
                                            (_selectedQtyByItem[line.item.id] ?? 0) +
                                                1;
                                        _syncRecommendedCashRefund();
                                      });
                                    },
                              icon: const Icon(LucideIcons.plus, size: 16),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if ((_selectedQtyByItem[line.item.id] ?? 0) > 0)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text(
                          'Barang layak jual — kembalikan ke stok',
                        ),
                        value: _restockByItem[line.item.id] ?? false,
                        onChanged: (v) {
                          setState(() {
                            _restockByItem[line.item.id] = v ?? false;
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),

        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Penyesuaian Nilai Penjualan', style: theme.textTheme.bodyMedium),
            Text(
              CurrencyFormatter.format(_computedSalesAdjustment),
              style: AppTypography.moneyStyle(context, fontSize: 16),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        AppCurrencyInputField(
          label: 'Dana Dikembalikan ke Pelanggan',
          controller: _cashRefundCtrl,
          helperText: widget.bundle.maxRefundableCashAmount == 0
              ? 'Transaksi belum dibayar: dana dikembalikan wajib Rp 0 (sisa tagihan akan berkurang otomatis).'
              : 'Maksimal ${CurrencyFormatter.format(_maxCashRefundAllowed)}',
        ),
        const SizedBox(height: AppSpacing.sm),

        Text('Metode Pengembalian Dana', style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final m in methodNames)
              ChoiceChip(
                label: Text(m),
                selected: _refundMethod == m,
                onSelected: (_) => setState(() => _refundMethod = m),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        AppInputField(
          label: 'Alasan Refund',
          controller: _reasonCtrl,
          isRequired: true,
          hintText: 'Contoh: Salah pesanan, pelanggan batal, kualitas tidak sesuai',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppInputField(
          label: 'Catatan Tambahan (Opsional)',
          controller: _notesCtrl,
          maxLines: 2,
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
              label: 'Konfirmasi Refund',
              icon: LucideIcons.rotateCcw,
              isDestructive: true,
              isLoading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ],
    );
  }
}
