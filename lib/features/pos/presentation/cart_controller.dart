import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/core/utils/id_generator.dart';
import 'package:catat_laris/features/pos/data/pos_repository.dart';
import 'package:catat_laris/features/pos/domain/pos_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final posRepositoryProvider = Provider<PosRepository>((ref) {
  return PosRepository(ref.watch(appDatabaseProvider));
});

final activePaymentMethodsProvider =
    StreamProvider<List<PaymentMethodRecord>>((ref) {
  return ref.watch(salesDaoProvider).watchPaymentMethods(activeOnly: true);
});

final cartControllerProvider =
    NotifierProvider<CartController, CartState>(CartController.new);

/// Controller keranjang belanja POS yang responsif.
class CartController extends Notifier<CartState> {
  @override
  CartState build() => const CartState();

  /// Toggle produk sederhana (tanpa varian/modifier) di katalog Kasir:
  /// - Belum ada di keranjang -> tambahkan 1 unit.
  /// - Sudah ada di keranjang -> batal / hapus dari keranjang (penambahan qty lewat panel kanan).
  void toggleSimpleProduct(ProductRecord product) {
    final exists = state.items.any(
      (i) =>
          i.product.id == product.id &&
          i.variant == null &&
          i.modifiers.isEmpty,
    );
    if (exists) {
      state = state.copyWith(
        items: state.items
            .where(
              (i) =>
                  !(i.product.id == product.id &&
                      i.variant == null &&
                      i.modifiers.isEmpty),
            )
            .toList(),
      );
    } else {
      addItem(product: product);
    }
  }

  /// Menambahkan item ke keranjang; menggabungkan kuantitas jika produk, varian,
  /// modifier, dan catatan sama persis.
  void addItem({
    required ProductRecord product,
    ProductVariantRecord? variant,
    List<SelectedModifier> modifiers = const [],
    int quantity = 1,
    int itemDiscountAmount = 0,
    String? notes,
  }) {
    if (quantity <= 0) return;

    final candidate = CartItem(
      lineId: IdGenerator.newId(),
      product: product,
      variant: variant,
      modifiers: modifiers,
      quantity: quantity,
      itemDiscountAmount: itemDiscountAmount,
      notes: notes == null || notes.trim().isEmpty ? null : notes.trim(),
    );

    final existingIdx = state.items.indexWhere(
      (i) => i.mergeSignature == candidate.mergeSignature,
    );

    if (existingIdx >= 0 && itemDiscountAmount == 0) {
      final existing = state.items[existingIdx];
      final updated = [...state.items];
      updated[existingIdx] = existing.copyWith(
        quantity: existing.quantity + quantity,
      );
      state = state.copyWith(items: updated);
    } else {
      state = state.copyWith(items: [...state.items, candidate]);
    }
  }

  void incrementQuantity(String lineId) {
    final updated = [
      for (final item in state.items)
        if (item.lineId == lineId)
          item.copyWith(quantity: item.quantity + 1)
        else
          item,
    ];
    state = state.copyWith(items: updated);
  }

  void decrementQuantity(String lineId) {
    final updated = <CartItem>[];
    for (final item in state.items) {
      if (item.lineId != lineId) {
        updated.add(item);
      } else if (item.quantity > 1) {
        updated.add(item.copyWith(quantity: item.quantity - 1));
      }
    }
    state = state.copyWith(items: updated);
  }

  void removeLine(String lineId) {
    state = state.copyWith(
      items: state.items.where((i) => i.lineId != lineId).toList(),
    );
  }

  void updateLineDetails({
    required String lineId,
    int? itemDiscountAmount,
    String? notes,
  }) {
    final updated = [
      for (final item in state.items)
        if (item.lineId == lineId)
          item.copyWith(
            itemDiscountAmount: itemDiscountAmount ?? item.itemDiscountAmount,
            notes: notes,
            clearNotes: notes != null && notes.trim().isEmpty,
          )
        else
          item,
    ];
    state = state.copyWith(items: updated);
  }

  void setOrderType(OrderType type) {
    state = state.copyWith(orderType: type);
  }

  void setTransactionDiscount(int amount) {
    state = state.copyWith(transactionDiscountAmount: amount < 0 ? 0 : amount);
  }

  void setAdditionalFee(int amount) {
    state = state.copyWith(additionalFee: amount < 0 ? 0 : amount);
  }

  void setCustomerInfo({String? name, String? phone, String? notes}) {
    state = state.copyWith(
      customerName: name ?? state.customerName,
      customerPhone: phone ?? state.customerPhone,
      orderNotes: notes ?? state.orderNotes,
    );
  }

  void clear() {
    state = const CartState();
  }
}
