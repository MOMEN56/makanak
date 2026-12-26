import 'package:equatable/equatable.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/pagination_status.dart';

import 'package:makanak/features/shop/data/models/product_model.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';

sealed class ProductsState extends Equatable {
  const ProductsState({this.priceSort = ProductPriceSort.none});

  final ProductPriceSort priceSort;

  @override
  List<Object?> get props => [priceSort];
}

class ProductsInitial extends ProductsState {
  const ProductsInitial();
}

class ProductsLoading extends ProductsState {
  const ProductsLoading({super.priceSort});
}

typedef ProductSelection = ({ProductModel product, int quantity});

class ProductsSuccess extends ProductsState {
  const ProductsSuccess(
    this.products, {
    super.priceSort,
    this.query = '',
    this.selectedProducts = const {},
    this.isAddingSelectedProducts = false,
    required this.pagination,
    this.refreshFailure,
    this.refreshFailureId = 0,
  });

  final List<ProductModel> products;
  final String query;
  final Map<String, ProductSelection> selectedProducts;
  final bool isAddingSelectedProducts;
  final PaginationStatus pagination;
  final Failure? refreshFailure;

  ProductsSuccess copyWith({
    List<ProductModel>? products,
    Map<String, ProductSelection>? selectedProducts,
    bool? isAddingSelectedProducts,
    PaginationStatus? pagination,
    Failure? refreshFailure,
    int? refreshFailureId,
  }) => ProductsSuccess(
    products ?? this.products,
    query: query,
    priceSort: priceSort,
    selectedProducts: selectedProducts ?? this.selectedProducts,
    isAddingSelectedProducts:
        isAddingSelectedProducts ?? this.isAddingSelectedProducts,
    pagination: pagination ?? this.pagination,
    refreshFailure: refreshFailure,
    refreshFailureId: refreshFailureId ?? this.refreshFailureId,
  );
  final int refreshFailureId;

  bool get hasActiveSearch => query.trim().isNotEmpty;

  @override
  List<Object?> get props => [
    products,
    priceSort,
    query,
    pagination,
    selectedProducts,
    isAddingSelectedProducts,
    refreshFailure,
    refreshFailureId,
  ];
}

class ProductsFailure extends ProductsState {
  const ProductsFailure(this.failure, {super.priceSort});

  final Failure failure;

  String get message => failure.message;
  bool get isNetworkFailure => failure.isNetwork;

  @override
  List<Object?> get props => [failure, priceSort];
}
