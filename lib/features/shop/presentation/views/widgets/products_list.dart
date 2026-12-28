import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_state.dart';
import 'package:makanak/core/pagination/pagination_status.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_cubit.dart';
import 'package:makanak/shared/widgets/pagination_footer.dart';
import 'package:makanak/shared/widgets/pagination_listener.dart';
import 'package:makanak/core/routing/app_route_arguments.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/core/utils/assets.dart';
import 'package:makanak/features/shop/data/models/product_model.dart';
import 'package:makanak/features/shop/domain/entities/product_availability_extension.dart';
import 'package:makanak/features/shop/presentation/views/product_details_view.dart';
import 'package:makanak/features/shop/presentation/views/widgets/product_card.dart';
import 'package:makanak/features/shop/presentation/views/widgets/products_grid_delegate.dart';
import 'package:makanak/features/shops/data/models/shop_model.dart';
import 'package:makanak/shared/widgets/message_emoji_widget.dart';

class ProductsList extends StatelessWidget {
  const ProductsList({
    super.key,
    required this.products,
    required this.isActive,
    required this.pagination,
    required this.resetKey,
    required this.primaryColor,
    required this.isShopOpen,
    this.shopModel,
    this.onCartRequested,
    this.bottomPadding = 0,
    this.emptyMessage = AppStrings.productsEmptySearch,
  });

  final List<ProductModel> products;
  final bool isActive;
  final PaginationStatus pagination;
  final Object resetKey;
  final Color primaryColor;
  final bool isShopOpen;
  final ShopModel? shopModel;
  final VoidCallback? onCartRequested;
  final double bottomPadding;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final visibleProducts = products
        .where((product) => !product.isHiddenFromCustomers)
        .toList(growable: false);

    if (visibleProducts.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(bottom: bottomPadding),
        child: MessageEmojiWidget(
          image: Assets.assetsIconsIdkEmoji,
          text: emptyMessage,
        ),
      );
    }

    final cubit = context.read<ProductsCubit>();
    return PaginationListener(
      enabled: isActive && pagination.canLoadMore,
      resetKey: resetKey,
      onLoadMore: cubit.loadMore,
      builder:
          (controller) => CustomScrollView(
            controller: controller,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverGrid.builder(
                itemCount: visibleProducts.length,
                gridDelegate: buildProductsGridDelegate(context),
                itemBuilder: (context, index) {
                  final product = visibleProducts[index];
                  return BlocSelector<
                    ProductsCubit,
                    ProductsState,
                    (int, bool)
                  >(
                    key: ValueKey(product.id),
                    selector:
                        (state) =>
                            state is ProductsSuccess
                                ? (
                                  state
                                          .selectedProducts[product.id]
                                          ?.quantity ??
                                      0,
                                  state.isAddingSelectedProducts,
                                )
                                : (0, false),
                    builder: (context, selection) {
                      final (quantity, adding) = selection;
                      return IgnorePointer(
                        ignoring: adding,
                        child: ProductCard(
                          product: product,
                          quantity: quantity,
                          primaryColor: primaryColor,
                          isShopOpen: isShopOpen,
                          onTap: () async {
                            FocusManager.instance.primaryFocus?.unfocus();
                            final result = await Navigator.pushNamed(
                              context,
                              ProductDetailsView.routeName,
                              arguments:
                                  ProductDetailsRouteArguments.fromModels(
                                    product: product,
                                    primaryColor: primaryColor,
                                    shopModel: shopModel,
                                    initialQuantity: quantity,
                                    productsCubit: cubit,
                                    returnToCartTab: onCartRequested != null,
                                  ),
                            );
                            if (!context.mounted) return;
                            if (result == ProductDetailsRouteResult.openCart) {
                              onCartRequested?.call();
                            }
                            FocusManager.instance.primaryFocus?.unfocus();
                          },
                          onQuantityChanged:
                              (quantity) =>
                                  cubit.selectProduct(product, quantity),
                        ),
                      );
                    },
                  );
                },
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(bottom: bottomPadding),
                  child: PaginationFooter(
                    status: pagination,
                    onRetry: cubit.retryLoadMore,
                  ),
                ),
              ),
            ],
          ),
    );
  }
}
