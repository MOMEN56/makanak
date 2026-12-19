import 'package:equatable/equatable.dart';

enum AppDeepLinkType { shop, product }

class AppDeepLink extends Equatable {
  const AppDeepLink._({
    required this.type,
    required this.shopId,
    this.productId,
  });

  const AppDeepLink.shop({required String shopId})
    : this._(type: AppDeepLinkType.shop, shopId: shopId);

  const AppDeepLink.product({required String shopId, required String productId})
    : this._(
        type: AppDeepLinkType.product,
        shopId: shopId,
        productId: productId,
      );

  final AppDeepLinkType type;
  final String shopId;
  final String? productId;

  static final _validId = RegExp(r'^[a-zA-Z0-9_-]+$');

  static AppDeepLink? fromIds(String? shopId, [String? productId]) {
    if (shopId == null || !_validId.hasMatch(shopId)) return null;
    if (productId == null) return AppDeepLink.shop(shopId: shopId);
    if (!_validId.hasMatch(productId)) return null;
    return AppDeepLink.product(shopId: shopId, productId: productId);
  }

  String get location =>
      Uri(
        scheme: 'makanak',
        host: 'shops',
        pathSegments: [
          shopId,
          if (productId != null) ...['products', productId!],
        ],
      ).toString();

  @override
  List<Object?> get props => [type, shopId, productId];
}
