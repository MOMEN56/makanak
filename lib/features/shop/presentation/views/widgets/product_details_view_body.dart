import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gap/gap.dart';
import 'package:makanak/core/routing/app_route_arguments.dart';
import 'package:makanak/core/utils/app_colors.dart';
import 'package:makanak/core/utils/app_spacing.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/core/utils/app_text_styles.dart';
import 'package:makanak/features/shop/data/models/product_model.dart';
import 'package:makanak/features/shop/domain/entities/product_availability_extension.dart';
import 'package:makanak/features/shop/presentation/actions/add_product_to_cart_action.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_cubit.dart';
import 'package:makanak/features/shop/presentation/views/widgets/product_details_image.dart';
import 'package:makanak/features/shop/presentation/views/widgets/shop_closed_notice_banner.dart';
import 'package:makanak/features/shop/presentation/views/widgets/show_product_added_snack_bar.dart';
import 'package:makanak/features/shops/data/models/shop_model.dart';
import 'package:makanak/shared/widgets/custom_button.dart';
import 'package:makanak/shared/widgets/quantity_selector.dart';

class ProductDetailsViewBody extends StatefulWidget {
  const ProductDetailsViewBody({
    super.key,
    required this.product,
    required this.primaryColor,
    this.shopModel,
    this.initialQuantity = 1,
    this.returnToCartTab = false,
  });

  final ProductModel product;
  final Color primaryColor;
  final ShopModel? shopModel;
  final int initialQuantity;
  final bool returnToCartTab;

  @override
  State<ProductDetailsViewBody> createState() => _ProductDetailsViewBodyState();
}

class _ProductDetailsViewBodyState extends State<ProductDetailsViewBody> {
  late int _standaloneQuantity =
      widget.initialQuantity < 1 ? 1 : widget.initialQuantity;
  bool _isAddingToCart = false;
  bool _closedByLatestValidation = false;

  bool get _isShopClosed =>
      widget.shopModel?.isOpen == false || _closedByLatestValidation;

  Future<void> _onAddButtonTap() async {
    if (!mounted ||
        _isAddingToCart ||
        widget.product.isUnavailableForPurchase ||
        _isShopClosed) {
      return;
    }

    final products = context.read<ProductsCubit?>();
    setState(() => _isAddingToCart = true);
    try {
      if (products == null) {
        final added = await _addProduct(widget.product, _standaloneQuantity);
        if (mounted && added) _standaloneQuantity = 1;
      } else {
        await products.addSelectedProducts(
          _addProduct,
          onlyProduct: widget.product,
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingToCart = false);
    }
  }

  Future<bool> _addProduct(ProductModel product, int quantity) async {
    final result = await AddProductToCartAction.run(
      context: context,
      product: product,
      primaryColor: widget.primaryColor,
      shopModel: widget.shopModel,
      quantity: quantity,
    );
    final addedProduct = result.wasAdded ? result.product : null;
    // The catalog still needs the result if the route was popped during saving.
    if (!mounted) return addedProduct != null;

    if (result.wasBlockedByClosedShop) {
      setState(() => _closedByLatestValidation = true);
    }

    if (addedProduct != null && ModalRoute.isCurrentOf(context) != false) {
      showProductAddedSnackBar(
        context: context,
        product: addedProduct,
        shopColor: widget.primaryColor,
        shopModel: widget.shopModel,
        quantity: quantity,
        onCartTap: widget.returnToCartTab ? _openCartTab : null,
      );
    }
    return addedProduct != null;
  }

  void _openCartTab() {
    if (!mounted) return;
    Navigator.of(context).pop(ProductDetailsRouteResult.openCart);
  }

  Widget _buildQuantitySelector(
    BuildContext context,
    StateSetter updateSelector,
  ) {
    final quantity = context.select<ProductsCubit?, int?>(
      (products) => products?.quantityForDetails(widget.product),
    );
    return IgnorePointer(
      ignoring: _isAddingToCart,
      child: QuantitySelector(
        value: quantity ?? _standaloneQuantity,
        color: widget.primaryColor,
        onChanged: (value) {
          if (_isAddingToCart) return;
          final products = context.read<ProductsCubit?>();
          if (products == null) {
            updateSelector(() => _standaloneQuantity = value);
          } else {
            products.selectProduct(widget.product, value);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final darkerPrimaryColor = AppColors.darkerShade(widget.primaryColor);
    final isAvailableForPurchase = widget.product.isAvailableForPurchase;
    final canPurchase = !_isShopClosed && isAvailableForPurchase;
    final showBottomButton = isAvailableForPurchase || _isShopClosed;
    final statusLabel =
        _isShopClosed
            ? AppStrings.shopClosedLabel
            : AppStrings.productOutOfStock;
    final statusBackgroundColor =
        _isShopClosed
            ? AppColors.searchFieldBackground
            : const Color(0xffFCE8E8);
    final statusForegroundColor =
        _isShopClosed ? AppColors.searchFieldGrey : const Color(0xffD85B5B);
    final contentBottomPadding = showBottomButton ? 120.0 : 24.0;

    return Container(
      color: Colors.white,
      child: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(20, 20, 20, contentBottomPadding),
            children: [
              ProductDetailsImage(imageUrl: widget.product.imageUrl),
              if (_isShopClosed) ...[
                const Gap(20),
                ShopClosedNoticeBanner(
                  workingHours: widget.shopModel?.workingHours ?? '',
                ),
              ],
              const Gap(24),
              Text(
                widget.product.name,
                style: TextStyles.bold24.copyWith(color: darkerPrimaryColor),
              ),
              const Gap(8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      widget.product.priceText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyles.bold16.copyWith(
                        color: widget.primaryColor,
                      ),
                    ),
                  ),
                  const Gap(8),
                  if (canPurchase)
                    StatefulBuilder(builder: _buildQuantitySelector)
                  else
                    Flexible(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: statusBackgroundColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            statusLabel,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            softWrap: true,
                            textAlign: TextAlign.center,
                            style: TextStyles.semiBold14.copyWith(
                              color: statusForegroundColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const Gap(20),
              Text(
                widget.product.desc,
                style: TextStyles.regular14.copyWith(
                  color: AppColors.shopCategoryColor,
                  height: 1.6,
                ),
              ),
            ],
          ),
          if (showBottomButton)
            PositionedDirectional(
              start: AppSpacing.screenEdge,
              end: AppSpacing.screenEdge,
              bottom: 0,
              child: SafeArea(
                minimum: const EdgeInsets.only(
                  bottom: AppSpacing.buttonBottomGap,
                ),
                child: CustomButton(
                  hint:
                      _isShopClosed
                          ? AppStrings.shopClosedNow
                          : _isAddingToCart
                          ? AppStrings.addToCartChecking
                          : AppStrings.addToCart,
                  onTap:
                      _isShopClosed || _isAddingToCart
                          ? null
                          : () => unawaited(_onAddButtonTap()),
                  preventRapidTaps: true,
                  hasShadowEffect: canPurchase,
                  color:
                      _isShopClosed
                          ? AppColors.searchFieldGrey
                          : widget.primaryColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
