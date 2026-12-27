import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:gap/gap.dart';
import 'package:makanak/core/helpers/bloc_state_change_helpers.dart';
import 'package:makanak/core/utils/app_empty_state_strings.dart';
import 'package:makanak/core/utils/app_colors.dart';
import 'package:makanak/core/utils/app_spacing.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/core/utils/app_text_styles.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';
import 'package:makanak/features/shop/presentation/actions/add_product_to_cart_action.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_cubit.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_state.dart';
import 'package:makanak/features/shop/presentation/views/widgets/fiilter_items_widgets.dart';
import 'package:makanak/features/shop/presentation/views/widgets/products_grid_skeleton.dart';
import 'package:makanak/features/shop/presentation/views/widgets/products_list.dart';
import 'package:makanak/features/shop/presentation/views/widgets/shop_closed_notice_banner.dart';
import 'package:makanak/features/shops/data/models/shop_model.dart';
import 'package:makanak/shared/widgets/app_snack_bar.dart';
import 'package:makanak/shared/widgets/custom_button.dart';
import 'package:makanak/shared/widgets/network_image_with_placeholder.dart';
import 'package:makanak/shared/views/no_internet_view.dart';
import 'package:makanak/shared/widgets/search_text_field.dart';
import 'package:makanak/shared/widgets/state_message.dart';

class ProductsViewBody extends StatefulWidget {
  const ProductsViewBody({
    super.key,
    required this.shopModel,
    this.bottomContentPadding = 0,
    this.isActive = true,
    this.onCartRequested,
    this.onFullScreenNetworkStateChanged,
  });

  final ShopModel shopModel;
  final double bottomContentPadding;
  final bool isActive;
  final VoidCallback? onCartRequested;
  final ValueChanged<bool>? onFullScreenNetworkStateChanged;

  @override
  State<ProductsViewBody> createState() => _ProductsViewBodyState();
}

class _ProductsViewBodyState extends State<ProductsViewBody> {
  static const double _floatingButtonHeight = 52;
  static const double _floatingButtonTopGap = 16;

  final TextEditingController _searchController = TextEditingController();

  double get _floatingButtonBottomOffset =>
      AppSpacing.buttonBottomGap + widget.bottomContentPadding;

  double get _productsBottomPadding =>
      _floatingButtonBottomOffset +
      _floatingButtonHeight +
      _floatingButtonTopGap;

  bool get _isShopClosed => !widget.shopModel.isOpen;

  @override
  void initState() {
    super.initState();
    _restoreSearchText(context.read<ProductsCubit>().appliedQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onPriceSortChanged(BuildContext context, ProductPriceSort priceSort) {
    context.read<ProductsCubit>().changePriceSort(
      widget.shopModel.id ?? '',
      priceSort,
    );
  }

  Future<void> _addSelectedProductsToCart() {
    final cubit = context.read<ProductsCubit>();
    return cubit.addSelectedProducts((product, quantity) async {
      if (!mounted || _isShopClosed) return false;
      final result = await AddProductToCartAction.run(
        context: context,
        product: product,
        quantity: quantity,
        primaryColor: AppColors.primaryColor,
        shopModel: widget.shopModel,
        onRemoveUnavailable: () => cubit.selectProduct(product, 0),
      );
      return result.wasAdded;
    });
  }

  void _restoreSearchText(String query) {
    if (_searchController.text == query) return;

    _searchController.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
  }

  void _showRefreshError(Failure failure) {
    if (failure.isNetwork) {
      AppSnackBar.showNetwork(context: context, message: failure.message);
      return;
    }

    AppSnackBar.show(
      context: context,
      message: failure.message,
      badgeText: AppStrings.retry,
      onBadgeTap: () {
        context.read<ProductsCubit>().retry(widget.shopModel.id ?? '');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const shopPrimaryColor = AppColors.primaryColor;
    return BlocConsumer<ProductsCubit, ProductsState>(
      listenWhen: _shouldListenToProductsState,
      listener: (context, state) {
        widget.onFullScreenNetworkStateChanged?.call(
          _isFullScreenNetworkFailure(state),
        );

        if (state is! ProductsSuccess) {
          return;
        }

        final refreshFailure = state.refreshFailure;
        if (refreshFailure != null) {
          _restoreSearchText(context.read<ProductsCubit>().appliedQuery);
          _showRefreshError(refreshFailure);
        }
      },
      buildWhen: _shouldRebuildProductsView,
      builder: (context, state) {
        if (state is ProductsFailure) {
          return state.failure.isNetwork
              ? NoInternetView(
                onRetry:
                    () => context.read<ProductsCubit>().retry(
                      widget.shopModel.id ?? '',
                    ),
              )
              : SafeArea(
                child: StateMessage(
                  message: state.message,
                  onRetry:
                      () => context.read<ProductsCubit>().retry(
                        widget.shopModel.id ?? '',
                      ),
                ),
              );
        }

        return SafeArea(
          bottom: widget.bottomContentPadding == 0,
          child: Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.screenEdge,
              right: AppSpacing.screenEdge,
              top: 8,
            ),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipOval(
                          child: NetworkImageWithPlaceholder(
                            imageUrl: widget.shopModel.imageUrl,
                            height: 50,
                            width: 50,
                            cacheWidth: 200,
                            cacheHeight: 200,
                            placeholderIcon: Icons.storefront_outlined,
                            placeholderColor: AppColors.greyBackground,
                            iconColor: AppColors.shopCategoryIconColor,
                          ),
                        ),
                        const Gap(12),
                        Expanded(
                          child: Text(
                            widget.shopModel.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyles.bold16.copyWith(
                              color: AppColors.darkerShade(shopPrimaryColor),
                              fontSize: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_isShopClosed) ...[
                      const Gap(16),
                      ShopClosedNoticeBanner(
                        workingHours: widget.shopModel.workingHours,
                      ),
                    ],
                    const Gap(24),
                    Row(
                      children: [
                        Expanded(
                          child: SearchTextField(
                            controller: _searchController,
                            hintText: AppStrings.productSearchHint,
                            onChanged: (value) {
                              context.read<ProductsCubit>().searchProducts(
                                widget.shopModel.id ?? '',
                                value,
                              );
                            },
                          ),
                        ),
                        const Gap(10),
                        BlocSelector<
                          ProductsCubit,
                          ProductsState,
                          ProductPriceSort
                        >(
                          selector: (state) => state.priceSort,
                          builder: (context, priceSort) {
                            return FilterItemsWidgets(
                              priceSort: priceSort,
                              onPriceSortChanged: (priceSort) {
                                _onPriceSortChanged(context, priceSort);
                              },
                            );
                          },
                        ),
                      ],
                    ),
                    const Gap(24),
                    Expanded(
                      child: BlocBuilder<ProductsCubit, ProductsState>(
                        buildWhen: _shouldRebuildProductsContent,
                        builder: (context, state) {
                          return switch (state) {
                            ProductsInitial() ||
                            ProductsLoading() => ProductsGridSkeleton(
                              bottomPadding: _productsBottomPadding,
                            ),
                            ProductsSuccess(
                              :final products,
                              :final hasActiveSearch,
                            ) =>
                              ProductsList(
                                products: products,
                                isActive: widget.isActive,
                                pagination: state.pagination,
                                resetKey: (state.query, state.priceSort),
                                primaryColor: shopPrimaryColor,
                                shopModel: widget.shopModel,
                                isShopOpen: widget.shopModel.isOpen,
                                emptyMessage:
                                    hasActiveSearch
                                        ? AppStrings.productsEmptySearch
                                        : AppEmptyStateStrings.productsEmpty,
                                onCartRequested: widget.onCartRequested,
                                bottomPadding: _productsBottomPadding,
                              ),
                            ProductsFailure() => const SizedBox.shrink(),
                          };
                        },
                      ),
                    ),
                  ],
                ),
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  bottom: _floatingButtonBottomOffset,
                  child:
                      BlocSelector<ProductsCubit, ProductsState, (bool, bool)>(
                        selector:
                            (state) =>
                                state is ProductsSuccess
                                    ? (
                                      state.selectedProducts.isNotEmpty,
                                      state.isAddingSelectedProducts,
                                    )
                                    : (false, false),
                        builder: (context, selection) {
                          final (hasSelection, adding) = selection;
                          final isAddToCartEnabled =
                              hasSelection && !adding && !_isShopClosed;
                          return CustomButton(
                            hint:
                                adding
                                    ? AppStrings.addToCartChecking
                                    : _isShopClosed
                                    ? AppStrings.shopClosedNow
                                    : AppStrings.addToCart,
                            onTap:
                                isAddToCartEnabled
                                    ? () =>
                                        unawaited(_addSelectedProductsToCart())
                                    : null,
                            preventRapidTaps: true,
                            hasShadowEffect: isAddToCartEnabled,
                            color:
                                isAddToCartEnabled
                                    ? shopPrimaryColor
                                    : AppColors.searchFieldGrey,
                          );
                        },
                      ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

bool _isFullScreenNetworkFailure(ProductsState state) {
  return state is ProductsFailure && state.failure.isNetwork;
}

bool _didRefreshFailureChange(ProductsState previous, ProductsState current) {
  return didRefreshFailureIdChange<ProductsState>(
    previous: previous,
    current: current,
    refreshFailureOf:
        (state) => state is ProductsSuccess ? state.refreshFailure : null,
    refreshFailureIdOf:
        (state) => state is ProductsSuccess ? state.refreshFailureId : -1,
  );
}

bool _shouldListenToProductsState(
  ProductsState previous,
  ProductsState current,
) {
  if (didFlagChange<ProductsState>(
    previous: previous,
    current: current,
    flagOf: _isFullScreenNetworkFailure,
  )) {
    return true;
  }

  if (current is! ProductsSuccess) {
    return false;
  }

  if (previous is! ProductsSuccess) {
    return true;
  }

  return _didRefreshFailureChange(previous, current);
}

bool _shouldRebuildProductsView(ProductsState previous, ProductsState current) {
  if (previous.runtimeType != current.runtimeType ||
      current is ProductsFailure) {
    return true;
  }

  return didFlagChange<ProductsState>(
    previous: previous,
    current: current,
    flagOf: _isFullScreenNetworkFailure,
  );
}

bool _shouldRebuildProductsContent(
  ProductsState previous,
  ProductsState current,
) {
  if (previous.runtimeType != current.runtimeType) {
    return true;
  }

  if (previous is ProductsSuccess && current is ProductsSuccess) {
    return previous.products != current.products ||
        previous.query != current.query ||
        previous.priceSort != current.priceSort ||
        previous.pagination != current.pagination;
  }

  if (previous is ProductsFailure && current is ProductsFailure) {
    return previous.message != current.message;
  }

  return false;
}
