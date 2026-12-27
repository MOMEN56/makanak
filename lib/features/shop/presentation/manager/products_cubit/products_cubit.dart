import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/core/pagination/pagination_status.dart';
import 'package:makanak/core/utils/bloc/safe_emit_mixin.dart';
import 'package:makanak/core/utils/debouncer.dart';
import 'package:makanak/features/shop/data/models/product_model.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';
import 'package:makanak/features/shop/domain/entities/product_availability_extension.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_state.dart';

class ProductsCubit extends Cubit<ProductsState>
    with SafeEmitMixin<ProductsState> {
  ProductsCubit(this._productsRepo) : super(const ProductsInitial());

  final ProductsRepo _productsRepo;
  final Debouncer _searchDebouncer = Debouncer(
    delay: const Duration(milliseconds: 400),
  );
  String _pendingQuery = '';
  String _shopId = '';
  ProductPriceSort _pendingPriceSort = ProductPriceSort.none;

  ProductPriceSort get appliedPriceSort =>
      _content?.priceSort ?? ProductPriceSort.none;
  int _shopGeneration = 0;
  int _requestId = 0;
  int _refreshFailureId = 0;
  int _offset = 0;
  bool _replacing = false;

  ProductsSuccess? get _content =>
      state is ProductsSuccess ? state as ProductsSuccess : null;
  String get appliedQuery => _content?.query ?? '';

  void _useShop(String shopId) {
    if (_shopId == shopId) return;
    _shopGeneration++;
    _shopId = shopId;
    _searchDebouncer.cancel();
    _requestId++;
    _offset = 0;
    _pendingQuery = '';
    _pendingPriceSort = ProductPriceSort.none;
    safeEmit(const ProductsLoading());
  }

  Future<void> fetchProducts(String shopId) {
    _useShop(shopId);
    _pendingPriceSort = ProductPriceSort.none;
    _pendingQuery = '';
    return refresh();
  }

  Future<void> retry(String shopId) {
    _useShop(shopId);
    return refresh();
  }

  void searchProducts(String shopId, String query) {
    if (_shopId != shopId) {
      _useShop(shopId);
    } else if (query.trim() == _pendingQuery) {
      return;
    }
    _pendingQuery = query.trim();
    _invalidatePages();
    _searchDebouncer.run(refresh);
  }

  Future<void> changePriceSort(String shopId, ProductPriceSort priceSort) {
    if (_shopId == shopId && priceSort == _pendingPriceSort) {
      return Future.value();
    }
    _useShop(shopId);
    _pendingPriceSort = priceSort;
    return refresh();
  }

  void _invalidatePages() {
    _requestId++;
    _replacing = true;
    final current = _content;
    if (current != null && current.pagination.isLoadingMore) {
      safeEmit(
        current.copyWith(
          pagination: current.pagination.copyWith(isLoadingMore: false),
        ),
      );
    }
  }

  Future<void> refresh() async {
    if (isClosed) return;
    _searchDebouncer.cancel();
    _invalidatePages();
    final request = _requestId;
    if (_content == null) {
      safeEmit(ProductsLoading(priceSort: _pendingPriceSort));
    }
    final result = await _productsRepo.fetchProductsByShopId(
      _shopId,
      priceSort: _pendingPriceSort,
      query: _pendingQuery,
    );
    if (isClosed || request != _requestId) return;
    _replacing = false;
    final current = _content;
    result.fold(
      (failure) {
        if (current == null) {
          safeEmit(ProductsFailure(failure, priceSort: _pendingPriceSort));
          return;
        }
        _pendingQuery = current.query;
        _pendingPriceSort = current.priceSort;
        safeEmit(
          current.copyWith(
            refreshFailure: failure,
            refreshFailureId: ++_refreshFailureId,
          ),
        );
      },
      (page) {
        _offset = page.consumedCount;
        safeEmit(
          ProductsSuccess(
            page.mergeInto(const [], (item) => item.id),
            query: _pendingQuery,
            priceSort: _pendingPriceSort,
            selectedProducts: _updatedSelection(current, page.items),
            isAddingSelectedProducts:
                current?.isAddingSelectedProducts ?? false,
            pagination: PaginationStatus(hasMore: page.hasMore),
          ),
        );
      },
    );
  }

  Future<void> loadMore() => _loadMore(retry: false);
  Future<void> retryLoadMore() => _loadMore(retry: true);

  Future<void> _loadMore({required bool retry}) async {
    final current = _content;
    if (isClosed || current == null || _replacing) return;
    final status = current.pagination;
    if (!status.hasMore ||
        status.isLoadingMore ||
        retry != (status.loadMoreFailure != null)) {
      return;
    }
    final request = _requestId;
    safeEmit(
      current.copyWith(
        pagination: status.copyWith(isLoadingMore: true, clearFailure: true),
      ),
    );
    final result = await _productsRepo.fetchProductsByShopId(
      _shopId,
      priceSort: current.priceSort,
      query: current.query,
      offset: _offset,
    );
    if (isClosed || request != _requestId) return;
    final latest = _content!;
    result.fold(
      (failure) {
        safeEmit(
          latest.copyWith(
            pagination: status.copyWith(loadMoreFailure: failure),
          ),
        );
      },
      (page) {
        _offset += page.consumedCount;
        safeEmit(
          latest.copyWith(
            products: page.mergeInto(latest.products, (item) => item.id),
            selectedProducts: _updatedSelection(latest, page.items),
            pagination: PaginationStatus(hasMore: page.hasMore),
          ),
        );
      },
    );
  }

  Map<String, ProductSelection> _updatedSelection(
    ProductsSuccess? current,
    List<ProductModel> page,
  ) {
    if (current == null || current.selectedProducts.isEmpty) return const {};
    final selected = Map.of(current.selectedProducts);
    for (final product in page) {
      final id = product.id;
      final old = selected[id];
      if (id != null && old != null) {
        selected[id] = (product: product, quantity: old.quantity);
      }
    }
    return Map.unmodifiable(selected);
  }

  void selectProduct(ProductModel product, int quantity) {
    final current = _content;
    final id = product.id;
    if (isClosed ||
        current == null ||
        current.isAddingSelectedProducts ||
        product.shopId != _shopId ||
        id == null ||
        id.trim().isEmpty ||
        quantity < 0) {
      return;
    }
    final selected = Map.of(current.selectedProducts);
    if (quantity == 0) {
      selected.remove(id);
    } else if (product.isAvailableForPurchase) {
      selected[id] = (product: product, quantity: quantity);
    }
    safeEmit(current.copyWith(selectedProducts: Map.unmodifiable(selected)));
  }

  int quantityForDetails(ProductModel product) {
    if (product.shopId != _shopId) return 1;
    return _content?.selectedProducts[product.id]?.quantity ?? 1;
  }

  Future<void> addSelectedProducts(
    Future<bool> Function(ProductModel, int) add, {
    ProductModel? onlyProduct,
  }) async {
    final current = _content;
    if (isClosed ||
        current == null ||
        current.isAddingSelectedProducts ||
        (onlyProduct != null && onlyProduct.shopId != _shopId)) {
      return;
    }

    // Details can submit the default one without creating a pending selection.
    final selections =
        onlyProduct == null
            ? current.selectedProducts.values
            : [
              (product: onlyProduct, quantity: quantityForDetails(onlyProduct)),
            ];
    if (selections.isEmpty) return;

    final shop = _shopGeneration;
    safeEmit(current.copyWith(isAddingSelectedProducts: true));
    try {
      for (final selection in selections) {
        final added = await add(selection.product, selection.quantity);
        if (isClosed || shop != _shopGeneration || !added) break;
        // A later failure must leave only unprocessed selections for retry.
        final latest = _content!;
        final remaining = Map.of(latest.selectedProducts)
          ..remove(selection.product.id);
        safeEmit(
          latest.copyWith(selectedProducts: Map.unmodifiable(remaining)),
        );
      }
    } finally {
      if (!isClosed && shop == _shopGeneration) {
        safeEmit(_content!.copyWith(isAddingSelectedProducts: false));
      }
    }
  }

  @override
  Future<void> close() {
    _searchDebouncer.dispose();
    return super.close();
  }
}
