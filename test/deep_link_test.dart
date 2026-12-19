import 'dart:async';

import 'package:dartz/dartz.dart' show Either, left, right;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/deep_linking/app_deep_link.dart';
import 'package:makanak/core/deep_linking/deep_link_navigator.dart';
import 'package:makanak/core/deep_linking/deep_link_parser.dart';
import 'package:makanak/core/deep_linking/install_referrer_parser.dart';
import 'package:makanak/core/deep_linking/install_referrer_service.dart';
import 'package:makanak/core/deep_linking/pending_deep_link_manager.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/routing/app_route_arguments.dart';
import 'package:makanak/core/routing/app_router.dart';
import 'package:makanak/core/utils/app_navigator_key.dart';
import 'package:makanak/core/utils/app_route_tracker.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_cubit.dart';
import 'package:makanak/features/auth/presentation/views/sign_in_view.dart';
import 'package:makanak/features/shop/data/models/product_model.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';
import 'package:makanak/features/shop/presentation/views/product_details_view.dart';
import 'package:makanak/features/shop/presentation/views/products_view.dart';
import 'package:makanak/features/shops/data/models/shop_model.dart';
import 'package:makanak/features/shops/data/repos/shops_repo.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_repo.dart' show FakeAuthRepo;

const _shop = AppDeepLink.shop(shopId: 'one');
const _product = AppDeepLink.product(shopId: 'one', productId: 'two');
const _model = ShopModel(id: 'one', name: 'Shop', category: 'Food');
const _channel = MethodChannel('makanak/install_referrer');

class _Shops extends Fake implements ShopsRepo {
  final requests = <String>[];
  Future<Either<Failure, ShopModel?>> Function(String)? resolve;

  @override
  Future<Either<Failure, ShopModel?>> fetchShopById(String shopId) async {
    requests.add(shopId);
    if (resolve != null) return resolve!(shopId);
    return right(ShopModel(id: shopId, name: 'Shop', category: 'Food'));
  }
}

class _Products extends Fake implements ProductsRepo {
  ProductModel? product = const ProductModel(
    id: 'two',
    shopId: 'one',
    name: 'Product',
    price: 1,
  );
  @override
  Future<Either<Failure, ProductModel?>> fetchProductByShopAndId({
    required String shopId,
    required String productId,
  }) async => right(product);
}

class _BrokenStorage extends Fake implements SharedPreferences {
  @override
  Object? get(String key) => null;
  @override
  Future<bool> setString(String key, String value) async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PendingDeepLinkManager pending;
  late DeepLinkNavigator links;
  late _Shops shops;
  late _Products products;
  late List<String> pushes;
  late String? user;
  late String referrer;
  late int calls;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void restart({PendingDeepLinkManager? storage}) {
    pending = storage ?? PendingDeepLinkManager();
    links = DeepLinkNavigator(shops, products, pending);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    shops = _Shops();
    products = _Products();
    pushes = [];
    user = null;
    calls = 0;
    referrer = 'shopId=one';
    restart();
    messenger.setMockMethodCallHandler(_channel, (call) async {
      if (call.method != 'getInstallReferrer') throw MissingPluginException();
      calls++;
      return referrer;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
    AppRouteTracker.currentSettings = null;
  });

  Future<void> install([String id = 'install-1']) =>
      InstallReferrerService(
        const InstallReferrerParser(),
        links,
        pending,
        installationId: () async => id,
      ).initialize();

  Future<void> mount(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: appNavigatorKey,
        navigatorObservers: [appRouteObserver],
        home: const Scaffold(),
        onGenerateRoute: (settings) {
          pushes.add(settings.name!);
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const Scaffold(),
          );
        },
      ),
    );
  }

  Future<void> finish(WidgetTester tester, Future<void> action) async {
    await tester.pumpAndSettle();
    await action;
  }

  Future<void> ready(WidgetTester tester) {
    user = 'user';
    return finish(tester, links.openPendingAfterLogin(() => user));
  }

  test('supports HTTPS and custom schemes for shops and products', () {
    const parser = DeepLinkParser();
    for (final prefix in [
      'makanak://shops',
      'https://momen56.github.io/shops',
    ]) {
      expect(parser.parse(Uri.parse('$prefix/one')), _shop);
      expect(parser.parse(Uri.parse('$prefix/one/products/two')), _product);
    }
    expect(parser.parse(Uri.parse('https://example.com/shops/one')), isNull);
    expect(parser.parse(Uri.parse('makanak://shops/bad%2Fid')), isNull);
    expect(parser.parse(Uri.parse('makanak://shops/one/products/')), isNull);
    expect(
      const InstallReferrerParser().parse('shopId=one&productId='),
      isNull,
    );
    expect(const InstallReferrerParser().parse('shopId=%ZZ'), isNull);
  });

  for (final product in [false, true]) {
    testWidgets(
      'fresh Play install opens the requested ${product ? 'product' : 'shop'} after login',
      (tester) async {
        await mount(tester);
        if (product) referrer = 'shopId=one&productId=two';
        await install();
        expect(pending.pending, [product ? _product : _shop]);
        expect(shops.requests, isEmpty);
        expect(pushes, isEmpty);
        await ready(tester);
        expect(pushes, [
          ProductsView.routeName,
          if (product) ProductDetailsView.routeName,
        ]);
        expect(pending.pending, isEmpty);
        restart();
        await install();
        expect(calls, 1);
        expect(pending.pending, isEmpty);
      },
    );
  }

  testWidgets('termination before sign-in and restart preserve the product', (
    tester,
  ) async {
    referrer = 'shopId=one&productId=two';
    await install();
    restart();
    await (await SharedPreferences.getInstance()).reload();
    await install();
    expect(pending.pending, [_product]);
    await mount(tester);
    await ready(tester);
    expect(pushes.last, ProductDetailsView.routeName);
    expect(calls, 1);
  });

  test(
    'same destination on a new installation is accepted despite old marker',
    () async {
      await install();
      await pending.complete(_shop);
      restart();
      await install('install-2');
      expect(calls, 2);
      expect(pending.pending, [_shop]);
    },
  );

  test(
    'failed storage keeps the link in memory and does not acknowledge Play',
    () async {
      restart(
        storage: PendingDeepLinkManager(
          preferences: () async => _BrokenStorage(),
        ),
      );
      await install();
      expect(pending.pending, [_shop]);
      expect(await pending.processedInstall('install-1'), isFalse);
      await install();
      expect(calls, 2);
    },
  );

  testWidgets('logged-out link waits for both a user and a mounted navigator', (
    tester,
  ) async {
    await links.handle(_shop);
    await links.openPendingAfterLogin(() => user);
    user = 'user';
    await links.openPendingAfterLogin(() => user);
    expect(shops.requests, isEmpty);
    await mount(tester);
    await ready(tester);
    expect(pushes, [ProductsView.routeName]);
  });

  testWidgets(
    'authenticated duplicate deliveries open once, a later tap after pop works',
    (tester) async {
      await mount(tester);
      await ready(tester);
      await finish(
        tester,
        Future.wait([links.handle(_shop), links.handle(_shop), install()]),
      );
      expect(calls, 1);
      expect(await pending.processedInstall('install-1'), isTrue);
      await finish(tester, links.handle(_shop));
      expect(pushes, [ProductsView.routeName]);
      appNavigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      await finish(tester, links.handle(_shop));
      expect(pushes.length, 2);
    },
  );

  testWidgets('network failure retains pending until a retry completes', (
    tester,
  ) async {
    await mount(tester);
    await ready(tester);
    shops.resolve =
        (_) async => left(const Failure.network(AppStrings.authNetworkError));
    await finish(tester, links.handle(_shop));
    expect(pushes, isEmpty);
    expect(pending.pending, [_shop]);
    restart();
    await pending.restore();
    expect(pending.pending, [_shop]);
    shops.resolve = null;
    await ready(tester);
    expect(pushes, [ProductsView.routeName]);
    expect(pending.pending, isEmpty);
  });

  testWidgets(
    'hidden shop and missing or mismatched product finish with a message',
    (tester) async {
      await mount(tester);
      await ready(tester);
      shops.resolve =
          (_) async => right(
            const ShopModel(
              id: 'one',
              name: 'S',
              category: 'C',
              isVisible: false,
            ),
          );
      await finish(tester, links.handle(_shop));
      expect(find.text(AppStrings.shopDataUnavailable), findsOneWidget);
      shops.resolve = null;
      products.product = null;
      await finish(tester, links.handle(_product));
      expect(find.text(AppStrings.productDataUnavailable), findsOneWidget);
      products.product = const ProductModel(
        id: 'two',
        shopId: 'other',
        name: 'P',
        price: 1,
      );
      await finish(tester, links.handle(_product));
      expect(pushes, isEmpty);
      expect(pending.pending, isEmpty);
    },
  );

  testWidgets(
    'logout mid-resolution retains both an in-flight link and a new link',
    (tester) async {
      await mount(tester);
      await ready(tester);
      final request = Completer<Either<Failure, ShopModel?>>();
      shops.resolve = (_) => request.future;
      final first = links.handle(_shop);
      await tester.pump();
      final second = links.handle(_product);
      await tester.pump();
      expect(pending.pending, [_shop, _product]);
      links.resetNavigationReadiness();
      request.complete(right(_model));
      await finish(tester, Future.wait([first, second]));
      expect(pushes, isEmpty);
      restart();
      shops.resolve = null;
      await ready(tester);
      expect(pushes, [
        ProductsView.routeName,
        ProductsView.routeName,
        ProductDetailsView.routeName,
      ]);
      expect(pending.pending, isEmpty);
    },
  );

  testWidgets('normal startup has no destination or navigation', (
    tester,
  ) async {
    await mount(tester);
    referrer = 'utm_source=google-play';
    await install();
    await ready(tester);
    expect(pushes, isEmpty);
    expect(shops.requests, isEmpty);
  });

  testWidgets(
    'manual shop route with no valid session shows login without a cart',
    (tester) async {
      final repo = FakeAuthRepo();
      final cubit = AuthCubit(repo);
      addTearDown(repo.events.close);
      addTearDown(cubit.close);
      await cubit.initialize();
      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            navigatorKey: appNavigatorKey,
            home: const Scaffold(),
            onGenerateRoute: onGenerateRoute,
          ),
        ),
      );
      appNavigatorKey.currentState!.pushNamed(
        ProductsView.routeName,
        arguments: ProductsRouteArguments.fromShop(_model),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SignInView), findsOneWidget);
      expect(find.byType(ProductsView), findsNothing);
    },
  );
}
