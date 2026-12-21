import 'package:catat_laris/core/database/app_database.dart';

/// Input model untuk menambah atau memperbarui varian produk.
class VariantDraft {
  const VariantDraft({
    this.id,
    required this.name,
    this.sku,
    required this.sellingPrice,
    this.costPrice,
    this.isActive = true,
  });

  final String? id;
  final String name;
  final String? sku;
  final int sellingPrice;

  /// Harga modal opsional (`null` berarti belum diketahui).
  final int? costPrice;
  final bool isActive;
}

/// Input model untuk menambah atau memperbarui produk lengkap beserta varian & modifier.
class ProductDraft {
  const ProductDraft({
    this.id,
    required this.name,
    this.categoryId,
    this.sku,
    this.description,
    this.imagePath,
    required this.sellingPrice,
    this.costPrice,
    this.isActive = true,
    this.trackStock = false,
    this.initialStock = 0,
    this.minStock = 0,
    this.unit = 'pcs',
    this.variants = const [],
    this.modifierGroupIds = const [],
  });

  final String? id;
  final String name;
  final String? categoryId;
  final String? sku;
  final String? description;
  final String? imagePath;
  final int sellingPrice;

  /// Harga modal opsional (PRD §4.3.1: `null` tidak pernah dianggap 0).
  final int? costPrice;
  final bool isActive;
  final bool trackStock;
  final int initialStock;
  final int minStock;
  final String unit;
  final List<VariantDraft> variants;
  final List<String> modifierGroupIds;
}

/// Input model pilihan di dalam grup modifier.
class ModifierItemDraft {
  const ModifierItemDraft({
    this.id,
    required this.name,
    this.priceDelta = 0,
    this.costDelta,
    this.isActive = true,
  });

  final String? id;
  final String name;
  final int priceDelta;
  final int? costDelta;
  final bool isActive;
}

/// Input model grup modifier lengkap dengan itemnya.
class ModifierGroupDraft {
  const ModifierGroupDraft({
    this.id,
    required this.name,
    this.isRequired = false,
    this.minSelection = 0,
    this.maxSelection = 1,
    this.isActive = true,
    this.items = const [],
  });

  final String? id;
  final String name;
  final bool isRequired;
  final int minSelection;
  final int maxSelection;
  final bool isActive;
  final List<ModifierItemDraft> items;
}

/// Grup modifier lengkap dengan daftar itemnya untuk tampilan UI & modal POS.
class ModifierGroupWithItems {
  const ModifierGroupWithItems({
    required this.group,
    required this.items,
  });

  final ModifierGroupRecord group;
  final List<ModifierGroupItemRecord> items;
}

/// Detail produk lengkap bersama varian dan relasi grup modifiernya.
class ProductDetails {
  const ProductDetails({
    required this.product,
    required this.variants,
    required this.modifierGroupIds,
  });

  final ProductRecord product;
  final List<ProductVariantRecord> variants;
  final List<String> modifierGroupIds;
}
