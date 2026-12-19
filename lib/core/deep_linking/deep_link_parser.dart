import 'package:makanak/core/deep_linking/app_deep_link.dart';

class DeepLinkParser {
  const DeepLinkParser();

  AppDeepLink? parse(Uri uri) {
    if (uri.userInfo.isNotEmpty || uri.hasPort) return null;
    final List<String> path;
    if (uri.scheme == 'makanak' && uri.host == 'shops') {
      path = ['shops', ...uri.pathSegments];
    } else if (uri.scheme == 'https' && uri.host == 'momen56.github.io') {
      path = uri.pathSegments;
    } else {
      return null;
    }

    return switch (path) {
      ['shops', final shop] => AppDeepLink.fromIds(shop),
      ['shops', final shop, 'products', final product] => AppDeepLink.fromIds(
        shop,
        product,
      ),
      _ => null,
    };
  }
}
