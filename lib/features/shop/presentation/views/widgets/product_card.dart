import 'package:flutter/material.dart';
import 'package:makanak/core/utils/app_colors.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/core/utils/app_text_styles.dart';
import 'package:makanak/features/shop/data/models/product_model.dart';
import 'package:makanak/features/shop/domain/entities/product_availability_extension.dart';
import 'package:makanak/features/shop/presentation/views/widgets/product_card_action_switcher.dart';
import 'package:makanak/shared/widgets/network_image_with_placeholder.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.quantity,
    required this.primaryColor,
    required this.isShopOpen,
    this.onTap,
    this.onQuantityChanged,
  });

  final ProductModel product;
  final int quantity;
  final Color primaryColor;
  final bool isShopOpen;
  final VoidCallback? onTap;
  final ValueChanged<int>? onQuantityChanged;

  @override
  Widget build(BuildContext context) {
    final darkerPrimaryColor = AppColors.darkerShade(primaryColor);
    final isAvailableForPurchase = product.isAvailableForPurchase;
    final canPurchase = isShopOpen && isAvailableForPurchase;
    final statusLabel =
        isShopOpen ? AppStrings.productOutOfStock : AppStrings.shopClosedLabel;
    final statusBackgroundColor =
        isShopOpen ? const Color(0xffFCE8E8) : AppColors.searchFieldBackground;
    final statusForegroundColor =
        isShopOpen ? const Color(0xffD85B5B) : AppColors.searchFieldGrey;

    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: NetworkImageWithPlaceholder(
                  imageUrl: product.imageUrl,
                  width: double.infinity,
                  cacheWidth: 400,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(
                right: 8,
                left: 4,
                top: 0,
                bottom: 8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyles.bold16.copyWith(
                      color: AppColors.shopNameColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.priceText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyles.semiBold14.copyWith(
                      color: darkerPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ProductCardActionSwitcher(
                    canPurchase: canPurchase,
                    showQuantitySelector: quantity > 0,
                    quantity: quantity,
                    primaryColor: primaryColor,
                    statusLabel: statusLabel,
                    statusBackgroundColor: statusBackgroundColor,
                    statusForegroundColor: statusForegroundColor,
                    onAddTap: () => onQuantityChanged?.call(1),
                    onQuantityChanged: onQuantityChanged,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
