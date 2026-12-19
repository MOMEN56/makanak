import 'package:makanak/core/deep_linking/app_deep_link.dart';

class InstallReferrerParser {
  const InstallReferrerParser();

  AppDeepLink? parse(String rawReferrer) {
    final referrer = rawReferrer.trim();
    if (referrer.isEmpty) {
      return null;
    }

    try {
      final params = Uri.splitQueryString(referrer);
      return AppDeepLink.fromIds(params['shopId'], params['productId']);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }
}
