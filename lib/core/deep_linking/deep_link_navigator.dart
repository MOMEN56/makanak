import 'dart:async';

import 'package:flutter/material.dart';
import 'package:makanak/core/deep_linking/app_deep_link.dart';
import 'package:makanak/core/deep_linking/pending_deep_link_manager.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/routing/app_route_arguments.dart';
import 'package:makanak/core/helper/print_helper.dart';
import 'package:makanak/core/utils/app_colors.dart';
import 'package:makanak/core/utils/app_navigator_key.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/core/utils/app_route_tracker.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';
import 'package:makanak/features/shop/presentation/views/product_details_view.dart';
import 'package:makanak/features/shop/presentation/views/products_view.dart';
import 'package:makanak/features/shops/data/repos/shops_repo.dart';

class DeepLinkNavigator {
  DeepLinkNavigator(this._shopsRepo, this._productsRepo, this._pending);

  final ShopsRepo _shopsRepo;
  final ProductsRepo _productsRepo;
  final PendingDeepLinkManager _pending;
  String? Function()? _currentUser;
  Future<void>? _opening;
  bool _rescan = false;
  int _generation = 0;

  Future<void> handle(AppDeepLink link, {String? install}) async {
    await _pending.save(link, install: install);
    await _drain();
  }

  Future<void> openPendingAfterLogin(String? Function() currentUser) async {
    _currentUser = currentUser;
    await _pending.restore();
    await _drain();
  }

  void resetNavigationReadiness() {
    _generation++;
    _currentUser = null;
    PrintHelper.tag('DeepLink', 'Navigation paused.');
  }

  Future<void> _drain() {
    _rescan = true;
    return _opening ??= Future.microtask(() async {
      try {
        while (_rescan) {
          _rescan = false;
          await _openPending();
        }
      } finally {
        _opening = null;
      }
    });
  }

  Future<void> _openPending() async {
    final user = _currentUser?.call();
    final navigator = appNavigatorKey.currentState;
    if (user == null || navigator == null || !navigator.mounted) {
      PrintHelper.tag('DeepLink', 'Waiting for sign-in and navigator.');
      return;
    }
    final generation = _generation;
    bool ready() =>
        generation == _generation &&
        _currentUser?.call() == user &&
        navigator.mounted &&
        navigator == appNavigatorKey.currentState;

    for (final link in _pending.pending) {
      if (!ready()) break;
      try {
        if (_showing(link) || await _open(link, navigator, ready)) {
          await _pending.complete(link);
        }
      } catch (error) {
        PrintHelper.warning(
          'Opening destination failed (${error.runtimeType}). Retained.',
          tag: 'DeepLink',
        );
        if (ready()) _showMessage(AppStrings.routeDataUnavailable);
      }
    }
  }

  bool _showing(AppDeepLink link) {
    final route = AppRouteTracker.currentSettings;
    final args = route?.arguments;
    if (link.type == AppDeepLinkType.shop) {
      return route?.name == ProductsView.routeName &&
          args is ProductsRouteArguments &&
          args.shop.shopId == link.shopId;
    }
    return route?.name == ProductDetailsView.routeName &&
        args is ProductDetailsRouteArguments &&
        args.product.shopId == link.shopId &&
        args.product.productId == link.productId;
  }

  Future<bool> _open(
    AppDeepLink link,
    NavigatorState navigator,
    bool Function() ready,
  ) async {
    PrintHelper.tag('DeepLink', 'Resolving ${link.type.name}.');
    final shopResult = await _shopsRepo.fetchShopById(link.shopId);
    if (!ready()) return false;
    if (shopResult.isLeft()) return shopResult.fold(_failed, (_) => false);
    final shop = shopResult.getOrElse(() => null);
    if (shop == null ||
        shop.id != link.shopId ||
        !shop.isVisible ||
        !shop.isActive) {
      return _unavailable(AppStrings.shopDataUnavailable);
    }
    final shopArgs = ProductsRouteArguments.fromShop(shop);
    if (!shopArgs.isValid) return _unavailable(AppStrings.shopDataUnavailable);

    ProductDetailsRouteArguments? details;
    final productId = link.productId;
    if (productId != null) {
      final result = await _productsRepo.fetchProductByShopAndId(
        shopId: link.shopId,
        productId: productId,
      );
      if (!ready()) return false;
      if (result.isLeft()) return result.fold(_failed, (_) => false);
      final product = result.getOrElse(() => null);
      if (product == null ||
          product.id != productId ||
          product.shopId != link.shopId ||
          !product.isVisible) {
        return _unavailable(AppStrings.productDataUnavailable);
      }
      details = ProductDetailsRouteArguments.fromModels(
        product: product,
        primaryColor: AppColors.primaryColor,
        shopModel: shop,
      );
      if (!details.isValid) {
        return _unavailable(AppStrings.productDataUnavailable);
      }
    }

    navigator.popUntil((route) => route.isFirst);
    navigator.pushNamed(ProductsView.routeName, arguments: shopArgs);
    if (details != null) {
      navigator.pushNamed(ProductDetailsView.routeName, arguments: details);
    }
    // pushNamed completes on pop. Confirm the actual top route after it builds.
    await WidgetsBinding.instance.endOfFrame;
    final opened = ready() && _showing(link);
    PrintHelper.tag(
      'DeepLink',
      opened ? 'Destination opened.' : 'Navigation interrupted. Retained.',
    );
    return opened;
  }

  bool _failed(Failure failure) {
    PrintHelper.warning(
      'Resolution failed (${failure.kind.name}). Retained.',
      tag: 'DeepLink',
    );
    _showMessage(failure.message, retry: true);
    return false;
  }

  bool _unavailable(String message) {
    PrintHelper.warning('Destination unavailable.', tag: 'DeepLink');
    // A confirmed missing or hidden destination cannot be retried successfully.
    return _showMessage(message);
  }

  bool _showMessage(String message, {bool retry = false}) {
    final context = appNavigatorKey.currentState?.context;
    if (context == null) return false;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return false;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action:
              retry
                  ? SnackBarAction(label: AppStrings.retry, onPressed: _drain)
                  : null,
        ),
      );
    return true;
  }
}
