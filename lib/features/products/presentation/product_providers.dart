import 'package:catat_laris/core/database/app_database.dart';
import 'package:catat_laris/core/database/database_provider.dart';
import 'package:catat_laris/features/products/data/product_repository.dart';
import 'package:catat_laris/features/products/domain/product_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(ref.watch(appDatabaseProvider));
});

/// Filter state untuk halaman Manajemen Produk.
class ProductFilterState {
  const ProductFilterState({
    this.searchQuery = '',
    this.categoryId,
    this.activeFilter = ProductActiveFilter.all,
    this.missingCostOnly = false,
  });

  final String searchQuery;
  final String? categoryId;
  final ProductActiveFilter activeFilter;
  final bool missingCostOnly;

  ProductFilterState copyWith({
    String? searchQuery,
    String? categoryId,
    bool clearCategory = false,
    ProductActiveFilter? activeFilter,
    bool? missingCostOnly,
  }) {
    return ProductFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      activeFilter: activeFilter ?? this.activeFilter,
      missingCostOnly: missingCostOnly ?? this.missingCostOnly,
    );
  }
}

enum ProductActiveFilter { all, active, inactive }

final productFilterProvider =
    NotifierProvider<ProductFilterNotifier, ProductFilterState>(
  ProductFilterNotifier.new,
);

class ProductFilterNotifier extends Notifier<ProductFilterState> {
  @override
  ProductFilterState build() => const ProductFilterState();

  void setSearch(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setCategory(String? categoryId) {
    state = categoryId == null
        ? state.copyWith(clearCategory: true)
        : state.copyWith(categoryId: categoryId);
  }

  void setActiveFilter(ProductActiveFilter filter) {
    state = state.copyWith(activeFilter: filter);
  }

  void setMissingCostOnly(bool value) {
    state = state.copyWith(missingCostOnly: value);
  }

  void reset() {
    state = const ProductFilterState();
  }
}

final categoriesStreamProvider = StreamProvider<List<CategoryRecord>>((ref) {
  return ref.watch(productRepositoryProvider).watchCategories();
});

final modifierGroupsStreamProvider =
    StreamProvider<List<ModifierGroupWithItems>>((ref) {
  return ref.watch(productRepositoryProvider).watchModifierGroupsWithItems();
});

final filteredProductsStreamProvider =
    StreamProvider<List<ProductRecord>>((ref) {
  final filter = ref.watch(productFilterProvider);
  final repo = ref.watch(productRepositoryProvider);

  return repo
      .watchProducts(
        searchQuery: filter.searchQuery,
        categoryId: filter.categoryId,
        activeOnly: filter.activeFilter == ProductActiveFilter.active,
      )
      .map((items) {
    return items.where((p) {
      if (filter.activeFilter == ProductActiveFilter.inactive && p.isActive) {
        return false;
      }
      if (filter.missingCostOnly && p.costPrice != null) {
        return false;
      }
      return true;
    }).toList();
  });
});
